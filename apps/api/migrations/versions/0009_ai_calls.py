"""ai_calls: the usage cap for model reads (docs/23). One new table, nothing altered.

Revision ID: 0009_ai_calls
Revises: 0008_planned_sets
Create Date: 2026-12-24 00:00:00.000000+00:00
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0009_ai_calls"
down_revision: str | None = "0008_planned_sets"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "ai_calls",
        sa.Column(
            "id",
            sa.dialects.postgresql.UUID(as_uuid=True),
            primary_key=True,
            server_default=sa.text("gen_random_uuid()"),
        ),
        sa.Column(
            "user_id",
            sa.dialects.postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("kind", sa.Text(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.text("now()"),
        ),
        # Bare name: the naming convention adds the table prefix and suffix.
        sa.CheckConstraint("kind in ('meal_photo', 'meal_text', 'scale')", name="kind"),
    )
    op.create_index("ai_calls_user_created_idx", "ai_calls", ["user_id", "created_at"])


def downgrade() -> None:
    op.drop_index("ai_calls_user_created_idx", table_name="ai_calls")
    op.drop_table("ai_calls")
