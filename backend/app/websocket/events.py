"""Queue realtime events so they are sent only if the transaction commits."""

import uuid
from typing import Any

from sqlalchemy.orm import Session

from app.core.database import after_commit
from app.websocket.hub import hub


def emit(db: Session, event: str, data: Any, *, users: list[uuid.UUID] = (), order_id: uuid.UUID | None = None):
    channels = [f"user:{u}" for u in users]
    if order_id:
        channels.append(f"order:{order_id}")
    if channels:
        after_commit(db, lambda: hub.publish(channels, event, data))
