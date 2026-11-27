"""Tailor accounts, verification documents (shared with riders) and workshops."""

import uuid
from datetime import date, datetime, time
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Numeric, Sequence, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base, Entity, SoftDelete, str_enum
from app.modules.catalog.models import Service
from app.modules.users.models import User

tailor_code_seq = Sequence("tailor_code_seq", start=1, metadata=Base.metadata)


class VerificationStatus(StrEnum):
    DRAFT = "draft"
    SUBMITTED = "submitted"
    APPROVED = "approved"
    REJECTED = "rejected"


class DocumentType(StrEnum):
    CNIC_FRONT = "cnic_front"
    CNIC_BACK = "cnic_back"
    SELFIE = "selfie"
    BUSINESS_PROOF = "business_proof"
    SHOP_PHOTO = "shop_photo"
    TAX = "tax"
    BANK_PROOF = "bank_proof"
    DRIVING_LICENSE = "driving_license"
    VEHICLE_REGISTRATION = "vehicle_registration"
    VEHICLE_PHOTO = "vehicle_photo"
    INSURANCE = "insurance"


class DocumentStatus(StrEnum):
    PENDING = "pending"
    VERIFIED = "verified"
    REJECTED = "rejected"


class Specialization(StrEnum):
    MENS = "mens_wear"
    WOMENS = "womens_wear"
    KIDS = "kids_wear"
    FORMAL = "formal_wear"
    PARTY = "party_wear"
    BRIDAL = "bridal_wear"
    CASUAL = "casual_wear"
    UNIFORMS = "uniforms"
    CUSTOM = "custom_stitching"
    ALTERATIONS = "alterations"


class ClosureKind(StrEnum):
    HOLIDAY = "holiday"
    LEAVE = "leave"
    TEMPORARY = "temporary"


class DayStatus(StrEnum):
    AVAILABLE = "available"
    LIMITED = "limited"
    CLOSED = "closed"


class VerificationDocument(Entity):
    __tablename__ = "verification_documents"
    __table_args__ = (UniqueConstraint("user_id", "doc_type"),)

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    doc_type: Mapped[DocumentType] = mapped_column(str_enum(DocumentType))
    file_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("files.id", ondelete="RESTRICT"))
    status: Mapped[DocumentStatus] = mapped_column(str_enum(DocumentStatus), default=DocumentStatus.PENDING)
    expiry_date: Mapped[date | None]
    review_note: Mapped[str | None] = mapped_column(String(300))
    reviewed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    reviewed_at: Mapped[datetime | None]


class Tailor(Entity):
    __tablename__ = "tailors"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True)
    code: Mapped[str] = mapped_column(String(20), unique=True)
    verification_status: Mapped[VerificationStatus] = mapped_column(
        str_enum(VerificationStatus), default=VerificationStatus.DRAFT, index=True
    )
    experience_years: Mapped[int] = mapped_column(default=0)
    submitted_at: Mapped[datetime | None]
    reviewed_at: Mapped[datetime | None]
    reviewed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    rejection_reason: Mapped[str | None] = mapped_column(String(300))
    user: Mapped[User] = relationship(foreign_keys=[user_id], lazy="joined")
    workshop: Mapped["Workshop | None"] = relationship(back_populates="tailor", lazy="selectin")


