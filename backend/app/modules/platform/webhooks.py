"""Outbound webhooks: events are queued transactionally and delivered with HMAC signatures."""

import hashlib
import hmac
import ipaddress
import json
import socket
from datetime import timedelta
from urllib.parse import urlsplit

import httpx
from fastapi.encoders import jsonable_encoder
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.database import SessionLocal, utcnow
from app.core.errors import Invalid
from app.core.security import decrypt
from app.modules.platform.models import Webhook, WebhookDelivery

MAX_ATTEMPTS = 6


def check_url(url: str) -> None:
    """Block server-side request forgery: HTTPS to a public address only outside development."""
    parts = urlsplit(url)
    if parts.scheme not in ("http", "https") or not parts.hostname:
        raise Invalid("Enter a valid http(s) URL.")
    if not get_settings().is_production:
        return
    if parts.scheme != "https":
        raise Invalid("Webhook URLs must use HTTPS.")
    try:
        addresses = {info[4][0] for info in socket.getaddrinfo(parts.hostname, None)}
    except OSError as exc:
        raise Invalid("The webhook host cannot be resolved.") from exc
    if any(not ipaddress.ip_address(a).is_global for a in addresses):
        raise Invalid("Webhooks cannot point to private network addresses.")


def publish_event(db: Session, event: str, payload: dict) -> None:
    hooks = db.scalars(select(Webhook).where(Webhook.is_active, Webhook.events.contains([event])))
    for hook in hooks:
        db.add(WebhookDelivery(webhook_id=hook.id, event=event, payload=jsonable_encoder(payload)))


def deliver_pending(db: Session | None = None, limit: int = 100) -> int:
    if db is None:
        with SessionLocal() as own:
            return deliver_pending(own, limit)
    now = utcnow()
    rows = db.scalars(
        select(WebhookDelivery)
        .where(
            WebhookDelivery.status == "pending",
            (WebhookDelivery.next_attempt_at.is_(None)) | (WebhookDelivery.next_attempt_at <= now),
        )
        .order_by(WebhookDelivery.created_at)
        .limit(limit)
        .with_for_update(skip_locked=True)
    ).all()
    sent = 0
    for row in rows:
        hook = db.get(Webhook, row.webhook_id)
        body = json.dumps({"id": str(row.id), "event": row.event, "data": row.payload}).encode()
        signature = hmac.new(decrypt(hook.secret_encrypted).encode(), body, hashlib.sha256).hexdigest()
        row.attempts += 1
        try:
            check_url(hook.url)
            response = httpx.post(
                hook.url,
                content=body,
                headers={"Content-Type": "application/json", "X-StitchLink-Signature": signature},
                timeout=10,
            )
            row.response_code = response.status_code
            response.raise_for_status()
        except (httpx.HTTPError, Invalid) as exc:
            row.error = type(exc).__name__
            if row.attempts >= MAX_ATTEMPTS:
                row.status = "failed"
            else:
                row.next_attempt_at = now + timedelta(minutes=2**row.attempts)
            continue
        row.status, row.error = "sent", None
        sent += 1
    db.commit()
    return sent
