import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, str_enum
from app.modules.orders.models import OrderImage, ProductionStage


class FittingStatus(StrEnum):
    SCHEDULED = "scheduled"
    COMPLETED = "completed"
    CANCELLED = "cancelled"


class FittingLocation(StrEnum):
    SHOP = "shop"
    HOME = "home"


class FitSatisfaction(StrEnum):
    PERFECT = "perfect"
    MINOR = "minor_adjustments"
    MAJOR = "major_changes"


class RevisionStatus(StrEnum):
    REQUESTED = "requested"
    APPROVED = "approved"
    REJECTED = "rejected"
    IN_PROGRESS = "in_progress"
    READY = "ready_for_refitting"
    COMPLETED = "completed"


class ProductionUpdate(Entity):
    __tablename__ = "production_updates"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    stage: Mapped[ProductionStage] = mapped_column(str_enum(ProductionStage))
    note: Mapped[str | None] = mapped_column(String(300))
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    photos: Mapped[list[OrderImage]] = relationship(viewonly=True, lazy="selectin")


class QualityCheck(Entity):
    __tablename__ = "quality_checks"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    checked_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    passed: Mapped[bool]
    note: Mapped[str | None] = mapped_column(String(300))
    items: Mapped[list["QualityCheckItem"]] = relationship(cascade="all, delete-orphan", lazy="selectin")


class QualityCheckItem(Entity):
    __tablename__ = "quality_check_items"
    __table_args__ = (UniqueConstraint("check_id", "code"),)

    check_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("quality_checks.id", ondelete="CASCADE"))
    code: Mapped[str] = mapped_column(String(40))
    passed: Mapped[bool]


class Fitting(Entity):
    __tablename__ = "fittings"
    __table_args__ = (
        CheckConstraint("ends_at > starts_at", name="times"),
        CheckConstraint("rating IS NULL OR rating BETWEEN 1 AND 5", name="rating"),
    )

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    status: Mapped[FittingStatus] = mapped_column(str_enum(FittingStatus), default=FittingStatus.SCHEDULED)
    location: Mapped[FittingLocation] = mapped_column(str_enum(FittingLocation))
    starts_at: Mapped[datetime] = mapped_column(index=True)
    ends_at: Mapped[datetime]
    rating: Mapped[int | None]
    feedback: Mapped[str | None] = mapped_column(String(300))
    satisfaction: Mapped[FitSatisfaction | None] = mapped_column(str_enum(FitSatisfaction))
    cancel_reason: Mapped[str | None] = mapped_column(String(200))


class Revision(Entity):
    __tablename__ = "revisions"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    status: Mapped[RevisionStatus] = mapped_column(
        str_enum(RevisionStatus), default=RevisionStatus.REQUESTED, index=True
    )
    changes: Mapped[list[str]] = mapped_column(ARRAY(String(40)))
    details: Mapped[str] = mapped_column(String(300))
    response_note: Mapped[str | None] = mapped_column(String(300))
    completion_notes: Mapped[str | None] = mapped_column(String(300))
    completed_at: Mapped[datetime | None]
    photos: Mapped[list[OrderImage]] = relationship(viewonly=True, lazy="selectin")
