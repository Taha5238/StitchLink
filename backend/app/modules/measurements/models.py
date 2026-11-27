import uuid
from datetime import datetime
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Numeric, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, SoftDelete, str_enum
from app.modules.catalog.models import GarmentType, MeasurementField


class Unit(StrEnum):
    INCH = "in"
    CM = "cm"


class MeasurementSource(StrEnum):
    MANUAL = "manual"
    AI = "ai"
    TAILOR = "tailor"


class MeasurementProfile(Entity, SoftDelete):
    __tablename__ = "measurement_profiles"

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    garment_type_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("garment_types.id", ondelete="RESTRICT"))
    name: Mapped[str] = mapped_column(String(80))
    unit: Mapped[Unit] = mapped_column(str_enum(Unit), default=Unit.INCH)
    is_default: Mapped[bool] = mapped_column(default=False)
    garment_type: Mapped[GarmentType] = relationship(lazy="joined")
    versions: Mapped[list["MeasurementVersion"]] = relationship(
        cascade="all, delete-orphan",
        order_by="MeasurementVersion.number.desc()",
        lazy="selectin",
        back_populates="profile",
    )


class MeasurementVersion(Entity):
    """Immutable once written; orders reference a version, so later edits never change an order."""

    __tablename__ = "measurement_versions"
    __table_args__ = (UniqueConstraint("profile_id", "number"),)

    profile_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("measurement_profiles.id", ondelete="CASCADE"), index=True
    )
    number: Mapped[int]
    source: Mapped[MeasurementSource] = mapped_column(str_enum(MeasurementSource))
    notes: Mapped[str | None] = mapped_column(String(500))
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    ai_job_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("ai_measurement_jobs.id", ondelete="SET NULL"))
    approved_at: Mapped[datetime | None]  # customer approval
    tailor_confirmed_at: Mapped[datetime | None]
    tailor_confirmed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    profile: Mapped[MeasurementProfile] = relationship(back_populates="versions")
    values: Mapped[list["MeasurementValue"]] = relationship(cascade="all, delete-orphan", lazy="selectin")


class MeasurementValue(Entity):
    __tablename__ = "measurement_values"
    __table_args__ = (
        UniqueConstraint("version_id", "field_id"),
        CheckConstraint("value_cm > 0", name="value"),
    )

    version_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("measurement_versions.id", ondelete="CASCADE"), index=True
    )
    field_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("measurement_fields.id", ondelete="RESTRICT"))
    value_cm: Mapped[Decimal] = mapped_column(Numeric(6, 2))
    field: Mapped[MeasurementField] = relationship(lazy="joined")
