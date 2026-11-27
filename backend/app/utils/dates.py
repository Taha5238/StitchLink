from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from sqlalchemy import func, literal_column

from app.core.database import utcnow

BUSINESS_TZ = ZoneInfo("Asia/Karachi")


def local_now() -> datetime:
    return utcnow().astimezone(BUSINESS_TZ)


def local_today() -> date:
    return local_now().date()


def day_bounds(day: date) -> tuple[datetime, datetime]:
    """[start, end) of a local business day, timezone aware."""
    start = datetime.combine(day, time.min, BUSINESS_TZ)
    return start, start + timedelta(days=1)


def end_of_day(day: date) -> datetime:
    return day_bounds(day)[1]


def sql_local_date(column):
    """The business-local calendar date of a timestamptz column, inside SQL.

    A literal offset (Pakistan has no daylight saving) works on servers without a timezone database
    and renders identically in SELECT and GROUP BY.
    """
    seconds = int(local_now().utcoffset().total_seconds())
    return func.date(func.timezone(literal_column(f"interval '{seconds} seconds'"), column))
