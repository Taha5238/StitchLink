"""Workshop setup, availability, capacity and public discovery."""

import uuid
from datetime import date, timedelta
from decimal import Decimal

from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.errors import Conflict, Invalid, NotFound
from app.core.http import apply_changes, like
from app.modules.assignments.models import AssigneeType, Assignment, AssignmentStatus
from app.modules.catalog.models import Service
from app.modules.customers.models import FavoriteWorkshop
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.orders.models import Order, OrderStatus
from app.modules.platform import settings_service
from app.modules.tailors import schemas as s
from app.modules.tailors import verification
from app.modules.tailors.models import (
    DayStatus,
    PortfolioItem,
    Specialization,
    Tailor,
    VerificationStatus,
    Workshop,
    WorkshopClosure,
    WorkshopDayOverride,
    WorkshopHours,
    WorkshopService,
    WorkshopSpecialization,
)
from app.modules.users.models import User, UserStatus
from app.utils.dates import day_bounds, local_today
from app.utils.geo import haversine_km

# Orders that occupy workshop capacity (offers count, so a workshop is never over-offered).
ACTIVE_WORK = (
    OrderStatus.AWAITING_ACCEPTANCE,
    OrderStatus.ASSIGNED,
    OrderStatus.AT_WORKSHOP,
    OrderStatus.IN_PRODUCTION,
    OrderStatus.QUALITY_CHECK,
)
MAX_PORTFOLIO = 40


# ---------------------------------------------------------------- setup


def save_workshop(db: Session, tailor: Tailor, data: s.WorkshopIn) -> Workshop:
    workshop = tailor.workshop or Workshop(tailor=tailor)
    for file_id, current in (
        (data.cover_file_id, workshop.cover_file_id),
        (data.logo_file_id, workshop.logo_file_id),
    ):
        if file_id and file_id != current:
            claim_file(db, file_id, tailor.user, FilePurpose.WORKSHOP)
    tailor.experience_years = data.experience_years
    for key, value in data.model_dump(exclude={"experience_years"}).items():
        setattr(workshop, key, value)
    db.add(workshop)
    db.commit()
    return workshop


def save_address(db: Session, workshop: Workshop, data: s.AddressIn) -> None:
    apply_changes(workshop, data)
    db.commit()


def set_specializations(db: Session, workshop: Workshop, values: list[Specialization]) -> None:
    current = {row.specialization: row for row in workshop.specializations}
    workshop.specializations = [
        current.get(v) or WorkshopSpecialization(specialization=v) for v in dict.fromkeys(values)
    ]
    db.commit()


def _check_price(db: Session, service: Service, price: Decimal) -> None:
    pricing = settings_service.get(db, "pricing")
    if not pricing["allow_custom_tailor_pricing"] and price != service.base_price:
        raise Invalid(f"{service.name} has a fixed price of {service.base_price}.")
    if pricing["enforce_min_max_price"]:
        low, high = service.min_price, service.max_price
        if (low is not None and price < low) or (high is not None and price > high):
            raise Invalid(f"{service.name} must be priced between {low or 0} and {high or 'any amount'}.")


def set_services(db: Session, workshop: Workshop, items: list[s.WorkshopServiceIn]) -> None:
    ids = [i.service_id for i in items]
    if len(ids) != len(set(ids)):
        raise Invalid("A service is listed twice.")
    services = {
        row.id: row for row in db.scalars(select(Service).where(Service.id.in_(ids), Service.deleted_at.is_(None)))
    }
    current = {row.service_id: row for row in workshop.services}
    rows = []
    for item in items:
        service = services.get(item.service_id)
        if service is None:
            raise Invalid("A selected service does not exist.")
        _check_price(db, service, item.price)
        row = current.get(item.service_id) or WorkshopService(service_id=item.service_id, service=service)
        for key, value in item.model_dump(exclude={"service_id"}).items():
            setattr(row, key, value)
        rows.append(row)
    workshop.services = rows
    db.commit()


def set_hours(db: Session, workshop: Workshop, days: list[s.HoursIn]) -> None:
    current = {row.weekday: row for row in workshop.hours}
    for day in days:
        row = current.get(day.weekday)
        if row is None:
            row = WorkshopHours(weekday=day.weekday)
            workshop.hours.append(row)
        row.is_open = day.is_open
        row.opens, row.closes = (day.opens, day.closes) if day.is_open else (None, None)
    db.commit()


def set_acceptance(db: Session, workshop: Workshop, data: s.AcceptanceIn) -> None:
    if any(getattr(data, f) is None for f in data.model_fields_set):
        raise Invalid("Settings cannot be empty.")
    apply_changes(workshop, data)
    if workshop.daily_capacity > workshop.weekly_capacity:
        raise Invalid("Daily capacity cannot exceed weekly capacity.")
    db.commit()


