"""Audited admin CRUD for simple configuration tables (no business rules of their own)."""

import uuid
from collections.abc import Callable

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import require_permission
from app.core.http import Data, Message, Page, PageParams, get_or_404, like, paginate
from app.modules.platform import audit
from app.modules.users.models import User


def register_crud(
    router: APIRouter,
    path: str,
    model: type,
    schema_in: type[BaseModel],
    schema_out: type[BaseModel],
    module: str,
    *,
    search: tuple = (),
    order_by=None,
    filters: tuple[str, ...] = (),
    validate: Callable[[Session, BaseModel], None] | None = None,
) -> None:
    """Add list/create/read/replace/delete under `path`, guarded by `<module>:read|write`."""
    read, write = require_permission(f"{module}:read"), require_permission(f"{module}:write")
    name = model.__name__
    slug = path.strip("/").replace("/", "_").replace("-", "_")

    def list_items(
        filter_field: str | None = None,
        filter_value: str | None = None,
        params: PageParams = Depends(),
        _: User = Depends(read),
        db: Session = Depends(get_db),
    ):
        stmt = select(model)
        if params.q and search:
            stmt = stmt.where(or_(*[column.ilike(like(params.q)) for column in search]))
        if filter_field in filters and filter_value is not None:
            stmt = stmt.where(getattr(model, filter_field) == filter_value)
        return paginate(db, stmt, params, default_sort=order_by if order_by is not None else model.created_at)

    def create_item(body: schema_in, actor: User = Depends(write), db: Session = Depends(get_db)):
        if validate:
            validate(db, body)
        row = model(**body.model_dump())
        db.add(row)
        db.flush()
        audit.record(db, actor, "create", module, f"Created {name}", row, body.model_dump(mode="json"))
        db.commit()
        db.refresh(row)
        return {"data": row}

    def read_item(item_id: uuid.UUID, _: User = Depends(read), db: Session = Depends(get_db)):
        return {"data": get_or_404(db, model, item_id)}

    def replace_item(
        item_id: uuid.UUID, body: schema_in, actor: User = Depends(write), db: Session = Depends(get_db)
    ):
        row = get_or_404(db, model, item_id)
        if validate:
            validate(db, body)
        for key, value in body.model_dump().items():
            setattr(row, key, value)
        audit.record(db, actor, "update", module, f"Updated {name}", row, body.model_dump(mode="json"))
        db.commit()
        db.refresh(row)
        return {"data": row}

    def delete_item(item_id: uuid.UUID, actor: User = Depends(write), db: Session = Depends(get_db)):
        row = get_or_404(db, model, item_id)
        audit.record(db, actor, "delete", module, f"Deleted {name}", row)
        db.delete(row)
        db.commit()
        return {"data": {"message": "Deleted."}}

    item = path + "/{item_id}"
    router.add_api_route(path, list_items, methods=["GET"], response_model=Page[schema_out], name=f"list_{slug}")
    router.add_api_route(
        path,
        create_item,
        methods=["POST"],
        status_code=201,
        response_model=Data[schema_out],
        name=f"create_{slug}",
    )
    router.add_api_route(item, read_item, methods=["GET"], response_model=Data[schema_out], name=f"get_{slug}")
    router.add_api_route(
        item, replace_item, methods=["PUT"], response_model=Data[schema_out], name=f"update_{slug}"
    )
    router.add_api_route(
        item, delete_item, methods=["DELETE"], response_model=Data[Message], name=f"delete_{slug}"
    )
