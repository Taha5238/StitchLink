import uuid
from datetime import date
from decimal import Decimal

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import current_tailor, current_user, current_workshop
from app.core.errors import NotFound
from app.core.http import Data, Message, Page
from app.modules.customers.models import Customer
from app.modules.tailors import schemas as s
from app.modules.tailors import service, verification
from app.modules.tailors.models import DocumentType, PortfolioItem, Specialization, Tailor, Workshop
from app.modules.users.models import AccountType, User

tailors = APIRouter(prefix="/tailors", tags=["Tailors"])
workshops = APIRouter(prefix="/workshops", tags=["Workshops"])
DONE = {"data": {"message": "Saved."}}


# ---------------------------------------------------------------- tailor registration


@tailors.get("/me", response_model=Data[s.TailorOut])
def me(tailor: Tailor = Depends(current_tailor), db: Session = Depends(get_db)):
    return {"data": service.tailor_out(db, tailor)}


@tailors.put("/me/documents/{doc_type}", response_model=Data[s.DocumentOut])
def put_document(
    doc_type: DocumentType,
    body: s.DocumentIn,
    tailor: Tailor = Depends(current_tailor),
    db: Session = Depends(get_db),
):
    return {"data": verification.put_document(db, tailor.user, doc_type, body.file_id, body.expiry_date)}


@tailors.post("/me/submit", response_model=Data[s.TailorOut])
def submit(tailor: Tailor = Depends(current_tailor), db: Session = Depends(get_db)):
    verification.mark_submitted(db, tailor, service.missing_registration(tailor))
    return {"data": service.tailor_out(db, tailor)}


# ---------------------------------------------------------------- my workshop


@workshops.put("/me", response_model=Data[s.MyWorkshop])
def save_workshop(body: s.WorkshopIn, tailor: Tailor = Depends(current_tailor), db: Session = Depends(get_db)):
    return {"data": s.MyWorkshop.of(service.save_workshop(db, tailor, body))}


@workshops.get("/me", response_model=Data[s.MyWorkshop])
def my_workshop(workshop: Workshop = Depends(current_workshop)):
    return {"data": s.MyWorkshop.of(workshop)}


@workshops.put("/me/address", response_model=Data[s.MyWorkshop])
def save_address(body: s.AddressIn, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)):
    service.save_address(db, workshop, body)
    return {"data": s.MyWorkshop.of(workshop)}


@workshops.put("/me/specializations", response_model=Data[s.MyWorkshop])
def specializations(
    body: s.SpecializationsIn, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)
):
    service.set_specializations(db, workshop, body.specializations)
    return {"data": s.MyWorkshop.of(workshop)}


@workshops.put("/me/services", response_model=Data[s.MyWorkshop])
def services(
    body: list[s.WorkshopServiceIn],
    workshop: Workshop = Depends(current_workshop),
    db: Session = Depends(get_db),
):
    service.set_services(db, workshop, body)
    return {"data": s.MyWorkshop.of(workshop)}


@workshops.put("/me/hours", response_model=Data[s.MyWorkshop])
def hours(body: s.WeekIn, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)):
    service.set_hours(db, workshop, body.days)
    return {"data": s.MyWorkshop.of(workshop)}


@workshops.patch("/me/settings", response_model=Data[s.MyWorkshop])
def acceptance(
    body: s.AcceptanceIn, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)
):
    service.set_acceptance(db, workshop, body)
    return {"data": s.MyWorkshop.of(workshop)}


@workshops.get("/me/capacity", response_model=Data[s.CapacityOut])
def capacity(workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)):
    return {"data": service.capacity(db, workshop)}


@workshops.get("/me/calendar", response_model=Data[list[s.DayOut]])
def calendar(
    start: date,
    end: date,
    workshop: Workshop = Depends(current_workshop),
    db: Session = Depends(get_db),
):
    return {"data": service.calendar(db, workshop, start, end)}


@workshops.put("/me/calendar", response_model=Data[Message])
def set_calendar(
    body: s.CalendarIn, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)
):
    service.set_calendar(db, workshop, body.days)
    return DONE


