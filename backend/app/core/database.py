"""SQLAlchemy base, session factory and after-commit hooks."""

import enum
import logging
import uuid
from collections.abc import Callable, Iterator
from datetime import UTC, datetime
from decimal import Decimal

from sqlalchemy import DateTime, Enum, MetaData, Numeric, create_engine, event, func
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, sessionmaker

from app.core.config import get_settings

log = logging.getLogger(__name__)

NAMING = {
    "ix": "ix_%(column_0_label)s",
    "uq": "uq_%(table_name)s_%(column_0_N_name)s",
    "ck": "ck_%(table_name)s_%(constraint_name)s",
    "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
    "pk": "pk_%(table_name)s",
}

Money = Numeric(12, 2)


def utcnow() -> datetime:
    return datetime.now(UTC)


def str_enum(cls: type[enum.StrEnum], name: str | None = None) -> Enum:
    """VARCHAR + CHECK constraint, so adding a value is an ordinary migration.

    Pass `name` when one table uses the same enum in two columns.
    """
    return Enum(
        cls,
        native_enum=False,
        create_constraint=True,
        name=name or cls.__name__.lower(),
        length=40,
        values_callable=lambda e: [m.value for m in e],
    )


class Base(DeclarativeBase):
    metadata = MetaData(naming_convention=NAMING)
    type_annotation_map = {datetime: DateTime(timezone=True), Decimal: Money}


class Entity(Base):
    __abstract__ = True

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=uuid.uuid4)
    created_at: Mapped[datetime] = mapped_column(default=utcnow, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(default=utcnow, onupdate=utcnow, server_default=func.now())


class SoftDelete:
    deleted_at: Mapped[datetime | None] = mapped_column(default=None)


_engine = None
SessionLocal = sessionmaker(expire_on_commit=False, autoflush=True)


def init_engine(url: str | None = None):
    global _engine
    if _engine is not None:
        _engine.dispose()
    _engine = create_engine(url or get_settings().database_url, pool_pre_ping=True)
    SessionLocal.configure(bind=_engine)
    return _engine


def get_engine():
    return _engine or init_engine()


def get_db() -> Iterator[Session]:
    get_engine()
    with SessionLocal() as session:
        yield session


def after_commit(db: Session, hook: Callable[[], None]) -> None:
    """Run `hook` only if the current transaction commits (realtime events, deliveries)."""
    db.info.setdefault("after_commit", []).append(hook)


@event.listens_for(Session, "after_commit")
def _run_hooks(session: Session) -> None:
    for hook in session.info.pop("after_commit", []):
        try:
            hook()
        except Exception:  # a failed side effect must not turn a committed request into an error
            log.exception("after-commit hook failed")


@event.listens_for(Session, "after_rollback")
def _drop_hooks(session: Session) -> None:
    session.info.pop("after_commit", None)
