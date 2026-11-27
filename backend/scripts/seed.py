"""Idempotent seed: roles, permissions, templates, catalogue, content and the first Super Admin.

    python scripts/seed.py

Admin credentials come from SEED_ADMIN_EMAIL / SEED_ADMIN_PASSWORD. Outside production the values
in `.env.example` are used when they are unset.
"""

import os
import sys
from decimal import Decimal
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))

import seed_data as data  # noqa: E402
from sqlalchemy import select  # noqa: E402
from sqlalchemy.orm import Session  # noqa: E402

from app.core import database  # noqa: E402
from app.core.config import BACKEND_DIR, get_settings  # noqa: E402
from app.core.models import Base  # noqa: E402,F401
from app.core.permissions import ALL_PERMISSIONS, MODULES, SUPER_ADMIN, SYSTEM_ROLES  # noqa: E402
from app.core.security import check_password_strength, hash_password  # noqa: E402
from app.modules.ai_consultation.models import DesignPrompt  # noqa: E402
from app.modules.ai_measurements.models import AiAlertRule  # noqa: E402
from app.modules.catalog.models import (  # noqa: E402
    FabricType,
    GarmentField,
    GarmentType,
    MeasurementField,
    Service,
    ServiceCategory,
    ServiceOption,
    UrgencyLevel,
)
from app.modules.notifications.models import NotificationTemplate  # noqa: E402
from app.modules.notifications.templates import TEMPLATES  # noqa: E402
from app.modules.platform.models import ServiceArea  # noqa: E402
from app.modules.support.models import ContentPage, Faq  # noqa: E402
from app.modules.users.models import AccountType, Permission, Role, User, UserStatus  # noqa: E402


def ensure(db: Session, model, lookup: dict, values: dict | None = None):
    """Create a row if no row matches `lookup`. Existing rows (admin edits) are never overwritten."""
    row = db.scalar(select(model).filter_by(**lookup))
    if row is None:
        row = model(**lookup, **(values or {}))
        db.add(row)
        db.flush()
    return row


def seed_access(db: Session) -> None:
    permissions = {}
    for code in ALL_PERMISSIONS:
        module, action = code.split(":")
        permissions[code] = ensure(
            db,
            Permission,
            {"code": code},
            {"module": module, "description": f"{action.title()} {MODULES[module]}"},
        )
    for name, (description, codes) in SYSTEM_ROLES.items():
        role = db.scalar(select(Role).where(Role.name == name))
        if role is None:
            role = Role(name=name, description=description, is_system=True)
            role.permissions = [permissions[c] for c in codes]
            db.add(role)
        elif name == SUPER_ADMIN:  # new permissions always reach the Super Admin
            role.permissions = list(permissions.values())
    db.flush()


def seed_admin(db: Session) -> str | None:
    if db.scalar(select(User.id).where(User.account_type == AccountType.ADMIN).limit(1)):
        return None
    defaults = {}
    if not get_settings().is_production:
        for line in (BACKEND_DIR / ".env.example").read_text(encoding="utf-8").splitlines():
            if line.startswith("SEED_ADMIN_"):
                key, _, value = line.partition("=")
                defaults[key] = value.strip()
    email = os.environ.get("SEED_ADMIN_EMAIL") or defaults.get("SEED_ADMIN_EMAIL")
    password = os.environ.get("SEED_ADMIN_PASSWORD") or defaults.get("SEED_ADMIN_PASSWORD")
    if not email or not password:
        raise SystemExit("Set SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD to create the first administrator.")
    check_password_strength(password, 12 if get_settings().is_production else 8)
    db.add(
        User(
            account_type=AccountType.ADMIN,
            status=UserStatus.ACTIVE,
            full_name="Super Admin",
            email=email.lower(),
            password_hash=hash_password(password),
            roles=[db.scalar(select(Role).where(Role.name == SUPER_ADMIN))],
        )
    )
    db.flush()
    return email


