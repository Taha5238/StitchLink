"""Development only: drive demo orders to later stages through the public API of a running server,
so the apps have real data for tracking, fitting, delivery and review screens.

    python scripts/scenario.py [--api http://localhost:8010/api/v1]

Creates two orders for the first demo customer and prints them as JSON: one being stitched
("in_production") and one handed to the customer ("delivered"). Needs `scripts/dev.py --demo`.
"""

import argparse
import json
import sys
from datetime import date
from pathlib import Path

import httpx

sys.path.insert(0, str(Path(__file__).resolve().parent))
from demo import CUSTOMERS, DEMO_PASSWORD, RIDERS, TAILORS  # noqa: E402


class Account:
    def __init__(self, api: str, kind: str, phone: str):
        self.client = httpx.Client(base_url=api, timeout=30)
        data = self(
            "POST", "/auth/login", json={"account_type": kind, "identifier": phone, "password": DEMO_PASSWORD}
        )
        self.client.headers["Authorization"] = f"Bearer {data['tokens']['access_token']}"

    def __call__(self, method: str, path: str, **kwargs):
        response = self.client.request(method, path, **kwargs)
        if response.status_code >= 300:
            raise SystemExit(f"{method} {path} -> {response.status_code}: {response.text[:400]}")
        return response.json()["data"]


def new_order(customer: Account, workshop_id: str) -> dict:
    service = next(
        s for s in customer("GET", "/services?order_type=stitching&page_size=100") if "Shirt" in s["name"]
    )
    profile = next(
        p for p in customer("GET", "/measurements/profiles") if p["garment_type_id"] == service["garment_type_id"]
    )
    address = customer("GET", "/customers/me/addresses")[0]
    return customer(
        "POST",
        "/orders",
        json={
            "order_type": "stitching",
            "items": [
                {"service_id": service["id"], "measurement_profile_id": profile["id"], "fabric_source": "customer"}
            ],
            "workshop_id": workshop_id,
            "pickup_address_id": address["id"],
            "pickup_date": date.today().isoformat(),  # today only needs riders to be online
            "pickup_slot_start": "11:00",
            "pickup_slot_end": "13:00",
            "payment_method": "cash_on_delivery",
        },
    )


def ride(
    riders: list[Account], customer: Account, tailor: Account, order_id: str, kind: str, cash: bool = False
) -> None:
    """The assigned rider takes the open leg from acceptance to completion."""
    for rider in riders:
        tasks = rider("GET", "/deliveries/tasks?scope=requests&page_size=100")
        task = next(
            (t for t in tasks if t["order_id"] == order_id and t["kind"] == kind and t["status"] == "assigned"),
            None,
        )
        if task:
            break
    else:
        raise SystemExit(f"No rider was offered the {kind} leg. Are the demo riders online?")
    base = f"/deliveries/tasks/{task['id']}"
    rider("POST", f"{base}/respond", json={"accept": True})
    for action in ("start", "arrive_origin"):
        rider("POST", f"{base}/step", json={"action": action, "latitude": "31.505000", "longitude": "74.345000"})
    # Whoever hands the parcel over shows its code.
    holder = customer if kind == "pickup" else tailor
    qr = holder("GET", f"/orders/{order_id}")["pickup_qr_code"]
    rider("POST", f"{base}/collect", json={"qr_code": qr})
    for action in ("head_to_destination", "arrive_destination"):
        rider("POST", f"{base}/step", json={"action": action, "latitude": "31.515000", "longitude": "74.352000"})
    rider("POST", "/riders/me/location", json={"latitude": "31.515500", "longitude": "74.351500"})
    otp = customer("GET", f"/orders/{order_id}")["delivery_otp"] if kind == "delivery" else None
    rider("POST", f"{base}/complete", json={"otp": otp, "cash_collected": cash})


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--api", default="http://localhost:8010/api/v1")
    api = parser.parse_args().api
    customer = Account(api, "customer", CUSTOMERS[0][0])
    tailors = [Account(api, "tailor", row[0]) for row in TAILORS]
    riders = [Account(api, "rider", row[0]) for row in RIDERS]
    for rider in riders:
        rider("PUT", "/riders/me/online", json={"online": True})
        # Only riders with a recent position are offered trips.
        rider("POST", "/riders/me/location", json={"latitude": "31.505000", "longitude": "74.345000"})
    workshop = tailors[1]("GET", "/workshops/me")["id"]
    result = {}
    for stage in ("in_production", "delivered"):
        order = new_order(customer, workshop)
        order_id = order["id"]
        # A busy workshop passes the order on, so ask who was offered it.
        offered = [t for t in tailors if any(r["id"] == order_id for r in t("GET", "/assignments/requests"))]
        if not offered:
            status = customer("GET", f"/orders/{order_id}")["status"]
            raise SystemExit(f"No demo workshop was offered the order (status {status}). Check their capacity.")
        tailor = offered[0]
        tailor("POST", f"/assignments/orders/{order_id}/accept")
        ride(riders, customer, tailor, order_id, "pickup")
        if tailor("GET", f"/orders/{order_id}")["status"] == "assigned":
            tailor("POST", f"/orders/{order_id}/received")
        tailor("POST", f"/production/orders/{order_id}/start")
        tailor(
            "POST", f"/production/orders/{order_id}/updates", json={"stage": "stitching", "note": "On the machine"}
        )
        if stage == "delivered":
            items = {row["code"]: True for row in tailor("GET", "/production/checklist")}
            tailor("POST", f"/production/orders/{order_id}/quality-check", json={"items": items})
            tailor("POST", f"/production/orders/{order_id}/ready")
            ride(riders, customer, tailor, order_id, "delivery", cash=True)
        result[stage] = {"id": order_id, "status": customer("GET", f"/orders/{order_id}")["status"]}
    print(json.dumps(result))


if __name__ == "__main__":
    main()
