"""Order creation, access, cancellation, issues, clarifications and completion."""

import uuid
from datetime import timedelta
from decimal import Decimal

from sqlalchemy import exists, select
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict, Forbidden, Invalid, NotFound
from app.core.security import decrypt
from app.modules.assignments import engine as assignments
from app.modules.assignments.models import ACTIVE_ASSIGNMENT, AssigneeType, Assignment, AssignmentStatus
from app.modules.catalog.models import OrderType
from app.modules.customers.models import Customer, CustomerAddress
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.logistics import service as logistics
from app.modules.logistics.models import OPEN_TASK, DeliveryTask, TaskKind, TaskStatus
from app.modules.measurements import service as measurements
from app.modules.measurements.models import MeasurementVersion
from app.modules.notifications.service import notify, notify_admins
from app.modules.orders import schemas as s
from app.modules.orders.models import (
    AssignmentMode,
    CancellationStatus,
    ClarificationRequest,
    FabricSource,
    HandoverMethod,
    ImageKind,
    IssueStatus,
    Order,
    OrderCancellation,
    OrderImage,
    OrderIssue,
    OrderItem,
    OrderItemOption,
    OrderMeasurement,
    OrderRequest,
    OrderStatus,
    PaymentMethod,
    PaymentStatus,
    order_code_seq,
)
from app.modules.orders.pricing import price_order, resolve_due_date
from app.modules.orders.state import add_history, require_status, transition
from app.modules.payments import service as payments
from app.modules.platform import audit, settings_service
from app.modules.production.models import Revision, RevisionStatus
from app.modules.tailors import service as tailors
from app.modules.users.models import AccountType, User
from app.utils.dates import local_today

CANCEL_NOW = (OrderStatus.PLACED, OrderStatus.AWAITING_ACCEPTANCE)
CANCEL_BY_REQUEST = (
    OrderStatus.ASSIGNED,
    OrderStatus.AT_WORKSHOP,
    OrderStatus.IN_PRODUCTION,
    OrderStatus.QUALITY_CHECK,
    OrderStatus.READY,
)
GARMENT_AT_WORKSHOP = (
    OrderStatus.AT_WORKSHOP,
    OrderStatus.IN_PRODUCTION,
    OrderStatus.QUALITY_CHECK,
    OrderStatus.READY,
)


def get_order(db: Session, order_id: uuid.UUID, *, lock: bool = False) -> Order:
    if lock:
        db.execute(select(Order.id).where(Order.id == order_id).with_for_update())
    order = db.get(Order, order_id, populate_existing=lock)
    if order is None:
        raise NotFound("Order was not found.")
    return order


def customer_order(db: Session, customer: Customer, order_id: uuid.UUID, *, lock: bool = False) -> Order:
    order = get_order(db, order_id, lock=lock)
    if order.customer_id != customer.id:
        raise NotFound("Order was not found.")
    return order


# ---------------------------------------------------------------- creation


def _address(db: Session, customer: Customer, address_id: uuid.UUID | None, what: str) -> CustomerAddress:
    address = db.get(CustomerAddress, address_id) if address_id else None
    if address is None or address.deleted_at or address.customer_id != customer.id:
        raise Invalid(f"Choose a {what} address.")
    return address


def _check_handover(db: Session, customer: Customer, data: s.OrderIn) -> None:
    if data.delivery_method == HandoverMethod.NOT_REQUIRED:
        raise Invalid("Choose how you want to receive your order.")
    if data.pickup_method == HandoverMethod.NOT_REQUIRED:
        if data.order_type != OrderType.STITCHING or any(
            i.fabric_source != FabricSource.TAILOR for i in data.items
        ):
            raise Invalid("Pickup is needed unless the tailor supplies all the fabric.")
    if data.pickup_method == HandoverMethod.DOORSTEP:
        _address(db, customer, data.pickup_address_id, "pickup")
        if not (data.pickup_date and data.pickup_slot_start and data.pickup_slot_end):
            raise Invalid("Choose a pickup date and time slot.")
        if data.pickup_slot_end <= data.pickup_slot_start:
            raise Invalid("The pickup time slot is invalid.")
    if data.pickup_date and not local_today() <= data.pickup_date:
        raise Invalid("The pickup date is in the past.")
    if data.delivery_method == HandoverMethod.DOORSTEP:
        _address(db, customer, data.delivery_address_id or data.pickup_address_id, "delivery")