# ---------------------------------------------------------------- availability


def add_closure(db: Session, workshop: Workshop, data: s.ClosureIn, row: WorkshopClosure | None = None):
    if data.end_date < local_today():
        raise Invalid("This period is already over.")
    row = row or WorkshopClosure(workshop_id=workshop.id)
    for key, value in data.model_dump().items():
        setattr(row, key, value)
    db.add(row)
    db.commit()
    return row


def get_closure(db: Session, workshop: Workshop, closure_id: uuid.UUID) -> WorkshopClosure:
    row = db.get(WorkshopClosure, closure_id)
    if row is None or row.workshop_id != workshop.id:
        raise NotFound("Holiday was not found.")
    return row


def closures_between(db: Session, workshop_id: uuid.UUID, start: date, end: date) -> list[WorkshopClosure]:
    return list(
        db.scalars(
            select(WorkshopClosure)
            .where(
                WorkshopClosure.workshop_id == workshop_id,
                WorkshopClosure.start_date <= end,
                WorkshopClosure.end_date >= start,
            )
            .order_by(WorkshopClosure.start_date)
        )
    )


def working_days(db: Session, workshop: Workshop, start: date, end: date) -> int:
    """Open days between two dates, honouring weekly hours, closures and calendar overrides."""
    closures = closures_between(db, workshop.id, start, end)
    overrides = {
        row.day: row.status
        for row in db.scalars(
            select(WorkshopDayOverride).where(
                WorkshopDayOverride.workshop_id == workshop.id, WorkshopDayOverride.day.between(start, end)
            )
        )
    }
    weekly = {h.weekday: h.is_open for h in workshop.hours}
    count = 0
    day = start
    while day <= end:
        if any(c.start_date <= day <= c.end_date for c in closures):
            is_open = False
        elif day in overrides:
            is_open = overrides[day] != DayStatus.CLOSED
        else:
            is_open = weekly.get(day.weekday(), not weekly)
        count += is_open
        day += timedelta(days=1)
    return count


def offers_on(db: Session, workshop_id: uuid.UUID, day: date) -> int:
    start, end = day_bounds(day)
    return db.scalar(
        select(func.count())
        .select_from(Assignment)
        .where(
            Assignment.workshop_id == workshop_id,
            Assignment.assignee_type == AssigneeType.TAILOR,
            Assignment.status.in_(
                (AssignmentStatus.OFFERED, AssignmentStatus.ACCEPTED, AssignmentStatus.COMPLETED)
            ),
            Assignment.created_at >= start,
            Assignment.created_at < end,
        )
    )


def calendar(db: Session, workshop: Workshop, start: date, end: date) -> list[s.DayOut]:
    if end < start or (end - start).days > 62:
        raise Invalid("Request at most two months.")
    closures = closures_between(db, workshop.id, start, end)
    overrides = {
        row.day: row
        for row in db.scalars(
            select(WorkshopDayOverride).where(
                WorkshopDayOverride.workshop_id == workshop.id, WorkshopDayOverride.day.between(start, end)
            )
        )
    }
    due = dict(
        db.execute(
            select(Order.due_date, func.count())
            .where(
                Order.workshop_id == workshop.id, Order.status.in_(ACTIVE_WORK), Order.due_date.between(start, end)
            )
            .group_by(Order.due_date)
        ).all()
    )
    weekly = {h.weekday: h.is_open for h in workshop.hours}
    days = []
    day = start
    while day <= end:
        override = overrides.get(day)
        capacity = workshop.daily_capacity
        if any(c.start_date <= day <= c.end_date for c in closures):
            status, capacity = DayStatus.CLOSED, 0
        elif override:
            status = override.status
            capacity = 0 if status == DayStatus.CLOSED else (override.capacity or capacity)
        elif not weekly.get(day.weekday(), not weekly):
            status, capacity = DayStatus.CLOSED, 0
        else:
            status = DayStatus.LIMITED if due.get(day, 0) >= capacity else DayStatus.AVAILABLE
        days.append(s.DayOut(day=day, status=status, capacity=capacity, booked=due.get(day, 0)))
        day += timedelta(days=1)
    return days


def set_calendar(db: Session, workshop: Workshop, items: list[s.DayIn]) -> None:
    if any(i.day < local_today() for i in items):
        raise Invalid("Past days cannot be changed.")
    current = {
        row.day: row
        for row in db.scalars(
            select(WorkshopDayOverride).where(
                WorkshopDayOverride.workshop_id == workshop.id,
                WorkshopDayOverride.day.in_([i.day for i in items]),
            )
        )
    }
    for item in items:
        row = current.get(item.day) or WorkshopDayOverride(workshop_id=workshop.id, day=item.day)
        row.status, row.capacity = item.status, item.capacity
        db.add(row)
        current[item.day] = row
    db.commit()


