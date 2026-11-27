"""Assignment rules, order validation, deadlines, fittings, revisions, chat, realtime and notifications."""

from datetime import timedelta

from app.core.database import utcnow
from app.integrations import messaging
from app.modules.assignments import engine
from app.modules.assignments.models import Assignment
from app.modules.deadlines import service as deadlines
from app.modules.notifications import service as notifications
from app.modules.notifications.models import NotificationDelivery
from app.modules.orders import service as orders
from app.modules.orders.models import Order
from app.utils.dates import local_today


def test_capacity_and_eligibility_cannot_be_bypassed(world):
    tiny = world.tailor("Tiny Shop", capacity=1)
    customer = world.customer()
    first = world.order(customer, workshop=tiny)
    assert first["status"] == "awaiting_acceptance"
    second = world.order(customer, workshop=tiny)
    assert second["status"] == "placed"  # full, and nobody else is eligible
    error = world.admin.post(
        "/admin/assignments/tailor",
        {"order_id": second["id"], "workshop_id": tiny.workshop_id, "reason": "force it"},
        status=409,
    )
    assert error["code"] == "not_eligible" and "At full capacity" in error["details"]
    candidates = world.admin.get(f"/admin/assignments/orders/{second['id']}/recommendations")
    assert candidates[0]["eligible"] is False and candidates[0]["score"] > 0


def test_closed_workshops_are_not_offered_work(world):
    tailor = world.tailor()
    today = local_today()
    tailor.post(
        "/workshops/me/closures",
        {
            "kind": "temporary",
            "title": "Maintenance",
            "start_date": today.isoformat(),
            "end_date": (today + timedelta(days=60)).isoformat(),
        },
    )
    order = world.order(world.customer(), workshop=tailor)
    assert order["status"] == "placed"
    days = tailor.get(
        "/workshops/me/calendar",
        params={"start": today.isoformat(), "end": (today + timedelta(days=3)).isoformat()},
    )
    assert {d["status"] for d in days} == {"closed"}


def test_offer_expiry_moves_on_and_auto_accept(world, db):
    slow = world.tailor("Slow Shop", lat="31.520000")
    quick = world.tailor("Quick Shop", lat="31.400000")
    quick.patch("/workshops/me/settings", {"auto_accept": True})
    order = world.order(world.customer(), workshop=slow)
    assignment = db.query(Assignment).filter_by(order_id=order["id"]).one()
    assignment.expires_at = utcnow() - timedelta(minutes=1)
    db.commit()
    assert engine.expire_offers(db) == 1
    current = world.admin.get(f"/admin/orders/{order['id']}")
    assert current["workshop_id"] == quick.workshop_id and current["status"] == "assigned"
    slow.post(f"/assignments/orders/{order['id']}/accept", status=404)


def test_order_validation_quote_and_idempotency(world):
    tailor = world.tailor()
    customer = world.customer()
    body = world.order_body(customer, workshop=tailor, urgency="express", coupon_code="SAVE10")
    customer.post("/orders/quote", body, status=422)  # unknown coupon
    world.admin.post("/admin/catalog/coupons", {"code": "SAVE10", "kind": "percent", "value": "10"})
    quote = customer.post("/orders/quote", body)
    assert (quote["subtotal"], quote["urgency_fee"], quote["discount"], quote["total"]) == (
        "2200.00",
        "500.00",
        "270.00",
        "2580.00",
    )
    too_soon = body | {"due_date": local_today().isoformat()}
    assert customer.post("/orders", too_soon, status=422)["code"] == "deadline_too_soon"
    no_measurements = body | {"items": [body["items"][0] | {"measurement_profile_id": None}]}
    assert customer.post("/orders", no_measurements, status=422)["code"] == "measurements_required"
    unavailable = world.order_body(customer, workshop=tailor, service_name="Coat Stitching")
    assert customer.post("/orders", unavailable, status=422)["code"] == "service_not_offered"
    headers = {"Idempotency-Key": "order-key-1"}
    body["pickup_date"] = local_today().isoformat()
    first = customer.post("/orders", body, headers=headers)
    again = customer.post("/orders", body, headers=headers)
    assert first["id"] == again["id"] and customer.get("/orders")["meta"]["total"] == 1
    customer.post("/orders/quote", body, status=422)  # coupon already used
    alteration = world.order_body(customer, workshop=tailor, order_type="alteration")
    customer.post("/orders", alteration, status=422)  # a stitching service in an alteration order


