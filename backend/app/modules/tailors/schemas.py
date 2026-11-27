import uuid
from datetime import date, datetime, time
from decimal import Decimal

from pydantic import Field, field_validator, model_validator

from app.core.http import Schema
from app.modules.authentication.schemas import UserOut, normalize_phone
from app.modules.catalog.models import OrderType
from app.modules.tailors.models import (
    ClosureKind,
    DayStatus,
    DocumentStatus,
    DocumentType,
    Specialization,
    VerificationStatus,
)

Lat = Field(None, ge=-90, le=90, decimal_places=6)
Lng = Field(None, ge=-180, le=180, decimal_places=6)


class WorkshopIn(Schema):
    name: str = Field(min_length=2, max_length=120)
    business_type: str = Field("Tailor Shop / Workshop", max_length=60)
    experience_years: int = Field(ge=0, le=70)
    description: str = Field("", max_length=300)
    phone: str | None = None
    cover_file_id: uuid.UUID | None = None
    logo_file_id: uuid.UUID | None = None
    home_fitting: bool = False

    _phone = field_validator("phone")(lambda cls, v: normalize_phone(v) if v else None)


class AddressIn(Schema):
    address: str = Field(min_length=3, max_length=200)
    city: str = Field(min_length=2, max_length=80)
    area: str = Field(min_length=2, max_length=100)
    latitude: Decimal | None = Lat
    longitude: Decimal | None = Lng


class SpecializationsIn(Schema):
    specializations: list[Specialization] = Field(min_length=1)


class WorkshopServiceIn(Schema):
    service_id: uuid.UUID
    price: Decimal = Field(ge=0, max_digits=12, decimal_places=2)
    min_days: int = Field(ge=0, le=90)
    max_days: int = Field(ge=0, le=180)
    is_active: bool = True

    @model_validator(mode="after")
    def _days(self):
        if self.max_days < self.min_days:
            raise ValueError("max_days must not be less than min_days.")
        return self


class WorkshopServiceOut(Schema):
    id: uuid.UUID
    service_id: uuid.UUID
    service_name: str
    order_type: OrderType
    garment_type_id: uuid.UUID
    price: Decimal
    min_days: int
    max_days: int
    is_active: bool

    @classmethod
    def of(cls, row) -> "WorkshopServiceOut":
        return cls(
            id=row.id,
            service_id=row.service_id,
            service_name=row.service.name,
            order_type=row.service.order_type,
            garment_type_id=row.service.garment_type_id,
            price=row.price,
            min_days=row.min_days,
            max_days=row.max_days,
            is_active=row.is_active,
        )


class HoursIn(Schema):
    weekday: int = Field(ge=0, le=6)
    is_open: bool
    opens: time | None = None
    closes: time | None = None

    @model_validator(mode="after")
    def _times(self):
        if self.is_open and (self.opens is None or self.closes is None or self.closes <= self.opens):
            raise ValueError("An open day needs an opening time before its closing time.")
        return self


class WeekIn(Schema):
    days: list[HoursIn] = Field(min_length=1, max_length=7)

    @model_validator(mode="after")
    def _unique(self):
        if len({d.weekday for d in self.days}) != len(self.days):
            raise ValueError("A weekday is listed twice.")
        return self


class AcceptanceIn(Schema):
    accepting_orders: bool | None = None
    auto_accept: bool | None = None
    max_orders_per_day: int | None = Field(None, ge=1, le=200)
    daily_capacity: int | None = Field(None, ge=1, le=200)
    weekly_capacity: int | None = Field(None, ge=1, le=1000)
    min_order_value: Decimal | None = Field(None, ge=0)


class ClosureIn(Schema):
    kind: ClosureKind
    title: str = Field(min_length=2, max_length=100)
    start_date: date
    end_date: date
    reason: str | None = Field(None, max_length=200)

    @model_validator(mode="after")
    def _range(self):
        if self.end_date < self.start_date:
            raise ValueError("The end date must not be before the start date.")
        return self


class ClosureOut(ClosureIn):
    id: uuid.UUID


class DayIn(Schema):
    day: date
    status: DayStatus
    capacity: int | None = Field(None, ge=0, le=200)


class CalendarIn(Schema):
    days: list[DayIn] = Field(min_length=1, max_length=62)


class DayOut(Schema):
    day: date
    status: DayStatus
    capacity: int
    booked: int


class CapacityOut(Schema):
    daily_capacity: int
    weekly_capacity: int
    active_orders: int
    utilization_percent: int
    accepted_today: int


class PortfolioIn(Schema):
    file_id: uuid.UUID
    title: str = Field("", max_length=120)
    category: Specialization | None = None


class PortfolioOut(PortfolioIn):
    id: uuid.UUID
    created_at: datetime


class DocumentIn(Schema):
    file_id: uuid.UUID
    expiry_date: date | None = None


class DocumentOut(Schema):
    id: uuid.UUID
    doc_type: DocumentType
    file_id: uuid.UUID
    status: DocumentStatus
    expiry_date: date | None
    review_note: str | None


class HoursOut(Schema):
    weekday: int
    is_open: bool
    opens: time | None
    closes: time | None


class WorkshopCard(Schema):
    id: uuid.UUID
    name: str
    area: str
    city: str
    logo_file_id: uuid.UUID | None
    cover_file_id: uuid.UUID | None
    rating_avg: Decimal
    rating_count: int
    experience_years: int
    verified: bool
    specializations: list[Specialization]
    starting_price: Decimal | None
    max_price: Decimal | None
    min_days: int | None
    max_days: int | None
    distance_km: float | None = None
    is_favorite: bool = False


class WorkshopDetail(WorkshopCard):
    business_type: str
    description: str
    address: str
    latitude: Decimal | None
    longitude: Decimal | None
    phone: str | None
    accepting_orders: bool
    home_fitting: bool
    completed_orders: int
    hours: list[HoursOut]
    services: list[WorkshopServiceOut]
    portfolio: list[PortfolioOut]
    upcoming_closures: list[ClosureOut]


class MyWorkshop(Schema):
    id: uuid.UUID
    name: str
    business_type: str
    description: str
    phone: str | None
    address: str
    area: str
    city: str
    latitude: Decimal | None
    longitude: Decimal | None
    logo_file_id: uuid.UUID | None
    cover_file_id: uuid.UUID | None
    home_fitting: bool
    accepting_orders: bool
    auto_accept: bool
    max_orders_per_day: int
    daily_capacity: int
    weekly_capacity: int
    min_order_value: Decimal
    rating_avg: Decimal
    rating_count: int
    specializations: list[Specialization]
    services: list[WorkshopServiceOut]
    hours: list[HoursOut]

    @classmethod
    def of(cls, w) -> "MyWorkshop":
        data = {k: getattr(w, k) for k in cls.model_fields if k not in ("specializations", "services", "hours")}
        return cls(
            **data,
            specializations=[s.specialization for s in w.specializations],
            services=[WorkshopServiceOut.of(s) for s in w.services],
            hours=[HoursOut.model_validate(h) for h in w.hours],
        )


class TailorOut(Schema):
    id: uuid.UUID
    code: str
    verification_status: VerificationStatus
    experience_years: int
    submitted_at: datetime | None
    rejection_reason: str | None
    user: UserOut
    workshop: MyWorkshop | None
    documents: list[DocumentOut]
    portfolio_count: int
    missing: list[str]
