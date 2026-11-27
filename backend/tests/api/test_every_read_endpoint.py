"""Call every GET operation against real data: no endpoint may answer with a server error."""

import re

from app.main import app
from app.utils.dates import local_today


def test_no_get_endpoint_fails(world):
    rider = world.rider()
    tailor = world.tailor()
    customer = world.customer()
    order = world.order(customer, workshop=tailor)
    tailor.post(f"/assignments/orders/{order['id']}/accept")
    qr = customer.get(f"/orders/{order['id']}")["pickup_qr_code"]
    pickup = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    world.ride(rider, pickup["id"], qr)
    world.produce(tailor, order["id"])
    delivery = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    shop_qr = tailor.get(f"/orders/{order['id']}")["pickup_qr_code"]
    otp = customer.get(f"/orders/{order['id']}")["delivery_otp"]
    rider.post(f"/deliveries/tasks/{delivery['id']}/respond", {"accept": True})
    for action in ("start", "arrive_origin"):
        rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": action})
    rider.post(f"/deliveries/tasks/{delivery['id']}/collect", {"qr_code": shop_qr})
    rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": "arrive_destination"})
    rider.post(f"/deliveries/tasks/{delivery['id']}/complete", {"otp": otp, "cash_collected": True})
    customer.post(f"/orders/{order['id']}/confirm-delivery")
    customer.post("/reviews", {"order_id": order["id"], "rating": 5})
    customer.post("/reviews", {"order_id": order["id"], "rating": 4, "target": "rider"})
    ticket = customer.post(
        "/support/tickets", {"category": "order", "subject": "Question", "description": "Where is my receipt?"}
    )
    chat = customer.post("/ai/consultation/messages", {"message": "A formal shirt for a wedding"})
    admin = world.admin
    admin.get("/admin/assignments/orders/" + order["id"] + "/recommendations")

    def first(actor, url, **params):
        result = actor.get(url, params=params)
        rows = result["data"] if isinstance(result, dict) and "data" in result else result
        return rows[0] if rows else None

    ids = {
        "order_id": order["id"],
        "workshop_id": tailor.workshop_id,
        "tailor_id": tailor.tailor_id,
        "rider_id": rider.rider_id,
        "customer_id": first(admin, "/admin/customers")["id"],
        "task_id": delivery["id"],
        "ticket_id": ticket["id"],
        "conversation_id": chat["conversation"]["id"],
        "design_id": chat["message"]["designs"][0]["id"],
        "profile_id": first(customer, "/measurements/profiles")["id"],
        "notification_id": first(customer, "/notifications")["id"],
        "review_id": first(customer, "/reviews/mine")["id"],
        "request_id": first(admin, "/admin/ai/requests")["id"],
        "user_id": tailor.id,
        "section": "business",
        "slug": "terms",
        "key": "orders",
        "withdrawal_id": None,
    }
    special = {
        "/admin/users/{user_id}": admin.get("/auth/me")["id"],
        "/messages/contacts/{order_id}": order["id"],
        "/messages/conversations/{conversation_id}": None,  # chat conversation, covered elsewhere
    }
    crud_ids = {}
    today = local_today().isoformat()
    query = {
        "start": today,
        "end": today,
        "audience": "customer",
        "audiences": "customer",
        "q": "SL",
        "order_type": "stitching",
        "first": 1,
        "second": 1,
    }
    schema = app.openapi()
    actors = [admin, customer, tailor, rider]
    failures, skipped, checked = [], [], 0
    for path, operations in schema["paths"].items():
        operation = operations.get("get")
        if not operation or not path.startswith("/api/v1"):
            continue
        short = path.removeprefix("/api/v1")
        url = short
        for name in re.findall(r"{(\w+)}", short):
            value = ids.get(name)
            if short in special:
                value = special[short]
            if name == "item_id":
                base = short.split("/{item_id}")[0]
                if base not in crud_ids:
                    row = first(admin, base)
                    crud_ids[base] = row["id"] if row else None
                value = crud_ids[base]
            if value is None:
                url = None
                break
            url = url.replace("{" + name + "}", str(value))
        if url is None:
            skipped.append(short)
            continue
        params = {
            p["name"]: query[p["name"]]
            for p in operation.get("parameters", [])
            if p["in"] == "query" and p.get("required") and p["name"] in query
        }
        if "/reports/" in short:
            params |= {"start": today, "end": today}
        statuses = []
        for actor in actors:
            response = actor.client.get(
                f"/api/v1{url}",
                params=params,
                headers={"Authorization": f"Bearer {actor.tokens['access_token']}"},
            )
            statuses.append(response.status_code)
            if response.status_code >= 500:
                failures.append(f"{short}: {response.status_code} {response.text[:200]}")
            if response.status_code < 400:
                checked += 1
                break
        else:
            skipped.append(f"{short} {statuses}")
    print(f"\nchecked={checked} skipped={len(skipped)}")
    for item in skipped:
        print("  skipped", item)
    assert not failures, "\n".join(failures)
    assert checked > 130


def test_every_report_exports_in_every_format(world):
    customer, tailor = world.customer(), world.tailor()
    world.order(customer, workshop=tailor)
    today = local_today().isoformat()
    signature = {"pdf": b"%PDF", "xlsx": b"PK", "csv": b"\xef\xbb\xbf"}
    for report in world.admin.get("/admin/reports"):
        for fmt, magic in signature.items():
            response = world.admin.get(
                f"/admin/reports/{report['key']}/export",
                params={"start": today, "end": today, "format": fmt},
            )
            assert response.content.startswith(magic), (report["key"], fmt)
