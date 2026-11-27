import uuid
from datetime import date, datetime, time
from decimal import Decimal

from pydantic import Field, model_validator

from app.core.http import Schema
from app.modules.catalog.models import OrderType, UrgencyCode
from app.modules.orders.models import (
    AssignmentMode,
    CancellationStatus,
    FabricSource,
    HandoverMethod,
    ImageKind,
    IssueStatus,
    OrderStatus,
    PaymentMethod,
    PaymentStatus,
    ProductionStage,
)


class ImageIn(Schema):
    file_id: uuid.UUID
    kind: ImageKind

    @model_validator(mode="after")
    def _kind(self):
        if self.kind in (ImageKind.PRODUCTION, ImageKind.REVISION, ImageKind.ISSUE):
            raise ValueError("Unsupported image type for a new order.")
        return self


class ItemIn(Schema):
    service_id: uuid.UUID
    quantity: int = Field(1, ge=1, le=20)
    option_ids: list[uuid.UUID] = Field(default_factory=list, max_length=20)
    measurement_profile_id: uuid.UUID | None = None
    fabric_source: FabricSource | None = None
    fabric_type_id: uuid.UUID | None = None
    fabric_name: str | None = Field(None, max_length=80)
    fabric_color: str | None = Field(None, max_length=40)
    fabric_meters: Decimal | None = Field(None, gt=0, le=50, decimal_places=2)
    design_notes: str | None = Field(None, max_length=500)
    current_size: str | None = Field(None, max_length=20)
    target_size: str | None = Field(None, max_length=20)
    images: list[ImageIn] = Field(default_factory=list, max_length=12)


class QuoteIn(Schema):
    order_type: OrderType
    items: list[ItemIn] = Field(min_length=1, max_length=50)
    urgency: UrgencyCode = UrgencyCode.NORMAL
    workshop_id: uuid.UUID | None = None
    pickup_method: HandoverMethod = HandoverMethod.DOORSTEP
    delivery_method: HandoverMethod = HandoverMethod.DOORSTEP
    coupon_code: str | None = Field(None, max_length=30)


class OrderIn(QuoteIn):
    due_date: date | None = None
    instructions: str | None = Field(None, max_length=500)
    pickup_address_id: uuid.UUID | None = None
    delivery_address_id: uuid.UUID | None = None
    pickup_date: date | None = None
    pickup_slot_start: time | None = None
    pickup_slot_end: time | None = None
    pickup_notes: str | None = Field(None, max_length=200)
    payment_method: PaymentMethod


class QuoteLine(Schema):
    service_id: uuid.UUID
    title: str
    quantity: int
    unit_price: Decimal
    options_total: Decimal
    fabric_price: Decimal
    line_total: Decimal


class Quote(Schema):
    currency: str
    items: list[QuoteLine]
    subtotal: Decimal
    design_customization: Decimal
    urgency_fee: Decimal
    pickup_fee: Decimal
    delivery_fee: Decimal
    discount: Decimal
    tax: Decimal
    total: Decimal
    earliest_due_date: date
    estimated_due_date: date


class OptionOut(Schema):
    group_code: str
    name: str
    price: Decimal


class MeasurementOut(Schema):
    profile_id: uuid.UUID
    profile_name: str
    version_number: int
    tailor_confirmed: bool
    values_cm: dict[str, Decimal]
    labels: dict[str, str]


class ImageOut(Schema):
    id: uuid.UUID
    file_id: uuid.UUID
    item_id: uuid.UUID | None
    kind: ImageKind


class ItemOut(Schema):
    id: uuid.UUID
    service_id: uuid.UUID
    garment_type_id: uuid.UUID
    title: str
    quantity: int
    unit_price: Decimal
    options_total: Decimal
    fabric_price: Decimal
    line_total: Decimal
    fabric_source: FabricSource | None
    fabric_name: str | None
    fabric_color: str | None
    fabric_meters: Decimal | None
    design_notes: str | None
    current_size: str | None
    target_size: str | None
    options: list[OptionOut]
    measurement: MeasurementOut | None = None


class Party(Schema):
    id: uuid.UUID
    user_id: uuid.UUID
    name: str
    phone: str | None
    rating: Decimal | None = None
    rating_count: int | None = None
    area: str | None = None


class AddressOut(Schema):
    id: uuid.UUID
    title: str
    recipient_name: str
    phone: str
    line1: str
    area: str
    city: str
    latitude: Decimal | None
    longitude: Decimal | None


class OrderSummary(Schema):
    id: uuid.UUID
    code: str
    order_type: OrderType
    status: OrderStatus
    stage: ProductionStage | None
    progress: int
    urgency: UrgencyCode
    title: str
    item_count: int
    total: Decimal
    currency: str
    payment_status: PaymentStatus
    due_date: date
    created_at: datetime
    delivered_at: datetime | None
    customer_name: str
    workshop_id: uuid.UUID | None
    workshop_name: str | None
    image_file_id: uuid.UUID | None


class OrderOut(OrderSummary):
    assignment_mode: AssignmentMode
    preferred_workshop_id: uuid.UUID | None
    instructions: str | None
    pickup_method: HandoverMethod
    delivery_method: HandoverMethod
    pickup_date: date | None
    pickup_slot_start: time | None
    pickup_slot_end: time | None
    pickup_notes: str | None
    pickup_address: AddressOut | None
    delivery_address: AddressOut | None
    subtotal: Decimal
    urgency_fee: Decimal
    pickup_fee: Decimal
    delivery_fee: Decimal
    discount: Decimal
    tax: Decimal
    payment_method: PaymentMethod
    accepted_at: datetime | None
    completed_at: datetime | None
    cancelled_at: datetime | None
    customer: Party | None
    workshop: Party | None
    items: list[ItemOut]
    images: list[ImageOut]
    pickup_qr_code: str | None = None
    delivery_otp: str | None = None
    cancellation_pending: bool = False
    can_cancel: bool = False


class HistoryOut(Schema):
    id: uuid.UUID
    status: OrderStatus
    event: str
    note: str | None
    created_at: datetime


class CancelIn(Schema):
    reason: str = Field(min_length=2, max_length=60)
    details: str | None = Field(None, max_length=300)


class CancellationOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    reason: str
    details: str | None
    status: CancellationStatus
    refund_amount: Decimal | None
    review_note: str | None
    created_at: datetime
    reviewed_at: datetime | None


class CancellationReviewIn(Schema):
    approve: bool
    refund_amount: Decimal | None = Field(None, ge=0)
    note: str = Field(min_length=2, max_length=300)


class IssueIn(Schema):
    issue_type: str = Field(min_length=2, max_length=60)
    description: str = Field(min_length=5, max_length=500)
    file_ids: list[uuid.UUID] = Field(default_factory=list, max_length=5)


class IssueOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    issue_type: str
    description: str
    status: IssueStatus
    resolution: str | None
    created_at: datetime
    resolved_at: datetime | None
    file_ids: list[uuid.UUID] = []


class IssueActionIn(Schema):
    action: str = Field(pattern=r"^(note|escalate|resolve)$")
    note: str = Field(min_length=2, max_length=500)


class ClarificationIn(Schema):
    reason: str = Field(min_length=2, max_length=60)
    message: str = Field(min_length=2, max_length=300)


class ClarificationReplyIn(Schema):
    response: str = Field(min_length=1, max_length=500)


class ClarificationOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    reason: str
    message: str
    response: str | None
    responded_at: datetime | None
    created_at: datetime
