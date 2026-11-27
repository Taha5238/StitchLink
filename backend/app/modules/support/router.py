"""Support tickets (all account types), FAQs and legal / help content."""

import uuid
from datetime import datetime

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.crud import register_crud
from app.core.database import get_db
from app.core.dependencies import current_user, require_permission
from app.core.errors import NotFound
from app.core.http import Data, Page, PageParams, Schema, get_or_404, like, paginate
from app.core.ratelimit import rate_limit
from app.modules.support import service
from app.modules.support.models import (
    ContentPage,
    Faq,
    SupportTicket,
    TicketCategory,
    TicketPriority,
    TicketStatus,
)
from app.modules.users.models import AccountType, User

router = APIRouter(prefix="/support", tags=["Support"])
admin = APIRouter(prefix="/admin/support", tags=["Admin: Support"])
Read = Depends(require_permission("support:read"))
Write = Depends(require_permission("support:write"))


class TicketIn(Schema):
    category: TicketCategory
    subject: str = Field(min_length=3, max_length=150)
    description: str = Field(min_length=5, max_length=2000)
    priority: TicketPriority = TicketPriority.MEDIUM
    order_id: uuid.UUID | None = None
    file_ids: list[uuid.UUID] = Field(default_factory=list, max_length=5)


class AdminTicketIn(TicketIn):
    user_id: uuid.UUID


class ReplyIn(Schema):
    body: str = Field(min_length=1, max_length=2000)
    file_ids: list[uuid.UUID] = Field(default_factory=list, max_length=5)


class TicketPatch(Schema):
    status: TicketStatus | None = None
    priority: TicketPriority | None = None
    assigned_to: uuid.UUID | None = None


class MessageOut(Schema):
    id: uuid.UUID
    sender_id: uuid.UUID
    from_staff: bool
    body: str
    created_at: datetime
    file_ids: list[uuid.UUID]


class TicketOut(Schema):
    id: uuid.UUID
    code: str
    category: TicketCategory
    subject: str
    priority: TicketPriority
    status: TicketStatus
    order_id: uuid.UUID | None
    order_code: str | None
    user_id: uuid.UUID
    user_name: str
    user_type: AccountType
    assigned_to: uuid.UUID | None
    created_at: datetime
    updated_at: datetime
    resolved_at: datetime | None


class TicketDetail(TicketOut):
    messages: list[MessageOut]


class FaqIn(Schema):
    audience: AccountType
    category: str = Field("general", max_length=40)
    question: str = Field(min_length=3, max_length=200)
    answer: str = Field(min_length=3, max_length=2000)
    sort_order: int = 0
    is_active: bool = True


class FaqOut(FaqIn):
    id: uuid.UUID


class PageIn(Schema):
    slug: str = Field(pattern=r"^[a-z0-9]+(-[a-z0-9]+)*$", max_length=60)
    title: str = Field(max_length=150)
    body: str = Field(max_length=100_000)
    version: int = Field(1, ge=1)


class PageOut(PageIn):
    id: uuid.UUID
    updated_at: datetime


def _ticket_stmt(status: TicketStatus | None, q: str | None):
    stmt = select(SupportTicket)
    if status:
        stmt = stmt.where(SupportTicket.status == status)
    if q:
        term = like(q.lstrip("#"))
        stmt = stmt.where(or_(SupportTicket.code.ilike(term), SupportTicket.subject.ilike(term)))
    return stmt


def _page(db: Session, stmt, params: PageParams) -> dict:
    page = paginate(db, stmt, params, {"created_at": SupportTicket.created_at}, SupportTicket.updated_at.desc())
    page["data"] = [service.ticket_out(db, t) for t in page["data"]]
    return page


# ---------------------------------------------------------------- users


