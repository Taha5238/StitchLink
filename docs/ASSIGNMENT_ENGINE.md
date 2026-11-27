# Assignment Engine

Code: `backend/app/modules/assignments/engine.py`. Deterministic, rule based (no ML model).

## Tailors
**Hard checks** (apply to automatic *and* manual assignment): verified and active; accepting orders; offers
every service; below weekly capacity and utilisation limit; below daily offer limit; order meets the minimum
value; deadline achievable given turnaround, holidays and calendar; within maximum distance; meets minimum
rating.

**Score** = weighted average (0–100) of factors in 0–1. Default weights (admin configurable):

| specialization | availability | workload | capacity | distance | rating | performance | complexity | deadline |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 20 | 10 | 15 | 10 | 15 | 12 | 10 | 4 | 4 |

New workshops get a neutral 0.7 for rating and performance; unknown distance scores 0.5.

**Flow:** the customer's chosen tailor is offered first if eligible; otherwise the best eligible one. Offers
expire (`offer_hours`); rejected/expired workshops are skipped; with nobody eligible the customer and admins
are told and the scheduler retries. `auto_accept` workshops accept immediately. Reassignment needs a reason
and is audit logged.

## Riders
Hard checks: verified and active; online and not on break (today) or scheduled to work (future); below the
active task limit; car/van for large orders. Weights: distance 50, workload 30, rating 20. Locations older
than 30 minutes count as unknown. Automatic offers expire after 15 minutes.

## Observability
Every automatic decision and recommendation is logged with candidates and score breakdown
(`ai_requests`/`ai_results`), which feeds the AI monitoring screens (acceptance, override rate, factors).

## Limits
Distance is straight-line (× 1.3 for road estimates); a maps API can replace `app/utils/geo.py`.
