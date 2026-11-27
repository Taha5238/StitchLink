"""Authentication, sessions, authorization and upload security."""

import pyotp
import pytest

from tests.helpers import PASSWORD, Actor, last_code, photo


def login(world, actor_or_phone, password=PASSWORD, kind="customer", status=None):
    phone = getattr(actor_or_phone, "phone", actor_or_phone)
    return world.guest.post(
        "/auth/login", {"account_type": kind, "identifier": phone, "password": password}, status=status
    )


def test_registration_requires_otp_and_strong_password(world):
    body = {
        "account_type": "customer",
        "full_name": "Sara Malik",
        "phone": "0301 5550001",
        "password": "weak",
        "accept_terms": True,
    }
    assert world.guest.post("/auth/register", body, status=422)["code"] == "weak_password"
    world.guest.post("/auth/register", body | {"password": PASSWORD})
    assert login(world, "+923015550001", status=403)["code"] == "verification_required"
    code = last_code("+923015550001")
    wrong = "0" * len(code) if code != "0" * len(code) else "1" * len(code)
    payload = {"account_type": "customer", "identifier": "+923015550001"}
    for _ in range(5):
        world.guest.post("/auth/verify", payload | {"code": wrong}, status=422)
    # After five wrong attempts even the right code is refused.
    assert world.guest.post("/auth/verify", payload | {"code": code}, status=429)["code"] == "otp_locked"
    world.guest.post("/auth/resend-otp", payload)
    tokens = world.guest.post("/auth/verify", payload | {"code": last_code("+923015550001")})
    assert tokens["user"]["status"] == "active"


def test_rider_codes_have_four_digits(world):
    world.guest.post(
        "/auth/register",
        {
            "account_type": "rider",
            "full_name": "Ali Raza",
            "phone": "+923015550002",
            "password": PASSWORD,
            "accept_terms": True,
        },
    )
    assert len(last_code("+923015550002")) == 4


def test_cannot_self_register_as_admin_or_reuse_a_number(world):
    existing = world.customer()
    body = {
        "account_type": "admin",
        "full_name": "Mallory",
        "phone": "+923015550003",
        "password": PASSWORD,
        "accept_terms": True,
    }
    world.guest.post("/auth/register", body, status=422)
    world.guest.post("/auth/register", body | {"account_type": "customer", "phone": existing.phone}, status=409)


def test_refresh_rotation_detects_reuse(world):
    actor = world.customer()
    first = actor.tokens["refresh_token"]
    second = world.guest.post("/auth/refresh", {"refresh_token": first})
    world.guest.post("/auth/refresh", {"refresh_token": first}, status=401)  # replay
    world.guest.post("/auth/refresh", {"refresh_token": second["refresh_token"]}, status=401)
    Actor(world.client, second).get("/auth/me", status=401)


def test_lockout_logout_and_password_reset(world):
    actor = world.customer()
    for _ in range(5):
        login(world, actor, "Wrong-Pass-1", status=401)
    assert login(world, actor, status=429)["code"] == "account_locked"
    world.guest.post("/auth/forgot-password", {"account_type": "customer", "identifier": actor.phone})
    world.guest.post(
        "/auth/reset-password",
        {
            "account_type": "customer",
            "identifier": actor.phone,
            "code": last_code(actor.phone),
            "new_password": "Brand-New-Pass-7",
        },
    )
    actor.get("/auth/me", status=401)  # reset ends every session
    fresh = Actor(world.client, login(world, actor, "Brand-New-Pass-7")["tokens"])
    fresh.post("/auth/logout")
    fresh.get("/auth/me", status=401)
    unknown = world.guest.post(
        "/auth/forgot-password", {"account_type": "customer", "identifier": "+923019999999"}
    )
    assert "If an account exists" in unknown["message"]


def test_totp_two_factor(world):
    actor = world.customer()
    setup = actor.post("/auth/2fa/setup", {"method": "totp", "password": PASSWORD})
    actor.post("/auth/2fa/confirm/totp", {"code": "000000"}, status=422)
    actor.post("/auth/2fa/confirm/totp", {"code": pyotp.TOTP(setup["secret"]).now()})
    result = login(world, actor)
    assert result["two_factor_required"] and result["tokens"] is None
    Actor(world.client, {"access_token": result["challenge_token"], "user": {"id": ""}}).get(
        "/auth/me", status=401
    )
    tokens = world.guest.post(
        "/auth/login/2fa",
        {"challenge_token": result["challenge_token"], "code": pyotp.TOTP(setup["secret"]).now()},
    )
    assert tokens["access_token"]


