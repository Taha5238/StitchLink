import uuid
from datetime import date, datetime, time
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Numeric, Sequence, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base, Entity, str_enum
from app.modules.catalog.models import OrderType, UrgencyCode
from app.modules.customers.models import Customer
from app.modules.tailors.models import Workshop

order_code_seq = Sequence("order_code_seq", start=10001, metadata=Base.metadata)


class OrderStatus(StrEnum):
    PLACED = "placed"  # waiting for a tailor to be matched
    AWAITING_ACCEPTANCE = "awaiting_acceptance"
    ASSIGNED = "assigned"
    AT_WORKSHOP = "at_workshop"
    IN_PRODUCTION = "in_production"
    QUALITY_CHECK = "quality_check"
    READY = "ready"
    OUT_FOR_DELIVERY = "out_for_delivery"
    DELIVERED = "delivered"
    COMPLETED = "completed"
    CANCELLED = "cancelled"


class ProductionStage(StrEnum):
    ACCEPTED = "accepted"
    WORK_STARTED = "work_started"
    CUTTING = "cutting"
    STITCHING = "stitching"
    FITTING = "fitting"
    FINISHING = "finishing"
    QUALITY_INSPECTION = "quality_inspection"
    READY = "ready_for_pickup"
    COMPLETED = "completed"


class HandoverMethod(StrEnum):
    DOORSTEP = "doorstep"  # a rider moves the garment
    SELF = "self"  # customer drops off / collects at the shop
    NOT_REQUIRED = "not_required"  # tailor supplies the fabric


class AssignmentMode(StrEnum):
    CUSTOMER_CHOICE = "customer_choice"
    AUTO = "auto"


class PaymentMethod(StrEnum):
    CARD = "card"
    JAZZCASH = "jazzcash"
    EASYPAISA = "easypaisa"
    BANK = "bank_transfer"
    COD = "cash_on_delivery"


class PaymentStatus(StrEnum):
    UNPAID = "unpaid"
    PENDING = "pending"
    PAID = "paid"
    FAILED = "failed"
    PARTIALLY_REFUNDED = "partially_refunded"
    REFUNDED = "refunded"


class FabricSource(StrEnum):
    CUSTOMER = "customer"
    TAILOR = "tailor"


class ImageKind(StrEnum):
    GARMENT_FRONT = "garment_front"
    GARMENT_BACK = "garment_back"
    GARMENT_DETAIL = "garment_detail"
    REFERENCE = "reference"
    FABRIC = "fabric"
    PRODUCTION = "production"
    REVISION = "revision"
    ISSUE = "issue"


class CancellationStatus(StrEnum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"


class IssueStatus(StrEnum):
    OPEN = "open"
    ESCALATED = "escalated"
    RESOLVED = "resolved"


class Order(Entity):
    __tablename__ = "orders"
    __table_args__ = (
        CheckConstraint("total >= 0 AND subtotal >= 0 AND discount >= 0", name="amounts"),
        CheckConstraint("progress BETWEEN 0 AND 100", name="progress"),
    )

    code: Mapped[str] = mapped_column(String(20), unique=True)
    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="RESTRICT"), index=True)
    workshop_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("workshops.id", ondelete="RESTRICT"), index=True
    )
    preferred_workshop_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("workshops.id", ondelete="SET NULL")
    )
    order_type: Mapped[OrderType] = mapped_column(str_enum(OrderType), index=True)
    status: Mapped[OrderStatus] = mapped_column(str_enum(OrderStatus), default=OrderStatus.PLACED, index=True)
    stage: Mapped[ProductionStage | None] = mapped_column(str_enum(ProductionStage))
    progress: Mapped[int] = mapped_column(default=0)
    urgency: Mapped[UrgencyCode] = mapped_column(str_enum(UrgencyCode), default=UrgencyCode.NORMAL)
    assignment_mode: Mapped[AssignmentMode] = mapped_column(str_enum(AssignmentMode))
    due_date: Mapped[date] = mapped_column(index=True)
    instructions: Mapped[str | None] = mapped_column(String(500))

    pickup_method: Mapped[HandoverMethod] = mapped_column(str_enum(HandoverMethod, "pickup_method"))
    delivery_method: Mapped[HandoverMethod] = mapped_column(str_enum(HandoverMethod, "delivery_method"))
    pickup_address_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("customer_addresses.id", ondelete="RESTRICT")
    )
    delivery_address_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("customer_addresses.id", ondelete="RESTRICT")
    )
    pickup_date: Mapped[date | None]
    pickup_slot_start: Mapped[time | None]
    pickup_slot_end: Mapped[time | None]
    pickup_notes: Mapped[str | None] = mapped_column(String(200))

    currency: Mapped[str] = mapped_column(String(3))
    subtotal: Mapped[Decimal]
    urgency_fee: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    pickup_fee: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    delivery_fee: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    discount: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    tax: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    total: Mapped[Decimal]
    coupon_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("coupons.id", ondelete="SET NULL"))
    payment_method: Mapped[PaymentMethod] = mapped_column(str_enum(PaymentMethod))
    payment_status: Mapped[PaymentStatus] = mapped_column(
        str_enum(PaymentStatus), default=PaymentStatus.UNPAID, index=True
    )
    idempotency_key: Mapped[str | None] = mapped_column(String(80))

    accepted_at: Mapped[datetime | None]
    work_started_at: Mapped[datetime | None]
    ready_at: Mapped[datetime | None]
    delivered_at: Mapped[datetime | None]
    completed_at: Mapped[datetime | None]
    cancelled_at: Mapped[datetime | None]

    customer: Mapped[Customer] = relationship(lazy="joined")
    workshop: Mapped[Workshop | None] = relationship(foreign_keys=[workshop_id], lazy="selectin")
    items: Mapped[list["OrderItem"]] = relationship(cascade="all, delete-orphan", lazy="selectin")
    images: Mapped[list["OrderImage"]] = relationship(cascade="all, delete-orphan", lazy="selectin")

    __mapper_args__ = {"eager_defaults": True}


