"""Platform settings, security monitoring, integrations, backups, health and global search."""

import uuid
from datetime import date, datetime

from fastapi import APIRouter, Depends, Query
from fastapi.responses import FileResponse
from pydantic import Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.crud import register_crud
from app.core.database import get_db, utcnow
from app.core.dependencies import Auth, current_auth, require_account, require_permission
from app.core.errors import Conflict, Forbidden, Invalid, NotFound
from app.core.http import Data, Message, Page, PageParams, Schema, get_or_404, like, paginate
from app.core.security import digest, encrypt, new_token
from app.modules.analytics.service import Period, last_days
from app.modules.catalog.models import Service
from app.modules.orders.models import Order, OrderStatusHistory
from app.modules.platform import audit, operations, settings_service
from app.modules.platform.models import (
    ApiKey,
    AuditLog,
    Backup,
    BackupKind,
    BackupStatus,
    PlatformHoliday,
    ServiceArea,
    Webhook,
    WebhookDelivery,
)
from app.modules.platform.webhooks import check_url
from app.modules.users.models import AccountType, LoginEvent, User, UserSession, UserStatus
from app.utils.dates import sql_local_date

public = APIRouter(prefix="/platform", tags=["Platform"])
admin = APIRouter(prefix="/admin", tags=["Admin: Platform & Security"])
SettingsRead = Depends(require_permission("settings:read"))
SettingsWrite = Depends(require_permission("settings:write"))
SecurityRead = Depends(require_permission("security:read"))
SecurityWrite = Depends(require_permission("security:write"))

# Settings sections edited from the settings screens; others have dedicated endpoints.
EDITABLE = (
    "business",
    "pricing",
    "commission",
    "tax",
    "payment_methods",
    "payouts",
    "rider_pay",
    "orders",
    "working_hours",
    "app_config",
    "providers",
    "backups",
)
# Money-related sections additionally need finance permission.
FINANCIAL = ("pricing", "commission", "tax", "payment_methods", "payouts", "rider_pay")
WEBHOOK_EVENTS = (
    "order.placed",
    "order.accepted",
    "order.ready",
    "order.delivered",
    "order.completed",
    "order.cancelled",
    "order.payment_received",
    "order.refunded",
    "order.out_for_delivery",
    "order.delivery_failed",
)


@public.get("/config", response_model=Data[dict])
def public_config(db: Session = Depends(get_db)):
    """What every app needs before sign-in (branding, maintenance, force update, payment options)."""
    business = settings_service.get(db, "business")
    app_config = settings_service.get(db, "app_config")
    methods = settings_service.get(db, "payment_methods")
    return {
        "data": {
            "business": {
                k: business[k]
                for k in (
                    "platform_name",
                    "currency",
                    "timezone",
                    "support_email",
                    "support_phone",
                    "whatsapp",
                    "support_hours",
                    "description",
                )
            },
            "app": app_config,
            "payment_methods": [m for m, enabled in methods.items() if enabled],
            "google_sign_in": bool(get_settings().google_client_ids),
            "features": settings_service.get(db, "ai")["features"],
        }
    }


@public.get("/service-areas", response_model=Data[list[dict]])
def service_areas(db: Session = Depends(get_db)):
    rows = db.scalars(
        select(ServiceArea).where(ServiceArea.is_active).order_by(ServiceArea.city, ServiceArea.area)
    )
    return {"data": [{"city": r.city, "area": r.area} for r in rows]}


# ---------------------------------------------------------------- settings


@admin.get("/settings", response_model=Data[dict])
def all_settings(_: User = SettingsRead, db: Session = Depends(get_db)):
    return {"data": {key: settings_service.get(db, key) for key in EDITABLE}}


