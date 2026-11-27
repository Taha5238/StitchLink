"""Response envelope, pagination, sorting and shared schema base."""

from dataclasses import dataclass
from typing import Any

from fastapi import Query
from pydantic import BaseModel, ConfigDict
from sqlalchemy import Select, func, select
from sqlalchemy.orm import Session

from app.core.errors import Invalid, NotFound


class Schema(BaseModel):
    model_config = ConfigDict(from_attributes=True, str_strip_whitespace=True)


class Data[T](BaseModel):
    data: T


class Meta(BaseModel):
    page: int
    page_size: int
    total: int
    pages: int


class Page[T](BaseModel):
    data: list[T]
    meta: Meta


class Message(BaseModel):
    message: str


@dataclass
class PageParams:
    page: int = Query(1, ge=1)
    page_size: int = Query(20, ge=1, le=100)
    sort: str | None = Query(None, description="Field name, prefix with '-' for descending")
    q: str | None = Query(None, max_length=100, description="Free-text search")


def like(term: str) -> str:
    """Escape a user search term for ILIKE."""
    escaped = term.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
    return f"%{escaped}%"


def paginate(
    db: Session,
    stmt: Select,
    params: PageParams,
    sortable: dict[str, Any] | None = None,
    default_sort: Any = None,
) -> dict[str, Any]:
    if params.sort:
        column = (sortable or {}).get(params.sort.lstrip("-"))
        if column is None:
            raise Invalid(f"Cannot sort by '{params.sort.lstrip('-')}'.", details=sorted(sortable or {}))
        stmt = stmt.order_by(None).order_by(column.desc() if params.sort.startswith("-") else column.asc())
    elif default_sort is not None:
        stmt = stmt.order_by(default_sort)
    total = db.scalar(select(func.count()).select_from(stmt.order_by(None).subquery())) or 0
    rows = db.scalars(stmt.limit(params.page_size).offset((params.page - 1) * params.page_size)).unique().all()
    pages = (total + params.page_size - 1) // params.page_size
    return {
        "data": list(rows),
        "meta": {"page": params.page, "page_size": params.page_size, "total": total, "pages": pages},
    }


def get_or_404[T](db: Session, model: type[T], ident: Any, what: str | None = None) -> T:
    obj = db.get(model, ident)
    if obj is None or getattr(obj, "deleted_at", None) is not None:
        raise NotFound(f"{what or model.__name__} was not found.")
    return obj


def apply_changes(obj: Any, payload: BaseModel) -> dict[str, Any]:
    """Copy explicitly provided fields onto an ORM object and return what changed."""
    changed = {}
    for key, value in payload.model_dump(exclude_unset=True).items():
        if getattr(obj, key) != value:
            changed[key] = value
            setattr(obj, key, value)
    return changed