def test_account_types_and_admin_permissions_are_enforced(world):
    customer, tailor = world.customer(), world.tailor()
    world.guest.get("/orders", status=401)
    customer.get("/admin/customers", status=403)
    tailor.get("/customers/me", status=403)
    customer.get("/wallet/overview", status=403)
    world.admin.get("/orders", status=403)

    roles = {r["name"]: r for r in world.admin.get("/admin/roles")}
    world.admin.post(
        "/admin/users",
        {
            "full_name": "Viewer One",
            "email": "viewer@example.com",
            "role_ids": [roles["Viewer"]["id"]],
            "password": PASSWORD,
        },
    )
    viewer = Actor(world.client, login(world, "viewer@example.com", kind="admin")["tokens"])
    assert viewer.get("/admin/customers")["meta"]["total"] == 1
    viewer.post("/admin/customers", {"full_name": "No Way", "phone": "+923015550009"}, status=403)
    viewer.get("/admin/audit-logs", status=403)
    viewer.put("/admin/settings/business", {"currency": "USD"}, status=403)
    super_id = roles["Super Admin"]["id"]
    viewer.post(
        "/admin/users", {"full_name": "Esc", "email": "esc@example.com", "role_ids": [super_id]}, status=403
    )
    me = world.admin.get("/auth/me")
    world.admin.patch(f"/admin/users/{me['id']}", {"role_ids": [roles["Viewer"]["id"]]}, status=403)


def test_suspension_applies_immediately(world):
    customer = world.customer()
    row = world.admin.get("/admin/customers")["data"][0]
    world.admin.post(f"/admin/customers/{row['id']}/status", {"status": "suspended"}, status=422)
    world.admin.post(
        f"/admin/customers/{row['id']}/status", {"status": "suspended", "reason": "Policy violation", "days": 7}
    )
    customer.get("/customers/me", status=401)
    assert login(world, customer, status=403)["code"] == "account_suspended"
    logs = world.admin.get("/admin/audit-logs", params={"module": "customers"})["data"]
    assert logs and logs[0]["actor_name"] == "Super Admin"


def test_users_cannot_reach_each_others_data(world):
    alice, mallory = world.customer("Alice A"), world.customer("Mallory M")
    tailor = world.tailor()
    order = world.order(alice, workshop=tailor)
    mallory.get(f"/orders/{order['id']}", status=404)
    mallory.post(f"/orders/{order['id']}/cancel", {"reason": "mine now"}, status=404)
    mallory.get(f"/tracking/orders/{order['id']}", status=404)
    mallory.get(f"/orders/{order['id']}/receipt", status=404)
    profile = alice.get("/measurements/profiles")[0]
    mallory.get(f"/measurements/profiles/{profile['id']}", status=404)
    mallory.delete(f"/customers/me/addresses/{alice.address}", status=404)
    # Another customer's address or measurements cannot be used in an order.
    body = world.order_body(mallory, workshop=tailor, pickup_address_id=alice.address)
    mallory.post("/orders", body, status=422)
    stolen = world.order_body(mallory, workshop=tailor, profile=profile["id"])
    mallory.post("/orders", stolen, status=404)


@pytest.mark.parametrize(
    ("data", "purpose"),
    [
        (b"<script>alert(1)</script>", "avatar"),
        (b"%PDF-1.4 fake", "avatar"),
        (b"", "garment"),
        (b"MZ\x90\x00 not an image", "document"),
    ],
)
def test_upload_rejects_bad_content(world, data, purpose):
    actor = world.customer()
    actor.request(
        "POST", "/files", data={"purpose": purpose}, files={"file": ("x.jpg", data, "image/jpeg")}, status=422
    )


def test_private_files_need_permission_and_valid_signature(world):
    owner, other = world.customer("Owner O"), world.customer("Other O")
    owner.request(
        "POST",
        "/files",
        data={"purpose": "document"},
        files={"file": ("big.jpg", b"\xff" * (6 * 1024 * 1024), "image/jpeg")},
        status=422,
    )
    file_id = owner.upload("body_photo", photo(fmt="PNG"))
    other.get(f"/files/{file_id}/url", status=403)
    world.admin.get(f"/files/{file_id}/url", status=403)  # body photos are not browsable by staff
    url = owner.get(f"/files/{file_id}/url")["url"]
    path = url.split("/api/v1", 1)[1]
    assert world.guest.get(path).content.startswith(b"\x89PNG")
    world.guest.get(path.replace("signature=", "signature=0"), status=403)
    world.guest.get(path.split("expires=")[0] + "expires=1&signature=abc", status=403)
    # A file uploaded by someone else cannot be attached.
    other.patch("/me/profile", {"avatar_file_id": file_id}, status=422)


def test_account_deletion_is_blocked_by_open_orders_then_anonymises(world):
    customer, tailor = world.customer(), world.tailor()
    order = world.order(customer, workshop=tailor)
    customer.post("/me/delete", {"password": PASSWORD}, status=409)
    customer.post(f"/orders/{order['id']}/cancel", {"reason": "Change in plan"})
    assert customer.get("/me/export")["orders"][0]["code"] == order["code"]
    customer.post("/me/delete", {"password": "nope"}, status=422)
    customer.post("/me/delete", {"password": PASSWORD})
    customer.get("/auth/me", status=401)
    login(world, customer, status=401)
    assert world.admin.get("/admin/customers")["meta"]["total"] == 0
