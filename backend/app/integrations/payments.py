"""Payment gateway adapters. Real gateways need merchant credentials and implement `PaymentGateway`."""

import hashlib
import hmac
import json
import uuid
from dataclasses import dataclass
from decimal import Decimal
from typing import Protocol

from app.core.config import get_settings
from app.core.errors import Invalid, Unauthorized, Unavailable


@dataclass
class Charge:
    reference: str
    checkout_url: str | None
    paid: bool = False


@dataclass
class WebhookEvent:
    event_id: str
    reference: str
    succeeded: bool
    amount: Decimal
    raw: dict


class PaymentGateway(Protocol):
    name: str

    def create_charge(self, amount: Decimal, currency: str, order_code: str, method: str) -> Charge: ...
    def refund(self, reference: str, amount: Decimal) -> str: ...
    def parse_webhook(self, body: bytes, signature: str) -> WebhookEvent: ...


class MockGateway:
    """Behaves like a hosted checkout: charges stay pending until a signed webhook arrives."""

    name = "mock"

    def create_charge(self, amount: Decimal, currency: str, order_code: str, method: str) -> Charge:
        reference = f"MOCK-{uuid.uuid4().hex[:16].upper()}"
        base = get_settings().public_base_url
        return Charge(reference, f"{base}/mock-checkout/{reference}")

    def refund(self, reference: str, amount: Decimal) -> str:
        return f"MOCKRF-{uuid.uuid4().hex[:16].upper()}"

    @staticmethod
    def sign(body: bytes) -> str:
        return hmac.new(get_settings().payment_webhook_secret.encode(), body, hashlib.sha256).hexdigest()

    def parse_webhook(self, body: bytes, signature: str) -> WebhookEvent:
        if not hmac.compare_digest(self.sign(body), signature or ""):
            raise Unauthorized("Invalid webhook signature.", code="bad_signature")
        try:
            data = json.loads(body)
            return WebhookEvent(
                event_id=str(data["event_id"]),
                reference=str(data["reference"]),
                succeeded=data["status"] == "succeeded",
                amount=Decimal(str(data["amount"])),
                raw=data,
            )
        except (ValueError, KeyError, ArithmeticError) as exc:
            raise Invalid("Malformed webhook payload.") from exc


def get_gateway() -> PaymentGateway:
    if get_settings().payment_provider == "mock":
        return MockGateway()
    raise Unavailable("Online payment is not available yet. Please choose cash on delivery.")
