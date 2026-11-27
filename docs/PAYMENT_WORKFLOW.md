# Payments, Commission and Payouts

## Charging
1. `POST /payments/orders/{id}/pay` with `Idempotency-Key` → gateway checkout URL (`pending`).
2. Gateway calls `POST /payments/webhook` (HMAC-SHA256 of the raw body in `X-Signature`).
3. Amount and event id are verified; replays are ignored; a second successful checkout is refunded.
4. On success the order is `paid` and tailor matching starts.

Cash on delivery creates the payment when cash is collected (rider on delivery, or tailor at self-collection)
and debits that person's wallet by the amount.

**Gateway status:** only `MockGateway` exists. JazzCash / Easypaisa / card adapters must implement
`PaymentGateway` (`app/integrations/payments.py`) from the provider's merchant documentation. Production
refuses the mock; with `PAYMENT_PROVIDER=disabled` only cash works.

## Settlement (on `completed`, once)
`base = items + urgency − refunds`; commission by model (percentage default 10 %, fixed, or tiered);
tailor ledger: `+base`, `−commission`. Riders are credited per completed trip: base fee + distance bonus
beyond the included km + incentive. Delivery fees, pickup fees and tax stay with the platform; coupons are
the platform's cost. Refunds after settlement claw back the tailor's share.

## Wallet and withdrawals
Balance = sum of append-only `ledger_entries`. A withdrawal debits immediately under a row lock;
staff `approve → pay (reference required)` or `reject` (reversal entry). Account numbers and IBANs are
encrypted; staff access to them is audited. All amounts are `Decimal`.