def workload(db: Session, workshop_id: uuid.UUID) -> int:
    return db.scalar(
        select(func.count())
        .select_from(Order)
        .where(Order.workshop_id == workshop_id, Order.status.in_(ACTIVE_WORK))
    )


def capacity(db: Session, workshop: Workshop) -> s.CapacityOut:
    active = workload(db, workshop.id)
    return s.CapacityOut(
        daily_capacity=workshop.daily_capacity,
        weekly_capacity=workshop.weekly_capacity,
        active_orders=active,
        utilization_percent=round(active * 100 / workshop.weekly_capacity),
        accepted_today=offers_on(db, workshop.id, local_today()),
    )


# ---------------------------------------------------------------- portfolio & registration


def portfolio(db: Session, workshop_id: uuid.UUID) -> list[PortfolioItem]:
    return list(
        db.scalars(
            select(PortfolioItem)
            .where(PortfolioItem.workshop_id == workshop_id, PortfolioItem.deleted_at.is_(None))
            .order_by(PortfolioItem.created_at.desc())
        )
    )


def add_portfolio(db: Session, workshop: Workshop, user: User, data: s.PortfolioIn) -> PortfolioItem:
    claim_file(db, data.file_id, user, FilePurpose.PORTFOLIO)
    if len(portfolio(db, workshop.id)) >= MAX_PORTFOLIO:
        raise Conflict(f"A portfolio can hold up to {MAX_PORTFOLIO} photos.")
    item = PortfolioItem(workshop_id=workshop.id, **data.model_dump())
    db.add(item)
    db.commit()
    return item


def missing_registration(tailor: Tailor) -> list[str]:
    workshop = tailor.workshop
    if workshop is None:
        return ["workshop information"]
    checks = {
        "workshop address": bool(workshop.address and workshop.city),
        "specializations": bool(workshop.specializations),
        "services and pricing": any(x.is_active for x in workshop.services),
        "working hours": any(h.is_open for h in workshop.hours),
    }
    return [name for name, ok in checks.items() if not ok]


def tailor_out(db: Session, tailor: Tailor) -> s.TailorOut:
    from app.modules.authentication.schemas import UserOut

    docs = verification.documents(db, tailor.user_id)
    return s.TailorOut(
        id=tailor.id,
        code=tailor.code,
        verification_status=tailor.verification_status,
        experience_years=tailor.experience_years,
        submitted_at=tailor.submitted_at,
        rejection_reason=tailor.rejection_reason,
        user=UserOut.of(tailor.user),
        workshop=s.MyWorkshop.of(tailor.workshop) if tailor.workshop else None,
        documents=[s.DocumentOut.model_validate(d) for d in docs],
        portfolio_count=len(portfolio(db, tailor.workshop.id)) if tailor.workshop else 0,
        missing=missing_registration(tailor) + verification.missing_documents(db, tailor.user),
    )


# ---------------------------------------------------------------- public discovery


def public_query():
    return (
        select(Workshop)
        .join(Tailor, Tailor.id == Workshop.tailor_id)
        .join(User, User.id == Tailor.user_id)
        .where(Tailor.verification_status == VerificationStatus.APPROVED, User.status == UserStatus.ACTIVE)
    )


def card(workshop: Workshop, favorites: set, lat=None, lng=None, service_ids: set | None = None) -> s.WorkshopCard:
    offered = [x for x in workshop.services if x.is_active and (not service_ids or x.service_id in service_ids)]
    distance = haversine_km(lat, lng, workshop.latitude, workshop.longitude)
    return s.WorkshopCard(
        id=workshop.id,
        name=workshop.name,
        area=workshop.area,
        city=workshop.city,
        logo_file_id=workshop.logo_file_id,
        cover_file_id=workshop.cover_file_id,
        rating_avg=workshop.rating_avg,
        rating_count=workshop.rating_count,
        experience_years=workshop.tailor.experience_years,
        verified=workshop.tailor.verification_status == VerificationStatus.APPROVED,
        specializations=[x.specialization for x in workshop.specializations],
        starting_price=min((x.price for x in offered), default=None),
        max_price=max((x.price for x in offered), default=None),
        min_days=min((x.min_days for x in offered), default=None),
        max_days=max((x.max_days for x in offered), default=None),
        distance_km=None if distance is None else round(distance, 1),
        is_favorite=workshop.id in favorites,
    )


def favorites_of(db: Session, customer_id: uuid.UUID | None) -> set:
    if customer_id is None:
        return set()
    return set(db.scalars(select(FavoriteWorkshop.workshop_id).where(FavoriteWorkshop.customer_id == customer_id)))


