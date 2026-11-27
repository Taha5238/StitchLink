"""Structured (JSON lines) logging in deployments, readable text in development."""

import json
import logging
import sys
from contextvars import ContextVar

from app.core.config import get_settings

request_id: ContextVar[str] = ContextVar("request_id", default="-")


class _Context(logging.Filter):
    def filter(self, record: logging.LogRecord) -> bool:
        record.request_id = request_id.get()
        return True


class _Json(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload = {
            "time": self.formatTime(record),
            "level": record.levelname,
            "logger": record.name,
            "request_id": getattr(record, "request_id", "-"),
            "message": record.getMessage(),
        }
        if record.exc_info:
            payload["exception"] = self.formatException(record.exc_info)
        return json.dumps(payload)


def configure_logging() -> None:
    handler = logging.StreamHandler(sys.stdout)
    handler.addFilter(_Context())
    if get_settings().is_production:
        handler.setFormatter(_Json())
    else:
        handler.setFormatter(logging.Formatter("%(asctime)s %(levelname)s [%(request_id)s] %(name)s: %(message)s"))
    root = logging.getLogger("stitchlink")
    app_root = logging.getLogger("app")
    for logger in (root, app_root):
        logger.handlers = [handler]
        logger.setLevel(logging.INFO)
        logger.propagate = False
