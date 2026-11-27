import uuid
from datetime import date, datetime
from decimal import Decimal

from pydantic import Field

from app.core.http import Schema
from app.modules.orders.models import PaymentMethod
from app.modules.payments.models import (
    ChargeStatus,
    CommissionModel,
    LedgerType,
    PayoutMethodType,
    RefundStatus,
    TransactionType,
    WithdrawalStatus,
)

Amount = Field(gt=0, max_digits=12, decimal_places=2)


class PayIn(Schema):
    method: PaymentMethod | None = None


class TransactionOut(Schema):
    type: TransactionType
    status: str
    amount: Decimal
    created_at: datetime


class PaymentOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    method: PaymentMethod
    provider: str
    status: ChargeStatus
    amount: Decimal
    refunded_amount: Decimal
    currency: str
    provider_reference: str | None
    checkout_url: str | None
    paid_at: datetime | None
    created_at: datetime
    order_code: str = ""
    transactions: list[TransactionOut] = []


class RefundIn(Schema):
    order_id: uuid.UUID
    amount: Decimal = Amount
    reason: str = Field(min_length=3, max_length=300)


class RefundOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    amount: Decimal
    reason: str
    status: RefundStatus
    processed_at: datetime | None
    created_at: datetime
    order_code: str = ""


class Overview(Schema):
    currency: str
    available: Decimal
    today: Decimal
    this_week: Decimal
    this_month: Decimal
    all_time: Decimal
    total_withdrawn: Decimal


class Point(Schema):
    date: date
    amount: Decimal


class Report(Schema):
    start: date
    end: date
    gross: Decimal
    commission: Decimal
    net: Decimal
    task_earnings: Decimal
    incentives: Decimal
    order_count: int
    pickups: int
    deliveries: int
    average_per_order: Decimal
    previous_net: Decimal
    change_percent: float | None
    series: list[Point]


class LedgerOut(Schema):
    id: uuid.UUID
    entry_type: LedgerType
    amount: Decimal
    currency: str
    description: str
    order_id: uuid.UUID | None
    task_id: uuid.UUID | None
    withdrawal_id: uuid.UUID | None
    created_at: datetime


class OrderEarning(Schema):
    order_id: uuid.UUID
    order_code: str
    order_amount: Decimal
    commission: Decimal
    other_deductions: Decimal
    net: Decimal
    currency: str
    completed_at: datetime | None


class TaskEarning(Schema):
    task_id: uuid.UUID
    order_code: str
    base_fee: Decimal
    distance_bonus: Decimal
    incentive: Decimal
    total: Decimal
    distance_km: Decimal | None
    completed_at: datetime | None
    destination_address: str
    currency: str


class PayoutMethodIn(Schema):
    type: PayoutMethodType
    bank_name: str | None = Field(None, max_length=80)
    account_title: str = Field(min_length=2, max_length=120)
    account_number: str = Field(min_length=6, max_length=34)
    iban: str | None = Field(None, max_length=34)
    is_primary: bool = False


class PayoutMethodOut(Schema):
    id: uuid.UUID
    type: PayoutMethodType
    bank_name: str | None
    account_title: str
    account_last4: str
    is_primary: bool


class WithdrawalIn(Schema):
    amount: Decimal = Amount
    payout_method_id: uuid.UUID


class WithdrawalOut(Schema):
    id: uuid.UUID
    code: str
    user_id: uuid.UUID
    user_name: str = ""
    account_type: str = ""
    amount: Decimal
    currency: str
    status: WithdrawalStatus
    reference: str | None
    note: str | None
    created_at: datetime
    paid_at: datetime | None
    method: PayoutMethodOut


class WithdrawalReview(Schema):
    action: str = Field(pattern=r"^(approve|pay|reject)$")
    reference: str | None = Field(None, max_length=120)
    note: str | None = Field(None, max_length=300)


class CommissionOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    order_code: str = ""
    workshop_name: str = ""
    model: CommissionModel
    rate: Decimal
    base_amount: Decimal
    commission_amount: Decimal
    tailor_amount: Decimal
    created_at: datetime


class FinanceSummary(Schema):
    currency: str
    revenue: Decimal
    refunds: Decimal
    commission: Decimal
    service_fees: Decimal
    platform_earnings: Decimal
    tailor_earnings: Decimal
    rider_earnings: Decimal
    payouts_paid: Decimal
    payouts_pending: Decimal
