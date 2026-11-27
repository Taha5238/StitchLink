# Order Workflow

```mermaid
stateDiagram-v2
  [*] --> placed
  placed --> awaiting_acceptance: offer (COD at once, online after payment)
  awaiting_acceptance --> assigned: tailor accepts
  awaiting_acceptance --> placed: rejected / expired
  assigned --> at_workshop: rider drop-off, self drop-off, or tailor fabric
  at_workshop --> in_production: start work
  in_production --> quality_check
  quality_check --> in_production: checklist fails
  quality_check --> ready: checklist passed
  ready --> out_for_delivery: rider scans workshop QR
  out_for_delivery --> delivered: customer OTP
  out_for_delivery --> ready: delivery failed
  ready --> delivered: customer collects at shop
  delivered --> completed: customer confirms or auto after 48 h
  completed --> [*]
```
`cancelled` is reachable from every state before `out_for_delivery`. Transitions are defined once in
`modules/orders/state.py`; every change writes a timeline row, a realtime event and partner webhooks.

Production stages and progress: accepted 5, work started 10, cutting 25, stitching 50, fitting 65,
finishing 80, quality inspection 90, ready 100.

## Cancellation
| When | Behaviour |
|---|---|
| placed / awaiting acceptance | immediate, full refund |
| assigned … ready | request → staff approve (full or partial refund) or decline |
| out for delivery or later | not possible; report an issue |

If the garment is already at the workshop, cancellation creates a return delivery.

## Pickup and delivery legs
`pending → assigned → accepted → en_route_to_origin → arrived_at_origin → picked_up →
en_route_to_destination → arrived_at_destination → completed` (or `failed` / `cancelled`).

- Pickup: rider scans the QR shown by the **customer**.
- Delivery: rider scans the QR shown by the **tailor**, then enters the 4-digit OTP held by the **customer**.
- Cash on delivery must be confirmed collected; it is debited from the rider's wallet.
- A failed leg can be rescheduled (new attempt, optionally a new address).

## Money
Prices are computed server side: items + options + tailor fabric + urgency + pickup/delivery − coupon + tax.
`Idempotency-Key` on creation prevents duplicate orders.

## Fittings and revisions
Fittings are 30-minute slots inside working hours, one per workshop per slot, shop or home.
Revisions: `requested → approved|rejected → in_progress → ready_for_refitting → completed`; allowed up to 14
days after completion. Open revisions or issues pause auto-completion.
