import uuid
from datetime import datetime

from fastapi import APIRouter, Depends
from pydantic import Field, model_validator
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.crud import register_crud
from app.core.database import get_db, utcnow
from app.core.dependencies import current_user, require_permission
from app.core.errors import Conflict, Invalid, NotFound
from app.core.http import Data, Message, Page, PageParams, Schema, get_or_404, like, paginate
from app.integrations import messaging
from app.modules.notifications import service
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
from app.modules.platform import audit
from app.modules.users.models import AccountType, User

router = APIRouter(prefix="/notifications", tags=["Notifications"])
admin = APIRouter(prefix="/admin/notifications", tags=["Admin: Notifications"])
Read = Depends(require_permission("notifications:read"))
Write = Depends(require_permission("notifications:write"))


class NotificationOut(Schema):
    id: uuid.UUID
    code: str
    category: Category
    title: str
    body: str
    data: dict | None
    read_at: datetime | None
    created_at: datetime


class Counts(Schema):
    unread: int
    total: int
    by_category: dict[str, int]


class PreferenceIn(Schema):
    preferences: dict[Category, bool]


class PreferenceOut(Schema):
    preferences: dict[Category, bool]
    mandatory: list[Category]


@router.get("", response_model=Page[NotificationOut])
def list_notifications(
    category: Category | None = None,
    unread_only: bool = False,
    params: PageParams = Depends(),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    stmt = select(Notification).where(Notification.user_id == user.id)
    if category:
        stmt = stmt.where(Notification.category == category)
    if unread_only:
        stmt = stmt.where(Notification.read_at.is_(None))
    return paginate(db, stmt, params, default_sort=Notification.created_at.desc())


@router.get("/counts", response_model=Data[Counts])
def counts(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.execute(
        select(Notification.category, func.count())
        .where(Notification.user_id == user.id)
        .group_by(Notification.category)
    ).all()
    return {
        "data": Counts(
            unread=service.unread_count(db, user.id),
            total=sum(n for _, n in rows),
            by_category={c.value: n for c, n in rows},
        )
    }


@router.get("/preferences", response_model=Data[PreferenceOut])
def preferences(user: User = Depends(current_user), db: Session = Depends(get_db)):
    stored = dict(
        db.execute(
            select(NotificationPreference.category, NotificationPreference.enabled).where(
                NotificationPreference.user_id == user.id
            )
        ).all()
    )
    return {
        "data": PreferenceOut(
            preferences={c: stored.get(c, True) for c in Category},
            mandatory=sorted(service.MANDATORY),
        )
    }


@router.put("/preferences", response_model=Data[PreferenceOut])
def save_preferences(body: PreferenceIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    current = {
        row.category: row
        for row in db.scalars(select(NotificationPreference).where(NotificationPreference.user_id == user.id))
    }
    for category, enabled in body.preferences.items():
        if category in service.MANDATORY and not enabled:
            raise Invalid(f"{category.value.title()} notifications cannot be turned off.")
        row = current.get(category) or NotificationPreference(user_id=user.id, category=category)
        row.enabled = enabled
        db.add(row)
    db.commit()
    return preferences(user, db)


@router.post("/read-all", response_model=Data[Message])
def read_all(user: User = Depends(current_user), db: Session = Depends(get_db)):
    service.mark_all_read(db, user.id)
    return {"data": {"message": "All notifications marked as read."}}


def _own(db: Session, user: User, notification_id: uuid.UUID) -> Notification:
    row = db.get(Notification, notification_id)
    if row is None or row.user_id != user.id:
        raise NotFound("Notification was not found.")
    return row


@router.get("/{notification_id}", response_model=Data[NotificationOut])
def open_notification(
    notification_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    row = _own(db, user, notification_id)
    row.read_at = row.read_at or utcnow()
    db.commit()
    return {"data": row}


@router.delete("/{notification_id}", response_model=Data[Message])
def delete_notification(
    notification_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    db.delete(_own(db, user, notification_id))
    db.commit()
    return {"data": {"message": "Removed."}}


# ---------------------------------------------------------------- admin


class TemplateIn(Schema):
    code: str = Field(pattern=r"^[a-z_]+(\.[a-z_]+)*$", max_length=60)
    audience: AccountType
    name: str = Field(max_length=100)
    category: Category
    channels: list[Channel] = Field(min_length=1)
    title_template: str = Field(min_length=1, max_length=150)
    body_template: str = Field(min_length=1, max_length=1000)
    is_active: bool = True


class TemplateOut(TemplateIn):
    id: uuid.UUID


def _check_template(_: Session, body: TemplateIn) -> None:
    from string import Formatter

    for text in (body.title_template, body.body_template):
        try:
            list(Formatter().parse(text))
        except ValueError as exc:
            raise Invalid("Check the {variables} in the template.") from exc


register_crud(
    admin,
    "/templates",
    NotificationTemplate,
    TemplateIn,
    TemplateOut,
    "notifications",
    search=(NotificationTemplate.name, NotificationTemplate.code),
    filters=("audience", "category"),
    order_by=NotificationTemplate.name,
    validate=_check_template,
)


class CampaignIn(Schema):
    name: str = Field(min_length=2, max_length=120)
    title: str = Field(min_length=2, max_length=150)
    body: str = Field(min_length=2, max_length=1000)
    audiences: list[AccountType] = Field(min_length=1)
    channels: list[Channel] = Field(min_length=1)
    category: Category = Category.PROMOTIONS
    scheduled_at: datetime | None = None
    send_now: bool = False

    @model_validator(mode="after")
    def _schedule(self):
        if self.scheduled_at and (self.scheduled_at.tzinfo is None or self.scheduled_at <= utcnow()):
            raise ValueError("Schedule a future time with a timezone.")
        if AccountType.ADMIN in self.audiences:
            raise ValueError("Campaigns target customers, tailors and riders.")
        return self


class CampaignOut(Schema):
    id: uuid.UUID
    name: str
    title: str
    body: str
    audiences: list[str]
    channels: list[str]
    category: Category
    status: CampaignStatus
    scheduled_at: datetime | None
    sent_at: datetime | None
    recipient_count: int
    created_at: datetime


@admin.get("/audience-size", response_model=Data[dict])
def audience_size(audiences: str, _: User = Read, db: Session = Depends(get_db)):
    wanted = [a for a in audiences.split(",") if a in ("customer", "tailor", "rider")]
    count = db.scalar(select(func.count()).select_from(service.audience_query(wanted).subquery()))
    return {"data": {"recipients": count}}


@admin.get("/campaigns", response_model=Page[CampaignOut])
def campaigns(
    status: CampaignStatus | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(Campaign)
    if status:
        stmt = stmt.where(Campaign.status == status)
    if params.q:
        stmt = stmt.where(Campaign.name.ilike(like(params.q)))
    return paginate(db, stmt, params, default_sort=Campaign.created_at.desc())


@admin.post("/campaigns", status_code=201, response_model=Data[CampaignOut])
def create_campaign(body: CampaignIn, actor: User = Write, db: Session = Depends(get_db)):
    campaign = Campaign(**body.model_dump(exclude={"send_now"}), created_by=actor.id)
    campaign.status = CampaignStatus.SCHEDULED if body.scheduled_at and not body.send_now else CampaignStatus.DRAFT
    db.add(campaign)
    db.flush()
    audit.record(db, actor, "create", "notifications", f"Campaign {campaign.name}", campaign)
    if body.send_now:
        service.send_campaign(db, campaign)
    db.commit()
    return {"data": campaign}


@admin.post("/campaigns/{campaign_id}/{action}", response_model=Data[CampaignOut])
def campaign_action(campaign_id: uuid.UUID, action: str, actor: User = Write, db: Session = Depends(get_db)):
    db.execute(select(Campaign.id).where(Campaign.id == campaign_id).with_for_update())
    campaign = get_or_404(db, Campaign, campaign_id, "Campaign")
    if action not in ("send", "cancel"):
        raise NotFound("Unknown action.")
    if campaign.status in (CampaignStatus.SENT, CampaignStatus.CANCELLED):
        raise Conflict(f"This campaign is already {campaign.status.value}.")
    audit.record(db, actor, action, "notifications", f"Campaign {campaign.name}", campaign)
    if action == "send":
        service.send_campaign(db, campaign)
    else:
        campaign.status = CampaignStatus.CANCELLED
        db.commit()
    return {"data": campaign}


class DeliveryOut(Schema):
    id: uuid.UUID
    user_name: str = ""
    audience: str = ""
    channel: Channel
    destination: str
    subject: str
    status: DeliveryStatus
    attempts: int
    error: str | None
    created_at: datetime
    sent_at: datetime | None


def _masked(channel: Channel, destination: str) -> str:
    if channel == Channel.EMAIL and "@" in destination:
        name, domain = destination.split("@", 1)
        return f"{name[:2]}***@{domain}"
    return f"***{destination[-4:]}"


@admin.get("/deliveries", response_model=Page[DeliveryOut])
def deliveries(
    channel: Channel | None = None,
    status: DeliveryStatus | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(NotificationDelivery)
    if channel:
        stmt = stmt.where(NotificationDelivery.channel == channel)
    if status:
        stmt = stmt.where(NotificationDelivery.status == status)
    if params.q:
        stmt = stmt.where(NotificationDelivery.subject.ilike(like(params.q)))
    page = paginate(db, stmt, params, default_sort=NotificationDelivery.created_at.desc())
    data = []
    for row in page["data"]:
        user = db.get(User, row.user_id)
        out = DeliveryOut.model_validate(row)
        out.destination = _masked(row.channel, row.destination)
        out.user_name, out.audience = user.full_name, user.account_type.value
        data.append(out)
    page["data"] = data
    return page


@admin.post("/deliveries/{delivery_id}/retry", response_model=Data[Message])
def retry(delivery_id: uuid.UUID, actor: User = Write, db: Session = Depends(get_db)):
    row = get_or_404(db, NotificationDelivery, delivery_id, "Delivery")
    if row.status != DeliveryStatus.FAILED:
        raise Conflict("Only failed deliveries can be retried.")
    row.status, row.attempts, row.next_attempt_at = DeliveryStatus.PENDING, 0, None
    audit.record(db, actor, "retry", "notifications", "Retried a notification", row)
    db.commit()
    return {"data": {"message": "Queued again."}}


@admin.get("/dashboard", response_model=Data[dict])
def dashboard(days: int = 30, _: User = Read, db: Session = Depends(get_db)):
    since = func.now() - func.make_interval(0, 0, 0, max(1, min(days, 365)))
    by_channel = db.execute(
        select(NotificationDelivery.channel, NotificationDelivery.status, func.count())
        .where(NotificationDelivery.created_at >= since)
        .group_by(NotificationDelivery.channel, NotificationDelivery.status)
    ).all()
    in_app = db.scalar(select(func.count()).select_from(Notification).where(Notification.created_at >= since))
    channels = {"in_app": in_app}
    statuses: dict[str, int] = {}
    for channel, status, count in by_channel:
        channels[channel.value] = channels.get(channel.value, 0) + count
        statuses[status.value] = statuses.get(status.value, 0) + count
    finished = statuses.get("sent", 0) + statuses.get("failed", 0)
    events = db.execute(
        select(Notification.code, func.count())
        .where(Notification.created_at >= since)
        .group_by(Notification.code)
        .order_by(func.count().desc())
        .limit(5)
    ).all()
    return {
        "data": {
            "total_sent": sum(channels.values()),
            "delivery_rate": round(statuses.get("sent", 0) * 100 / finished, 1) if finished else None,
            "statuses": statuses,
            "by_channel": channels,
            "top_events": [{"code": c, "count": n} for c, n in events],
            "active_templates": db.scalar(
                select(func.count()).select_from(NotificationTemplate).where(NotificationTemplate.is_active)
            ),
            "campaigns": db.scalar(select(func.count()).select_from(Campaign).where(Campaign.created_at >= since)),
        }
    }


class TestIn(Schema):
    channel: Channel
    destination: str = Field(min_length=5, max_length=254)
    message: str = Field("This is a test message from StitchLink.", max_length=300)


@admin.post("/test", response_model=Data[Message])
def send_test(body: TestIn, actor: User = Write, db: Session = Depends(get_db)):
    """'Send test SMS / email' on the provider settings screen."""
    from app.core import ratelimit
    from app.core.errors import Unavailable

    ratelimit.check("provider-test", str(actor.id), 5, 600)
    try:
        if body.channel == Channel.SMS:
            messaging.send_sms(body.destination, body.message)
        elif body.channel == Channel.EMAIL:
            messaging.send_email(body.destination, "StitchLink test", body.message)
        elif body.channel == Channel.PUSH:
            messaging.send_push(body.destination, "StitchLink test", body.message)
        else:
            raise Invalid("Choose SMS, email or push.")
    except messaging.DeliveryError as exc:
        raise Unavailable(str(exc)) from exc
    audit.record(db, actor, "test", "notifications", f"Test {body.channel.value} sent")
    db.commit()
    return {"data": {"message": "Test message sent."}}
