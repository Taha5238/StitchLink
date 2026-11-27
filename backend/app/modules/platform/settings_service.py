"""Typed platform settings stored as one JSON document per section, merged over defaults."""

import copy
import uuid
from decimal import Decimal
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import Invalid, NotFound
from app.modules.platform.models import PlatformSetting

# Money and rates are strings so they round-trip as Decimal.
DEFAULTS: dict[str, dict[str, Any]] = {
    "business": {
        "platform_name": "StitchLink",
        "business_name": "StitchLink (Pvt.) Ltd.",
        "support_email": "support@stitchlink.com",
        "support_phone": "+923001234567",
        "whatsapp": "+923001234567",
        "support_hours": "Mon - Sat, 9:00 AM - 9:00 PM",
        "description": "On-demand tailoring, stitching and alteration services.",
        "currency": "PKR",
        "timezone": "Asia/Karachi",
        "logo_file_id": None,
    },
    "pricing": {
        "pickup_fee": "150.00",
        "delivery_fee": "0.00",
        "allow_custom_tailor_pricing": True,
        "enforce_min_max_price": True,
        "surge_pricing_for_urgent": False,
        "surge_percent": "0",
    },
    "commission": {
        "model": "percentage",  # percentage | fixed | tiered
        "percentage": "10",
        "fixed_amount": "0",
        "tiers": [
            {"up_to": "2000", "rate": "10"},
            {"up_to": "5000", "rate": "12"},
            {"up_to": None, "rate": "15"},
        ],
    },
    "tax": {"enabled": False, "type": "Sales Tax (Pakistan)", "rate": "16", "show_on_invoice": True},
    "payment_methods": {
        "card": True,
        "jazzcash": True,
        "easypaisa": True,
        "bank_transfer": False,
        "cash_on_delivery": True,
    },
    "payouts": {"min_withdrawal": "500.00", "processing_note": "Processed within 24-48 hours."},
    "rider_pay": {
        "pickup_base": "150.00",
        "delivery_base": "250.00",
        "included_km": "1.5",
        "per_extra_km": "30.00",
        "max_active_tasks": 5,
        "large_order_items": 6,  # more items than this needs a car or van
        "offer_minutes": 15,
        "location_max_age_minutes": 30,
    },
    "assignment": {
        "auto_enabled": True,
        "max_distance_km": "20",
        "min_rating": "0",
        "max_utilization_percent": 100,
        "offer_hours": 4,
        "reassign_delayed_after_hours": 12,
        "tailor_weights": {
            "specialization": 20,
            "availability": 10,
            "workload": 15,
            "capacity": 10,
            "distance": 15,
            "rating": 12,
            "performance": 10,
            "complexity": 4,
            "deadline": 4,
        },
        "rider_weights": {"distance": 50, "workload": 30, "rating": 20},
    },
    "orders": {"auto_complete_hours": 48, "max_items": 20, "max_reference_images": 5, "min_lead_days": 1},
    "deadlines": {
        "reminder_hours": 24,
        "approaching_hours": 48,
        "at_risk_threshold": 70,
        "escalation_threshold": 90,
        "alerts": {
            "reminder": True,
            "at_risk": True,
            "delayed": True,
            "extension": True,
            "escalation": True,
        },
        "channels": ["in_app", "email"],
    },
    "working_hours": {
        "days": [
            {"weekday": d, "is_open": True, "opens": "09:00", "closes": "21:00" if d < 6 else "20:00"}
            for d in range(7)
        ],
        "always_open": False,
        "same_day_service": True,
        "urgent_orders": True,
    },
    "app_config": {
        "customer_app_enabled": True,
        "tailor_app_enabled": True,
        "rider_app_enabled": True,
        "in_app_notifications": True,
        "force_update": False,
        "min_version": "1.0.0",
        "maintenance_mode": False,
        "maintenance_message": "We are performing maintenance. Please try again soon.",
    },
    "security": {
        "require_2fa_for_admins": False,
        "password_min_length": 8,
        "session_timeout_minutes": 0,  # 0 = refresh token lifetime
        "max_failed_logins": 5,
        "lockout_minutes": 15,
        "ip_allowlist": [],
    },
    "ai": {
        "primary_model": "",
        "backup_model": "",
        "temperature": 0.3,
        "max_tokens": 1500,
        "top_p": 0.9,
        "consultation_prompt": (
            "You are the StitchLink AI stylist for a custom tailoring service in Pakistan. "
            "Suggest garment designs, fabrics, colours and stitching styles. Politely decline unrelated topics."
        ),
        "daily_consultation_limit": 50,
        "daily_tryon_limit": 10,
        "monthly_cost_limit": "0",
        "cost_per_1k_input": "0",
        "cost_per_1k_output": "0",
        "tryon_cost_per_job": "0",
        "measurement_min_confidence": 60,
        "features": {"consultation": True, "tryon": True, "measurement": True, "recommendation": True},
    },
    "providers": {"sms_enabled": True, "email_enabled": True, "push_enabled": True},
    "backups": {"auto_enabled": True, "hour_utc": 21, "keep": 14},
}


