"""The order status machine and its activity timeline."""

import uuid

from sqlalchemy.orm import Session

from app.core.errors import Conflict
from app.modules.orders.models import Order, OrderStatus, OrderStatusHistory
from app.modules.platform.webhooks import publish_event
from app.modules.users.models import User
from app.websocket.events import emit

S = OrderStatus
TRANSITIONS: dict[OrderStatus, frozenset[OrderStatus]] = {
    S.PLACED: frozenset({S.AWAITING_ACCEPTANCE, S.CANCELLED}),
    S.AWAITING_ACCEPTANCE: frozenset({S.PLACED, S.ASSIGNED, S.CANCELLED}),
    S.ASSIGNED: frozenset({S.PLACED, S.AWAITING_ACCEPTANCE, S.AT_WORKSHOP, S.CANCELLED}),
    S.AT_WORKSHOP: frozenset({S.PLACED, S.AWAITING_ACCEPTANCE, S.IN_PRODUCTION, S.CANCELLED}),
    S.IN_PRODUCTION: frozenset({S.AWAITING_ACCEPTANCE, S.QUALITY_CHECK, S.CANCELLED}),
    S.QUALITY_CHECK: frozenset({S.IN_PRODUCTION, S.READY, S.CANCELLED}),
    S.READY: frozenset({S.IN_PRODUCTION, S.OUT_FOR_DELIVERY, S.DELIVERED, S.CANCELLED}),
    S.OUT_FOR_DELIVERY: frozenset({S.READY, S.DELIVERED}),
    S.DELIVERED: frozenset({S.COMPLETED}),
    S.COMPLETED: frozenset(),
    S.CANCELLED: frozenset(),
}
CLOSED = (S.COMPLETED, S.CANCELLED)


def participants(order: Order) -> list[uuid.UUID]:
    users = [order.customer.user_id]
    if order.workshop:
        users.append(order.workshop.tailor.user_id)
    return users


def add_history(
    db: Session, order: Order, event: str, actor: User | None = None, note: str | None = None, data=None
) -> None:
    db.add(
        OrderStatusHistory(
            order_id=order.id,
            status=order.status,
            event=event,
            note=note,
            actor_id=actor.id if actor else None,
            data=data,
        )
    )
    # Subscribed partner webhooks receive every timeline event they ask for.
    publish_event(
        db,
        f"order.{event}",
        {"order_id": order.id, "code": order.code, "status": order.status, "progress": order.progress},
    )


def transition(
    db: Session, order: Order, status: OrderStatus, event: str, actor: User | None = None, note: str | None = None
) -> None:
    if status != order.status:
        if status not in TRANSITIONS[order.status]:
            raise Conflict(
                f"An order that is {order.status.value.replace('_', ' ')} cannot become "
                f"{status.value.replace('_', ' ')}.",
                code="invalid_order_state",
            )
        order.status = status
    add_history(db, order, event, actor, note)
    payload = {
        "order_id": order.id,
        "code": order.code,
        "status": order.status,
        "stage": order.stage,
        "progress": order.progress,
        "event": event,
    }
    emit(db, "order.status", payload, users=participants(order), order_id=order.id)


def require_status(order: Order, *allowed: OrderStatus) -> None:
    if order.status not in allowed:
        raise Conflict(
            f"This is not possible while the order is {order.status.value.replace('_', ' ')}.",
            code="invalid_order_state",
        )
