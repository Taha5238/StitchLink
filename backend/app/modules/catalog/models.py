import uuid
from datetime import date
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Numeric, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, SoftDelete, str_enum


class OrderType(StrEnum):
    STITCHING = "stitching"
    ALTERATION = "alteration"


class BodySection(StrEnum):
    UPPER = "upper"
    LOWER = "lower"


class UrgencyCode(StrEnum):
    NORMAL = "normal"
    FAST = "fast"
    EXPRESS = "express"


class CouponKind(StrEnum):
    PERCENT = "percent"
    FIXED = "fixed"


class ServiceCategory(Entity):
    __tablename__ = "service_categories"

    name: Mapped[str] = mapped_column(String(80), unique=True)
    slug: Mapped[str] = mapped_column(String(80), unique=True)
    icon: Mapped[str] = mapped_column(String(60), default="scissors")
    description: Mapped[str] = mapped_column(String(300), default="")
    is_active: Mapped[bool] = mapped_column(default=True)
    sort_order: Mapped[int] = mapped_column(default=0)


class MeasurementField(Entity):
    __tablename__ = "measurement_fields"
    __table_args__ = (CheckConstraint("min_cm > 0 AND max_cm > min_cm", name="range"),)

    code: Mapped[str] = mapped_column(String(40), unique=True)
    label: Mapped[str] = mapped_column(String(60))
    section: Mapped[BodySection] = mapped_column(str_enum(BodySection))
    min_cm: Mapped[Decimal] = mapped_column(Numeric(6, 2))
    max_cm: Mapped[Decimal] = mapped_column(Numeric(6, 2))
    guide: Mapped[str] = mapped_column(String(300), default="")
    sort_order: Mapped[int] = mapped_column(default=0)


class GarmentType(Entity):
    __tablename__ = "garment_types"

    name: Mapped[str] = mapped_column(String(80), unique=True)
    slug: Mapped[str] = mapped_column(String(80), unique=True)
    audience: Mapped[str] = mapped_column(String(20), default="unisex")  # men, women, kids, unisex
    image_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"))
    is_active: Mapped[bool] = mapped_column(default=True)
    sort_order: Mapped[int] = mapped_column(default=0)
    fields: Mapped[list["GarmentField"]] = relationship(
        cascade="all, delete-orphan", order_by="GarmentField.sort_order", lazy="selectin"
    )


class GarmentField(Entity):
    __tablename__ = "garment_measurement_fields"
    __table_args__ = (UniqueConstraint("garment_type_id", "field_id"),)

    garment_type_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("garment_types.id", ondelete="CASCADE"), index=True
    )
    field_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("measurement_fields.id", ondelete="RESTRICT"))
    required: Mapped[bool] = mapped_column(default=True)
    sort_order: Mapped[int] = mapped_column(default=0)
    field: Mapped[MeasurementField] = relationship(lazy="joined")


class Service(Entity, SoftDelete):
    __tablename__ = "services"
    __table_args__ = (
        CheckConstraint("base_price >= 0", name="price"),
        CheckConstraint("min_days >= 0 AND max_days >= min_days", name="days"),
    )

    category_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("service_categories.id", ondelete="RESTRICT"), index=True
    )
    garment_type_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("garment_types.id", ondelete="RESTRICT"), index=True
    )
    order_type: Mapped[OrderType] = mapped_column(str_enum(OrderType), index=True)
    name: Mapped[str] = mapped_column(String(120), unique=True)
    description: Mapped[str] = mapped_column(String(400), default="")
    base_price: Mapped[Decimal]
    min_price: Mapped[Decimal | None]
    max_price: Mapped[Decimal | None]
    min_days: Mapped[int]
    max_days: Mapped[int]
    workload_hours: Mapped[int] = mapped_column(default=6)
    is_active: Mapped[bool] = mapped_column(default=True)
    category: Mapped[ServiceCategory] = relationship(lazy="joined")
    garment_type: Mapped[GarmentType] = relationship(lazy="joined")


class ServiceOption(Entity):
    """Design / alteration choices (neck, sleeves, collar, fit, extras, alteration_type)."""

    __tablename__ = "service_options"
    __table_args__ = (
        UniqueConstraint("garment_type_id", "order_type", "group_code", "name"),
        CheckConstraint("extra_price >= 0", name="price"),
    )

    garment_type_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("garment_types.id", ondelete="CASCADE"), index=True
    )  # NULL = applies to every garment
    order_type: Mapped[OrderType] = mapped_column(str_enum(OrderType))
    group_code: Mapped[str] = mapped_column(String(40))
    name: Mapped[str] = mapped_column(String(80))
    description: Mapped[str] = mapped_column(String(200), default="")
    extra_price: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    image_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"))
    is_active: Mapped[bool] = mapped_column(default=True)
    sort_order: Mapped[int] = mapped_column(default=0)


class FabricType(Entity):
    __tablename__ = "fabric_types"
    __table_args__ = (CheckConstraint("price_per_meter >= 0", name="price"),)

    name: Mapped[str] = mapped_column(String(80), unique=True)
    price_per_meter: Mapped[Decimal]
    is_active: Mapped[bool] = mapped_column(default=True)


class UrgencyLevel(Entity):
    __tablename__ = "urgency_levels"
    __table_args__ = (
        UniqueConstraint("order_type", "code"),
        CheckConstraint("max_days >= min_days", name="days"),
    )

    order_type: Mapped[OrderType] = mapped_column(str_enum(OrderType))
    code: Mapped[UrgencyCode] = mapped_column(str_enum(UrgencyCode))
    min_days: Mapped[int]
    max_days: Mapped[int]
    extra_charge: Mapped[Decimal] = mapped_column(default=Decimal("0"))


class Coupon(Entity):
    __tablename__ = "coupons"
    __table_args__ = (CheckConstraint("value > 0", name="value"),)

    code: Mapped[str] = mapped_column(String(30), unique=True)
    kind: Mapped[CouponKind] = mapped_column(str_enum(CouponKind))
    value: Mapped[Decimal]
    min_order_value: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    max_discount: Mapped[Decimal | None]
    valid_from: Mapped[date | None]  # inclusive
    valid_to: Mapped[date | None]
    max_uses: Mapped[int | None]
    per_customer_limit: Mapped[int] = mapped_column(default=1)
    used_count: Mapped[int] = mapped_column(default=0)
    is_active: Mapped[bool] = mapped_column(default=True)