class Workshop(Entity):
    __tablename__ = "workshops"
    __table_args__ = (
        CheckConstraint("daily_capacity > 0 AND weekly_capacity > 0", name="capacity"),
        CheckConstraint("max_orders_per_day > 0", name="max_per_day"),
    )

    tailor_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("tailors.id", ondelete="CASCADE"), unique=True)
    name: Mapped[str] = mapped_column(String(120), index=True)
    business_type: Mapped[str] = mapped_column(String(60), default="Tailor Shop / Workshop")
    description: Mapped[str] = mapped_column(String(300), default="")
    phone: Mapped[str | None] = mapped_column(String(20))
    address: Mapped[str] = mapped_column(String(200), default="")
    area: Mapped[str] = mapped_column(String(100), default="")
    city: Mapped[str] = mapped_column(String(80), default="", index=True)
    latitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    longitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    logo_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"))
    cover_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"))
    accepting_orders: Mapped[bool] = mapped_column(default=True)
    auto_accept: Mapped[bool] = mapped_column(default=False)
    home_fitting: Mapped[bool] = mapped_column(default=False)
    max_orders_per_day: Mapped[int] = mapped_column(default=5)
    daily_capacity: Mapped[int] = mapped_column(default=5)
    weekly_capacity: Mapped[int] = mapped_column(default=30)
    min_order_value: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    # Denormalised from reviews, recalculated by the reviews service.
    rating_avg: Mapped[Decimal] = mapped_column(Numeric(3, 2), default=Decimal("0"))
    rating_count: Mapped[int] = mapped_column(default=0)

    tailor: Mapped[Tailor] = relationship(back_populates="workshop", lazy="joined")
    specializations: Mapped[list["WorkshopSpecialization"]] = relationship(
        cascade="all, delete-orphan", lazy="selectin"
    )
    services: Mapped[list["WorkshopService"]] = relationship(cascade="all, delete-orphan", lazy="selectin")
    hours: Mapped[list["WorkshopHours"]] = relationship(
        cascade="all, delete-orphan", order_by="WorkshopHours.weekday", lazy="selectin"
    )


class WorkshopSpecialization(Base):
    __tablename__ = "workshop_specializations"

    workshop_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("workshops.id", ondelete="CASCADE"), primary_key=True
    )
    specialization: Mapped[Specialization] = mapped_column(str_enum(Specialization), primary_key=True)


class WorkshopService(Entity):
    __tablename__ = "workshop_services"
    __table_args__ = (
        UniqueConstraint("workshop_id", "service_id"),
        CheckConstraint("price >= 0", name="price"),
        CheckConstraint("max_days >= min_days", name="days"),
    )

    workshop_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("workshops.id", ondelete="CASCADE"), index=True)
    service_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("services.id", ondelete="RESTRICT"), index=True)
    price: Mapped[Decimal]
    min_days: Mapped[int]
    max_days: Mapped[int]
    is_active: Mapped[bool] = mapped_column(default=True)
    service: Mapped[Service] = relationship(lazy="joined")


class WorkshopHours(Entity):
    __tablename__ = "workshop_availability"
    __table_args__ = (
        UniqueConstraint("workshop_id", "weekday"),
        CheckConstraint("weekday BETWEEN 0 AND 6", name="weekday"),
        CheckConstraint("NOT is_open OR (opens IS NOT NULL AND closes > opens)", name="times"),
    )

    workshop_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("workshops.id", ondelete="CASCADE"), index=True)
    weekday: Mapped[int]  # 0 = Monday
    is_open: Mapped[bool] = mapped_column(default=True)
    opens: Mapped[time | None]
    closes: Mapped[time | None]


class WorkshopClosure(Entity):
    __tablename__ = "workshop_holidays"
    __table_args__ = (CheckConstraint("end_date >= start_date", name="range"),)

    workshop_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("workshops.id", ondelete="CASCADE"), index=True)
    kind: Mapped[ClosureKind] = mapped_column(str_enum(ClosureKind))
    title: Mapped[str] = mapped_column(String(100))
    start_date: Mapped[date]
    end_date: Mapped[date]
    reason: Mapped[str | None] = mapped_column(String(200))


class WorkshopDayOverride(Entity):
    """Availability calendar and per-day capacity override."""

    __tablename__ = "workshop_capacity"
    __table_args__ = (UniqueConstraint("workshop_id", "day"),)

    workshop_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("workshops.id", ondelete="CASCADE"), index=True)
    day: Mapped[date]
    status: Mapped[DayStatus] = mapped_column(str_enum(DayStatus))
    capacity: Mapped[int | None]


class PortfolioItem(Entity, SoftDelete):
    __tablename__ = "portfolio_items"

    workshop_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("workshops.id", ondelete="CASCADE"), index=True)
    file_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("files.id", ondelete="RESTRICT"))
    title: Mapped[str] = mapped_column(String(120), default="")
    category: Mapped[Specialization | None] = mapped_column(str_enum(Specialization))
