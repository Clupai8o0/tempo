"""Account and device sync, with transaction-ordered per-user revisions."""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0011_account_sync"
down_revision = "0010_ai_calls_machine"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "user_sync",
        sa.Column(
            "user_id", sa.UUID(), sa.ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
        ),
        sa.Column("rev", sa.BigInteger(), nullable=False, server_default="0"),
    )
    for table in ("exercises", "workout_sessions", "exercise_sets"):
        op.add_column(table, sa.Column("rev", sa.BigInteger(), nullable=False, server_default="0"))
    for column in (
        sa.Column("time_zone", sa.Text()),
        sa.Column("local_day", sa.Date()),
        sa.Column("local_hour", sa.SmallInteger()),
        sa.Column("quiet", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("feel", sa.Text()),
        sa.Column("source", sa.Text()),
        sa.Column("legacy_sets", sa.Integer()),
        sa.Column("legacy_volume_kg", sa.Numeric()),
        sa.Column("sync_ready", sa.Boolean(), nullable=False, server_default=sa.text("true")),
    ):
        op.add_column("workout_sessions", column)
    op.create_check_constraint("local_hour", "workout_sessions", "local_hour BETWEEN 0 AND 23")
    op.create_check_constraint(
        "source", "workout_sessions", "source IN ('live','backfill','import')"
    )
    for column in (
        sa.Column("block", sa.Integer()),
        sa.Column("seq", sa.Integer()),
        sa.Column("done_at", sa.DateTime(timezone=True)),
        sa.Column("local_day", sa.Date()),
        sa.Column("entered_weight", sa.Numeric()),
        sa.Column("entered_unit", sa.Text()),
    ):
        op.add_column("exercise_sets", column)
    op.create_check_constraint("entered_unit", "exercise_sets", "entered_unit IN ('kg','lb')")
    op.add_column("exercises", sa.Column("app_move", postgresql.JSONB()))
    op.add_column("exercises", sa.Column("client_key", sa.Text()))
    # Today's date alone is midnight UTC, up to 14 hours away where today has already begun.
    op.execute(
        "UPDATE workout_sessions "
        "SET sync_ready = (performed_at <= CURRENT_TIMESTAMP + interval '14 hours')"
    )
    # One stable ordering across tables, including tombstones, before any trigger runs.
    op.execute("""
        CREATE TEMP TABLE sync_backfill ON COMMIT DROP AS
        SELECT kind, id, user_id,
               row_number() OVER (PARTITION BY user_id ORDER BY kind, created_at, id) AS rev
        FROM (
            SELECT 0 AS kind, id, created_by_user_id AS user_id, created_at
            FROM exercises WHERE created_by_user_id IS NOT NULL
            UNION ALL SELECT 1, id, user_id, created_at FROM workout_sessions
            UNION ALL SELECT 2, id, user_id, created_at FROM exercise_sets
        ) rows
    """)
    for kind, table in enumerate(("exercises", "workout_sessions", "exercise_sets")):
        op.execute(
            f"UPDATE {table} t SET rev=b.rev FROM sync_backfill b WHERE b.kind={kind} AND t.id=b.id"
        )
    op.execute("""
        INSERT INTO user_sync(user_id, rev)
        SELECT u.id, coalesce(max(b.rev), 0) FROM users u
        LEFT JOIN sync_backfill b ON b.user_id=u.id GROUP BY u.id
    """)
    op.execute("""
        CREATE FUNCTION assign_sync_rev() RETURNS trigger LANGUAGE plpgsql AS $$
        DECLARE owner uuid; ignored text[] := ARRAY['is_pr','pr_type','rev'];
        BEGIN
            IF TG_TABLE_NAME = 'exercises' THEN
                owner := NEW.created_by_user_id;
                ignored := ignored || ARRAY['updated_at'];
                ignored := ignored || ARRAY(SELECT key FROM jsonb_object_keys(to_jsonb(NEW)) key
                                             WHERE key LIKE 'illustration_%');
                IF owner IS NULL THEN
                    NEW.rev := 0;
                    RETURN NEW;
                END IF;
            ELSE
                owner := NEW.user_id;
            END IF;
            IF TG_OP = 'UPDATE' THEN
                IF (to_jsonb(NEW) - ignored) = (to_jsonb(OLD) - ignored) THEN
                    NEW.rev := OLD.rev;
                    RETURN NEW;
                END IF;
            END IF;
            IF TG_TABLE_NAME = 'workout_sessions' THEN
                NEW.sync_ready := NEW.performed_at <= clock_timestamp() + interval '14 hours';
            END IF;
            INSERT INTO user_sync(user_id, rev) VALUES(owner, 1)
            ON CONFLICT (user_id) DO UPDATE SET rev = user_sync.rev + 1
            RETURNING rev INTO NEW.rev;
            RETURN NEW;
        END $$
    """)
    for table in ("workout_sessions", "exercise_sets", "exercises"):
        op.execute(
            f"CREATE TRIGGER {table}_sync_rev BEFORE INSERT OR UPDATE ON {table} FOR EACH ROW EXECUTE FUNCTION assign_sync_rev()"
        )
        owner = "created_by_user_id" if table == "exercises" else "user_id"
        op.create_index(
            f"{table}_sync_idx",
            table,
            [owner, "rev"],
            postgresql_where=(
                sa.text("created_by_user_id IS NOT NULL") if table == "exercises" else None
            ),
        )
    op.execute("""
        INSERT INTO oauth_clients(client_id, client_name, redirect_uris, is_dynamic, scope)
        VALUES ('tempo-ios', 'Tempo for iPhone', ARRAY['com.clupai.tempo:/oauth/callback'],
                false, 'workouts.read workouts.write') ON CONFLICT (client_id) DO NOTHING
    """)


def downgrade() -> None:
    op.execute("DELETE FROM oauth_clients WHERE client_id='tempo-ios' AND NOT is_dynamic")
    for table in ("workout_sessions", "exercise_sets", "exercises"):
        op.execute(f"DROP TRIGGER {table}_sync_rev ON {table}")
        op.drop_index(f"{table}_sync_idx", table_name=table)
        op.drop_column(table, "rev")
    op.execute("DROP FUNCTION assign_sync_rev()")
    op.drop_constraint("source", "workout_sessions", type_="check")
    op.drop_constraint("local_hour", "workout_sessions", type_="check")
    op.drop_constraint("entered_unit", "exercise_sets", type_="check")
    for column in (
        "time_zone",
        "local_day",
        "local_hour",
        "quiet",
        "feel",
        "source",
        "legacy_sets",
        "legacy_volume_kg",
        "sync_ready",
    ):
        op.drop_column("workout_sessions", column)
    for column in ("block", "seq", "done_at", "local_day", "entered_weight", "entered_unit"):
        op.drop_column("exercise_sets", column)
    op.drop_column("exercises", "app_move")
    op.drop_column("exercises", "client_key")
    op.drop_table("user_sync")