@admin.get("/settings/overview", response_model=Data[dict])
def settings_overview(_: User = SettingsRead, db: Session = Depends(get_db)):
    business = settings_service.get(db, "business")
    checks = {
        "Business details": all(business[k] for k in ("platform_name", "support_email", "support_phone")),
        "Service catalogue": db.scalar(select(func.count()).select_from(Service).where(Service.is_active)) > 0,
        "Payment methods": any(settings_service.get(db, "payment_methods").values()),
        "Service areas": db.scalar(select(func.count()).select_from(ServiceArea)) > 0,
        "Logo": business["logo_file_id"] is not None,
    }
    env = get_settings()
    for name, value in (
        ("Payment gateway", env.payment_provider),
        ("SMS provider", env.sms_provider),
        ("Email provider", env.email_provider),
        ("Push provider", env.push_provider),
    ):
        checks[name] = value not in ("mock", "console", "disabled")
    return {
        "data": {
            "modules": len(EDITABLE),
            "completed": sum(checks.values()),
            "pending": sum(not v for v in checks.values()),
            "percent": round(sum(checks.values()) * 100 / len(checks)),
            "checks": checks,
        }
    }


@admin.get("/settings/{section}", response_model=Data[dict])
def read_settings(section: str, _: User = SettingsRead, db: Session = Depends(get_db)):
    if section not in EDITABLE and section != "security":
        raise NotFound("Unknown settings section.")
    return {"data": settings_service.get(db, section)}


@admin.put("/settings/{section}", response_model=Data[dict])
def write_settings(section: str, body: dict, actor: User = SettingsWrite, db: Session = Depends(get_db)):
    if section not in EDITABLE:
        raise NotFound("Unknown settings section.")
    if section in FINANCIAL and "finance:write" not in actor.permission_codes:
        raise Forbidden("Changing pricing or payments also needs finance permission.")
    before = settings_service.get(db, section)
    value = settings_service.update(db, section, body, actor.id)
    changes = {k: [before.get(k), value[k]] for k in body if before.get(k) != value[k]}
    audit.record(db, actor, "update", "settings", f"Changed {section.replace('_', ' ')} settings", changes=changes)
    db.commit()
    return {"data": value}


class AreaIn(Schema):
    city: str = Field(min_length=2, max_length=80)
    area: str = Field(min_length=2, max_length=100)
    is_active: bool = True


class AreaOut(AreaIn):
    id: uuid.UUID


class HolidayIn(Schema):
    day: date
    title: str = Field(min_length=2, max_length=100)


class HolidayOut(HolidayIn):
    id: uuid.UUID


register_crud(
    admin,
    "/service-areas",
    ServiceArea,
    AreaIn,
    AreaOut,
    "settings",
    search=(ServiceArea.city, ServiceArea.area),
    filters=("city",),
    order_by=ServiceArea.city,
)
register_crud(
    admin,
    "/holidays",
    PlatformHoliday,
    HolidayIn,
    HolidayOut,
    "settings",
    search=(PlatformHoliday.title,),
    order_by=PlatformHoliday.day,
)


# ---------------------------------------------------------------- security


class PolicyIn(Schema):
    require_2fa_for_admins: bool | None = None
    password_min_length: int | None = Field(None, ge=8, le=64)
    session_timeout_minutes: int | None = Field(None, ge=0, le=43200)
    max_failed_logins: int | None = Field(None, ge=3, le=20)
    lockout_minutes: int | None = Field(None, ge=1, le=1440)
    ip_allowlist: list[str] | None = Field(None, max_length=50)


@admin.get("/security/policy", response_model=Data[dict])
def policy(_: User = SecurityRead, db: Session = Depends(get_db)):
    return {"data": settings_service.get(db, "security")}


@admin.put("/security/policy", response_model=Data[dict])
def save_policy(
    body: PolicyIn, auth: Auth = Depends(current_auth), actor: User = SecurityWrite, db: Session = Depends(get_db)
):
    import ipaddress

    changes = body.model_dump(exclude_unset=True, exclude_none=True)
    if networks := changes.get("ip_allowlist"):
        try:
            parsed = [ipaddress.ip_network(n.strip(), strict=False) for n in networks]
        except ValueError as exc:
            raise Invalid("Enter IP addresses or ranges such as 192.168.1.0/24.") from exc
        # Refuse a list that would lock the current administrator out.
        current = ipaddress.ip_address(auth.session.ip_address) if _is_ip(auth.session.ip_address) else None
        if current and not any(current in n for n in parsed):
            raise Conflict(f"Add your own address ({current}) so you are not locked out.")
        changes["ip_allowlist"] = [str(n) for n in parsed]
    value = settings_service.update(db, "security", changes, actor.id)
    audit.record(db, actor, "update", "security", "Security policy changed", changes=changes)
    db.commit()
    return {"data": value}