@router.get("/tickets", response_model=Page[TicketOut])
def my_tickets(
    status: TicketStatus | None = None,
    params: PageParams = Depends(),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    return _page(db, _ticket_stmt(status, params.q).where(SupportTicket.user_id == user.id), params)


@router.post(
    "/tickets", status_code=201, response_model=Data[TicketDetail], dependencies=[rate_limit("ticket", 15)]
)
def create(body: TicketIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    ticket = service.create(db, user, user, body)
    return {"data": service.ticket_out(db, ticket, detail=True)}


def _own(db: Session, user: User, ticket_id: uuid.UUID) -> SupportTicket:
    ticket = db.get(SupportTicket, ticket_id)
    if ticket is None or ticket.user_id != user.id:
        raise NotFound("Ticket was not found.")
    return ticket


@router.get("/tickets/{ticket_id}", response_model=Data[TicketDetail])
def read(ticket_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return {"data": service.ticket_out(db, _own(db, user, ticket_id), detail=True)}


@router.post(
    "/tickets/{ticket_id}/replies",
    response_model=Data[TicketDetail],
    dependencies=[rate_limit("ticket-reply", 30)],
)
def reply(ticket_id: uuid.UUID, body: ReplyIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    ticket = _own(db, user, ticket_id)
    service.reply(db, ticket, user, body.body, body.file_ids, staff=False)
    return {"data": service.ticket_out(db, ticket, detail=True)}


@router.get("/faqs", response_model=Data[list[FaqOut]])
def faqs(audience: AccountType, category: str | None = None, q: str | None = None, db: Session = Depends(get_db)):
    stmt = select(Faq).where(Faq.audience == audience, Faq.is_active)
    if category:
        stmt = stmt.where(Faq.category == category)
    if q:
        stmt = stmt.where(or_(Faq.question.ilike(like(q)), Faq.answer.ilike(like(q))))
    return {"data": list(db.scalars(stmt.order_by(Faq.sort_order, Faq.question)))}


@router.get("/contact", response_model=Data[dict])
def contact(db: Session = Depends(get_db)):
    from app.modules.platform import settings_service

    business = settings_service.get(db, "business")
    keys = ("support_email", "support_phone", "whatsapp", "support_hours")
    return {"data": {k: business[k] for k in keys}}


@router.get("/pages/{slug}", response_model=Data[PageOut])
def content_page(slug: str, db: Session = Depends(get_db)):
    page = db.scalar(select(ContentPage).where(ContentPage.slug == slug))
    if page is None:
        raise NotFound("Page was not found.")
    return {"data": page}


# ---------------------------------------------------------------- admin


@admin.get("/tickets", response_model=Page[TicketOut])
def all_tickets(
    status: TicketStatus | None = None,
    category: TicketCategory | None = None,
    user_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = _ticket_stmt(status, params.q)
    if category:
        stmt = stmt.where(SupportTicket.category == category)
    if user_id:
        stmt = stmt.where(SupportTicket.user_id == user_id)
    return _page(db, stmt, params)


@admin.get("/stats", response_model=Data[dict])
def stats(_: User = Read, db: Session = Depends(get_db)):
    rows = db.execute(select(SupportTicket.status, func.count()).group_by(SupportTicket.status)).all()
    counts = {s.value: 0 for s in TicketStatus} | {s.value: n for s, n in rows}
    return {"data": counts | {"total": sum(counts.values())}}


@admin.post("/tickets", status_code=201, response_model=Data[TicketDetail])
def create_for_user(body: AdminTicketIn, actor: User = Write, db: Session = Depends(get_db)):
    user = get_or_404(db, User, body.user_id, "User")
    ticket = service.create(db, user, actor, body)
    return {"data": service.ticket_out(db, ticket, detail=True)}


@admin.get("/tickets/{ticket_id}", response_model=Data[TicketDetail])
def admin_read(ticket_id: uuid.UUID, _: User = Read, db: Session = Depends(get_db)):
    ticket = get_or_404(db, SupportTicket, ticket_id, "Ticket")
    return {"data": service.ticket_out(db, ticket, detail=True)}


@admin.post("/tickets/{ticket_id}/replies", response_model=Data[TicketDetail])
def admin_reply(ticket_id: uuid.UUID, body: ReplyIn, actor: User = Write, db: Session = Depends(get_db)):
    ticket = get_or_404(db, SupportTicket, ticket_id, "Ticket")
    service.reply(db, ticket, actor, body.body, body.file_ids, staff=True)
    return {"data": service.ticket_out(db, ticket, detail=True)}


@admin.patch("/tickets/{ticket_id}", response_model=Data[TicketDetail])
def admin_update(ticket_id: uuid.UUID, body: TicketPatch, actor: User = Write, db: Session = Depends(get_db)):
    ticket = get_or_404(db, SupportTicket, ticket_id, "Ticket")
    service.update(db, ticket, actor, body.model_dump(exclude_unset=True))
    return {"data": service.ticket_out(db, ticket, detail=True)}


register_crud(
    admin,
    "/faqs",
    Faq,
    FaqIn,
    FaqOut,
    "support",
    search=(Faq.question,),
    filters=("audience", "category"),
    order_by=Faq.sort_order,
)
register_crud(
    admin,
    "/pages",
    ContentPage,
    PageIn,
    PageOut,
    "support",
    search=(ContentPage.title,),
    order_by=ContentPage.slug,
)
