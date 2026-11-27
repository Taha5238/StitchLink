"""Sample data for local development, created through the real API so every rule applies.

Accounts use the phone numbers below and the password in DEMO_PASSWORD (development only).
"""

import io
import os
from datetime import timedelta

from PIL import Image

DEMO_PASSWORD = "Demo-Pass-2026"
TAILORS = [
    ("+923110000001", "Ahmed Raza", "Raza Tailors", "Johar Town", "31.469700", "74.272800"),
    ("+923110000002", "Bilal Ahmed", "Classic Tailors", "Gulberg III", "31.520400", "74.358700"),
    ("+923110000003", "Hina Tariq", "Noor Boutique", "Model Town", "31.483500", "74.325600"),
]
CUSTOMERS = [("+923120000001", "Ayesha Khan"), ("+923120000002", "Usman Ali"), ("+923120000003", "Sara Malik")]
RIDERS = [("+923130000001", "Muhammad Ali", "LEA-4587"), ("+923130000002", "Fahad Khan", "LXR-7890")]


def _image(color: tuple) -> bytes:
    out = io.BytesIO()
    Image.new("RGB", (640, 640), color).save(out, "JPEG")
    return out.getvalue()


def create() -> None:
    from fastapi.testclient import TestClient

    from app.core import database
    from app.core.config import get_settings
    from app.core.security import hash_password
    from app.main import app
    from app.modules.users.models import AccountType, User, UserStatus
    from app.modules.users.service import create_profile
    from app.utils.dates import local_today

    if get_settings().is_production:
        raise SystemExit("Demo data is not allowed in production.")
    with database.SessionLocal() as db:
        if db.query(User).filter_by(phone=CUSTOMERS[0][0]).first():
            return
        for kind, rows in (("tailor", TAILORS), ("customer", CUSTOMERS), ("rider", RIDERS)):
            for phone, name, *_ in rows:
                user = User(
                    account_type=AccountType(kind),
                    status=UserStatus.ACTIVE,
                    full_name=name,
                    phone=phone,
                    password_hash=hash_password(DEMO_PASSWORD),
                )
                db.add(user)
                db.flush()
                create_profile(db, user)
        db.commit()

    client = TestClient(app)

    def login(kind: str, identifier: str, password: str = DEMO_PASSWORD):
        response = client.post(
            "/api/v1/auth/login", json={"account_type": kind, "identifier": identifier, "password": password}
        )
        token = response.json()["data"]["tokens"]["access_token"]

        def call(method: str, url: str, **kwargs):
            result = client.request(
                method, f"/api/v1{url}", headers={"Authorization": f"Bearer {token}"}, **kwargs
            )
            result.raise_for_status()
            body = result.json()
            return body.get("data", body)

        return call

    def upload(call, purpose: str, color=(122, 13, 44)) -> str:
        return call(
            "POST", "/files", data={"purpose": purpose}, files={"file": ("demo.jpg", _image(color), "image/jpeg")}
        )["id"]

    admin = login(
        "admin",
        os.environ.get("SEED_ADMIN_EMAIL", "admin@example.com"),
        os.environ.get("SEED_ADMIN_PASSWORD", "DevAdmin-Pass-2026"),
    )
    services = client.get("/api/v1/services", params={"page_size": 100}).json()["data"]

    workshops = []
    for phone, _name, shop, area, lat, lng in TAILORS:
        call = login("tailor", phone)
        call(
            "PUT",
            "/workshops/me",
            json={"name": shop, "experience_years": 8, "description": "Custom stitching and alterations."},
        )
        call(
            "PUT",
            "/workshops/me/address",
            json={
                "address": f"Main Market, {area}",
                "city": "Lahore",
                "area": area,
                "latitude": lat,
                "longitude": lng,
            },
        )
        call(
            "PUT",
            "/workshops/me/specializations",
            json={
                "specializations": ["mens_wear", "womens_wear", "formal_wear", "custom_stitching", "alterations"]
            },
        )
        call(
            "PUT",
            "/workshops/me/services",
            json=[
                {
                    "service_id": s["id"],
                    "price": s["base_price"],
                    "min_days": s["min_days"],
                    "max_days": s["max_days"],
                }
                for s in services
            ],
        )
        call(
            "PUT",
            "/workshops/me/hours",
            json={
                "days": [
                    {"weekday": d, "is_open": d < 6, **({"opens": "10:00", "closes": "19:00"} if d < 6 else {})}
                    for d in range(7)
                ]
            },
        )
        for doc in ("cnic_front", "cnic_back"):
            call("PUT", f"/tailors/me/documents/{doc}", json={"file_id": upload(call, "document")})
        profile = call("POST", "/tailors/me/submit")
        admin("POST", f"/admin/tailors/{profile['id']}/review", json={"approve": True})
        workshops.append((profile["workshop"]["id"], call))

    for index, (phone, _name, plate) in enumerate(RIDERS):
        call = login("rider", phone)
        call("PATCH", "/me/profile", json={"date_of_birth": "1998-03-15"})
        call(
            "PATCH",
            "/riders/me",
            json={
                "city": "Lahore",
                "address": "Gulberg III",
                "cnic_number": f"35202-123456{index}-8",
                "cnic_expiry": "2032-10-20",
                "emergency_name": "Ahmad Raza",
                "emergency_relation": "Brother",
                "emergency_phone": "+923011234567",
            },
        )
        call(
            "PUT",
            "/riders/me/vehicle",
            json={
                "vehicle_type": "motorcycle",
                "brand": "Honda",
                "model": "CG 125",
                "year": 2022,
                "color": "Red",
                "registration_number": plate,
            },
        )
        for doc in ("cnic_front", "cnic_back", "vehicle_registration"):
            call("PUT", f"/riders/me/documents/{doc}", json={"file_id": upload(call, "document")})
        profile = call("POST", "/riders/me/submit")
        admin("POST", f"/admin/riders/{profile['id']}/review", json={"approve": True})
        call("PUT", "/riders/me/online", json={"online": True})
        call("POST", "/riders/me/location", json={"latitude": "31.500000", "longitude": "74.340000"})

    today = local_today()
    names = ["Shirt Stitching", "Kurta Stitching", "3 Piece Suit Stitching"]
    for index, (phone, name) in enumerate(CUSTOMERS):
        call = login("customer", phone)
        address = call(
            "POST",
            "/customers/me/addresses",
            json={
                "title": "Home",
                "recipient_name": name,
                "phone": phone,
                "line1": f"House {24 + index}, Block C",
                "area": "Gulberg III",
                "city": "Lahore",
                "latitude": "31.516000",
                "longitude": "74.351000",
            },
        )
        service = next(s for s in services if s["name"] == names[index])
        values = {
            f["field"]["code"]: {
                "neck": 15,
                "shoulder": 17.5,
                "chest": 40,
                "armhole": 18,
                "sleeve": 24,
                "length": 30,
                "waist": 34,
                "hip": 40,
                "thigh": 24,
                "trouser_length": 40,
            }[f["field"]["code"]]
            for f in service["garment_type"]["fields"]
        }
        measurement = call(
            "POST",
            "/measurements/profiles",
            json={"name": "My Fit", "garment_type_id": service["garment_type_id"], "values": values},
        )
        call(
            "POST",
            "/orders",
            json={
                "order_type": "stitching",
                "items": [
                    {
                        "service_id": service["id"],
                        "measurement_profile_id": measurement["id"],
                        "fabric_source": "customer",
                        "fabric_name": "Cotton",
                    }
                ],
                "workshop_id": workshops[index][0],
                "pickup_address_id": address["id"],
                "pickup_date": (today + timedelta(days=1)).isoformat(),
                "pickup_slot_start": "11:00",
                "pickup_slot_end": "13:00",
                "payment_method": "cash_on_delivery",
            },
        )
    print("Demo data created. Password for demo phone numbers is DEMO_PASSWORD in scripts/demo.py.")
