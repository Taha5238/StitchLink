from datetime import date, datetime, time, timedelta
from decimal import Decimal
from types import SimpleNamespace

import pytest

from app.core.config import Settings
from app.core.errors import Invalid
from app.core.security import check_password_strength, decrypt, encrypt, mask
from app.modules.assignments.engine import weighted
from app.modules.authentication.schemas import normalize_phone
from app.modules.deadlines.models import RiskLevel
from app.modules.deadlines.service import assess
from app.modules.measurements.models import Unit
from app.modules.measurements.service import from_cm, to_cm
from app.modules.notifications.service import in_quiet_hours, render
from app.modules.orders.models import OrderStatus
from app.modules.orders.state import TRANSITIONS
from app.modules.payments.service import compute_commission
from app.modules.platform import settings_service
from app.utils.dates import BUSINESS_TZ

COMMISSION = settings_service.DEFAULTS["commission"]


@pytest.mark.parametrize(
    ("config", "base", "expected"),
    [
        ({"model": "percentage"}, "5000", "500.00"),
        ({"model": "percentage", "percentage": "12.5"}, "333.33", "41.67"),
        ({"model": "fixed", "fixed_amount": "250"}, "5000", "250.00"),
        ({"model": "fixed", "fixed_amount": "250"}, "100", "100.00"),  # never above the base
        ({"model": "tiered"}, "2000", "200.00"),
        ({"model": "tiered"}, "2000.01", "240.00"),
        ({"model": "tiered"}, "8000", "1200.00"),
    ],
)
def test_commission(config, base, expected):
    assert compute_commission(COMMISSION | config, Decimal(base))[2] == Decimal(expected)


def test_deadline_risk():
    today = date(2026, 11, 28)
    now = datetime(2026, 11, 28, 12, tzinfo=BUSINESS_TZ)
    assert assess(100, now - timedelta(days=5), today, now).score == 0
    late = assess(90, now - timedelta(days=9), today - timedelta(days=1), now)
    assert late.delayed and late.score == 100 and late.level == RiskLevel.HIGH
    behind = assess(10, now - timedelta(days=5), today, now)
    on_track = assess(60, now - timedelta(days=1), today + timedelta(days=5), now)
    assert behind.score >= 80 > on_track.score
    unassigned = assess(0, now, today + timedelta(days=1), now, assigned=False)
    assert unassigned.score >= 85


def test_weighted_scoring_is_normalised():
    assert weighted({"a": 1.0, "b": 0.0}, {"a": 3, "b": 1}) == 75.0
    assert weighted({"a": 5.0}, {"a": 1}) == 100.0
    assert weighted({"a": 1.0}, {}) == 0.0


def test_order_state_machine_is_closed():
    assert TRANSITIONS[OrderStatus.COMPLETED] == TRANSITIONS[OrderStatus.CANCELLED] == frozenset()
    assert OrderStatus.DELIVERED not in TRANSITIONS[OrderStatus.PLACED]
    assert set(TRANSITIONS) == set(OrderStatus)


def test_unit_conversion_round_trip():
    assert to_cm(Decimal("40"), Unit.INCH) == Decimal("101.60")
    assert from_cm(to_cm(Decimal("17.5"), Unit.INCH), Unit.INCH) == Decimal("17.5")


@pytest.mark.parametrize("raw", ["0300 1234567", "+92 300 123-4567", "0092 300 1234567"])
def test_phone_normalisation(raw):
    assert normalize_phone(raw) == "+923001234567"


def test_bad_phone():
    with pytest.raises(ValueError):
        normalize_phone("12ab")


def test_password_rules_and_encryption():
    check_password_strength("Strong-Pass-1")
    with pytest.raises(Invalid):
        check_password_strength("alllowercase1")
    secret = encrypt("3520212345678")
    assert secret != "3520212345678" and decrypt(secret) == "3520212345678"
    assert mask("3520212345678").endswith("5678") and "3520" not in mask("3520212345678")


def test_templates_cannot_reach_object_attributes():
    assert render("Order {order_code} {missing}", {"order_code": "SL-1"}) == "Order SL-1"
    assert render("{user.__class__}", {"user": object()}) == ""


def test_quiet_hours_wrap_midnight():
    user = SimpleNamespace(quiet_hours_start=time(22), quiet_hours_end=time(7), timezone="Asia/Karachi")
    assert in_quiet_hours(user, datetime(2026, 1, 1, 23, tzinfo=BUSINESS_TZ))
    assert in_quiet_hours(user, datetime(2026, 1, 1, 6, tzinfo=BUSINESS_TZ))
    assert not in_quiet_hours(user, datetime(2026, 1, 1, 12, tzinfo=BUSINESS_TZ))


def test_production_refuses_unsafe_configuration():
    with pytest.raises(ValueError, match="Unsafe production configuration"):
        Settings(environment="production", _env_file=None)