def _is_ip(value: str | None) -> bool:
    import ipaddress

    try:
        ipaddress.ip_address(value or "")
    except ValueError:
        return False
    return True


class AuditOut(Schema):
    id: uuid.UUID
    actor_id: uuid.UUID | None
    actor_name: str
    action: str
    module: str
    entity_type: str | None
    entity_id: str | None
    summary: str
    changes: dict | None
    ip_address: str | None
    created_at: datetime


@admin.get("/audit-logs", response_model=Page[AuditOut])
def audit_logs(
    module: str | None = None,
    action: str | None = None,
    actor_id: uuid.UUID | None = None,
    entity_id: str | None = None,
    start: date | None = None,
    end: date | None = None,
    params: PageParams = Depends(),
    _: User = SecurityRead,
    db: Session = Depends(get_db),
):
    stmt = select(AuditLog)
    for column, value in (
        (AuditLog.module, module),
        (AuditLog.action, action),
        (AuditLog.actor_id, actor_id),
        (AuditLog.entity_id, entity_id),
    ):
        if value:
            stmt = stmt.where(column == value)
    if start or end:
        stmt = stmt.where(Period(start or date(2020, 1, 1), end or date.today()).covers(AuditLog.created_at))
    if params.q:
        term = like(params.q)
        stmt = stmt.where(
            AuditLog.summary.ilike(term) | AuditLog.actor_name.ilike(term) | AuditLog.ip_address.ilike(term)
        )
    return paginate(db, stmt, params, {"created_at": AuditLog.created_at}, AuditLog.created_at.desc())


class LoginRow(Schema):
    id: uuid.UUID
    user_id: uuid.UUID | None
    identifier: str
    account_type: AccountType
    success: bool
    reason: str | None
    ip_address: str | None
    user_agent: str | None
    created_at: datetime


@admin.get("/security/logins", response_model=Page[LoginRow])
def logins(
    success: bool | None = None,
    account_type: AccountType | None = AccountType.ADMIN,
    params: PageParams = Depends(),
    _: User = SecurityRead,
    db: Session = Depends(get_db),
):
    stmt = select(LoginEvent)
    if success is not None:
        stmt = stmt.where(LoginEvent.success == success)
    if account_type:
        stmt = stmt.where(LoginEvent.account_type == account_type)
    if params.q:
        stmt = stmt.where(LoginEvent.identifier.ilike(like(params.q)))
    return paginate(db, stmt, params, default_sort=LoginEvent.created_at.desc())


@admin.get("/security/overview", response_model=Data[dict])
def security_overview(days: int = 30, _: User = SecurityRead, db: Session = Depends(get_db)):
    period = last_days(days)

    def count(model, *where) -> int:
        return db.scalar(select(func.count()).select_from(model).where(*where))

    in_period = period.covers(LoginEvent.created_at)
    admin_login = LoginEvent.account_type == AccountType.ADMIN
    day = sql_local_date(LoginEvent.created_at)
    trend = db.execute(
        select(day, func.count(), func.count().filter(LoginEvent.success.is_(False)))
        .where(in_period, admin_login)
        .group_by(day)
        .order_by(day)
    ).all()
    suspicious = db.execute(
        select(LoginEvent.identifier, func.count(), func.max(LoginEvent.created_at))
        .where(in_period, LoginEvent.success.is_(False))
        .group_by(LoginEvent.identifier)
        .having(func.count() >= 5)
        .order_by(func.count().desc())
        .limit(10)
    ).all()
    now = utcnow()
    return {
        "data": {
            "activities": count(AuditLog, period.covers(AuditLog.created_at)),
            "admin_users": count(User, User.account_type == AccountType.ADMIN, User.status != UserStatus.DELETED),
            "logins": count(LoginEvent, in_period, admin_login, LoginEvent.success),
            "failed_logins": count(LoginEvent, in_period, admin_login, LoginEvent.success.is_(False)),
            "locked_accounts": count(User, User.locked_until > now),
            "suspended_accounts": count(User, User.status == UserStatus.SUSPENDED),
            "trend": [{"date": d, "attempts": n, "failed": f} for d, n, f in trend],
            "suspicious": [{"identifier": i, "failures": n, "last_at": last} for i, n, last in suspicious],
        }
    }


