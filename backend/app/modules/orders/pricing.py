"""Server-side pricing. Clients never send prices."""

from dataclasses import dataclass
from datetime import date, timedelta
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.errors import Invalid
from app.modules.catalog.models import (
    Coupon,
    CouponKind,
    FabricType,
    OrderType,
    Service,
    ServiceOption,
    UrgencyLevel,
)
from app.modules.orders import schemas as s
from app.modules.orders.models import FabricSource, HandoverMethod, Order, OrderStatus
from app.modules.platform import settings_service
from app.modules.tailors.models import Workshop
from app.utils.dates import local_today

# Option groups where several choices may be combined; all other groups take one.
MULTI_SELECT = {"extras", "alteration_type"}
CENT = Decimal("0.01")
ZERO = Decimal("0.00")


def money(value: Decimal) -> Decimal:
    return value.quantize(CENT, ROUND_HALF_UP)


@dataclass
class PricedItem:
    request: s.ItemIn
    service: Service
    options: list[ServiceOption]
    fabric: FabricType | None
    line: s.QuoteLine


@dataclass
class Priced:
    quote: s.Quote
    items: list[PricedItem]
    coupon: Coupon | None


def _price_item(db: Session, order_type: OrderType, item: s.ItemIn, workshop: Workshop | None) -> PricedItem:
    service = db.get(Service, item.service_id)
    if service is None or not service.is_active or service.deleted_at:
        raise Invalid("A selected service is no longer available.")
    if service.order_type != order_type:
        raise Invalid(f"{service.name} is not a {order_type.value} service.")
    price = service.base_price
    if workshop:
        offer = next((x for x in workshop.services if x.service_id == service.id and x.is_active), None)
        if offer is None:
            raise Invalid(f"{workshop.name} does not offer {service.name}.", code="service_not_offered")
        price = offer.price
    if len(item.option_ids) != len(set(item.option_ids)):
        raise Invalid("An option is selected twice.")
    options = list(db.scalars(select(ServiceOption).where(ServiceOption.id.in_(item.option_ids))))
    if len(options) != len(item.option_ids) or any(
        not o.is_active or o.order_type != order_type or o.garment_type_id not in (None, service.garment_type_id)
        for o in options
    ):
        raise Invalid(f"A selected option is not available for {service.name}.")
    groups = [o.group_code for o in options if o.group_code not in MULTI_SELECT]
    if len(groups) != len(set(groups)):
        raise Invalid("Choose only one option per design group.")
    options_total = sum((o.extra_price for o in options), ZERO)

    fabric, fabric_price = None, ZERO
    if item.fabric_source == FabricSource.TAILOR:
        if order_type != OrderType.STITCHING:
            raise Invalid("Fabric can only be bought for stitching orders.")
        fabric = db.get(FabricType, item.fabric_type_id) if item.fabric_type_id else None
        if fabric is None or not fabric.is_active or not item.fabric_meters:
            raise Invalid("Choose the fabric and quantity to buy from the tailor.")
        fabric_price = money(fabric.price_per_meter * item.fabric_meters)
    line = s.QuoteLine(
        service_id=service.id,
        title=service.name,
        quantity=item.quantity,
        unit_price=money(price),
        options_total=money(options_total),
        fabric_price=fabric_price,
        line_total=money((price + options_total + fabric_price) * item.quantity),
    )
    return PricedItem(item, service, options, fabric, line)


def coupon_discount(db: Session, code: str, customer_id, amount: Decimal, *, lock: bool = False):
    stmt = select(Coupon).where(Coupon.code == code.upper())
    coupon = db.scalar(stmt.with_for_update() if lock else stmt)
    today = local_today()
    if (
        coupon is None
        or not coupon.is_active
        or (coupon.valid_from and today < coupon.valid_from)
        or (coupon.valid_to and today > coupon.valid_to)
        or (coupon.max_uses is not None and coupon.used_count >= coupon.max_uses)
    ):
        raise Invalid("This coupon is not valid.", code="invalid_coupon")
    if amount < coupon.min_order_value:
        raise Invalid(f"This coupon needs an order of at least {coupon.min_order_value}.", code="invalid_coupon")
    used = db.scalar(
        select(func.count())
        .select_from(Order)
        .where(
            Order.customer_id == customer_id, Order.coupon_id == coupon.id, Order.status != OrderStatus.CANCELLED
        )
    )
    if used >= coupon.per_customer_limit:
        raise Invalid("You have already used this coupon.", code="invalid_coupon")
    discount = amount * coupon.value / 100 if coupon.kind == CouponKind.PERCENT else coupon.value
    if coupon.max_discount is not None:
        discount = min(discount, coupon.max_discount)
    return coupon, money(min(discount, amount))


def urgency_level(db: Session, order_type: OrderType, code) -> UrgencyLevel:
    level = db.scalar(select(UrgencyLevel).where(UrgencyLevel.order_type == order_type, UrgencyLevel.code == code))
    if level is None:
        raise Invalid("This delivery speed is not available.")
    return level


def price_order(db: Session, data: s.QuoteIn, customer_id, workshop: Workshop | None, *, lock=False) -> Priced:
    limits = settings_service.get(db, "orders")
    if len(data.items) > limits["max_items"]:
        raise Invalid(f"An order can contain up to {limits['max_items']} items.")
    items = [_price_item(db, data.order_type, item, workshop) for item in data.items]
    pricing = settings_service.get(db, "pricing")
    subtotal = money(sum((i.line.line_total for i in items), ZERO))
    level = urgency_level(db, data.order_type, data.urgency)
    urgency_fee = level.extra_charge
    if pricing["surge_pricing_for_urgent"] and data.urgency != "normal":
        urgency_fee += subtotal * Decimal(pricing["surge_percent"]) / 100
    urgency_fee = money(urgency_fee)
    pickup_fee = money(Decimal(pricing["pickup_fee"])) if data.pickup_method == HandoverMethod.DOORSTEP else ZERO
    delivery_fee = (
        money(Decimal(pricing["delivery_fee"])) if data.delivery_method == HandoverMethod.DOORSTEP else ZERO
    )
    service_amount = subtotal + urgency_fee
    coupon, discount = None, ZERO
    if data.coupon_code:
        coupon, discount = coupon_discount(db, data.coupon_code, customer_id, service_amount, lock=lock)
    tax_settings = settings_service.get(db, "tax")
    tax = ZERO
    if tax_settings["enabled"]:
        tax = money((service_amount - discount) * Decimal(tax_settings["rate"]) / 100)
    today = local_today()
    quote = s.Quote(
        currency=settings_service.get(db, "business")["currency"],
        items=[i.line for i in items],
        subtotal=subtotal,
        design_customization=money(sum((i.line.options_total * i.line.quantity for i in items), ZERO)),
        urgency_fee=urgency_fee,
        pickup_fee=pickup_fee,
        delivery_fee=delivery_fee,
        discount=discount,
        tax=tax,
        total=money(service_amount + pickup_fee + delivery_fee - discount + tax),
        earliest_due_date=today + timedelta(days=level.min_days),
        estimated_due_date=today + timedelta(days=level.max_days),
    )
    return Priced(quote, items, coupon)


def resolve_due_date(quote: s.Quote, requested: date | None) -> date:
    if requested is None:
        return quote.estimated_due_date
    if requested < quote.earliest_due_date:
        raise Invalid(
            f"The earliest possible date is {quote.earliest_due_date:%d %b %Y}. Choose a faster service level.",
            code="deadline_too_soon",
        )
    if (requested - local_today()).days > 180:
        raise Invalid("Choose a date within the next six months.")
    return requested
