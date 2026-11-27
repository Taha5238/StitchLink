"""Event driven notifications with preferences, quiet hours and retried delivery."""

import logging
import uuid
from datetime import datetime, timedelta
from string import Formatter
from zoneinfo import ZoneInfo

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, after_commit, utcnow
from app.integrations import messaging
from app.modules.notifications.models import (
    Campaign,
    CampaignStatus,
    Category,
    Channel,
    DeliveryStatus,
    Notification,
    NotificationDelivery,
    NotificationPreference,
    NotificationTemplate,
)
from app.modules.notifications.templates import TEMPLATES
from app.modules.platform import settings_service
from app.modules.users.models import AccountType, Permission, Role, User, UserSession, UserStatus
from app.websocket.events import emit

log = logging.getLogger(__name__)
MAX_ATTEMPTS = 5
# Security and payment messages are always delivered.
MANDATORY = {Category.SECURITY, Category.PAYMENTS}


class _Blank(dict):
    def __missing__(self, key: str) -> str:
        return ""


def render(template: str, context: dict) -> str:
    """Substitute {name} only; attribute and index access in admin-written templates is ignored."""
    parts = []
    for literal, field, _, _ in Formatter().parse(template):
        parts.append(literal)
        if field is not None:
            parts.append(str(_Blank(context)[field]))
    return "".join(parts).strip()


def _template(db: Session, code: str, audience: AccountType):
    row = db.scalar(
        select(NotificationTemplate).where(
            NotificationTemplate.code == code, NotificationTemplate.audience == audience
        )
    )
    if row:
        return (row.category, row.channels, row.title_template, row.body_template) if row.is_active else None
    for t_code, t_audience, category, channels, title, body in TEMPLATES:
        if t_code == code and t_audience == audience:
            return Category(category), list(channels), title, body
    log.warning("no notification template for %s/%s", code, audience)
    return None


def in_quiet_hours(user: User, now: datetime | None = None) -> bool:
    start, end = user.quiet_hours_start, user.quiet_hours_end
    if not start or not end or start == end:
        return False
    local = (now or utcnow()).astimezone(ZoneInfo(user.timezone)).time()
    return start <= local < end if start < end else local >= start or local < end


def notify(db: Session, user_id: uuid.UUID, code: str, data: dict | None = None, **context) -> None:
    """Create the in-app notification and queue outbound deliveries in the caller's transaction."""
    user = db.get(User, user_id)
    if user is None or user.status == UserStatus.DELETED:
        return
    template = _template(db, code, user.account_type)
    if template is None:
        return
    category, channels, title_t, body_t = template
    _send(db, user, code, category, channels, render(title_t, context), render(body_t, context), data)


def _send(db, user, code, category, channels, title, body, data=None, campaign_id=None) -> None:
    if category not in MANDATORY:
        enabled = db.scalar(
            select(NotificationPreference.enabled).where(
                NotificationPreference.user_id == user.id, NotificationPreference.category == category
            )
        )
        if enabled is False:
            return
    notification = None
    if Channel.IN_APP in channels:
        notification = Notification(
            id=uuid.uuid4(),
            user_id=user.id,
            code=code,
            category=category,
            title=title[:150],
            body=body[:1000],
            data=data,
            campaign_id=campaign_id,
        )
        db.add(notification)
        emit(
            db,
            "notification",
            {
                "id": notification.id,
                "code": code,
                "category": category,
                "title": title,
                "body": body,
                "data": data,
            },
            users=[user.id],
        )
    providers = settings_service.get(db, "providers")
    destinations: list[tuple[Channel, str]] = []
    if Channel.EMAIL in channels and user.email and providers["email_enabled"]:
        destinations.append((Channel.EMAIL, user.email))
    if Channel.SMS in channels and user.phone and providers["sms_enabled"]:
        destinations.append((Channel.SMS, user.phone))
    if Channel.PUSH in channels and user.push_enabled and providers["push_enabled"] and not in_quiet_hours(user):
        tokens = db.scalars(
            select(UserSession.push_token)
            .where(
                UserSession.user_id == user.id,
                UserSession.revoked_at.is_(None),
                UserSession.expires_at > utcnow(),
                UserSession.push_token.is_not(None),
            )
            .distinct()
        )
        destinations += [(Channel.PUSH, token) for token in tokens]
    for channel, destination in destinations:
        db.add(
            NotificationDelivery(
                user_id=user.id,
                notification_id=notification.id if notification else None,
                channel=channel,
                destination=destination,
                subject=title[:150],
                body=body[:1000],
            )
        )
    if destinations and not db.info.get("delivery_hook"):
        db.info["delivery_hook"] = True
        after_commit(db, lambda: _kick_delivery(db))


