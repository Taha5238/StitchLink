"""The complete workflow from the brief, plus failure paths, across all four account types."""

from decimal import Decimal

from app.integrations import messaging


def test_order_to_review_and_settlement(world):
    rider = world.rider()
    tailor = world.tailor()
    customer = world.customer()

    # Customer creates an order paid online; nothing is assigned until payment is confirmed.
    order = world.order(customer, workshop=tailor, payment="jazzcash")
    assert order["status"] == "placed"
    assert Decimal(order["total"]) == Decimal("2350.00")  # 2200 stitching + 150 pickup
    payment = customer.post(f"/payments/orders/{order['id']}/pay", {}, headers={"Idempotency-Key": "pay-key-0001"})
    again = customer.post(f"/payments/orders/{order['id']}/pay", {}, headers={"Idempotency-Key": "pay-key-0001"})
    assert again["id"] == payment["id"]
    assert tailor.get("/assignments/requests") == []
    assert world.webhook(payment, event="evt-1")["message"] == "paid"
    assert world.webhook(payment, event="evt-1")["message"] == "duplicate"

    # Tailor receives and accepts the request.
    requests = tailor.get("/assignments/requests")
    assert [r["code"] for r in requests] == [order["code"]]
    hidden = tailor.get(f"/orders/{order['id']}")
    assert hidden["pickup_address"]["line1"] == "" and hidden["customer"]["phone"] is None
    tailor.post(f"/assignments/orders/{order['id']}/accept")

    # Pickup: the rider scans the code shown by the customer.
    mine = customer.get(f"/orders/{order['id']}")
    assert mine["status"] == "assigned" and mine["pickup_qr_code"]
    pickup = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    assert pickup["origin"]["phone"] is None  # hidden until accepted
    rider.post(f"/deliveries/tasks/{pickup['id']}/respond", {"accept": True})
    rider.post(f"/deliveries/tasks/{pickup['id']}/step", {"action": "start"})
    rider.post(f"/deliveries/tasks/{pickup['id']}/step", {"action": "arrive_origin"})
    wrong = rider.post(f"/deliveries/tasks/{pickup['id']}/collect", {"qr_code": "WRONG-CODE"}, status=422)
    assert wrong["code"] == "qr_mismatch"
    rider.post(f"/deliveries/tasks/{pickup['id']}/collect", {"qr_code": mine["pickup_qr_code"]})
    rider.post(f"/deliveries/tasks/{pickup['id']}/step", {"action": "arrive_destination"})
    rider.post(f"/deliveries/tasks/{pickup['id']}/complete", {})
    assert customer.get(f"/orders/{order['id']}")["status"] == "at_workshop"

    # Production, quality gate, ready.
    tailor.post(f"/production/orders/{order['id']}/ready", status=409)
    world.produce(tailor, order["id"])
    ready = tailor.get(f"/orders/{order['id']}")
    assert ready["status"] == "ready" and ready["progress"] == 100

    # Delivery leg: rider assigned automatically, QR from the workshop, OTP from the customer.
    delivery = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    assert delivery["kind"] == "delivery"
    shop_qr = tailor.get(f"/orders/{order['id']}")["pickup_qr_code"]
    rider.post(f"/deliveries/tasks/{delivery['id']}/respond", {"accept": True})
    rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": "start"})
    rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": "arrive_origin"})
    rider.post(f"/deliveries/tasks/{delivery['id']}/collect", {"qr_code": shop_qr})
    otp = customer.get(f"/orders/{order['id']}")["delivery_otp"]
    assert len(otp) == 4 and any(otp in m.body for m in messaging.outbox if m.channel == "sms")
    rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": "arrive_destination"})
    bad = "0000" if otp != "0000" else "1111"
    rider.post(f"/deliveries/tasks/{delivery['id']}/complete", {"otp": bad}, status=422)
    rider.post(f"/deliveries/tasks/{delivery['id']}/complete", {"otp": otp})
    assert customer.get(f"/orders/{order['id']}")["status"] == "delivered"

    # Confirmation settles money: 10% commission on the 2200 service amount.
    done = customer.post(f"/orders/{order['id']}/confirm-delivery")
    assert done["status"] == "completed"
    earning = tailor.get(f"/wallet/orders/{order['id']}")
    assert (earning["order_amount"], earning["commission"], earning["net"]) == ("2200.00", "220.00", "1980.00")
    rider_wallet = rider.get("/wallet/overview")
    assert Decimal(rider_wallet["available"]) >= Decimal("400")  # pickup 150 + delivery 250 + distance

    review = customer.post(
        "/reviews", {"order_id": order["id"], "rating": 5, "quality": 5, "comment": "Excellent"}
    )
    customer.post("/reviews", {"order_id": order["id"], "rating": 4}, status=409)
    tailor.post(f"/reviews/{review['id']}/response", {"response": "Thank you!"})
    assert customer.get(f"/workshops/{tailor.workshop_id}")["rating_avg"] == "5.00"

    receipt = customer.get(f"/orders/{order['id']}/receipt")
    assert receipt.content.startswith(b"%PDF")
    events = [h["event"] for h in customer.get(f"/orders/{order['id']}/timeline")]
    for expected in (
        "placed",
        "payment_received",
        "accepted",
        "at_workshop",
        "work_started",
        "ready",
        "out_for_delivery",
        "delivered",
        "completed",
    ):
        assert expected in events

    # Withdrawal debits once; rejection returns the money.
    method = tailor.post(
        "/wallet/methods",
        {
            "type": "bank",
            "bank_name": "Meezan Bank",
            "account_title": "Ahmed Raza",
            "account_number": "027401051234",
        },
    )
    assert method["account_last4"] == "1234"
    tailor.post("/wallet/withdrawals", {"amount": "99999.00", "payout_method_id": method["id"]}, status=422)
    withdrawal = tailor.post("/wallet/withdrawals", {"amount": "1500.00", "payout_method_id": method["id"]})
    assert tailor.get("/wallet/overview")["available"] == "480.00"
    world.admin.post(
        f"/admin/finance/withdrawals/{withdrawal['id']}/review", {"action": "reject", "note": "Title mismatch"}
    )
    assert tailor.get("/wallet/overview")["available"] == "1980.00"