class AdminSessionOut(Schema):
    id: uuid.UUID
    user_id: uuid.UUID
    user_name: str
    device_name: str | None
    platform: str | None
    ip_address: str | None
    user_agent: str | None
    last_used_at: datetime
    created_at: datetime
    current: bool


@admin.get("/security/sessions", response_model=Page[AdminSessionOut])
def sessions(
    params: PageParams = Depends(),
    auth: Auth = Depends(current_auth),
    _: User = SecurityRead,
    db: Session = Depends(get_db),
):
    stmt = (
        select(UserSession)
        .join(User, User.id == UserSession.user_id)
        .where(
            User.account_type == AccountType.ADMIN,
            UserSession.revoked_at.is_(None),
            UserSession.expires_at > utcnow(),
        )
    )
    if params.q:
        term = like(params.q)
        stmt = stmt.where(User.full_name.ilike(term) | UserSession.device_name.ilike(term))
    page = paginate(db, stmt, params, default_sort=UserSession.last_used_at.desc())
    page["data"] = [
        AdminSessionOut(
            **{
                k: getattr(row, k)
                for k in (
                    "id",
                    "user_id",
                    "device_name",
                    "platform",
                    "ip_address",
                    "user_agent",
                    "last_used_at",
                    "created_at",
                )
            },
            user_name=db.get(User, row.user_id).full_name,
            current=row.id == auth.session.id,
        )
        for row in page["data"]
    ]
    return page


@admin.delete("/security/sessions/{session_id}", response_model=Data[Message])
def end_session(session_id: uuid.UUID, actor: User = SecurityWrite, db: Session = Depends(get_db)):
    row = get_or_404(db, UserSession, session_id, "Session")
    row.revoked_at = row.revoked_at or utcnow()
    audit.record(db, actor, "revoke", "security", "Ended a session", row)
    db.commit()
    return {"data": {"message": "Session ended."}}


# ---------------------------------------------------------------- API keys & webhooks


class ApiKeyIn(Schema):
    name: str = Field(min_length=2, max_length=80)
    scopes: list[str] = Field(min_length=1)


class ApiKeyOut(Schema):
    id: uuid.UUID
    name: str
    prefix: str
    scopes: list[str]
    is_active: bool
    last_used_at: datetime | None
    created_at: datetime


class ApiKeyCreated(ApiKeyOut):
    key: str


# Keys grant read access for partner integrations only.
API_SCOPES = ("orders:read", "catalog:read", "reports:read")


def _scopes(scopes: list[str], actor: User) -> list[str]:
    if unknown := set(scopes) - set(API_SCOPES):
        raise Invalid("Unknown scopes.", details=sorted(unknown))
    if extra := set(scopes) - actor.permission_codes:
        raise Forbidden("You cannot grant permissions you do not have.", details=sorted(extra))
    return sorted(set(scopes))


@admin.get("/api-keys", response_model=Page[ApiKeyOut])
def api_keys(params: PageParams = Depends(), _: User = SecurityRead, db: Session = Depends(get_db)):
    return paginate(db, select(ApiKey), params, default_sort=ApiKey.created_at.desc())


@admin.post("/api-keys", status_code=201, response_model=Data[ApiKeyCreated])
def create_api_key(body: ApiKeyIn, actor: User = SecurityWrite, db: Session = Depends(get_db)):
    """The full key is returned once; only its hash is stored."""
    secret = f"sl_{new_token(32)}"
    row = ApiKey(
        name=body.name,
        prefix=secret[:10],
        key_hash=digest(secret),
        scopes=_scopes(body.scopes, actor),
        created_by=actor.id,
    )
    db.add(row)
    db.flush()
    audit.record(db, actor, "create", "security", f"API key {row.name}", row, {"scopes": row.scopes})
    db.commit()
    return {"data": ApiKeyCreated(**ApiKeyOut.model_validate(row).model_dump(), key=secret)}