def create_order(db: Session, customer: Customer, data: s.OrderIn, key: str | None) -> Order:
    """Atomic: price, snapshot measurements and images, record history, start matching."""
    if key:
        db.execute(select(Customer.id).where(Customer.id == customer.id).with_for_update())
        previous = db.scalar(
            select(OrderRequest.order_id).where(OrderRequest.customer_id == customer.id, OrderRequest.key == key)
        )
        if previous:
            return get_order(db, previous)
    user = customer.user
    if not settings_service.get(db, "payment_methods").get(data.payment_method.value):
        raise Invalid("This payment method is not available.")
    _check_handover(db, customer, data)
    workshop = None
    if data.workshop_id:
        workshop = tailors.public_workshop(db, data.workshop_id)
    priced = price_order(db, data, customer.id, workshop, lock=True)
    quote = priced.quote
    due = resolve_due_date(quote, data.due_date)
    if data.pickup_date and data.pickup_date >= due:
        raise Invalid("The pickup date must be before the due date.")

    order = Order(
        code=f"SL-{db.scalar(select(order_code_seq.next_value()))}",
        customer=customer,
        preferred_workshop_id=workshop.id if workshop else None,
        order_type=data.order_type,
        status=OrderStatus.PLACED,
        urgency=data.urgency,
        assignment_mode=AssignmentMode.CUSTOMER_CHOICE if workshop else AssignmentMode.AUTO,
        due_date=due,
        instructions=data.instructions,
        pickup_method=data.pickup_method,
        delivery_method=data.delivery_method,
        pickup_address_id=data.pickup_address_id if data.pickup_method == HandoverMethod.DOORSTEP else None,
        delivery_address_id=(data.delivery_address_id or data.pickup_address_id)
        if data.delivery_method == HandoverMethod.DOORSTEP
        else None,
        pickup_date=data.pickup_date,
        pickup_slot_start=data.pickup_slot_start,
        pickup_slot_end=data.pickup_slot_end,
        pickup_notes=data.pickup_notes,
        payment_method=data.payment_method,
        coupon_id=priced.coupon.id if priced.coupon else None,
        **quote.model_dump(
            include={
                "currency",
                "subtotal",
                "urgency_fee",
                "pickup_fee",
                "delivery_fee",
                "discount",
                "tax",
                "total",
            }
        ),
    )
    db.add(order)
    db.flush()
    references = 0
    for priced_item in priced.items:
        references += _add_item(db, user, customer, order, priced_item)
    limit = settings_service.get(db, "orders")["max_reference_images"]
    if references > limit:
        raise Invalid(f"Add at most {limit} reference images.")
    if priced.coupon:
        priced.coupon.used_count += 1
    if key:
        db.add(OrderRequest(customer_id=customer.id, key=key, order_id=order.id))
    add_history(db, order, "placed", user, "Your order has been received.")
    notify(db, user.id, "order.placed", {"order_id": str(order.id)}, order_code=order.code)
    if order.payment_method == PaymentMethod.COD:
        assignments.auto_assign(db, order)
    db.commit()
    db.refresh(order)
    return order


def _add_item(db: Session, user: User, customer: Customer, order: Order, priced) -> int:
    request, service = priced.request, priced.service
    item = OrderItem(
        order_id=order.id,
        garment_type_id=service.garment_type_id,
        fabric_source=request.fabric_source,
        fabric_type_id=priced.fabric.id if priced.fabric else None,
        fabric_name=priced.fabric.name if priced.fabric else request.fabric_name,
        fabric_color=request.fabric_color,
        fabric_meters=request.fabric_meters,
        design_notes=request.design_notes,
        current_size=request.current_size,
        target_size=request.target_size,
        **priced.line.model_dump(),
        options=[
            OrderItemOption(option_id=o.id, group_code=o.group_code, name=o.name, price=o.extra_price)
            for o in priced.options
        ],
    )
    order.items.append(item)
    db.flush()
    if request.measurement_profile_id:
        profile = measurements.get_profile(db, customer.id, request.measurement_profile_id)
        if profile.garment_type_id != service.garment_type_id:
            raise Invalid(f"The measurement profile '{profile.name}' is for a different garment.")
        version = measurements.latest(profile)
        if version is None:
            raise Invalid(f"The measurement profile '{profile.name}' has no approved measurements.")
        item.measurement = OrderMeasurement(version_id=version.id)
    elif order.order_type == OrderType.STITCHING:
        raise Invalid(f"Choose measurements for {service.name}.", code="measurements_required")
    garment_photos = references = 0
    for image in request.images:
        purpose = FilePurpose.REFERENCE if image.kind == ImageKind.REFERENCE else FilePurpose.GARMENT
        claim_file(db, image.file_id, user, purpose)
        order.images.append(OrderImage(item_id=item.id, file_id=image.file_id, kind=image.kind))
        references += image.kind == ImageKind.REFERENCE
        garment_photos += image.kind in (ImageKind.GARMENT_FRONT, ImageKind.GARMENT_BACK, ImageKind.GARMENT_DETAIL)
    if order.order_type == OrderType.ALTERATION and not garment_photos:
        raise Invalid("Add at least one photo of the garment to be altered.", code="photos_required")
    return references