def test_cash_on_delivery_debits_the_collecting_rider(world):
    rider, tailor, customer = world.rider(), world.tailor(), world.customer()
    order = world.order(customer, workshop=tailor)
    tailor.post(f"/assignments/orders/{order['id']}/accept")
    qr = customer.get(f"/orders/{order['id']}")["pickup_qr_code"]
    pickup = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    world.ride(rider, pickup["id"], qr)
    world.produce(tailor, order["id"])
    delivery = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    assert delivery["cash_to_collect"] == order["total"]
    shop_qr = tailor.get(f"/orders/{order['id']}")["pickup_qr_code"]
    otp = customer.get(f"/orders/{order['id']}")["delivery_otp"]
    rider.post(f"/deliveries/tasks/{delivery['id']}/respond", {"accept": True})
    for action in ("start", "arrive_origin"):
        rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": action})
    rider.post(f"/deliveries/tasks/{delivery['id']}/collect", {"qr_code": shop_qr})
    rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": "arrive_destination"})
    rider.post(f"/deliveries/tasks/{delivery['id']}/complete", {"otp": otp}, status=409)
    rider.post(f"/deliveries/tasks/{delivery['id']}/complete", {"otp": otp, "cash_collected": True})
    customer.post(f"/orders/{order['id']}/confirm-delivery")
    assert Decimal(rider.get("/wallet/overview")["available"]) < 0  # holds the platform's cash
    assert customer.get(f"/orders/{order['id']}")["payment_status"] == "paid"
    assert tailor.get("/wallet/overview")["available"] == "1980.00"