def get(db: Session, key: str) -> dict[str, Any]:
    if key not in DEFAULTS:
        raise NotFound("Unknown settings section.")
    row = db.scalar(select(PlatformSetting).where(PlatformSetting.key == key))
    return copy.deepcopy(DEFAULTS[key]) | (row.value if row else {})


def money(db: Session, key: str, field: str) -> Decimal:
    return Decimal(str(get(db, key)[field]))


def _check_type(name: str, default: Any, value: Any) -> None:
    if default is None or value is None:
        return
    if isinstance(default, bool) != isinstance(value, bool):
        raise Invalid(f"'{name}' has the wrong type.")
    if isinstance(default, str):
        if not isinstance(value, str):
            raise Invalid(f"'{name}' must be text.")
        try:
            numeric_default = Decimal(default)
        except ArithmeticError:
            return
        try:
            number = Decimal(value)
        except ArithmeticError as exc:
            raise Invalid(f"'{name}' must be a number.") from exc
        if not number.is_finite() or (numeric_default >= 0 and number < 0):
            raise Invalid(f"'{name}' must be a non-negative number.")
    elif isinstance(default, (int, float)):
        if not isinstance(value, (int, float)) or value < 0:
            raise Invalid(f"'{name}' must be a non-negative number.")
    elif not isinstance(value, type(default)):
        raise Invalid(f"'{name}' has the wrong type.")


def update(db: Session, key: str, changes: dict[str, Any], actor_id: uuid.UUID | None) -> dict[str, Any]:
    current = get(db, key)
    for name, value in changes.items():
        if name not in DEFAULTS[key]:
            raise Invalid(f"Unknown setting '{name}'.")
        _check_type(name, DEFAULTS[key][name], value)
        current[name] = value
    if key == "commission":
        if current["model"] not in ("percentage", "fixed", "tiered"):
            raise Invalid("Commission model must be percentage, fixed or tiered.")
        rates = [current["percentage"], *(t["rate"] for t in current["tiers"])]
        if any(not 0 <= Decimal(str(r)) <= 100 for r in rates):
            raise Invalid("Commission rates must be between 0 and 100.")
        if not current["tiers"] or current["tiers"][-1]["up_to"] is not None:
            raise Invalid("The last commission tier must have no upper limit.")
    if key == "assignment":
        for group in ("tailor_weights", "rider_weights"):
            weights = current[group]
            if set(weights) != set(DEFAULTS[key][group]) or any(
                isinstance(w, bool) or not isinstance(w, (int, float)) or w < 0 for w in weights.values()
            ):
                raise Invalid(f"'{group}' needs a non-negative number for every factor.")
            if not sum(weights.values()):
                raise Invalid(f"At least one factor in '{group}' must be above zero.")
    row = db.scalar(select(PlatformSetting).where(PlatformSetting.key == key))
    if row is None:
        db.add(PlatformSetting(key=key, value=current, updated_by=actor_id))
    else:
        row.value, row.updated_by = current, actor_id
    db.flush()
    return current