# ---------------------------------------------------------------- cancellation


def can_cancel(order: Order) -> bool:
    return order.status in CANCEL_NOW + CANCEL_BY_REQUEST


def pending_cancellation(db: Session, order_id: uuid.UUID) -> OrderCancellation | None:
    return db.scalar(
        select(OrderCancellation).where(
            OrderCancellation.order_id == order_id, OrderCancellation.status == CancellationStatus.PENDING
        )
    )


def request_cancellation(db: Session, order: Order, user: User, data: s.CancelIn) -> OrderCancellation:
    """Immediate before a tailor accepts; afterwards an administrator decides."""
    if not can_cancel(order):
        raise Conflict("This order can no longer be cancelled.", code="invalid_order_state")
    if pending_cancellation(db, order.id):
        raise Conflict("A cancellation request is already being reviewed.")
    row = OrderCancellation(order_id=order.id, requested_by=user.id, reason=data.reason, details=data.details)
    db.add(row)
    if order.status in CANCEL_NOW:
        row.status, row.reviewed_at = CancellationStatus.APPROVED, utcnow()
        row.refund_amount = cancel_order(db, order, user, data.reason)
    else:
        add_history(db, order, "cancellation_requested", user, data.reason)
        notify_admins(
            db,
            "orders:write",
            "Cancellation request",
            f"Order #{order.code}: {data.reason}",
            {"order_id": str(order.id)},
        )
    db.commit()
    return row


def cancel_order(
    db: Session, order: Order, actor: User | None, reason: str, refund_amount: Decimal | None = None
) -> Decimal:
    """Close assignments and tasks, return the garment, refund. The caller commits."""
    status_before = order.status
    workshop = order.workshop
    transition(db, order, OrderStatus.CANCELLED, "cancelled", actor, reason)
    order.cancelled_at = utcnow()
    for assignment in db.scalars(
        select(Assignment).where(Assignment.order_id == order.id, Assignment.status.in_(ACTIVE_ASSIGNMENT))
    ):
        assignment.status = AssignmentStatus.CANCELLED
        if assignment.assignee_type == AssigneeType.TAILOR:
            notify(db, assignment.workshop.tailor.user_id, "order.cancelled", order_code=order.code)
    for task in db.scalars(
        select(DeliveryTask).where(DeliveryTask.order_id == order.id, DeliveryTask.status.in_(OPEN_TASK))
    ):
        logistics.cancel_task(db, task, actor, "Order cancelled")
    db.flush()
    if (
        workshop
        and status_before in GARMENT_AT_WORKSHOP
        and order.pickup_method != HandoverMethod.NOT_REQUIRED
        and order.delivery_address_id
    ):
        logistics.create_task(db, order, TaskKind.DELIVERY, local_today(), note="Return of cancelled order")
    refunded = payments.refund_on_cancel(db, order, actor, reason, refund_amount)
    notify(
        db,
        order.customer.user_id,
        "order.cancelled",
        {"order_id": str(order.id)},
        order_code=order.code,
        note=f"Refund: {order.currency} {refunded}" if refunded else "",
    )
    return refunded