def test_payment_webhook_security(world):
    customer, tailor = world.customer(), world.tailor()
    order = world.order(customer, workshop=tailor, payment="card")
    payment = customer.post(f"/payments/orders/{order['id']}/pay", {}, headers={"Idempotency-Key": "k-000001"})
    assert world.webhook(payment, signature="forged", expect=401)["code"] == "bad_signature"
    assert world.webhook(payment, amount="1.00")["message"] == "failed"
    assert customer.get(f"/orders/{order['id']}")["payment_status"] == "failed"
    assert tailor.get("/assignments/requests") == []
    retry = customer.post(f"/payments/orders/{order['id']}/pay", {}, headers={"Idempotency-Key": "k-000002"})
    assert world.webhook(retry)["message"] == "paid"
    customer.post(f"/payments/orders/{order['id']}/pay", {}, headers={"Idempotency-Key": "k-000003"}, status=409)


def test_deadline_scan_extension_and_auto_complete(world, db):
    customer, tailor = world.customer(), world.tailor()
    order = world.order(customer, workshop=tailor)
    tailor.post(f"/assignments/orders/{order['id']}/accept")
    row = db.get(Order, order["id"])
    row.created_at, row.due_date = utcnow() - timedelta(days=10), local_today() - timedelta(days=1)
    db.commit()
    counts = deadlines.scan(db)
    assert counts["high"] == 1 and counts["created"] >= 2
    assert deadlines.scan(db)["created"] == 0  # alerts are not duplicated
    delayed = world.admin.get("/admin/deadlines/orders", params={"view": "delayed"})
    assert delayed[0]["risk_score"] == 100
    request = tailor.post(
        "/deadlines/extensions",
        {
            "order_id": order["id"],
            "requested_due": (local_today() + timedelta(days=5)).isoformat(),
            "reason": "Material delay",
        },
    )
    world.admin.post(f"/admin/deadlines/extensions/{request['id']}", {"approve": True})
    db.expire_all()  # the API changed these rows in another session
    assert deadlines.scan(db)["resolved"] >= 1

    row = db.get(Order, order["id"], populate_existing=True)
    row.status, row.delivered_at = "delivered", utcnow() - timedelta(hours=72)
    db.commit()
    assert orders.auto_complete(db) == 1


def test_fitting_revision_and_issue(world, db):
    customer, tailor = world.customer(), world.tailor()
    order = world.order(customer, workshop=tailor, pickup_method="self")
    tailor.post(f"/assignments/orders/{order['id']}/accept")
    tailor.post(f"/orders/{order['id']}/received")
    tailor.post(f"/production/orders/{order['id']}/start")
    when = (utcnow() + timedelta(days=1)).replace(hour=7, minute=0, second=0, microsecond=0).isoformat()
    fitting = customer.post(f"/orders/{order['id']}/fittings", {"starts_at": when})
    customer.post(f"/orders/{order['id']}/fittings", {"starts_at": when}, status=409)
    customer.post(f"/orders/{order['id']}/fittings/{fitting['id']}/feedback", {"rating": 5}, status=409)
    customer.post(f"/orders/{order['id']}/fittings/{fitting['id']}/cancel", {"reason": "Busy"})
    revision = customer.post(
        f"/orders/{order['id']}/revisions",
        {
            "changes": ["length", "sleeves"],
            "details": "Shorten by 1.5 inches",
            "photo_ids": [customer.upload("issue")],
        },
    )
    for action in ("approve", "start", "ready", "complete"):
        result = tailor.post(f"/orders/{order['id']}/revisions/{revision['id']}", {"action": action})
    assert result["status"] == "completed" and result["photo_ids"]
    issue = customer.post(
        f"/orders/{order['id']}/issues",
        {"issue_type": "Poor finishing quality", "description": "Loose threads on the cuff."},
    )
    world.admin.post(f"/admin/orders/issues/{issue['id']}", {"action": "resolve", "note": "Tailor will fix"})


