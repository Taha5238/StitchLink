import uuid
from datetime import date
from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import Field, model_validator
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.crud import register_crud
from app.core.database import get_db, utcnow
from app.core.dependencies import require_permission
from app.core.errors import Invalid
from app.core.http import Data, Message, Page, PageParams, Schema, get_or_404, like, paginate
from app.modules.catalog.models import (
    BodySection,
    Coupon,
    CouponKind,
    FabricType,
    GarmentField,
    GarmentType,
    MeasurementField,
    OrderType,
    Service,
    ServiceCategory,
    ServiceOption,
    UrgencyCode,
    UrgencyLevel,
)
from app.modules.platform import audit
from app.modules.users.models import User

router = APIRouter(prefix="/services", tags=["Services & Catalog"])
admin_router = APIRouter(prefix="/admin/catalog", tags=["Admin: Catalog"])
SLUG = r"^[a-z0-9]+(-[a-z0-9]+)*$"
Price = Field(ge=0, max_digits=12, decimal_places=2)


class CategoryIn(Schema):
    name: str = Field(min_length=2, max_length=80)
    slug: str = Field(pattern=SLUG, max_length=80)
    icon: str = Field("scissors", max_length=60)
    description: str = Field("", max_length=300)
    is_active: bool = True
    sort_order: int = 0


class CategoryOut(CategoryIn):
    id: uuid.UUID


class FieldIn(Schema):
    code: str = Field(pattern=r"^[a-z0-9_]+$", max_length=40)
    label: str = Field(max_length=60)
    section: BodySection
    min_cm: Decimal = Field(gt=0)
    max_cm: Decimal = Field(gt=0, le=400)
    guide: str = Field("", max_length=300)
    sort_order: int = 0

    @model_validator(mode="after")
    def _range(self):
        if self.max_cm <= self.min_cm:
            raise ValueError("max_cm must be greater than min_cm.")
        return self


class FieldOut(FieldIn):
    id: uuid.UUID


class GarmentFieldIn(Schema):
    field_id: uuid.UUID
    required: bool = True


class GarmentIn(Schema):
    name: str = Field(min_length=2, max_length=80)
    slug: str = Field(pattern=SLUG, max_length=80)
    audience: str = Field("unisex", pattern=r"^(men|women|kids|unisex)$")
    image_file_id: uuid.UUID | None = None
    is_active: bool = True
    sort_order: int = 0
    fields: list[GarmentFieldIn] = []


class GarmentFieldOut(Schema):
    required: bool
    field: FieldOut


class GarmentOut(Schema):
    id: uuid.UUID
    name: str
    slug: str
    audience: str
    image_file_id: uuid.UUID | None
    is_active: bool
    sort_order: int
    fields: list[GarmentFieldOut] = []


class ServiceIn(Schema):
    category_id: uuid.UUID
    garment_type_id: uuid.UUID
    order_type: OrderType
    name: str = Field(min_length=2, max_length=120)
    description: str = Field("", max_length=400)
    base_price: Decimal = Price
    min_price: Decimal | None = Field(None, ge=0)
    max_price: Decimal | None = Field(None, ge=0)
    min_days: int = Field(ge=0, le=90)
    max_days: int = Field(ge=0, le=180)
    workload_hours: int = Field(6, ge=1, le=200)
    is_active: bool = True

    @model_validator(mode="after")
    def _ranges(self):
        if self.max_days < self.min_days:
            raise ValueError("max_days must not be less than min_days.")
        low = self.min_price if self.min_price is not None else self.base_price
        high = self.max_price if self.max_price is not None else self.base_price
        if not low <= self.base_price <= high:
            raise ValueError("base_price must be between min_price and max_price.")
        return self


class ServiceOut(ServiceIn):
    id: uuid.UUID
    category: CategoryOut
    garment_type: GarmentOut


class OptionIn(Schema):
    garment_type_id: uuid.UUID | None = None
    order_type: OrderType
    group_code: str = Field(pattern=r"^[a-z0-9_]+$", max_length=40)
    name: str = Field(max_length=80)
    description: str = Field("", max_length=200)
    extra_price: Decimal = Field(Decimal("0"), ge=0)
    image_file_id: uuid.UUID | None = None
    is_active: bool = True
    sort_order: int = 0


class OptionOut(OptionIn):
    id: uuid.UUID


class FabricIn(Schema):
    name: str = Field(max_length=80)
    price_per_meter: Decimal = Price
    is_active: bool = True


class FabricOut(FabricIn):
    id: uuid.UUID


class UrgencyIn(Schema):
    order_type: OrderType
    code: UrgencyCode
    min_days: int = Field(ge=0, le=90)
    max_days: int = Field(ge=0, le=180)
    extra_charge: Decimal = Field(Decimal("0"), ge=0)

    @model_validator(mode="after")
    def _days(self):
        if self.max_days < self.min_days:
            raise ValueError("max_days must not be less than min_days.")
        return self