def _kick_delivery(db: Session) -> None:
    db.info.pop("delivery_hook", None)
    from app.workers.celery_app import enqueue

    enqueue("deliver_notifications")


def notify_admins(db: Session, permission: str, title: str, message: str, data: dict | None = None) -> None:
    admins = db.scalars(
        select(User)
        .where(User.account_type == AccountType.ADMIN, User.status == UserStatus.ACTIVE)
        .join(User.roles)
        .join(Role.permissions)
        .where(Permission.code == permission)
    ).unique()
    for admin in admins:
        notify(db, admin.id, "admin.alert", data, title=title, message=message)


def deliver_pending(db: Session | None = None, limit: int = 200) -> int:
    """Send queued deliveries; failures back off exponentially and stop after MAX_ATTEMPTS."""
    if db is None:
        with SessionLocal() as own:
            return deliver_pending(own, limit)
    now = utcnow()
    rows = db.scalars(
        select(NotificationDelivery)
        .where(
            NotificationDelivery.status == DeliveryStatus.PENDING,
            (NotificationDelivery.next_attempt_at.is_(None)) | (NotificationDelivery.next_attempt_at <= now),
        )
        .order_by(NotificationDelivery.created_at)
        .limit(limit)
        .with_for_update(skip_locked=True)
    ).all()
    sent = 0
    for row in rows:
        row.attempts += 1
        try:
            if row.channel == Channel.SMS:
                messaging.send_sms(row.destination, row.body)
            elif row.channel == Channel.EMAIL:
                messaging.send_email(row.destination, row.subject, row.body)
            else:
                messaging.send_push(row.destination, row.subject, row.body)
        except messaging.DeliveryError as exc:
            row.error = str(exc)[:300]
            if row.attempts >= MAX_ATTEMPTS:
                row.status = DeliveryStatus.FAILED
            else:
                row.next_attempt_at = now + timedelta(minutes=2**row.attempts)
            continue
        row.status, row.sent_at, row.error = DeliveryStatus.SENT, utcnow(), None
        sent += 1
    db.commit()
    return sent


def unread_count(db: Session, user_id: uuid.UUID) -> int:
    return db.scalar(select(func.count()).where(Notification.user_id == user_id, Notification.read_at.is_(None)))


def mark_all_read(db: Session, user_id: uuid.UUID) -> None:
    db.execute(
        update(Notification)
        .where(Notification.user_id == user_id, Notification.read_at.is_(None))
        .values(read_at=utcnow())
    )
    db.commit()


def audience_query(audiences: list[str]):
    return select(User).where(User.account_type.in_(audiences), User.status == UserStatus.ACTIVE)


def send_campaign(db: Session, campaign: Campaign) -> int:
    users = db.scalars(audience_query(campaign.audiences)).all()
    for user in users:
        _send(
            db,
            user,
            "campaign",
            campaign.category,
            campaign.channels,
            campaign.title,
            campaign.body,
            campaign_id=campaign.id,
        )
    campaign.status, campaign.sent_at, campaign.recipient_count = CampaignStatus.SENT, utcnow(), len(users)
    db.commit()
    return len(users)


def send_due_campaigns(db: Session) -> int:
    due = db.scalars(
        select(Campaign)
        .where(Campaign.status == CampaignStatus.SCHEDULED, Campaign.scheduled_at <= utcnow())
        .with_for_update(skip_locked=True)
    ).all()
    for campaign in due:
        send_campaign(db, campaign)
    return len(due)