def review_cancellation(db: Session, actor: User, row: OrderCancellation, data: s.CancellationReviewIn) -> None:
    if row.status != CancellationStatus.PENDING:
        raise Conflict("This request was already reviewed.")
    order = get_order(db, row.order_id, lock=True)
    if data.approve:
        row.refund_amount = cancel_order(db, order, actor, data.note, data.refund_amount)
        row.status = CancellationStatus.APPROVED
    else:
        row.status = CancellationStatus.REJECTED
        add_history(db, order, "cancellation_rejected", actor, data.note)
    row.reviewed_by, row.reviewed_at, row.review_note = actor.id, utcnow(), data.note
    notify(
        db,
        order.customer.user_id,
        "order.cancellation_reviewed",
        {"order_id": str(order.id)},
        order_code=order.code,
        result="approved" if data.approve else "declined",
        note=data.note,
    )
    audit.record(
        db,
        actor,
        "approve" if data.approve else "reject",
        "orders",
        f"Cancellation of #{order.code}",
        order,
        {"refund": str(row.refund_amount), "note": data.note},
    )
    db.commit()


# ---------------------------------------------------------------- issues & clarification


def report_issue(db: Session, order: Order, user: User, data: s.IssueIn) -> OrderIssue:
    issue = OrderIssue(
        order_id=order.id, raised_by=user.id, issue_type=data.issue_type, description=data.description
    )
    db.add(issue)
    db.flush()
    for file_id in dict.fromkeys(data.file_ids):
        claim_file(db, file_id, user, FilePurpose.ISSUE)
        db.add(OrderImage(order_id=order.id, issue_id=issue.id, file_id=file_id, kind=ImageKind.ISSUE))
    add_history(db, order, "issue_reported", user, data.issue_type)
    notify_admins(
        db,
        "support:write",
        "Order issue reported",
        f"Order #{order.code}: {data.issue_type}",
        {"order_id": str(order.id), "issue_id": str(issue.id)},
    )
    db.commit()
    return issue


def issue_out(db: Session, issue: OrderIssue) -> s.IssueOut:
    out = s.IssueOut.model_validate(issue)
    out.file_ids = list(db.scalars(select(OrderImage.file_id).where(OrderImage.issue_id == issue.id)))
    return out


def act_on_issue(db: Session, actor: User, issue: OrderIssue, data: s.IssueActionIn) -> None:
    if issue.status == IssueStatus.RESOLVED:
        raise Conflict("This issue is already resolved.")
    order = get_order(db, issue.order_id)
    if data.action == "resolve":
        issue.status, issue.resolution = IssueStatus.RESOLVED, data.note
        issue.resolved_by, issue.resolved_at = actor.id, utcnow()
    elif data.action == "escalate":
        issue.status = IssueStatus.ESCALATED
    add_history(db, order, f"issue_{data.action}", actor, data.note)
    audit.record(db, actor, data.action, "orders", f"Issue on #{order.code}: {data.note}", issue)
    db.commit()


def ask_clarification(db: Session, order: Order, user: User, data: s.ClarificationIn) -> ClarificationRequest:
    row = ClarificationRequest(order_id=order.id, requested_by=user.id, **data.model_dump())
    db.add(row)
    add_history(db, order, "clarification_requested", user, data.message)
    notify(
        db,
        order.customer.user_id,
        "clarification.requested",
        {"order_id": str(order.id)},
        order_code=order.code,
        message=data.message,
    )
    db.commit()
    return row


def answer_clarification(db: Session, order: Order, user: User, row_id: uuid.UUID, text: str):
    row = db.get(ClarificationRequest, row_id)
    if row is None or row.order_id != order.id:
        raise NotFound("Request was not found.")
    if row.responded_at:
        raise Conflict("You have already replied.")
    row.response, row.responded_at = text, utcnow()
    add_history(db, order, "clarification_answered", user, text)
    notify(
        db,
        row.requested_by,
        "clarification.answered",
        {"order_id": str(order.id)},
        order_code=order.code,
        message=text[:200],
    )
    db.commit()
    return row


# ---------------------------------------------------------------- handover & completion


