"""Order chat between the customer, the accepted tailor and the assigned rider."""

import uuid

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import utcnow
from app.core.errors import Forbidden, Invalid, NotFound
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.logistics.models import OPEN_TASK, DeliveryTask, TaskStatus
from app.modules.messaging.models import ChatMessage, Conversation, ConversationParticipant, MessageType
from app.modules.orders.models import Order, OrderStatus
from app.modules.users.models import AccountType, User
from app.websocket.events import emit

NEEDS_FILE = (MessageType.IMAGE, MessageType.FILE)


def contacts(db: Session, order: Order) -> dict[uuid.UUID, User]:
    """Users who may currently talk about this order."""
    people = {order.customer.user_id: order.customer.user}
    if order.workshop and order.accepted_at and order.status != OrderStatus.CANCELLED:
        user = order.workshop.tailor.user
        people[user.id] = user
    for task in db.scalars(
        select(DeliveryTask).where(
            DeliveryTask.order_id == order.id,
            DeliveryTask.status.in_(OPEN_TASK),
            DeliveryTask.status.not_in((TaskStatus.PENDING, TaskStatus.ASSIGNED)),
        )
    ):
        people[task.rider.user_id] = task.rider.user
    return people


def open_conversation(db: Session, user: User, order_id: uuid.UUID, other_id: uuid.UUID) -> Conversation:
    order = db.get(Order, order_id)
    people = contacts(db, order) if order else {}
    if user.id not in people or other_id not in people or other_id == user.id:
        raise Forbidden("You cannot message this person about this order.", code="chat_not_allowed")
    first, second = sorted((str(user.id), str(other_id)))
    key = f"order:{order_id}:{first}:{second}"
    db.execute(select(Order.id).where(Order.id == order_id).with_for_update())
    conversation = db.scalar(select(Conversation).where(Conversation.key == key))
    if conversation is None:
        conversation = Conversation(
            key=key,
            order_id=order_id,
            participants=[ConversationParticipant(user_id=user.id), ConversationParticipant(user_id=other_id)],
        )
        db.add(conversation)
    db.commit()
    db.refresh(conversation)
    return conversation


def membership(
    db: Session, user: User, conversation_id: uuid.UUID
) -> tuple[Conversation, ConversationParticipant]:
    conversation = db.get(Conversation, conversation_id)
    me = next((p for p in conversation.participants if p.user_id == user.id), None) if conversation else None
    if me is None:
        raise NotFound("Conversation was not found.")
    return conversation, me


def can_send(db: Session, conversation: Conversation) -> bool:
    """History stays readable, but a rider (or replaced tailor) cannot keep writing afterwards."""
    if conversation.order_id is None:
        return False
    allowed = contacts(db, db.get(Order, conversation.order_id))
    return all(p.user_id in allowed for p in conversation.participants)


def send(
    db: Session,
    user: User,
    conversation_id: uuid.UUID,
    kind: MessageType,
    body: str,
    file_id: uuid.UUID | None,
    meta: dict | None,
) -> ChatMessage:
    conversation, me = membership(db, user, conversation_id)
    if not can_send(db, conversation):
        raise Forbidden("This conversation is closed.", code="chat_closed")
    if kind in NEEDS_FILE:
        if not file_id:
            raise Invalid("Attach a file.")
        claim_file(db, file_id, user, FilePurpose.CHAT, FilePurpose.PRODUCTION, FilePurpose.REFERENCE)
    elif file_id:
        raise Invalid("This message type has no attachment.")
    if kind == MessageType.TEXT and not body:
        raise Invalid("Type a message.")
    if kind == MessageType.LOCATION:
        lat, lng = (meta or {}).get("latitude"), (meta or {}).get("longitude")
        if not isinstance(lat, (int, float)) or not isinstance(lng, (int, float)):
            raise Invalid("A location needs coordinates.")
        meta = {"latitude": lat, "longitude": lng}
    now = utcnow()
    message = ChatMessage(
        conversation_id=conversation.id,
        sender_id=user.id,
        type=kind,
        body=body,
        file_id=file_id,
        meta=meta,
        created_at=now,
    )
    db.add(message)
    conversation.last_message_at = me.last_read_at = now
    db.flush()
    others = [p.user_id for p in conversation.participants if p.user_id != user.id]
    emit(
        db,
        "chat.message",
        {
            "id": message.id,
            "conversation_id": conversation.id,
            "order_id": conversation.order_id,
            "sender_id": user.id,
            "type": kind,
            "body": body,
            "file_id": file_id,
            "meta": meta,
            "created_at": now,
        },
        users=[user.id, *others],
    )
    _push(db, user, others, body or kind.value.title(), conversation)
    db.commit()
    return message


def _push(db: Session, sender: User, recipients: list[uuid.UUID], preview: str, conversation) -> None:
    """A push notification only; chat messages do not fill the notification centre."""
    from app.core.database import after_commit
    from app.modules.notifications.models import Channel, NotificationDelivery
    from app.modules.notifications.service import in_quiet_hours
    from app.modules.users.models import UserSession
    from app.workers.celery_app import enqueue

    queued = False
    for user_id in recipients:
        user = db.get(User, user_id)
        if not user.push_enabled or in_quiet_hours(user):
            continue
        for token in db.scalars(
            select(UserSession.push_token)
            .where(
                UserSession.user_id == user_id,
                UserSession.revoked_at.is_(None),
                UserSession.expires_at > utcnow(),
                UserSession.push_token.is_not(None),
            )
            .distinct()
        ):
            db.add(
                NotificationDelivery(
                    user_id=user_id,
                    channel=Channel.PUSH,
                    destination=token,
                    subject=sender.full_name,
                    body=preview[:200],
                )
            )
            queued = True
    if queued:
        after_commit(db, lambda: enqueue("deliver_notifications"))


def unread(db: Session, participant: ConversationParticipant) -> int:
    stmt = (
        select(func.count())
        .select_from(ChatMessage)
        .where(
            ChatMessage.conversation_id == participant.conversation_id,
            ChatMessage.sender_id != participant.user_id,
        )
    )
    if participant.last_read_at:
        stmt = stmt.where(ChatMessage.created_at > participant.last_read_at)
    return db.scalar(stmt)


def role_label(user: User) -> str:
    return {AccountType.CUSTOMER: "Customer", AccountType.TAILOR: "Tailor", AccountType.RIDER: "Rider"}.get(
        user.account_type, "Support"
    )
