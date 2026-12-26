"""Allow machine reads in the shared AI usage count.

Revision ID: 0010_ai_calls_machine
Revises: 0009_ai_calls
Create Date: 2026-12-26 00:00:00.000000+00:00
"""

from __future__ import annotations

from collections.abc import Sequence

from alembic import op

revision: str = "0010_ai_calls_machine"
down_revision: str | None = "0009_ai_calls"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.drop_constraint("kind", "ai_calls", type_="check")
    op.create_check_constraint(
        "kind", "ai_calls", "kind in ('meal_photo', 'meal_text', 'scale', 'machine')"
    )


def downgrade() -> None:
    # Wait for in-flight reservations before deleting, then hold the lock through the swap.
    op.execute("LOCK TABLE ai_calls IN ACCESS EXCLUSIVE MODE")
    op.execute("DELETE FROM ai_calls WHERE kind = 'machine'")
    op.drop_constraint("kind", "ai_calls", type_="check")
    op.create_check_constraint("kind", "ai_calls", "kind in ('meal_photo', 'meal_text', 'scale')")
