import uuid
from datetime import date, datetime, time
from decimal import Decimal

from pydantic import Field, field_validator, model_validator

from app.core.http import Schema
from app.modules.authentication.schemas import UserOut, normalize_phone
from app.modules.riders.models import RegistrationType, VehicleType
from app.modules.tailors.models import VerificationStatus
from app.modules.tailors.schemas import DocumentOut


class RiderDetailsIn(Schema):
    city: str | None = Field(None, min_length=2, max_length=80)
    address: str | None = Field(None, max_length=200)
    cnic_number: str | None = Field(None, max_length=15)
    cnic_expiry: date | None = None
    emergency_name: str | None = Field(None, min_length=2, max_length=120)
    emergency_relation: str | None = Field(None, max_length=40)
    emergency_phone: str | None = None

    _phone = field_validator("emergency_phone")(lambda cls, v: normalize_phone(v) if v else None)


class VehicleIn(Schema):
    vehicle_type: VehicleType
    brand: str = Field(min_length=1, max_length=60)
    model: str = Field(min_length=1, max_length=60)
    year: int = Field(ge=1980)
    color: str = Field(max_length=30)
    registration_number: str = Field(min_length=3, max_length=30)
    registration_type: RegistrationType = RegistrationType.PERSONAL
    registration_expiry: date | None = None

    _upper = field_validator("registration_number")(lambda cls, v: v.upper().strip())


class VehicleOut(VehicleIn):
    id: uuid.UUID


class ScheduleDay(Schema):
    weekday: int = Field(ge=0, le=6)
    enabled: bool
    starts: time
    ends: time

    @model_validator(mode="after")
    def _times(self):
        if self.enabled and self.ends <= self.starts:
            raise ValueError("The end time must be after the start time.")
        return self


class ScheduleIn(Schema):
    days: list[ScheduleDay] = Field(max_length=7)
    auto_schedule: bool | None = None


class BreakIn(Schema):
    enabled: bool
    start: time | None = None
    end: time | None = None
    weekdays: list[int] = Field(default_factory=list, max_length=7)

    @model_validator(mode="after")
    def _check(self):
        if any(d < 0 or d > 6 for d in self.weekdays):
            raise ValueError("Weekdays are numbered 0 (Monday) to 6.")
        if self.enabled and not (self.start and self.end and self.end > self.start and self.weekdays):
            raise ValueError("Choose break start, end and days.")
        return self


class OnlineIn(Schema):
    online: bool


class LocationIn(Schema):
    latitude: Decimal = Field(ge=-90, le=90)
    longitude: Decimal = Field(ge=-180, le=180)
    accuracy_m: Decimal | None = Field(None, ge=0, le=100000)

    @field_validator("latitude", "longitude")
    @classmethod
    def _precision(cls, v: Decimal) -> Decimal:
        return v.quantize(Decimal("0.000001"))


class Availability(Schema):
    is_online: bool
    on_break: bool
    auto_schedule: bool
    online_seconds_today: int
    completed_today: int
    earnings_today: Decimal


class Performance(Schema):
    rating: Decimal
    rating_count: int
    total_tasks: int
    completed_tasks: int
    completion_percent: int
    on_time_percent: int
    average_distance_km: Decimal


class RiderOut(Schema):
    id: uuid.UUID
    code: str
    verification_status: VerificationStatus
    city: str
    address: str
    cnic_masked: str | None
    cnic_expiry: date | None
    emergency_name: str | None
    emergency_relation: str | None
    emergency_phone: str | None
    submitted_at: datetime | None
    rejection_reason: str | None
    is_online: bool
    auto_schedule: bool
    break_enabled: bool
    break_start: time | None
    break_end: time | None
    break_weekdays: list[int]
    rating_avg: Decimal
    rating_count: int
    created_at: datetime
    user: UserOut
    vehicle: VehicleOut | None
    schedule: list[ScheduleDay]
    documents: list[DocumentOut]
    missing: list[str]