@workshops.get("/me/closures", response_model=Data[list[s.ClosureOut]])
def closures(
    include_past: bool = False,
    workshop: Workshop = Depends(current_workshop),
    db: Session = Depends(get_db),
):
    start = date.min if include_past else utcnow().date()
    return {"data": service.closures_between(db, workshop.id, start, date.max)}


@workshops.post("/me/closures", status_code=201, response_model=Data[s.ClosureOut])
def add_closure(body: s.ClosureIn, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)):
    return {"data": service.add_closure(db, workshop, body)}


@workshops.put("/me/closures/{closure_id}", response_model=Data[s.ClosureOut])
def edit_closure(
    closure_id: uuid.UUID,
    body: s.ClosureIn,
    workshop: Workshop = Depends(current_workshop),
    db: Session = Depends(get_db),
):
    row = service.get_closure(db, workshop, closure_id)
    return {"data": service.add_closure(db, workshop, body, row)}


@workshops.delete("/me/closures/{closure_id}", response_model=Data[Message])
def delete_closure(
    closure_id: uuid.UUID, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)
):
    db.delete(service.get_closure(db, workshop, closure_id))
    db.commit()
    return {"data": {"message": "Removed."}}


@workshops.get("/me/portfolio", response_model=Data[list[s.PortfolioOut]])
def my_portfolio(workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)):
    return {"data": service.portfolio(db, workshop.id)}


@workshops.post("/me/portfolio", status_code=201, response_model=Data[s.PortfolioOut])
def add_portfolio(
    body: s.PortfolioIn,
    tailor: Tailor = Depends(current_tailor),
    workshop: Workshop = Depends(current_workshop),
    db: Session = Depends(get_db),
):
    return {"data": service.add_portfolio(db, workshop, tailor.user, body)}


@workshops.delete("/me/portfolio/{item_id}", response_model=Data[Message])
def delete_portfolio(
    item_id: uuid.UUID, workshop: Workshop = Depends(current_workshop), db: Session = Depends(get_db)
):
    item = db.get(PortfolioItem, item_id)
    if item is None or item.workshop_id != workshop.id or item.deleted_at:
        raise NotFound("Photo was not found.")
    item.deleted_at = utcnow()
    db.commit()
    return {"data": {"message": "Photo removed."}}


# ---------------------------------------------------------------- discovery (customers)


def _customer_id(user: User, db: Session) -> uuid.UUID | None:
    if user.account_type != AccountType.CUSTOMER:
        return None
    return db.query(Customer.id).filter_by(user_id=user.id).scalar()


@workshops.get("", response_model=Page[s.WorkshopCard])
def search(
    q: str | None = Query(None, max_length=100),
    specialization: list[Specialization] | None = Query(None),
    garment_type_id: uuid.UUID | None = None,
    service_id: uuid.UUID | None = None,
    min_rating: Decimal | None = Query(None, ge=0, le=5),
    min_price: Decimal | None = Query(None, ge=0),
    max_price: Decimal | None = Query(None, ge=0),
    lat: float | None = Query(None, ge=-90, le=90),
    lng: float | None = Query(None, ge=-180, le=180),
    max_distance_km: float | None = Query(None, gt=0),
    city: str | None = None,
    sort: str = "recommended",
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    return service.search(
        db,
        q=q,
        specializations=specialization,
        garment_type_id=garment_type_id,
        service_id=service_id,
        min_rating=min_rating,
        min_price=min_price,
        max_price=max_price,
        lat=lat,
        lng=lng,
        max_distance_km=max_distance_km,
        city=city,
        sort=sort,
        page=page,
        page_size=page_size,
        customer_id=_customer_id(user, db),
    )


@workshops.get("/{workshop_id}", response_model=Data[s.WorkshopDetail])
def workshop_detail(
    workshop_id: uuid.UUID,
    lat: float | None = None,
    lng: float | None = None,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    workshop = service.public_workshop(db, workshop_id)
    return {"data": service.detail(db, workshop, _customer_id(user, db), lat, lng)}
