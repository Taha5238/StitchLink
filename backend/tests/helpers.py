"""Drive the public API the way the apps do."""

import io
import itertools
import json
import random
import re
import uuid
from datetime import date

from PIL import Image

from app.integrations import messaging
from app.integrations.payments import MockGateway
from app.utils.dates import local_today

PASSWORD = "Test-Pass-2026"
_numbers = itertools.count(3000000)


def photo(width: int = 640, height: int = 960, fmt: str = "JPEG") -> bytes:
    noise = random.Random(width * height).randbytes(width // 8 * (height // 8) * 3)
    image = Image.frombytes("RGB", (width // 8, height // 8), noise).resize((width, height), Image.NEAREST)
    out = io.BytesIO()
    image.save(out, fmt)
    return out.getvalue()


def last_code(destination: str) -> str:
    for sent in reversed(messaging.outbox):
        if sent.to == destination and (found := re.search(r"code is (\d+)", sent.body)):
            return found.group(1)
    raise AssertionError(f"no code was sent to {destination}")


class Actor:
    def __init__(self, client, tokens: dict | None = None, phone: str = ""):
        self.client, self.tokens, self.phone = client, tokens, phone
        self.id = tokens["user"]["id"] if tokens else None

    def request(self, method: str, url: str, *, status: int | None = None, **kwargs):
        headers = kwargs.pop("headers", {})
        if self.tokens:
            headers["Authorization"] = f"Bearer {self.tokens['access_token']}"
        response = self.client.request(method, f"/api/v1{url}", headers=headers, **kwargs)
        expected = (status,) if status else (200, 201, 202)
        assert response.status_code in expected, f"{method} {url} -> {response.status_code}: {response.text}"
        if "json" in response.headers.get("content-type", ""):
            body = response.json()
            if "error" in body:
                return body["error"]
            return body if "meta" in body else body.get("data", body)
        return response

    def get(self, url, **kw):
        return self.request("GET", url, **kw)

    def post(self, url, json=None, **kw):
        return self.request("POST", url, json=json, **kw)

    def put(self, url, json=None, **kw):
        return self.request("PUT", url, json=json, **kw)

    def patch(self, url, json=None, **kw):
        return self.request("PATCH", url, json=json, **kw)

    def delete(self, url, **kw):
        return self.request("DELETE", url, **kw)

    def upload(self, purpose: str, data: bytes | None = None, name: str = "photo.jpg") -> str:
        return self.request(
            "POST", "/files", data={"purpose": purpose}, files={"file": (name, data or photo(), "image/jpeg")}
        )["id"]


class World:
    """Factory for verified accounts and orders."""

    def __init__(self, client, db):
        self.client, self.db = client, db
        self.guest = Actor(client)
        self._admin = None

    @property
    def admin(self) -> Actor:
        if self._admin is None:
            result = self.guest.post(
                "/auth/login",
                {"account_type": "admin", "identifier": "admin@example.com", "password": "DevAdmin-Pass-2026"},
            )
            self._admin = Actor(self.client, result["tokens"])
        return self._admin

    def register(self, kind: str, name: str = "Ayesha Khan") -> Actor:
        phone = f"+92300{next(_numbers)}"
        self.guest.post(
            "/auth/register",
            {"account_type": kind, "full_name": name, "phone": phone, "password": PASSWORD, "accept_terms": True},
        )
        tokens = self.guest.post(
            "/auth/verify", {"account_type": kind, "identifier": phone, "code": last_code(phone)}
        )
        return Actor(self.client, tokens, phone)

    # ------------------------------------------------------------ catalogue lookups

    def service(self, name: str) -> dict:
        page = self.guest.get("/services", params={"q": name, "page_size": 100})
        return next(s for s in page["data"] if s["name"] == name)

    # ------------------------------------------------------------ accounts

    def customer(self, name: str = "Ayesha Khan") -> Actor:
        actor = self.register("customer", name)
        actor.address = actor.post(
            "/customers/me/addresses",
            {
                "title": "Home",
                "recipient_name": name,
                "phone": actor.phone,
                "line1": "House 24, Block C",
                "area": "Gulberg III",
                "city": "Lahore",
                "latitude": "31.520400",
                "longitude": "74.358700",
            },
        )["id"]
        return actor

    def measurement(self, customer: Actor, service: dict, name: str = "My Fit") -> str:
        fields = service["garment_type"]["fields"]
        typical = {
            "neck": 15,
            "shoulder": 17.5,
            "chest": 40,
            "armhole": 18,
            "sleeve": 24.5,
            "length": 30,
            "waist": 34,
            "hip": 40,
            "thigh": 24,
            "trouser_length": 40,
        }
        values = {f["field"]["code"]: typical[f["field"]["code"]] for f in fields}
        return customer.post(
            "/measurements/profiles",
            {"name": name, "garment_type_id": service["garment_type_id"], "values": values},
        )["id"]

    def tailor(
        self,
        name: str = "Raza Tailors",
        services=("Shirt Stitching",),
        *,
        approve=True,
        lat="31.469700",
        capacity: int = 30,
    ) -> Actor:
        actor = self.register("tailor", name.split()[0] + " Raza")
        actor.put(
            "/workshops/me",
            {"name": name, "experience_years": 8, "description": "Professional stitching."},
        )
        actor.put(
            "/workshops/me/address",
            {
                "address": "Shop 12, Main Market",
                "city": "Lahore",
                "area": "Johar Town",
                "latitude": lat,
                "longitude": "74.272800",
            },
        )
        actor.put(
            "/workshops/me/specializations",
            {"specializations": ["mens_wear", "womens_wear", "custom_stitching", "alterations"]},
        )
        offers = []
        for service_name in services:
            service = self.service(service_name)
            offers.append(
                {
                    "service_id": service["id"],
                    "price": service["base_price"],
                    "min_days": service["min_days"],
                    "max_days": service["max_days"],
                }
            )
        actor.put("/workshops/me/services", offers)
        actor.put(
            "/workshops/me/hours",
            {"days": [{"weekday": d, "is_open": True, "opens": "00:00", "closes": "23:59"} for d in range(7)]},
        )
        actor.patch(
            "/workshops/me/settings",
            {"weekly_capacity": capacity, "daily_capacity": min(capacity, 20), "max_orders_per_day": 20},
        )
        for doc in ("cnic_front", "cnic_back"):
            actor.put(f"/tailors/me/documents/{doc}", {"file_id": actor.upload("document")})
        profile = actor.post("/tailors/me/submit")
        actor.tailor_id = profile["id"]
        actor.workshop_id = profile["workshop"]["id"]
        if approve:
            self.admin.post(f"/admin/tailors/{actor.tailor_id}/review", {"approve": True})
        return actor

    def rider(self, name: str = "Muhammad Ali", *, online: bool = True) -> Actor:
        actor = self.register("rider", name)
        actor.patch("/me/profile", {"date_of_birth": "2000-03-15"})
        suffix = actor.phone[-4:]
        actor.patch(
            "/riders/me",
            {
                "city": "Lahore",
                "address": "Gulberg",
                "cnic_number": f"35202-123{suffix}-8",
                "cnic_expiry": "2032-10-20",
                "emergency_name": "Ahmad Raza",
                "emergency_relation": "Brother",
                "emergency_phone": "+923011234567",
            },
        )
        actor.put(
            "/riders/me/vehicle",
            {
                "vehicle_type": "motorcycle",
                "brand": "Honda",
                "model": "CG 125",
                "year": 2022,
                "color": "Red",
                "registration_number": f"LEA-{suffix}",
            },
        )
        for doc in ("cnic_front", "cnic_back", "vehicle_registration"):
            actor.put(f"/riders/me/documents/{doc}", {"file_id": actor.upload("document")})
        actor.rider_id = actor.post("/riders/me/submit")["id"]
        self.admin.post(f"/admin/riders/{actor.rider_id}/review", {"approve": True})
        if online:
            actor.put("/riders/me/online", {"online": True})
            actor.post("/riders/me/location", {"latitude": "31.500000", "longitude": "74.340000"})
        return actor

    # ------------------------------------------------------------ orders

    def order_body(
        self,
        customer: Actor,
        *,
        workshop: Actor | None = None,
        payment: str = "cash_on_delivery",
        profile: str | None = None,
        service_name: str = "Shirt Stitching",
        **extra,
    ) -> dict:
        service = self.service(service_name)
        profile = profile or self.measurement(customer, service, f"Fit {uuid.uuid4().hex[:6]}")
        today: date = local_today()
        return {
            "order_type": "stitching",
            "items": [
                {
                    "service_id": service["id"],
                    "measurement_profile_id": profile,
                    "fabric_source": "customer",
                    "fabric_name": "Cotton",
                }
            ],
            "workshop_id": workshop.workshop_id if workshop else None,
            "pickup_address_id": customer.address,
            "pickup_date": today.isoformat(),
            "pickup_slot_start": "23:00",
            "pickup_slot_end": "23:30",
            "payment_method": payment,
        } | extra

    def order(self, customer: Actor, **kwargs) -> dict:
        return customer.post("/orders", self.order_body(customer, **kwargs))

    def webhook(
        self,
        payment: dict,
        *,
        status: str = "succeeded",
        amount=None,
        event: str | None = None,
        signature: str | None = None,
        expect: int = 200,
    ):
        body = json.dumps(
            {
                "event_id": event or uuid.uuid4().hex,
                "reference": payment["provider_reference"],
                "status": status,
                "amount": amount or payment["amount"],
            }
        ).encode()
        return self.guest.request(
            "POST",
            "/payments/webhook",
            content=body,
            status=expect,
            headers={"X-Signature": signature or MockGateway.sign(body), "Content-Type": "application/json"},
        )

    def ride(self, rider: Actor, task_id: str, qr_code: str, **complete) -> dict:
        """Accept (if needed) and finish a trip."""
        task = rider.get(f"/deliveries/tasks/{task_id}")
        if task["status"] == "assigned":
            rider.post(f"/deliveries/tasks/{task_id}/respond", {"accept": True})
        rider.post(f"/deliveries/tasks/{task_id}/step", {"action": "start"})
        rider.post(f"/deliveries/tasks/{task_id}/step", {"action": "arrive_origin"})
        rider.post(f"/deliveries/tasks/{task_id}/collect", {"qr_code": qr_code})
        rider.post(f"/deliveries/tasks/{task_id}/step", {"action": "head_to_destination"})
        rider.post(f"/deliveries/tasks/{task_id}/step", {"action": "arrive_destination"})
        return rider.post(f"/deliveries/tasks/{task_id}/complete", complete)

    def produce(self, tailor: Actor, order_id: str) -> None:
        tailor.post(f"/production/orders/{order_id}/start")
        for stage in ("cutting", "stitching", "finishing", "quality_inspection"):
            tailor.post(f"/production/orders/{order_id}/updates", {"stage": stage})
        items = {i["code"]: True for i in tailor.get("/production/checklist")}
        tailor.post(f"/production/orders/{order_id}/quality-check", {"items": items})
        tailor.post(f"/production/orders/{order_id}/ready")

    def tasks(self, order_id: str) -> list[dict]:
        return self.admin.get(f"/tracking/orders/{order_id}")