def seed_catalogue(db: Session) -> None:
    fields = {}
    for order, (code, label, section, low, high, guide) in enumerate(data.FIELDS):
        fields[code] = ensure(
            db,
            MeasurementField,
            {"code": code},
            {
                "label": label,
                "section": section,
                "min_cm": low,
                "max_cm": high,
                "guide": guide,
                "sort_order": order,
            },
        )
    garments = {}
    for order, (slug, name, audience, required, optional) in enumerate(data.GARMENTS):
        garment = db.scalar(select(GarmentType).where(GarmentType.slug == slug))
        if garment is None:
            garment = GarmentType(slug=slug, name=name, audience=audience, sort_order=order)
            wanted = [(c, True) for c in required] + [(c, False) for c in optional]
            wanted.sort(key=lambda item: fields[item[0]].sort_order)
            garment.fields = [
                GarmentField(field=fields[code], required=needed, sort_order=i)
                for i, (code, needed) in enumerate(wanted)
            ]
            db.add(garment)
            db.flush()
        garments[slug] = garment
    categories = {}
    for order, (slug, name, icon, description) in enumerate(data.CATEGORIES):
        categories[slug] = ensure(
            db,
            ServiceCategory,
            {"slug": slug},
            {"name": name, "icon": icon, "description": description, "sort_order": order},
        )
    for order_type, rows in (("stitching", data.STITCHING), ("alteration", data.ALTERATION)):
        for name, slug, price, low, high, min_days, max_days, hours in rows:
            ensure(
                db,
                Service,
                {"name": name},
                {
                    "category_id": categories[order_type].id,
                    "garment_type_id": garments[slug].id,
                    "order_type": order_type,
                    "base_price": Decimal(price),
                    "min_price": Decimal(low),
                    "max_price": Decimal(high),
                    "min_days": min_days,
                    "max_days": max_days,
                    "workload_hours": hours,
                },
            )
    for order_type, slug, group, options in data.OPTIONS:
        garment_id = garments[slug].id if slug else None
        for order, (name, price) in enumerate(options):
            ensure(
                db,
                ServiceOption,
                {"order_type": order_type, "garment_type_id": garment_id, "group_code": group, "name": name},
                {"extra_price": Decimal(price), "sort_order": order},
            )
    for name, price in data.FABRICS:
        ensure(db, FabricType, {"name": name}, {"price_per_meter": Decimal(price)})
    for order_type, code, min_days, max_days, extra in data.URGENCY:
        ensure(
            db,
            UrgencyLevel,
            {"order_type": order_type, "code": code},
            {"min_days": min_days, "max_days": max_days, "extra_charge": Decimal(extra)},
        )


def seed_content(db: Session) -> None:
    for code, audience, category, channels, title, body in TEMPLATES:
        ensure(
            db,
            NotificationTemplate,
            {"code": code, "audience": audience},
            {
                "name": code.replace(".", " ").replace("_", " ").title(),
                "category": category,
                "channels": list(channels),
                "title_template": title,
                "body_template": body,
            },
        )
    for city, areas in data.SERVICE_AREAS.items():
        for area in areas:
            ensure(db, ServiceArea, {"city": city, "area": area})
    for order, (category, text) in enumerate(data.PROMPTS):
        ensure(db, DesignPrompt, {"text": text}, {"category": category, "sort_order": order})
    for alert_type, threshold, window in data.AI_RULES:
        ensure(
            db,
            AiAlertRule,
            {"alert_type": alert_type},
            {"threshold": threshold, "window_minutes": window, "channels": ["in_app", "email"]},
        )
    for audience, items in data.FAQS.items():
        for order, (category, question, answer) in enumerate(items):
            ensure(
                db,
                Faq,
                {"audience": audience, "question": question},
                {"category": category, "answer": answer, "sort_order": order},
            )
    for slug, (title, body) in data.PAGES.items():
        ensure(db, ContentPage, {"slug": slug}, {"title": title, "body": body})


def seed(db: Session) -> str | None:
    seed_access(db)
    email = seed_admin(db)
    seed_catalogue(db)
    seed_content(db)
    db.commit()
    return email


if __name__ == "__main__":
    database.get_engine()
    with database.SessionLocal() as session:
        created = seed(session)
    print("Seed complete." + (f" Super Admin created: {created}" if created else ""))