def confirm_received(db: Session, order: Order, tailor_user: User) -> None:
    """Workshop confirms it holds the garment (self drop-off or transfer)."""
    require_status(order, OrderStatus.ASSIGNED)
    open_pickup = db.scalar(
        select(DeliveryTask.id).where(
            DeliveryTask.order_id == order.id,
            DeliveryTask.kind == TaskKind.PICKUP,
            DeliveryTask.status.in_(OPEN_TASK),
            DeliveryTask.status.not_in((TaskStatus.PENDING, TaskStatus.ASSIGNED, TaskStatus.ACCEPTED)),
        )
    )
    if open_pickup:
        raise Conflict("A rider is bringing this garment. It is received when the rider completes the drop-off.")
    if order.pickup_method == HandoverMethod.DOORSTEP:
        for task in db.scalars(
            select(DeliveryTask).where(
                DeliveryTask.order_id == order.id,
                DeliveryTask.kind == TaskKind.PICKUP,
                DeliveryTask.status.in_(OPEN_TASK),
            )
        ):
            logistics.cancel_task(db, task, tailor_user, "Garment received at the workshop")
    transition(db, order, OrderStatus.AT_WORKSHOP, "received", tailor_user)
    notify(
        db,
        order.customer.user_id,
        "order.received",
        {"order_id": str(order.id)},
        order_code=order.code,
        workshop=order.workshop.name,
    )
    db.commit()


def hand_over(db: Session, order: Order, tailor_user: User, cash_received: bool) -> None:
    """Customer collects from the shop."""
    require_status(order, OrderStatus.READY)
    if order.delivery_method != HandoverMethod.SELF:
        raise Conflict("This order is delivered by a rider.")
    if order.payment_status != PaymentStatus.PAID:
        if order.payment_method != PaymentMethod.COD or not cash_received:
            raise Conflict("Collect the payment before handing over the order.", code="payment_required")
        payments.collect_cash(db, order, tailor_user)
    mark_delivered(db, order, tailor_user)
    db.commit()


def mark_delivered(db: Session, order: Order, actor: User | None) -> None:
    order.delivered_at = utcnow()
    transition(db, order, OrderStatus.DELIVERED, "delivered", actor)
    notify(db, order.customer.user_id, "order.delivered", {"order_id": str(order.id)}, order_code=order.code)


def complete_order(db: Session, order: Order, actor: User | None) -> None:
    require_status(order, OrderStatus.DELIVERED)
    transition(db, order, OrderStatus.COMPLETED, "completed", actor)
    order.completed_at = utcnow()
    payments.settle_order(db, order)
    notify(db, order.customer.user_id, "order.completed", {"order_id": str(order.id)}, order_code=order.code)


def confirm_delivery(db: Session, order: Order, user: User) -> None:
    complete_order(db, order, user)
    db.commit()


def auto_complete(db: Session | None = None) -> int:
    """Scheduler job. Orders with an open issue or revision stay open."""
    if db is None:
        with SessionLocal() as own:
            return auto_complete(own)
    hours = settings_service.get(db, "orders")["auto_complete_hours"]
    open_revision = exists().where(
        Revision.order_id == Order.id,
        Revision.status.not_in((RevisionStatus.COMPLETED, RevisionStatus.REJECTED)),
    )
    open_issue = exists().where(OrderIssue.order_id == Order.id, OrderIssue.status != IssueStatus.RESOLVED)
    ids = db.scalars(
        select(Order.id).where(
            Order.status == OrderStatus.DELIVERED,
            Order.delivered_at <= utcnow() - timedelta(hours=hours),
            ~open_revision,
            ~open_issue,
        )
    ).all()
    for order_id in ids:
        order = get_order(db, order_id, lock=True)
        if order.status == OrderStatus.DELIVERED:
            complete_order(db, order, None)
        db.commit()
    return len(ids)


# ---------------------------------------------------------------- views


def summary(order: Order) -> s.OrderSummary:
    first = order.items[0] if order.items else None
    image = next((i.file_id for i in order.images if i.kind not in (ImageKind.PRODUCTION, ImageKind.ISSUE)), None)
    title = first.title if first else "Order"
    if len(order.items) > 1:
        title += f" +{len(order.items) - 1}"
    return s.OrderSummary(
        id=order.id,
        code=order.code,
        order_type=order.order_type,
        status=order.status,
        stage=order.stage,
        progress=order.progress,
        urgency=order.urgency,
        title=title,
        item_count=sum(i.quantity for i in order.items),
        total=order.total,
        currency=order.currency,
        payment_status=order.payment_status,
        due_date=order.due_date,
        created_at=order.created_at,
        delivered_at=order.delivered_at,
        customer_name=order.customer.user.full_name,
        workshop_id=order.workshop_id,
        workshop_name=order.workshop.name if order.workshop else None,
        image_file_id=image,
    )


