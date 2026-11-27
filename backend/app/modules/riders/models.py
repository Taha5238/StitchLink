import uuid
from datetime import date, datetime, time
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Numeric, Sequence, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.types import Integer

from app.core.database import Base, Entity, str_enum
from app.modules.tailors.models import VerificationStatus
from app.modules.users.models import User

rider_code_seq = Sequence("rider_code_seq", start=10001, metadata=Base.metadata)


class VehicleType(StrEnum):
    MOTORCYCLE = "motorcycle"
    SCOOTER = "scooter"
    CAR = "car"
    VAN = "van"


class RegistrationType(StrEnum):
    PERSONAL = "personal"
    COMMERCIAL = "commercial"


class Rider(Entity):
    __tablename__ = "riders"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True)
    code: Mapped[str] = mapped_column(String(20), unique=True)
    verification_status: Mapped[VerificationStatus] = mapped_column(
        str_enum(VerificationStatus), default=VerificationStatus.DRAFT, index=True
    )
    city: Mapped[str] = mapped_column(String(80), default="")
    address: Mapped[str] = mapped_column(String(200), default="")
    cnic_encrypted: Mapped[str | None] = mapped_column(String(255))
    cnic_expiry: Mapped[date | None]
    emergency_name: Mapped[str | None] = mapped_column(String(120))
    emergency_relation: Mapped[str | None] = mapped_column(String(40))
    emergency_phone: Mapped[str | None] = mapped_column(String(20))
    submitted_at: Mapped[datetime | None]
    reviewed_at: Mapped[datetime | None]
    reviewed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    rejection_reason: Mapped[str | None] = mapped_column(String(300))

    is_online: Mapped[bool] = mapped_column(default=False, index=True)
    auto_schedule: Mapped[bool] = mapped_column(default=False)
    latitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    longitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    location_at: Mapped[datetime | None]
    break_enabled: Mapped[bool] = mapped_column(default=False)
    break_start: Mapped[time | None]
    break_end: Mapped[time | None]
    break_weekdays: Mapped[list[int]] = mapped_column(ARRAY(Integer), default=list)
    rating_avg: Mapped[Decimal] = mapped_column(Numeric(3, 2), default=Decimal("0"))
    rating_count: Mapped[int] = mapped_column(default=0)

    user: Mapped[User] = relationship(foreign_keys=[user_id], lazy="joined")
    vehicle: Mapped["RiderVehicle | None"] = relationship(cascade="all, delete-orphan", lazy="selectin")
    schedule: Mapped[list["RiderSchedule"]] = relationship(
        cascade="all, delete-orphan", order_by="RiderSchedule.weekday", lazy="selectin"
    )


class RiderVehicle(Entity):
    __tablename__ = "rider_vehicles"

    rider_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("riders.id", ondelete="CASCADE"), unique=True)
    vehicle_type: Mapped[VehicleType] = mapped_column(str_enum(VehicleType))
    brand: Mapped[str] = mapped_column(String(60))
    model: Mapped[str] = mapped_column(String(60))
    year: Mapped[int]
    color: Mapped[str] = mapped_column(String(30))
    registration_number: Mapped[str] = mapped_column(String(30), unique=True)
    registration_type: Mapped[RegistrationType] = mapped_column(
        str_enum(RegistrationType), default=RegistrationType.PERSONAL
    )
    registration_expiry: Mapped[date | None]


class RiderSchedule(Entity):
    __tablename__ = "rider_schedules"
    __table_args__ = (
        UniqueConstraint("rider_id", "weekday"),
        CheckConstraint("weekday BETWEEN 0 AND 6", name="weekday"),
        CheckConstraint("NOT enabled OR ends > starts", name="times"),
    )

    rider_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("riders.id", ondelete="CASCADE"), index=True)
    weekday: Mapped[int]
    enabled: Mapped[bool] = mapped_column(default=True)
    starts: Mapped[time]
    ends: Mapped[time]


class RiderOnlineSession(Entity):
    __tablename__ = "rider_online_sessions"

    rider_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("riders.id", ondelete="CASCADE"), index=True)
    started_at: Mapped[datetime]
    ended_at: Mapped[datetime | None]


class RiderLocation(Entity):
    __tablename__ = "rider_locations"

    rider_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("riders.id", ondelete="CASCADE"), index=True)
    task_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("delivery_tasks.id", ondelete="SET NULL"), index=True
    )
    latitude: Mapped[Decimal] = mapped_column(Numeric(9, 6))
    longitude: Mapped[Decimal] = mapped_column(Numeric(9, 6))
    accuracy_m: Mapped[Decimal | None] = mapped_column(Numeric(8, 2))
    recorded_at: Mapped[datetime] = mapped_column(index=True)