class OrderRequest(Entity):
    """Idempotency record for order creation: one key per customer creates one order."""

    __tablename__ = "order_requests"
    __table_args__ = (UniqueConstraint("customer_id", "key"),)

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"))
    key: Mapped[str] = mapped_column(String(80))
    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"))


class OrderItem(Entity):
    __tablename__ = "order_items"
    __table_args__ = (CheckConstraint("quantity > 0 AND line_total >= 0", name="amounts"),)

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    service_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("services.id", ondelete="RESTRICT"))
    garment_type_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("garment_types.id", ondelete="RESTRICT"))
    title: Mapped[str] = mapped_column(String(120))
    quantity: Mapped[int] = mapped_column(default=1)
    unit_price: Mapped[Decimal]
    options_total: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    fabric_price: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    line_total: Mapped[Decimal]
    fabric_source: Mapped[FabricSource | None] = mapped_column(str_enum(FabricSource))
    fabric_type_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("fabric_types.id", ondelete="SET NULL"))
    fabric_name: Mapped[str | None] = mapped_column(String(80))
    fabric_color: Mapped[str | None] = mapped_column(String(40))
    fabric_meters: Mapped[Decimal | None] = mapped_column(Numeric(5, 2))
    design_notes: Mapped[str | None] = mapped_column(String(500))
    current_size: Mapped[str | None] = mapped_column(String(20))
    target_size: Mapped[str | None] = mapped_column(String(20))
    options: Mapped[list["OrderItemOption"]] = relationship(cascade="all, delete-orphan", lazy="selectin")
    measurement: Mapped["OrderMeasurement | None"] = relationship(cascade="all, delete-orphan", lazy="selectin")


class OrderItemOption(Entity):
    """Price snapshot of a chosen option."""

    __tablename__ = "order_item_options"

    item_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("order_items.id", ondelete="CASCADE"), index=True)
    option_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("service_options.id", ondelete="SET NULL"))
    group_code: Mapped[str] = mapped_column(String(40))
    name: Mapped[str] = mapped_column(String(80))
    price: Mapped[Decimal]


class OrderMeasurement(Entity):
    __tablename__ = "order_measurements"

    item_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("order_items.id", ondelete="CASCADE"), unique=True)
    version_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("measurement_versions.id", ondelete="RESTRICT"))


class OrderImage(Entity):
    __tablename__ = "garment_images"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    item_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("order_items.id", ondelete="CASCADE"))
    revision_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("revisions.id", ondelete="CASCADE"))
    issue_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("order_issues.id", ondelete="CASCADE"))
    production_update_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("production_updates.id", ondelete="CASCADE")
    )
    file_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("files.id", ondelete="RESTRICT"), index=True)
    kind: Mapped[ImageKind] = mapped_column(str_enum(ImageKind))


class OrderStatusHistory(Entity):
    """The order activity timeline."""

    __tablename__ = "order_status_history"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    status: Mapped[OrderStatus] = mapped_column(str_enum(OrderStatus))
    event: Mapped[str] = mapped_column(String(60))
    note: Mapped[str | None] = mapped_column(String(500))
    actor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    data: Mapped[dict | None] = mapped_column(JSONB)


class OrderCancellation(Entity):
    __tablename__ = "order_cancellations"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    requested_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    reason: Mapped[str] = mapped_column(String(60))
    details: Mapped[str | None] = mapped_column(String(300))
    status: Mapped[CancellationStatus] = mapped_column(
        str_enum(CancellationStatus), default=CancellationStatus.PENDING, index=True
    )
    refund_amount: Mapped[Decimal | None]
    reviewed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    reviewed_at: Mapped[datetime | None]
    review_note: Mapped[str | None] = mapped_column(String(300))


class OrderIssue(Entity):
    """Customer problem report / dispute."""

    __tablename__ = "order_issues"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    raised_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    issue_type: Mapped[str] = mapped_column(String(60))
    description: Mapped[str] = mapped_column(String(500))
    status: Mapped[IssueStatus] = mapped_column(str_enum(IssueStatus), default=IssueStatus.OPEN, index=True)
    resolution: Mapped[str | None] = mapped_column(String(500))
    resolved_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    resolved_at: Mapped[datetime | None]


class ClarificationRequest(Entity):
    __tablename__ = "clarification_requests"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    requested_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    reason: Mapped[str] = mapped_column(String(60))
    message: Mapped[str] = mapped_column(String(300))
    response: Mapped[str | None] = mapped_column(String(500))
    responded_at: Mapped[datetime | None]
