# Notifications and Realtime

Domain services call `notify(db, user_id, "event.code", data, **variables)`. Within the same transaction it
writes the in-app notification and outbound delivery rows; after commit it publishes a realtime event and
queues delivery.

- Templates: defaults in `modules/notifications/templates.py`, seeded and editable per audience.
- Channels: in-app, push (FCM), email (SMTP), SMS (Twilio). `console` providers log instead (dev only).
- Preferences per category (payments and security are mandatory); quiet hours suppress push.
- Retries: exponential backoff, 5 attempts, then `failed` (admin can retry).
- Campaigns: immediate or scheduled broadcast by audience and channel.

## WebSocket
`/api/v1/ws`; authenticate with the first frame. Channels are the user's own plus subscribed orders (access
checked). Sessions are re-validated while connected. With `REDIS_URL` events fan out across processes.

## Scheduled jobs (`app/workers/celery_app.py`)
Deliveries, webhooks, campaigns, AI jobs, offer expiry, assignment retry, deadline scan, auto-completion,
rider schedules, task and fitting reminders, AI alerts, file retention, nightly backup.

**Push note:** the FCM sender uses a deployment-supplied OAuth access token (`FCM_ACCESS_TOKEN`), which
expires hourly; add service-account token refresh before production use.
