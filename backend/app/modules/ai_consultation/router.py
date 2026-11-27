import uuid
from datetime import datetime

from fastapi import APIRouter, Depends, Query
from pydantic import Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.crud import register_crud
from app.core.database import get_db, utcnow
from app.core.dependencies import current_customer
from app.core.errors import NotFound
from app.core.http import Data, Message, Page, PageParams, Schema, like, paginate
from app.core.ratelimit import rate_limit
from app.modules.ai_consultation import service
from app.modules.ai_consultation.models import AiConversation, AiDesign, DesignPrompt
from app.modules.customers.models import Customer

router = APIRouter(prefix="/ai/consultation", tags=["AI Consultation"])
admin = APIRouter(prefix="/admin/ai", tags=["Admin: AI"])


class SendIn(Schema):
    conversation_id: uuid.UUID | None = None
    message: str = Field(min_length=1, max_length=1000)


class DesignOut(Schema):
    id: uuid.UUID
    title: str
    description: str
    fabrics: list[str]
    colors: list[str]
    style_details: str
    occasion: str
    tags: list[str]
    image_file_id: uuid.UUID | None
    created_at: datetime


class MessageOut(Schema):
    id: uuid.UUID
    role: str
    content: str
    created_at: datetime
    designs: list[DesignOut]


class ConversationOut(Schema):
    id: uuid.UUID
    title: str
    created_at: datetime
    updated_at: datetime


class ConversationDetail(ConversationOut):
    messages: list[MessageOut]


class Reply(Schema):
    conversation: ConversationOut
    message: MessageOut


class PromptIn(Schema):
    category: str = Field(max_length=30)
    text: str = Field(min_length=3, max_length=200)
    sort_order: int = 0
    is_active: bool = True


class PromptOut(PromptIn):
    id: uuid.UUID


@router.get("/prompts", response_model=Data[list[PromptOut]])
def prompts(category: str | None = None, db: Session = Depends(get_db)):
    stmt = select(DesignPrompt).where(DesignPrompt.is_active)
    if category:
        stmt = stmt.where(DesignPrompt.category == category)
    return {"data": list(db.scalars(stmt.order_by(DesignPrompt.sort_order)))}


@router.post("/messages", response_model=Data[Reply], dependencies=[rate_limit("ai-chat", 20)])
def send(body: SendIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    conversation, answer = service.send(db, customer, body.conversation_id, body.message)
    return {"data": {"conversation": conversation, "message": answer}}


@router.get("/conversations", response_model=Page[ConversationOut])
def conversations(
    params: PageParams = Depends(),
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    stmt = select(AiConversation).where(
        AiConversation.customer_id == customer.id, AiConversation.deleted_at.is_(None)
    )
    if params.q:
        stmt = stmt.where(AiConversation.title.ilike(like(params.q)))
    return paginate(db, stmt, params, default_sort=AiConversation.updated_at.desc())


@router.get("/conversations/{conversation_id}", response_model=Data[ConversationDetail])
def conversation(
    conversation_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    return {"data": service.get_conversation(db, customer, conversation_id)}


@router.delete("/conversations/{conversation_id}", response_model=Data[Message])
def delete(
    conversation_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    service.get_conversation(db, customer, conversation_id).deleted_at = utcnow()
    db.commit()
    return {"data": {"message": "Conversation deleted."}}


@router.get("/designs", response_model=Data[list[DesignOut]])
def designs(
    limit: int = Query(30, ge=1, le=100),
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    stmt = select(AiDesign).where(AiDesign.customer_id == customer.id).order_by(AiDesign.created_at.desc())
    return {"data": list(db.scalars(stmt.limit(limit)))}


@router.get("/designs/{design_id}", response_model=Data[DesignOut])
def design(design_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    row = db.get(AiDesign, design_id)
    if row is None or row.customer_id != customer.id:
        raise NotFound("Design was not found.")
    return {"data": row}


register_crud(
    admin,
    "/prompts",
    DesignPrompt,
    PromptIn,
    PromptOut,
    "ai",
    search=(DesignPrompt.text,),
    filters=("category",),
    order_by=DesignPrompt.sort_order,
)
