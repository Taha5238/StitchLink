import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import ForeignKey, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Entity, str_enum
from app.modules.users.models import AccountType


class Channel(StrEnum):
    IN_APP = "in_app"
    PUSH = "push"
    EMAIL = "email"
    SMS = "sms"


class Category(StrEnum):
    ORDERS = "orders"
    FITTINGS = "fittings"
    REVISIONS = "revisions"
    PICKUPS = "pickups"
    DELIVERIES = "deliveries"
    REMINDERS = "reminders"
    PAYMENTS = "payments"
    DEADLINES = "deadlines"
    ASSIGNMENTS = "assignments"
    PROMOTIONS = "promotions"
    SUPPORT = "support"
    SECURITY = "security"
    GENERAL = "general"


class DeliveryStatus(StrEnum):
    PENDING = "pending"
    SENT = "sent"
    FAILED = "failed"
    SKIPPED = "skipped"


class CampaignStatus(StrEnum):
    DRAFT = "draft"
    SCHEDULED = "scheduled"
    SENT = "sent"
    CANCELLED = "cancelled"


class NotificationTemplate(Entity):
    __tablename__ = "notification_templates"
    __table_args__ = (UniqueConstraint("code", "audience"),)

    code: Mapped[str] = mapped_column(String(60), index=True)  # event trigger, e.g. order.placed
    audience: Mapped[AccountType] = mapped_column(str_enum(AccountType))
    name: Mapped[str] = mapped_column(String(100))
    category: Mapped[Category] = mapped_column(str_enum(Category))
    channels: Mapped[list[str]] = mapped_column(ARRAY(String(10)))
    title_template: Mapped[str] = mapped_column(String(150))
    body_template: Mapped[str] = mapped_column(String(1000))
    is_active: Mapped[bool] = mapped_column(default=True)


class Campaign(Entity):
    __tablename__ = "campaigns"

    name: Mapped[str] = mapped_column(String(120))
    title: Mapped[str] = mapped_column(String(150))
    body: Mapped[str] = mapped_column(String(1000))
    audiences: Mapped[list[str]] = mapped_column(ARRAY(String(10)))
    channels: Mapped[list[str]] = mapped_column(ARRAY(String(10)))
    category: Mapped[Category] = mapped_column(str_enum(Category), default=Category.PROMOTIONS)
    status: Mapped[CampaignStatus] = mapped_column(
        str_enum(CampaignStatus), default=CampaignStatus.DRAFT, index=True
    )
    scheduled_at: Mapped[datetime | None]
    sent_at: Mapped[datetime | None]
    recipient_count: Mapped[int] = mapped_column(default=0)
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))


class Notification(Entity):
    __tablename__ = "notifications"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    code: Mapped[str] = mapped_column(String(60))
    category: Mapped[Category] = mapped_column(str_enum(Category), index=True)
    title: Mapped[str] = mapped_column(String(150))
    body: Mapped[str] = mapped_column(String(1000))
    data: Mapped[dict | None] = mapped_column(JSONB)  # deep-link ids
    read_at: Mapped[datetime | None]
    campaign_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("campaigns.id", ondelete="SET NULL"), index=True
    )


class NotificationDelivery(Entity):
    __tablename__ = "notification_deliveries"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    notification_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("notifications.id", ondelete="CASCADE"), index=True
    )
    channel: Mapped[Channel] = mapped_column(str_enum(Channel))
    destination: Mapped[str] = mapped_column(String(320))
    subject: Mapped[str] = mapped_column(String(150))
    body: Mapped[str] = mapped_column(String(1000))
    status: Mapped[DeliveryStatus] = mapped_column(
        str_enum(DeliveryStatus), default=DeliveryStatus.PENDING, index=True
    )
    attempts: Mapped[int] = mapped_column(default=0)
    next_attempt_at: Mapped[datetime | None]
    sent_at: Mapped[datetime | None]
    error: Mapped[str | None] = mapped_column(String(300))


class NotificationPreference(Entity):
    __tablename__ = "notification_preferences"
    __table_args__ = (UniqueConstraint("user_id", "category"),)

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    category: Mapped[Category] = mapped_column(str_enum(Category))
    enabled: Mapped[bool] = mapped_column(default=True)