def test_rejection_moves_to_the_next_tailor_and_admin_reassigns_with_reason(world):
    first = world.tailor("Classic Tailors", lat="31.520000")
    second = world.tailor("Elite Stitch", lat="31.400000")
    customer = world.customer()
    order = world.order(customer, workshop=first)

    first.post(f"/assignments/orders/{order['id']}/reject", {"reason": "Too busy"})
    assert [r["id"] for r in second.get("/assignments/requests")] == [order["id"]]
    assert first.get("/assignments/requests") == []
    first.get(f"/orders/{order['id']}", status=404)
    second.post(f"/assignments/orders/{order['id']}/accept")

    body = {"order_id": order["id"], "workshop_id": first.workshop_id}
    world.admin.post("/admin/assignments/tailor", body, status=422)
    world.admin.post("/admin/assignments/tailor", body | {"reason": "Customer asked"})
    history = world.admin.get("/admin/assignments/history", params={"order_id": order["id"]})["data"]
    assert {"rejected", "reassigned", "offered"} <= {h["status"] for h in history}


def test_failed_delivery_can_be_rescheduled(world):
    rider, tailor, customer = world.rider(), world.tailor(), world.customer()
    order = world.order(customer, workshop=tailor)
    tailor.post(f"/assignments/orders/{order['id']}/accept")
    qr = customer.get(f"/orders/{order['id']}")["pickup_qr_code"]
    pickup = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    world.ride(rider, pickup["id"], qr)
    world.produce(tailor, order["id"])
    delivery = rider.get("/deliveries/tasks", params={"scope": "requests"})["data"][0]
    shop_qr = tailor.get(f"/orders/{order['id']}")["pickup_qr_code"]
    rider.post(f"/deliveries/tasks/{delivery['id']}/respond", {"accept": True})
    for action in ("start", "arrive_origin"):
        rider.post(f"/deliveries/tasks/{delivery['id']}/step", {"action": action})
    rider.post(f"/deliveries/tasks/{delivery['id']}/collect", {"qr_code": shop_qr})
    rider.post(f"/deliveries/tasks/{delivery['id']}/fail", {"reason": "Customer not available"})
    assert customer.get(f"/orders/{order['id']}")["status"] == "ready"
    new = customer.post(
        f"/tracking/tasks/{delivery['id']}/reschedule",
        {"scheduled_date": order["due_date"], "slot_start": "14:00", "slot_end": "16:00"},
    )
    assert new["attempt"] == 2 and new["id"] != delivery["id"]


def test_cancellation_before_and_after_acceptance_refunds(world):
    tailor, customer = world.tailor(), world.customer()
    early = world.order(customer, workshop=tailor)
    result = customer.post(f"/orders/{early['id']}/cancel", {"reason": "Change in plan"})
    assert result["status"] == "approved"
    assert tailor.get("/assignments/requests") == []

    late = world.order(customer, workshop=tailor, payment="card")
    payment = customer.post(f"/payments/orders/{late['id']}/pay", {}, headers={"Idempotency-Key": "late-pay-01"})
    world.webhook(payment)
    tailor.post(f"/assignments/orders/{late['id']}/accept")
    request = customer.post(f"/orders/{late['id']}/cancel", {"reason": "Found a better option"})
    assert request["status"] == "pending"
    customer.post(f"/orders/{late['id']}/cancel", {"reason": "again"}, status=409)
    world.admin.post(
        f"/admin/orders/cancellations/{request['id']}",
        {"approve": True, "refund_amount": "2000.00", "note": "Pickup already arranged"},
    )
    final = customer.get(f"/orders/{late['id']}")
    assert (final["status"], final["payment_status"]) == ("cancelled", "partially_refunded")
    over = {"order_id": late["id"], "amount": "999.00", "reason": "More than left"}
    world.admin.post("/admin/finance/refunds", over, status=422)
