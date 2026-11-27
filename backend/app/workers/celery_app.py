"""Celery application and job registry.

Without REDIS_URL (development, tests) `enqueue` runs the job immediately in-process.
Run in deployments:
    celery -A app.workers.celery_app worker --loglevel=info
    celery -A app.workers.celery_app beat --loglevel=info
"""

import importlib
import logging

from celery import Celery
from celery.schedules import crontab

from app.core.config import get_settings

log = logging.getLogger(__name__)

# job name -> "module:function"; every function opens its own database session when none is given.
JOBS = {
    "deliver_notifications": "app.modules.notifications.service:deliver_pending",
    "send_campaigns": "app.workers.jobs:send_campaigns",
    "deliver_webhooks": "app.modules.platform.webhooks:deliver_pending",
    "process_measurement": "app.workers.jobs:process_measurement",
    "process_pending_measurements": "app.modules.ai_measurements.service:process_pending",
    "process_tryon": "app.workers.jobs:process_tryon",
    "process_pending_tryons": "app.modules.virtual_tryon.service:process_pending",
    "expire_offers": "app.modules.assignments.engine:expire_offers",
    "assign_pending": "app.modules.assignments.engine:assign_pending",
    "scan_deadlines": "app.modules.deadlines.service:scan",
    "auto_complete_orders": "app.modules.orders.service:auto_complete",
    "rider_schedules": "app.modules.riders.service:apply_auto_schedules",
    "task_reminders": "app.modules.logistics.service:send_reminders",
    "fitting_reminders": "app.modules.production.service:fitting_reminders",
    "ai_alerts": "app.modules.analytics.ai_monitoring:evaluate_alerts",
    "cleanup_files": "app.workers.jobs:cleanup_files",
    "backup": "app.modules.platform.operations:scheduled_backup",
}
SCHEDULE: dict[str, float | crontab] = {
    "deliver_notifications": 60,
    "deliver_webhooks": 60,
    "send_campaigns": 60,
    "process_pending_measurements": 60,
    "process_pending_tryons": 30,
    "expire_offers": 60,
    "assign_pending": 300,
    "scan_deadlines": 900,
    "auto_complete_orders": 900,
    "rider_schedules": 60,
    "task_reminders": 300,
    "fitting_reminders": 3600,
    "ai_alerts": 300,
    "cleanup_files": 3600,
    "backup": crontab(hour=21, minute=0),
}

celery = Celery("stitchlink", broker=get_settings().redis_url or "memory://")
celery.conf.update(
    task_acks_late=True,
    task_ignore_result=True,
    worker_prefetch_multiplier=1,
    task_time_limit=1900,
    timezone="UTC",
    beat_schedule={
        name: {"task": "run_job", "schedule": when, "args": (name,)} for name, when in SCHEDULE.items()
    },
)


def run(name: str, *args):
    module, function = JOBS[name].split(":")
    return getattr(importlib.import_module(module), function)(*args)


@celery.task(name="run_job")
def run_job(name: str, *args) -> None:
    from app.core import database
    from app.core.models import Base  # noqa: F401  (registers every table)

    database.get_engine()
    run(name, *args)


def enqueue(name: str, *args) -> None:
    """Queue a job after a request. Failures never break the request; the scheduler retries."""
    try:
        if get_settings().redis_url:
            run_job.delay(name, *args)
        else:
            run(name, *args)
    except Exception:
        log.exception("could not run job %s", name)
