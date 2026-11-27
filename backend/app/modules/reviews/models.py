import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, str_enum
from app.modules.users.models import User


class ReviewTarget(StrEnum):
    WORKSHOP = "workshop"
    RIDER = "rider"


class Review(Entity):
    __tablename__ = "reviews"
    __table_args__ = (
        UniqueConstraint("order_id", "author_id", "target"),
        CheckConstraint("rating BETWEEN 1 AND 5", name="rating"),
        CheckConstraint(
            "(target = 'workshop' AND workshop_id IS NOT NULL) OR (target = 'rider' AND rider_id IS NOT NULL)",
            name="target",
        ),
    )

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    author_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    target: Mapped[ReviewTarget] = mapped_column(str_enum(ReviewTarget))
    workshop_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("workshops.id", ondelete="CASCADE"), index=True
    )
    rider_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("riders.id", ondelete="CASCADE"), index=True)
    rating: Mapped[int]
    quality: Mapped[int | None]
    fitting: Mapped[int | None]
    timeliness: Mapped[int | None]
    communication: Mapped[int | None]
    comment: Mapped[str | None] = mapped_column(String(500))
    response: Mapped[str | None] = mapped_column(String(300))
    responded_at: Mapped[datetime | None]
    is_hidden: Mapped[bool] = mapped_column(default=False)
    author: Mapped[User] = relationship(lazy="joined")
