"""Write audit entries inside the caller's transaction."""

from contextvars import ContextVar
from typing import Any

from fastapi.encoders import jsonable_encoder
from sqlalchemy.orm import Session

from app.modules.platform.models import AuditLog
from app.modules.users.models import User

# (ip, user agent) of the current request, set by middleware.
request_origin: ContextVar[tuple[str | None, str | None]] = ContextVar("request_origin", default=(None, None))

_SECRET_KEYS = ("password", "secret", "token", "otp", "code_hash", "cnic", "account_number", "iban")


def _redact(changes: dict[str, Any]) -> dict[str, Any]:
    return {k: ("***" if any(s in k.lower() for s in _SECRET_KEYS) else v) for k, v in changes.items()}


def record(
    db: Session,
    actor: User | None,
    action: str,
    module: str,
    summary: str,
    entity: Any = None,
    changes: dict[str, Any] | None = None,
) -> None:
    ip, agent = request_origin.get()
    db.add(
        AuditLog(
            actor_id=actor.id if actor else None,
            actor_name=actor.full_name if actor else "System",
            action=action,
            module=module,
            summary=summary[:300],
            entity_type=type(entity).__name__ if entity is not None else None,
            entity_id=str(entity.id) if entity is not None else None,
            changes=jsonable_encoder(_redact(changes)) if changes else None,
            ip_address=ip,
            user_agent=agent[:300] if agent else None,
        )
    )
