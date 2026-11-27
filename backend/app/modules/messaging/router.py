import uuid
from datetime import datetime

from fastapi import APIRouter, Depends, Query
from pydantic import Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import current_user
from app.core.http import Data, Message, Schema
from app.core.ratelimit import rate_limit
from app.modules.messaging import service
from app.modules.messaging.models import ChatMessage, Conversation, ConversationParticipant, MessageType
from app.modules.orders import service as orders
from app.modules.orders.models import Order
from app.modules.users.models import User
from app.websocket.events import emit

router = APIRouter(prefix="/messages", tags=["Messaging"])


class OpenIn(Schema):
    order_id: uuid.UUID
    user_id: uuid.UUID


class SendIn(Schema):
    type: MessageType = MessageType.TEXT
    body: str = Field("", max_length=2000)
    file_id: uuid.UUID | None = None
    meta: dict | None = None


class ContactOut(Schema):
    user_id: uuid.UUID
    name: str
    role: str
    avatar_file_id: uuid.UUID | None


class MessageOut(Schema):
    id: uuid.UUID
    conversation_id: uuid.UUID
    sender_id: uuid.UUID
    type: MessageType
    body: str
    file_id: uuid.UUID | None
    meta: dict | None
    created_at: datetime


class ConversationOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID | None
    order_code: str | None
    other: ContactOut
    last_message: MessageOut | None
    last_message_at: datetime | None
    unread: int
    other_last_read_at: datetime | None
    can_send: bool


def _contact(user: User) -> ContactOut:
    return ContactOut(
        user_id=user.id, name=user.full_name, role=service.role_label(user), avatar_file_id=user.avatar_file_id
    )


def _conversation_out(db: Session, conversation: Conversation, user: User) -> ConversationOut:
    me = next(p for p in conversation.participants if p.user_id == user.id)
    other = next(p for p in conversation.participants if p.user_id != user.id)
    last = db.scalar(
        select(ChatMessage)
        .where(ChatMessage.conversation_id == conversation.id)
        .order_by(ChatMessage.created_at.desc())
        .limit(1)
    )
    order = db.get(Order, conversation.order_id) if conversation.order_id else None
    return ConversationOut(
        id=conversation.id,
        order_id=conversation.order_id,
        order_code=order.code if order else None,
        other=_contact(other.user),
        last_message=MessageOut.model_validate(last) if last else None,
        last_message_at=conversation.last_message_at,
        unread=service.unread(db, me),
        other_last_read_at=other.last_read_at,
        can_send=service.can_send(db, conversation),
    )


@router.get("/contacts/{order_id}", response_model=Data[list[ContactOut]])
def contacts(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = orders.get_order(db, order_id)
    orders.require_view(db, order, user)
    people = service.contacts(db, order)
    if user.id not in people:
        return {"data": []}
    return {"data": [_contact(u) for key, u in people.items() if key != user.id]}


@router.get("/conversations", response_model=Data[list[ConversationOut]])
def conversations(
    q: str | None = Query(None, max_length=100),
    order_id: uuid.UUID | None = None,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    stmt = (
        select(Conversation)
        .join(ConversationParticipant, ConversationParticipant.conversation_id == Conversation.id)
        .where(ConversationParticipant.user_id == user.id)
        .order_by(Conversation.last_message_at.desc().nulls_last())
        .limit(100)
    )
    if order_id:
        stmt = stmt.where(Conversation.order_id == order_id)
    data = [_conversation_out(db, c, user) for c in db.scalars(stmt)]
    if q:
        term = q.lower()
        data = [c for c in data if term in c.other.name.lower() or term in (c.order_code or "").lower()]
    return {"data": data}


@router.post("/conversations", response_model=Data[ConversationOut])
def open_conversation(body: OpenIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    conversation = service.open_conversation(db, user, body.order_id, body.user_id)
    return {"data": _conversation_out(db, conversation, user)}


@router.get("/conversations/{conversation_id}", response_model=Data[list[MessageOut]])
def messages(
    conversation_id: uuid.UUID,
    before: datetime | None = None,
    limit: int = Query(50, ge=1, le=100),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """Newest page, returned oldest first. Pass `before` to load earlier messages."""
    conversation, _ = service.membership(db, user, conversation_id)
    stmt = select(ChatMessage).where(ChatMessage.conversation_id == conversation.id)
    if before:
        stmt = stmt.where(ChatMessage.created_at < before)
    rows = list(db.scalars(stmt.order_by(ChatMessage.created_at.desc()).limit(limit)))
    return {"data": rows[::-1]}


@router.post(
    "/conversations/{conversation_id}",
    status_code=201,
    response_model=Data[MessageOut],
    dependencies=[rate_limit("chat", 90)],
)
def send(
    conversation_id: uuid.UUID, body: SendIn, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    message = service.send(db, user, conversation_id, body.type, body.body, body.file_id, body.meta)
    return {"data": message}


@router.post("/conversations/{conversation_id}/read", response_model=Data[Message])
def read(conversation_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    conversation, me = service.membership(db, user, conversation_id)
    me.last_read_at = utcnow()
    emit(
        db,
        "chat.read",
        {"conversation_id": conversation.id, "user_id": user.id, "read_at": me.last_read_at},
        users=[p.user_id for p in conversation.participants if p.user_id != user.id],
    )
    db.commit()
    return {"data": {"message": "Read."}}