def test_chat_and_realtime_events(world):
    customer, tailor, stranger = world.customer(), world.tailor(), world.customer("Other Person")
    order = world.order(customer, workshop=tailor)
    # Chat opens only after the tailor accepts.
    body = {"order_id": order["id"], "user_id": tailor.id}
    customer.post("/messages/conversations", body, status=403)
    tailor.post(f"/assignments/orders/{order['id']}/accept")
    stranger.post("/messages/conversations", body, status=403)
    conversation = customer.post("/messages/conversations", body)
    stranger.get(f"/messages/conversations/{conversation['id']}", status=404)

    with world.client.websocket_connect("/api/v1/ws") as socket:
        socket.send_json({"type": "auth", "token": tailor.tokens["access_token"]})
        assert socket.receive_json()["event"] == "ready"
        socket.send_json({"type": "subscribe", "order_id": order["id"]})
        assert socket.receive_json()["event"] == "subscribed"
        customer.post(f"/messages/conversations/{conversation['id']}", {"body": "Assalamualaikum"})
        event = socket.receive_json()
        assert event["event"] == "chat.message" and event["data"]["body"] == "Assalamualaikum"
        socket.send_json({"type": "nonsense"})
        assert socket.receive_json()["event"] == "error"

    assert tailor.get("/messages/conversations")[0]["unread"] == 1
    tailor.post(f"/messages/conversations/{conversation['id']}/read")
    assert tailor.get("/messages/conversations")[0]["unread"] == 0


def test_websocket_rejects_bad_tokens_and_foreign_orders(world):
    customer, tailor, stranger = world.customer(), world.tailor(), world.customer("Other Person")
    order = world.order(customer, workshop=tailor)
    with world.client.websocket_connect("/api/v1/ws") as socket:
        socket.send_json({"type": "auth", "token": "garbage"})
        assert socket.receive()["code"] == 4401
    with world.client.websocket_connect("/api/v1/ws") as socket:
        socket.send_json({"type": "auth", "token": stranger.tokens["access_token"]})
        socket.receive_json()
        socket.send_json({"type": "subscribe", "order_id": order["id"]})
        assert socket.receive_json()["data"]["code"] == "forbidden"


def test_notifications_preferences_and_retry(world, db, monkeypatch):
    customer, tailor = world.customer(), world.tailor()
    customer.put("/notifications/preferences", {"preferences": {"payments": False}}, status=422)
    customer.put("/notifications/preferences", {"preferences": {"orders": False}})
    world.order(customer, workshop=tailor)
    assert customer.get("/notifications")["meta"]["total"] == 0
    assert tailor.get("/notifications/counts")["unread"] >= 1

    def broken(*_):
        raise messaging.DeliveryError("down")

    monkeypatch.setattr(messaging, "send_email", broken)
    other = world.customer("Third Person")
    # Admins are told about new tickets by email, which is failing right now.
    other.post("/support/tickets", {"category": "order", "subject": "Help", "description": "Please call me."})
    failed = db.query(NotificationDelivery).filter(NotificationDelivery.error == "down").all()
    assert failed and all(d.status == "pending" and d.next_attempt_at for d in failed)
    monkeypatch.undo()
    for delivery in failed:
        delivery.next_attempt_at = utcnow() - timedelta(seconds=1)
    db.commit()
    assert notifications.deliver_pending(db) >= len(failed)


def test_campaign_reaches_audience(world):
    customer = world.customer()
    result = world.admin.post(
        "/admin/notifications/campaigns",
        {
            "name": "Winter",
            "title": "New winter designs",
            "body": "Explore now.",
            "audiences": ["customer"],
            "channels": ["in_app"],
            "send_now": True,
        },
    )
    assert result["status"] == "sent" and result["recipient_count"] == 1
    assert customer.get("/notifications")["data"][0]["title"] == "New winter designs"


def test_maintenance_mode_pauses_mobile_apps_only(world):
    customer = world.customer()
    world.admin.put("/admin/settings/app_config", {"maintenance_mode": True})
    assert customer.get("/customers/me", headers={"X-App": "customer"}, status=503)["code"] == "maintenance"
    customer.get("/platform/config", headers={"X-App": "customer"})
    world.admin.get("/admin/customers")


def test_settings_validation(world):
    admin = world.admin
    admin.put("/admin/settings/commission", {"percentage": "150"}, status=422)
    admin.put("/admin/settings/pricing", {"pickup_fee": "-5"}, status=422)
    admin.put("/admin/settings/pricing", {"unknown": 1}, status=422)
    admin.put("/admin/assignments/config", {"tailor_weights": {"distance": 1}}, status=422)
    assert admin.put("/admin/settings/commission", {"model": "tiered"})["model"] == "tiered"
