import uuid

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import utcnow
from app.core.errors import Conflict, Invalid
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.notifications.service import notify, notify_admins
from app.modules.orders.models import Order
from app.modules.platform import audit
from app.modules.support.models import (
    SupportTicket,
    TicketAttachment,
    TicketMessage,
    TicketStatus,
    ticket_code_seq,
)
from app.modules.users.models import AccountType, User


def _message(db: Session, sender: User, body: str, file_ids: list[uuid.UUID], staff: bool) -> TicketMessage:
    unique = list(dict.fromkeys(file_ids))
    for file_id in unique:
        claim_file(db, file_id, sender, FilePurpose.ISSUE, FilePurpose.CHAT)
    return TicketMessage(
        sender_id=sender.id,
        from_staff=staff,
        body=body,
        created_at=utcnow(),
        attachments=[TicketAttachment(file_id=f) for f in unique],
    )


def create(db: Session, owner: User, author: User, data) -> SupportTicket:
    if data.order_id:
        from app.modules.files.service import _order_participant

        order = db.get(Order, data.order_id)
        if order is None or (
            owner.account_type != AccountType.ADMIN and not _order_participant(db, owner, order.id)
        ):
            raise Invalid("This order was not found.")
    staff = author.id != owner.id
    ticket = SupportTicket(
        code=f"ST-{db.scalar(select(ticket_code_seq.next_value()))}",
        user=owner,
        order_id=data.order_id,
        category=data.category,
        subject=data.subject,
        priority=data.priority,
        messages=[_message(db, author, data.description, data.file_ids, staff)],
    )
    db.add(ticket)
    db.flush()
    if not staff:
        notify_admins(
            db,
            "support:write",
            "New support ticket",
            f"#{ticket.code}: {ticket.subject}",
            {"ticket_id": str(ticket.id)},
        )
    else:
        audit.record(db, author, "create", "support", f"Ticket {ticket.code} opened for {owner.full_name}", ticket)
    db.commit()
    return ticket


def reply(db: Session, ticket: SupportTicket, sender: User, body: str, file_ids, *, staff: bool) -> None:
    if ticket.status == TicketStatus.CLOSED:
        raise Conflict("This ticket is closed. Open a new one.")
    ticket.messages.append(_message(db, sender, body, file_ids, staff))
    ticket.updated_at = utcnow()
    if staff:
        ticket.status = TicketStatus.IN_PROGRESS
        ticket.assigned_to = ticket.assigned_to or sender.id
        notify(db, ticket.user_id, "ticket.reply", {"ticket_id": str(ticket.id)}, ticket_code=ticket.code)
    else:
        if ticket.status == TicketStatus.RESOLVED:
            ticket.status, ticket.resolved_at = TicketStatus.OPEN, None
        if ticket.assigned_to:
            notify(db, ticket.assigned_to, "ticket.reply", {"ticket_id": str(ticket.id)}, ticket_code=ticket.code)
    db.commit()


def update(db: Session, ticket: SupportTicket, actor: User, changes: dict) -> None:
    if assignee_id := changes.get("assigned_to"):
        assignee = db.get(User, assignee_id)
        if assignee is None or assignee.account_type != AccountType.ADMIN:
            raise Invalid("Tickets can only be assigned to staff.")
    for key, value in changes.items():
        if value is None and key != "assigned_to":
            raise Invalid(f"{key} cannot be empty.")
        setattr(ticket, key, value)
    if "status" in changes:
        done = ticket.status in (TicketStatus.RESOLVED, TicketStatus.CLOSED)
        ticket.resolved_at = (ticket.resolved_at or utcnow()) if done else None
    audit.record(db, actor, "update", "support", f"Ticket {ticket.code} updated", ticket, changes)
    db.commit()


def ticket_out(db: Session, ticket: SupportTicket, detail: bool = False) -> dict:
    order = db.get(Order, ticket.order_id) if ticket.order_id else None
    data = {
        k: getattr(ticket, k)
        for k in (
            "id",
            "code",
            "category",
            "subject",
            "priority",
            "status",
            "order_id",
            "user_id",
            "assigned_to",
            "created_at",
            "updated_at",
            "resolved_at",
        )
    }
    data |= {
        "order_code": order.code if order else None,
        "user_name": ticket.user.full_name,
        "user_type": ticket.user.account_type,
    }
    if detail:
        data["messages"] = [
            {
                "id": m.id,
                "sender_id": m.sender_id,
                "from_staff": m.from_staff,
                "body": m.body,
                "created_at": m.created_at,
                "file_ids": [a.file_id for a in m.attachments],
            }
            for m in ticket.messages
        ]
    return data