class UrgencyOut(UrgencyIn):
    id: uuid.UUID


class CouponIn(Schema):
    code: str = Field(pattern=r"^[A-Z0-9_-]{3,30}$")
    kind: CouponKind
    value: Decimal = Field(gt=0)
    min_order_value: Decimal = Field(Decimal("0"), ge=0)
    max_discount: Decimal | None = Field(None, gt=0)
    valid_from: date | None = None
    valid_to: date | None = None
    max_uses: int | None = Field(None, ge=1)
    per_customer_limit: int = Field(1, ge=1)
    is_active: bool = True

    @model_validator(mode="after")
    def _percent(self):
        if self.kind == CouponKind.PERCENT and self.value > 100:
            raise ValueError("A percentage discount cannot exceed 100.")
        return self


class CouponOut(CouponIn):
    id: uuid.UUID
    used_count: int


# ---------------------------------------------------------------- public catalogue


@router.get("/categories", response_model=Data[list[CategoryOut]])
def categories(db: Session = Depends(get_db)):
    stmt = select(ServiceCategory).where(ServiceCategory.is_active).order_by(ServiceCategory.sort_order)
    return {"data": list(db.scalars(stmt))}


@router.get("/garments", response_model=Data[list[GarmentOut]])
def garments(audience: str | None = None, order_type: OrderType | None = None, db: Session = Depends(get_db)):
    stmt = select(GarmentType).where(GarmentType.is_active).order_by(GarmentType.sort_order, GarmentType.name)
    if audience:
        stmt = stmt.where(GarmentType.audience.in_([audience, "unisex"]))
    if order_type:
        stmt = stmt.where(
            GarmentType.id.in_(
                select(Service.garment_type_id).where(
                    Service.order_type == order_type, Service.is_active, Service.deleted_at.is_(None)
                )
            )
        )
    return {"data": list(db.scalars(stmt))}


@router.get("/measurement-fields", response_model=Data[list[FieldOut]])
def measurement_fields(db: Session = Depends(get_db)):
    return {"data": list(db.scalars(select(MeasurementField).order_by(MeasurementField.sort_order)))}


@router.get("", response_model=Page[ServiceOut])
def services(
    order_type: OrderType | None = None,
    category_id: uuid.UUID | None = None,
    garment_type_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    db: Session = Depends(get_db),
):
    stmt = select(Service).where(Service.is_active, Service.deleted_at.is_(None))
    if order_type:
        stmt = stmt.where(Service.order_type == order_type)
    if category_id:
        stmt = stmt.where(Service.category_id == category_id)
    if garment_type_id:
        stmt = stmt.where(Service.garment_type_id == garment_type_id)
    if params.q:
        stmt = stmt.where(Service.name.ilike(like(params.q)))
    return paginate(db, stmt, params, {"price": Service.base_price, "name": Service.name}, Service.name)


@router.get("/options", response_model=Data[list[OptionOut]])
def options(order_type: OrderType, garment_type_id: uuid.UUID | None = None, db: Session = Depends(get_db)):
    stmt = select(ServiceOption).where(
        ServiceOption.is_active,
        ServiceOption.order_type == order_type,
        or_(ServiceOption.garment_type_id.is_(None), ServiceOption.garment_type_id == garment_type_id),
    )
    return {"data": list(db.scalars(stmt.order_by(ServiceOption.group_code, ServiceOption.sort_order)))}


@router.get("/fabrics", response_model=Data[list[FabricOut]])
def fabrics(db: Session = Depends(get_db)):
    return {"data": list(db.scalars(select(FabricType).where(FabricType.is_active).order_by(FabricType.name)))}


@router.get("/urgency", response_model=Data[list[UrgencyOut]])
def urgency(order_type: OrderType, db: Session = Depends(get_db)):
    stmt = select(UrgencyLevel).where(UrgencyLevel.order_type == order_type)
    return {"data": list(db.scalars(stmt.order_by(UrgencyLevel.extra_charge)))}


# ---------------------------------------------------------------- administration

register_crud(
    admin_router,
    "/categories",
    ServiceCategory,
    CategoryIn,
    CategoryOut,
    "catalog",
    search=(ServiceCategory.name,),
    order_by=ServiceCategory.sort_order,
)
register_crud(
    admin_router,
    "/measurement-fields",
    MeasurementField,
    FieldIn,
    FieldOut,
    "catalog",
    search=(MeasurementField.label,),
    order_by=MeasurementField.sort_order,
)
register_crud(
    admin_router,
    "/options",
    ServiceOption,
    OptionIn,
    OptionOut,
    "catalog",
    search=(ServiceOption.name,),
    filters=("group_code", "order_type"),
)
register_crud(admin_router, "/fabrics", FabricType, FabricIn, FabricOut, "catalog", search=(FabricType.name,))
register_crud(admin_router, "/urgency", UrgencyLevel, UrgencyIn, UrgencyOut, "catalog", filters=("order_type",))
register_crud(admin_router, "/coupons", Coupon, CouponIn, CouponOut, "catalog", search=(Coupon.code,))