def _measurement(db: Session, item: OrderItem) -> s.MeasurementOut | None:
    if not item.measurement:
        return None
    version = db.get(MeasurementVersion, item.measurement.version_id)
    return s.MeasurementOut(
        profile_id=version.profile_id,
        profile_name=version.profile.name,
        version_number=version.number,
        tailor_confirmed=version.tailor_confirmed_at is not None,
        values_cm={v.field.code: v.value_cm for v in version.values},
        labels={v.field.code: v.field.label for v in version.values},
    )


def detail(db: Session, order: Order, viewer: User) -> s.OrderOut:
    """The same order, redacted for who is looking."""
    kind = viewer.account_type
    customer_user = order.customer.user
    committed = order.accepted_at is not None  # an offer alone reveals no contact details
    show_customer = kind != AccountType.CUSTOMER
    workshop = None
    if order.workshop:
        w = order.workshop
        workshop = s.Party(
            id=w.id,
            user_id=w.tailor.user_id,
            name=w.name,
            phone=w.phone or w.tailor.user.phone,
            rating=w.rating_avg,
            rating_count=w.rating_count,
            area=w.area,
        )
    address_ids = [order.pickup_address_id, order.delivery_address_id]
    pickup, delivery = (db.get(CustomerAddress, i) if i else None for i in address_ids)

    def address(row):
        if row is None:
            return None
        out = s.AddressOut.model_validate(row)
        if kind == AccountType.TAILOR and not committed:
            # Before accepting, a tailor only needs to know the neighbourhood.
            out.line1, out.phone, out.latitude, out.longitude = "", "", None, None
        return out

    items = []
    for item in order.items:
        out = s.ItemOut.model_validate(
            {
                **{k: getattr(item, k) for k in s.ItemOut.model_fields if k not in ("measurement",)},
                "options": item.options,
            }
        )
        out.measurement = _measurement(db, item)
        items.append(out)
    result = s.OrderOut(
        **summary(order).model_dump(),
        **{
            k: getattr(order, k)
            for k in (
                "assignment_mode",
                "preferred_workshop_id",
                "instructions",
                "pickup_method",
                "delivery_method",
                "pickup_date",
                "pickup_slot_start",
                "pickup_slot_end",
                "pickup_notes",
                "subtotal",
                "urgency_fee",
                "pickup_fee",
                "delivery_fee",
                "discount",
                "tax",
                "payment_method",
                "accepted_at",
                "completed_at",
                "cancelled_at",
            )
        },
        pickup_address=address(pickup),
        delivery_address=address(delivery),
        customer=s.Party(
            id=order.customer_id,
            user_id=customer_user.id,
            name=customer_user.full_name,
            phone=customer_user.phone if committed or kind == AccountType.ADMIN else None,
        )
        if show_customer
        else None,
        workshop=workshop,
        items=items,
        images=[s.ImageOut.model_validate(i) for i in order.images],
        cancellation_pending=pending_cancellation(db, order.id) is not None,
        can_cancel=kind == AccountType.CUSTOMER and can_cancel(order),
    )
    # Handover secrets are shown only to the party that must present them.
    open_tasks = db.scalars(
        select(DeliveryTask).where(DeliveryTask.order_id == order.id, DeliveryTask.status.in_(OPEN_TASK))
    ).all()
    for task in open_tasks:
        presents_qr = AccountType.CUSTOMER if task.kind == TaskKind.PICKUP else AccountType.TAILOR
        if kind == presents_qr:
            result.pickup_qr_code = task.qr_code
        if task.kind == TaskKind.DELIVERY and kind == AccountType.CUSTOMER:
            result.delivery_otp = decrypt(task.otp_encrypted)
    return result


def require_view(db: Session, order: Order, user: User) -> None:
    from app.modules.files.service import _order_participant

    if user.account_type == AccountType.ADMIN:
        if "orders:read" not in user.permission_codes:
            raise Forbidden("You do not have permission to view orders.")
    elif not _order_participant(db, user, order.id):
        raise NotFound("Order was not found.")