@admin.patch("/api-keys/{key_id}", response_model=Data[ApiKeyOut])
def toggle_api_key(key_id: uuid.UUID, active: bool, actor: User = SecurityWrite, db: Session = Depends(get_db)):
    row = get_or_404(db, ApiKey, key_id, "API key")
    row.is_active = active
    audit.record(db, actor, "update", "security", f"API key {row.name} {'enabled' if active else 'disabled'}", row)
    db.commit()
    return {"data": row}


@admin.delete("/api-keys/{key_id}", response_model=Data[Message])
def delete_api_key(key_id: uuid.UUID, actor: User = SecurityWrite, db: Session = Depends(get_db)):
    row = get_or_404(db, ApiKey, key_id, "API key")
    audit.record(db, actor, "delete", "security", f"API key {row.name}", row)
    db.delete(row)
    db.commit()
    return {"data": {"message": "API key deleted."}}


class WebhookIn(Schema):
    name: str = Field(min_length=2, max_length=80)
    url: str = Field(max_length=500)
    events: list[str] = Field(min_length=1)
    is_active: bool = True


class WebhookOut(WebhookIn):
    id: uuid.UUID
    created_at: datetime


class WebhookCreated(WebhookOut):
    secret: str


def _check_webhook(body: WebhookIn) -> None:
    check_url(body.url)
    if unknown := set(body.events) - set(WEBHOOK_EVENTS):
        raise Invalid("Unknown events.", details=sorted(unknown))


@admin.get("/webhooks/events", response_model=Data[list[str]])
def webhook_events(_: User = SecurityRead):
    return {"data": list(WEBHOOK_EVENTS)}


@admin.get("/webhooks", response_model=Page[WebhookOut])
def webhooks(params: PageParams = Depends(), _: User = SecurityRead, db: Session = Depends(get_db)):
    return paginate(db, select(Webhook), params, default_sort=Webhook.created_at.desc())


@admin.post("/webhooks", status_code=201, response_model=Data[WebhookCreated])
def create_webhook(body: WebhookIn, actor: User = SecurityWrite, db: Session = Depends(get_db)):
    _check_webhook(body)
    secret = new_token(32)
    row = Webhook(**body.model_dump(), secret_encrypted=encrypt(secret))
    db.add(row)
    db.flush()
    audit.record(db, actor, "create", "security", f"Webhook {row.name}", row, {"url": row.url})
    db.commit()
    return {"data": WebhookCreated(**WebhookOut.model_validate(row).model_dump(), secret=secret)}


@admin.put("/webhooks/{webhook_id}", response_model=Data[WebhookOut])
def update_webhook(
    webhook_id: uuid.UUID, body: WebhookIn, actor: User = SecurityWrite, db: Session = Depends(get_db)
):
    _check_webhook(body)
    row = get_or_404(db, Webhook, webhook_id, "Webhook")
    for key, value in body.model_dump().items():
        setattr(row, key, value)
    audit.record(db, actor, "update", "security", f"Webhook {row.name}", row, {"url": row.url})
    db.commit()
    return {"data": row}


@admin.delete("/webhooks/{webhook_id}", response_model=Data[Message])
def delete_webhook(webhook_id: uuid.UUID, actor: User = SecurityWrite, db: Session = Depends(get_db)):
    row = get_or_404(db, Webhook, webhook_id, "Webhook")
    audit.record(db, actor, "delete", "security", f"Webhook {row.name}", row)
    db.delete(row)
    db.commit()
    return {"data": {"message": "Webhook deleted."}}


@admin.get("/webhooks/{webhook_id}/deliveries", response_model=Page[dict])
def webhook_deliveries(
    webhook_id: uuid.UUID, params: PageParams = Depends(), _: User = SecurityRead, db: Session = Depends(get_db)
):
    stmt = select(WebhookDelivery).where(WebhookDelivery.webhook_id == webhook_id)
    page = paginate(db, stmt, params, default_sort=WebhookDelivery.created_at.desc())
    page["data"] = [
        {
            "id": d.id,
            "event": d.event,
            "status": d.status,
            "attempts": d.attempts,
            "response_code": d.response_code,
            "error": d.error,
            "created_at": d.created_at,
        }
        for d in page["data"]
    ]
    return page


