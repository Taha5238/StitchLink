# Project Overview

StitchLink connects customers who need stitching or alterations with verified tailors and delivery riders.

| Application | Users | Technology | Planned screens |
|---|---|---|---:|
| Customer app | Customers | Flutter | 150 |
| Tailor app | Tailors / workshops | Flutter | 100 |
| Rider app | Pickup & delivery riders | Flutter | 96 |
| Admin dashboard | Staff | Flutter Web | 140 |
| Backend | all of the above | Python, FastAPI, PostgreSQL | – |

Core flow: customer orders → payment → tailor matched and accepts → rider collects → production and quality
check → rider delivers (QR + OTP) → customer confirms → commission and wallets settle → review.

Requirements: `MASTER_PROMPT.md`. Visual source of truth: `design/`. Status: `../CHECKLIST.md`.
