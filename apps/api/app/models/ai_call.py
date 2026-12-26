"""``ai_calls``: one row per paid model read, which is all the usage cap counts (docs/23).

No photo, note or reply is ever stored.
"""

from __future__ import annotations

import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, ForeignKey, Index, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, created_at_col, uuid_pk

AI_CALL_KINDS = ("meal_photo", "meal_text", "scale", "machine")


class AiCall(Base):
    __tablename__ = "ai_calls"
    __table_args__ = (
        CheckConstraint("kind in ('meal_photo', 'meal_text', 'scale', 'machine')", name="kind"),
        Index("ai_calls_user_created_idx", "user_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = uuid_pk()
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    kind: Mapped[str] = mapped_column(Text, nullable=False)
    created_at: Mapped[datetime] = created_at_col()