def search(
    db: Session,
    *,
    q: str | None = None,
    specializations: list[Specialization] | None = None,
    garment_type_id: uuid.UUID | None = None,
    service_id: uuid.UUID | None = None,
    min_rating: Decimal | None = None,
    min_price: Decimal | None = None,
    max_price: Decimal | None = None,
    lat: float | None = None,
    lng: float | None = None,
    max_distance_km: float | None = None,
    city: str | None = None,
    sort: str = "recommended",
    page: int = 1,
    page_size: int = 20,
    customer_id: uuid.UUID | None = None,
) -> dict:
    stmt = public_query()
    if q:
        term = like(q)
        stmt = stmt.where(
            or_(
                Workshop.name.ilike(term),
                Workshop.area.ilike(term),
                Workshop.id.in_(select(WorkshopService.workshop_id).join(Service).where(Service.name.ilike(term))),
            )
        )
    if city:
        stmt = stmt.where(func.lower(Workshop.city) == city.lower())
    if specializations:
        stmt = stmt.where(
            Workshop.id.in_(
                select(WorkshopSpecialization.workshop_id).where(
                    WorkshopSpecialization.specialization.in_(specializations)
                )
            )
        )
    if min_rating:
        stmt = stmt.where(Workshop.rating_avg >= min_rating)
    service_ids: set | None = None
    if garment_type_id or service_id or min_price is not None or max_price is not None:
        offered = select(WorkshopService.workshop_id).join(Service).where(WorkshopService.is_active)
        if garment_type_id:
            offered = offered.where(Service.garment_type_id == garment_type_id)
        if service_id:
            offered = offered.where(Service.id == service_id)
            service_ids = {service_id}
        if min_price is not None:
            offered = offered.where(WorkshopService.price >= min_price)
        if max_price is not None:
            offered = offered.where(WorkshopService.price <= max_price)
        stmt = stmt.where(Workshop.id.in_(offered))
    favorites = favorites_of(db, customer_id)
    # Distance ranking happens in memory; move to PostGIS if a city grows past a few thousand shops.
    cards = [card(w, favorites, lat, lng, service_ids) for w in db.scalars(stmt).unique()]
    if max_distance_km is not None and lat is not None:
        cards = [c for c in cards if c.distance_km is not None and c.distance_km <= max_distance_km]
    far = float("inf")
    keys = {
        "nearby": lambda c: (c.distance_km if c.distance_km is not None else far,),
        "top_rated": lambda c: (-c.rating_avg, -c.rating_count),
        "price": lambda c: (c.starting_price if c.starting_price is not None else Decimal("Infinity"),),
        # Rating weighted by review volume, minus a distance penalty.
        "recommended": lambda c: (
            -(
                float(c.rating_avg) * min(c.rating_count, 50) / 50
                + float(c.rating_avg)
                - min(c.distance_km or 0, 30) / 10
            ),
            c.name,
        ),
    }
    if sort not in keys:
        raise Invalid("Unknown sort order.", details=sorted(keys))
    cards.sort(key=keys[sort])
    total = len(cards)
    return {
        "data": cards[(page - 1) * page_size : page * page_size],
        "meta": {
            "page": page,
            "page_size": page_size,
            "total": total,
            "pages": (total + page_size - 1) // page_size,
        },
    }


def detail(db: Session, workshop: Workshop, customer_id=None, lat=None, lng=None) -> s.WorkshopDetail:
    base = card(workshop, favorites_of(db, customer_id), lat, lng)
    completed = db.scalar(
        select(func.count())
        .select_from(Order)
        .where(Order.workshop_id == workshop.id, Order.status == OrderStatus.COMPLETED)
    )
    today = local_today()
    return s.WorkshopDetail(
        **base.model_dump(),
        business_type=workshop.business_type,
        description=workshop.description,
        address=workshop.address,
        latitude=workshop.latitude,
        longitude=workshop.longitude,
        phone=workshop.phone,
        accepting_orders=workshop.accepting_orders,
        home_fitting=workshop.home_fitting,
        completed_orders=completed,
        hours=[s.HoursOut.model_validate(h) for h in workshop.hours],
        services=[s.WorkshopServiceOut.of(x) for x in workshop.services if x.is_active],
        portfolio=[s.PortfolioOut.model_validate(p) for p in portfolio(db, workshop.id)],
        upcoming_closures=[
            s.ClosureOut.model_validate(c)
            for c in closures_between(db, workshop.id, today, today + timedelta(days=60))
        ],
    )


def public_workshop(db: Session, workshop_id: uuid.UUID) -> Workshop:
    workshop = db.scalar(public_query().where(Workshop.id == workshop_id))
    if workshop is None:
        raise NotFound("Tailor was not found.")
    return workshop
