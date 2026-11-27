import uuid
from datetime import datetime
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, Numeric, Sequence, String, UniqueConstraint, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base, Entity, SoftDelete, str_enum
from app.modules.orders.models import PaymentMethod

withdrawal_code_seq = Sequence("withdrawal_code_seq", start=100001, metadata=Base.metadata)


class ChargeStatus(StrEnum):
    PENDING = "pending"
    PAID = "paid"
    FAILED = "failed"
    CANCELLED = "cancelled"


class TransactionType(StrEnum):
    CHARGE = "charge"
    REFUND = "refund"
    WEBHOOK = "webhook"


class RefundStatus(StrEnum):
    PENDING = "pending"
    PROCESSED = "processed"
    REJECTED = "rejected"
    FAILED = "failed"


class CommissionModel(StrEnum):
    PERCENTAGE = "percentage"
    FIXED = "fixed"
    TIERED = "tiered"


class LedgerType(StrEnum):
    ORDER_EARNING = "order_earning"  # gross service amount
    COMMISSION = "commission"
    TASK_EARNING = "task_earning"
    INCENTIVE = "incentive"
    WITHDRAWAL = "withdrawal"
    WITHDRAWAL_REVERSAL = "withdrawal_reversal"
    ADJUSTMENT = "adjustment"


class PayoutMethodType(StrEnum):
    BANK = "bank"
    EASYPAISA = "easypaisa"
    JAZZCASH = "jazzcash"


class WithdrawalStatus(StrEnum):
    PENDING = "pending"
    APPROVED = "approved"
    PAID = "paid"
    REJECTED = "rejected"


class Payment(Entity):
    __tablename__ = "payments"
    __table_args__ = (
        CheckConstraint("amount >= 0 AND refunded_amount >= 0 AND refunded_amount <= amount", name="amounts"),
        UniqueConstraint("order_id", "idempotency_key"),
        Index("uq_payments_one_paid", "order_id", unique=True, postgresql_where=text("status = 'paid'")),
    )

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="RESTRICT"), index=True)
    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="RESTRICT"), index=True)
    method: Mapped[PaymentMethod] = mapped_column(str_enum(PaymentMethod))
    provider: Mapped[str] = mapped_column(String(30))
    status: Mapped[ChargeStatus] = mapped_column(str_enum(ChargeStatus), default=ChargeStatus.PENDING, index=True)
    amount: Mapped[Decimal]
    refunded_amount: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    currency: Mapped[str] = mapped_column(String(3))
    provider_reference: Mapped[str | None] = mapped_column(String(120), unique=True)
    checkout_url: Mapped[str | None] = mapped_column(String(500))
    idempotency_key: Mapped[str] = mapped_column(String(80))
    paid_at: Mapped[datetime | None]
    transactions: Mapped[list["PaymentTransaction"]] = relationship(
        cascade="all, delete-orphan", order_by="PaymentTransaction.created_at", lazy="selectin"
    )


class PaymentTransaction(Entity):
    __tablename__ = "payment_transactions"

    payment_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("payments.id", ondelete="CASCADE"), index=True)
    type: Mapped[TransactionType] = mapped_column(str_enum(TransactionType))
    status: Mapped[str] = mapped_column(String(30))
    amount: Mapped[Decimal]
    # Unique so a replayed webhook is applied once.
    provider_event_id: Mapped[str | None] = mapped_column(String(120), unique=True)
    raw: Mapped[dict | None] = mapped_column(JSONB)


class Refund(Entity):
    __tablename__ = "refunds"
    __table_args__ = (CheckConstraint("amount > 0", name="amount"),)

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="RESTRICT"), index=True)
    payment_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("payments.id", ondelete="RESTRICT"))
    amount: Mapped[Decimal]
    reason: Mapped[str] = mapped_column(String(300))
    status: Mapped[RefundStatus] = mapped_column(str_enum(RefundStatus), default=RefundStatus.PENDING, index=True)
    requested_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    processed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    processed_at: Mapped[datetime | None]
    provider_reference: Mapped[str | None] = mapped_column(String(120))


class Commission(Entity):
    __tablename__ = "commissions"

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="RESTRICT"), unique=True)
    workshop_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("workshops.id", ondelete="RESTRICT"), index=True)
    model: Mapped[CommissionModel] = mapped_column(str_enum(CommissionModel))
    rate: Mapped[Decimal] = mapped_column(Numeric(12, 2))  # percent, or the fixed amount
    base_amount: Mapped[Decimal]
    commission_amount: Mapped[Decimal]
    tailor_amount: Mapped[Decimal]


class LedgerEntry(Entity):
    """Append-only wallet ledger; a balance is the sum of a user's entries."""

    __tablename__ = "ledger_entries"
    __table_args__ = (
        Index(
            "uq_ledger_order",
            "user_id",
            "entry_type",
            "order_id",
            unique=True,
            postgresql_where=text(
                "order_id IS NOT NULL AND task_id IS NULL AND withdrawal_id IS NULL AND entry_type <> 'adjustment'"
            ),
        ),
        Index(
            "uq_ledger_task",
            "user_id",
            "entry_type",
            "task_id",
            unique=True,
            postgresql_where=text("task_id IS NOT NULL"),
        ),
        Index(
            "uq_ledger_withdrawal",
            "user_id",
            "entry_type",
            "withdrawal_id",
            unique=True,
            postgresql_where=text("withdrawal_id IS NOT NULL"),
        ),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"), index=True)
    entry_type: Mapped[LedgerType] = mapped_column(str_enum(LedgerType), index=True)
    amount: Mapped[Decimal]  # signed
    currency: Mapped[str] = mapped_column(String(3))
    order_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("orders.id", ondelete="RESTRICT"))
    task_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("delivery_tasks.id", ondelete="RESTRICT"))
    withdrawal_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("withdrawals.id", ondelete="RESTRICT"))
    description: Mapped[str] = mapped_column(String(160))


class PayoutMethod(Entity, SoftDelete):
    __tablename__ = "payouts_methods"
    __table_args__ = (
        Index(
            "uq_payout_methods_primary",
            "user_id",
            unique=True,
            postgresql_where=text("is_primary AND deleted_at IS NULL"),
        ),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    type: Mapped[PayoutMethodType] = mapped_column(str_enum(PayoutMethodType))
    bank_name: Mapped[str | None] = mapped_column(String(80))
    account_title: Mapped[str] = mapped_column(String(120))
    account_number_encrypted: Mapped[str] = mapped_column(String(255))
    account_last4: Mapped[str] = mapped_column(String(4))
    iban_encrypted: Mapped[str | None] = mapped_column(String(255))
    is_primary: Mapped[bool] = mapped_column(default=False)


class Withdrawal(Entity):
    __tablename__ = "withdrawals"
    __table_args__ = (CheckConstraint("amount > 0", name="amount"),)

    code: Mapped[str] = mapped_column(String(20), unique=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"), index=True)
    payout_method_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("payouts_methods.id", ondelete="RESTRICT"))
    amount: Mapped[Decimal]
    currency: Mapped[str] = mapped_column(String(3))
    status: Mapped[WithdrawalStatus] = mapped_column(
        str_enum(WithdrawalStatus), default=WithdrawalStatus.PENDING, index=True
    )
    reference: Mapped[str | None] = mapped_column(String(120))
    note: Mapped[str | None] = mapped_column(String(300))
    reviewed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    reviewed_at: Mapped[datetime | None]
    paid_at: Mapped[datetime | None]
    method: Mapped[PayoutMethod] = relationship(lazy="joined")
