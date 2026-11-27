import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import ForeignKey, Sequence, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base, Entity, str_enum
from app.modules.users.models import AccountType, User

ticket_code_seq = Sequence("ticket_code_seq", start=1001, metadata=Base.metadata)


class TicketStatus(StrEnum):
    OPEN = "open"
    IN_PROGRESS = "in_progress"
    RESOLVED = "resolved"
    CLOSED = "closed"


class TicketPriority(StrEnum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"


class TicketCategory(StrEnum):
    ORDER = "order"
    PICKUP = "pickup"
    DELIVERY = "delivery"
    PAYMENT = "payment"
    ACCOUNT = "account"
    MEASUREMENT = "measurement"
    TECHNICAL = "technical"
    FEATURE_REQUEST = "feature_request"
    OTHER = "other"


class SupportTicket(Entity):
    __tablename__ = "support_tickets"

    code: Mapped[str] = mapped_column(String(20), unique=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    order_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("orders.id", ondelete="SET NULL"), index=True)
    category: Mapped[TicketCategory] = mapped_column(str_enum(TicketCategory))
    subject: Mapped[str] = mapped_column(String(150))
    priority: Mapped[TicketPriority] = mapped_column(str_enum(TicketPriority), default=TicketPriority.MEDIUM)
    status: Mapped[TicketStatus] = mapped_column(str_enum(TicketStatus), default=TicketStatus.OPEN, index=True)
    assigned_to: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    resolved_at: Mapped[datetime | None]
    user: Mapped[User] = relationship(foreign_keys=[user_id], lazy="joined")
    messages: Mapped[list["TicketMessage"]] = relationship(
        cascade="all, delete-orphan", order_by="TicketMessage.created_at", lazy="selectin"
    )


class TicketMessage(Entity):
    __tablename__ = "ticket_messages"

    ticket_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("support_tickets.id", ondelete="CASCADE"), index=True)
    sender_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    from_staff: Mapped[bool] = mapped_column(default=False)
    body: Mapped[str] = mapped_column(String(2000))
    attachments: Mapped[list["TicketAttachment"]] = relationship(cascade="all, delete-orphan", lazy="selectin")


class TicketAttachment(Entity):
    __tablename__ = "ticket_attachments"
    __table_args__ = (UniqueConstraint("message_id", "file_id"),)

    message_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("ticket_messages.id", ondelete="CASCADE"), index=True)
    file_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("files.id", ondelete="RESTRICT"), index=True)


class Faq(Entity):
    __tablename__ = "faqs"

    audience: Mapped[AccountType] = mapped_column(str_enum(AccountType), index=True)
    category: Mapped[str] = mapped_column(String(40), default="general")
    question: Mapped[str] = mapped_column(String(200))
    answer: Mapped[str] = mapped_column(String(2000))
    sort_order: Mapped[int] = mapped_column(default=0)
    is_active: Mapped[bool] = mapped_column(default=True)


class ContentPage(Entity):
    """Terms, privacy policy, about and help articles."""

    __tablename__ = "content_pages"

    slug: Mapped[str] = mapped_column(String(60), unique=True)
    title: Mapped[str] = mapped_column(String(150))
    body: Mapped[str]
    version: Mapped[int] = mapped_column(default=1)