# ---------------------------------------------------------------- backups, health, search, activity


class BackupOut(Schema):
    id: uuid.UUID
    name: str
    kind: BackupKind
    status: BackupStatus
    size_bytes: int
    error: str | None
    created_at: datetime


@admin.get("/backups", response_model=Page[BackupOut])
def backups(params: PageParams = Depends(), _: User = SecurityRead, db: Session = Depends(get_db)):
    return paginate(db, select(Backup), params, default_sort=Backup.created_at.desc())


@admin.post("/backups", status_code=201, response_model=Data[BackupOut])
def create_backup(actor: User = SecurityWrite, db: Session = Depends(get_db)):
    row = operations.run_backup(db, BackupKind.MANUAL, actor.id)
    audit.record(db, actor, "create", "security", f"Backup {row.name} {row.status.value}", row)
    db.commit()
    return {"data": row}


@admin.get("/backups/{backup_id}/download")
def download_backup(backup_id: uuid.UUID, actor: User = SecurityWrite, db: Session = Depends(get_db)):
    row = get_or_404(db, Backup, backup_id, "Backup")
    path = get_settings().backup_dir / row.name
    if row.status != BackupStatus.COMPLETED or not path.is_file():
        raise NotFound("The backup file is not available.")
    audit.record(db, actor, "export", "security", f"Downloaded {row.name}", row)
    db.commit()
    return FileResponse(path, filename=row.name, media_type="application/octet-stream")


@admin.get("/health", response_model=Data[dict])
def health(_: User = Depends(require_account(AccountType.ADMIN)), db: Session = Depends(get_db)):
    return {"data": {"services": operations.health(db), "system": operations.system_metrics()}}


@admin.get("/search", response_model=Data[dict])
def search(
    q: str = Query(min_length=2, max_length=100),
    actor: User = Depends(require_permission("dashboard:read")),
    db: Session = Depends(get_db),
):
    return {"data": operations.search(db, actor, q)}


@admin.get("/activity", response_model=Data[list[dict]])
def activity(
    kind: str = "all",
    limit: int = Query(50, ge=1, le=200),
    actor: User = Depends(require_permission("dashboard:read")),
    db: Session = Depends(get_db),
):
    """Live feed built from order timelines, new accounts and staff actions."""
    if kind not in ("all", "orders", "users", "assignments", "system"):
        raise Invalid("Unknown activity filter.")
    items: list[dict] = []
    allowed = actor.permission_codes
    if kind in ("all", "orders", "assignments") and "orders:read" in allowed:
        stmt = select(OrderStatusHistory, Order.code).join(Order, Order.id == OrderStatusHistory.order_id)
        if kind == "assignments":
            stmt = stmt.where(
                OrderStatusHistory.event.in_(("offered", "accepted", "rejected", "expired", "no_tailor_available"))
            )
        for history, code in db.execute(stmt.order_by(OrderStatusHistory.created_at.desc()).limit(limit)):
            items.append(
                {
                    "type": "order",
                    "event": history.event,
                    "title": f"Order #{code}",
                    "detail": history.note,
                    "entity_id": history.order_id,
                    "at": history.created_at,
                }
            )
    if kind in ("all", "users") and "customers:read" in allowed:
        for user in db.scalars(
            select(User).where(User.status != UserStatus.DELETED).order_by(User.created_at.desc()).limit(limit)
        ):
            items.append(
                {
                    "type": "user",
                    "event": f"{user.account_type.value}_joined",
                    "title": user.full_name,
                    "detail": None,
                    "entity_id": user.id,
                    "at": user.created_at,
                }
            )
    if kind in ("all", "system") and "security:read" in allowed:
        for log in db.scalars(select(AuditLog).order_by(AuditLog.created_at.desc()).limit(limit)):
            items.append(
                {
                    "type": "system",
                    "event": log.action,
                    "title": log.summary,
                    "detail": log.actor_name,
                    "entity_id": log.entity_id,
                    "at": log.created_at,
                }
            )
    items.sort(key=lambda i: i["at"], reverse=True)
    return {"data": items[:limit]}
