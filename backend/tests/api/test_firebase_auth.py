"""Tests for Firebase Phone Auth endpoints."""

from unittest.mock import patch

from tests.helpers import PASSWORD


def mock_firebase_claims(phone: str = "+923001112233"):
    return {
        "iss": "https://securetoken.google.com/stitchlink-3a969",
        "aud": "stitchlink-3a969",
        "sub": "mock_firebase_sub_123",
        "phone_number": phone,
    }


def test_register_with_firebase_phone_success(world):
    with patch(
        "app.modules.authentication.service.verify_firebase_token",
        return_value=mock_firebase_claims("+923001112233"),
    ):
        res = world.guest.post(
            "/auth/register-firebase",
            {
                "account_type": "customer",
                "id_token": "fake_firebase_token",
                "full_name": "Firebase User",
                "password": PASSWORD,
                "accept_terms": True,
            },
        )
        assert res["user"]["phone"] == "+923001112233"
        assert res["user"]["status"] == "active"
        assert "access_token" in res


def test_firebase_phone_login_existing_user(world):
    # Register customer first
    with patch(
        "app.modules.authentication.service.verify_firebase_token",
        return_value=mock_firebase_claims("+923009998877"),
    ):
        world.guest.post(
            "/auth/register-firebase",
            {
                "account_type": "customer",
                "id_token": "token_for_reg",
                "full_name": "Test Customer",
                "password": PASSWORD,
                "accept_terms": True,
            },
        )

        # Login via Firebase Phone
        login_res = world.guest.post(
            "/auth/firebase-phone",
            {
                "account_type": "customer",
                "id_token": "token_for_login",
            },
        )
        assert login_res["user"]["phone"] == "+923009998877"
        assert "access_token" in login_res


def test_verify_phone_firebase_endpoint(world):
    # Create customer with regular registration
    user = world.customer()
    with patch(
        "app.modules.authentication.service.verify_firebase_token",
        return_value=mock_firebase_claims("+923005556677"),
    ):
        res = user.post(
            "/auth/verify-phone-firebase",
            {"id_token": "verify_token"},
        )
        assert "+923005556677" in res["message"]