def _save_garment(db: Session, garment: GarmentType, body: GarmentIn) -> None:
    for key, value in body.model_dump(exclude={"fields"}).items():
        setattr(garment, key, value)
    ids = [f.field_id for f in body.fields]
    if len(ids) != len(set(ids)):
        raise Invalid("A measurement field is listed twice.")
    existing = {link.field_id: link for link in garment.fields}
    links = []
    for position, item in enumerate(body.fields):
        link = existing.get(item.field_id) or GarmentField(field_id=item.field_id)
        link.required, link.sort_order = item.required, position
        links.append(link)
    garment.fields = links


@admin_router.get("/garments", response_model=Page[GarmentOut])
def admin_garments(
    params: PageParams = Depends(),
    _: User = Depends(require_permission("catalog:read")),
    db: Session = Depends(get_db),
):
    stmt = select(GarmentType)
    if params.q:
        stmt = stmt.where(GarmentType.name.ilike(like(params.q)))
    return paginate(db, stmt, params, {"name": GarmentType.name}, GarmentType.sort_order)


@admin_router.post("/garments", status_code=201, response_model=Data[GarmentOut])
def create_garment(
    body: GarmentIn, actor: User = Depends(require_permission("catalog:write")), db: Session = Depends(get_db)
):
    garment = GarmentType()
    _save_garment(db, garment, body)
    db.add(garment)
    db.flush()
    audit.record(db, actor, "create", "catalog", f"Created garment {garment.name}", garment)
    db.commit()
    db.refresh(garment)
    return {"data": garment}


@admin_router.put("/garments/{garment_id}", response_model=Data[GarmentOut])
def update_garment(
    garment_id: uuid.UUID,
    body: GarmentIn,
    actor: User = Depends(require_permission("catalog:write")),
    db: Session = Depends(get_db),
):
    garment = get_or_404(db, GarmentType, garment_id, "Garment")
    _save_garment(db, garment, body)
    audit.record(db, actor, "update", "catalog", f"Updated garment {garment.name}", garment)
    db.commit()
    db.expire(garment)
    return {"data": garment}


@admin_router.get("/services", response_model=Page[ServiceOut])
def admin_services(
    order_type: OrderType | None = None,
    params: PageParams = Depends(),
    _: User = Depends(require_permission("catalog:read")),
    db: Session = Depends(get_db),
):
    stmt = select(Service).where(Service.deleted_at.is_(None))
    if order_type:
        stmt = stmt.where(Service.order_type == order_type)
    if params.q:
        stmt = stmt.where(Service.name.ilike(like(params.q)))
    return paginate(db, stmt, params, {"name": Service.name, "price": Service.base_price}, Service.name)


@admin_router.post("/services", status_code=201, response_model=Data[ServiceOut])
def create_service(
    body: ServiceIn, actor: User = Depends(require_permission("catalog:write")), db: Session = Depends(get_db)
):
    service = Service(**body.model_dump())
    db.add(service)
    db.flush()
    audit.record(db, actor, "create", "catalog", f"Created service {service.name}", service)
    db.commit()
    db.refresh(service)
    return {"data": service}


@admin_router.put("/services/{service_id}", response_model=Data[ServiceOut])
def update_service(
    service_id: uuid.UUID,
    body: ServiceIn,
    actor: User = Depends(require_permission("catalog:write")),
    db: Session = Depends(get_db),
):
    service = get_or_404(db, Service, service_id, "Service")
    changes = {}
    for key, value in body.model_dump().items():
        if getattr(service, key) != value:
            changes[key] = [getattr(service, key), value]
            setattr(service, key, value)
    audit.record(db, actor, "update", "catalog", f"Updated service {service.name}", service, changes)
    db.commit()
    db.refresh(service)
    return {"data": service}


@admin_router.delete("/services/{service_id}", response_model=Data[Message])
def delete_service(
    service_id: uuid.UUID,
    actor: User = Depends(require_permission("catalog:write")),
    db: Session = Depends(get_db),
):
    service = get_or_404(db, Service, service_id, "Service")
    service.deleted_at, service.is_active = utcnow(), False
    service.name = f"{service.name[:90]} (removed {service.id.hex[:8]})"
    audit.record(db, actor, "delete", "catalog", f"Removed service {service.name}", service)
    db.commit()
    return {"data": {"message": "Service removed."}}
