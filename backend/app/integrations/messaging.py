"""SMS, email and push senders. `console` providers record the message instead of sending it."""

import logging
import smtplib
from collections import deque
from dataclasses import dataclass
from email.message import EmailMessage

import httpx

from app.core.config import get_settings

log = logging.getLogger("stitchlink.outbound")


class DeliveryError(Exception):
    """A temporary or permanent failure; the notification worker retries."""


@dataclass
class Sent:
    channel: str
    to: str
    subject: str
    body: str


# Messages captured by console providers (read by tests and local development).
outbox: deque[Sent] = deque(maxlen=200)


def _console(channel: str, to: str, subject: str, body: str) -> None:
    outbox.append(Sent(channel, to, subject, body))
    log.info("[%s] to=%s subject=%s body=%s", channel, to, subject, body)


def send_sms(to: str, body: str) -> None:
    s = get_settings()
    if s.sms_provider == "console":
        return _console("sms", to, "", body)
    try:
        response = httpx.post(
            f"https://api.twilio.com/2010-04-01/Accounts/{s.twilio_account_sid}/Messages.json",
            data={"To": to, "From": s.twilio_sender, "Body": body},
            auth=(s.twilio_account_sid or "", s.twilio_auth_token or ""),
            timeout=15,
        )
        response.raise_for_status()
    except httpx.HTTPError as exc:
        raise DeliveryError(f"SMS provider error: {type(exc).__name__}") from exc


def send_email(to: str, subject: str, body: str) -> None:
    s = get_settings()
    if s.email_provider == "console":
        return _console("email", to, subject, body)
    message = EmailMessage()
    message["From"], message["To"], message["Subject"] = s.email_from, to, subject
    message.set_content(body)
    try:
        with smtplib.SMTP(s.smtp_host or "", s.smtp_port, timeout=20) as smtp:
            smtp.starttls()
            if s.smtp_user:
                smtp.login(s.smtp_user, s.smtp_password or "")
            smtp.send_message(message)
    except (OSError, smtplib.SMTPException) as exc:
        raise DeliveryError(f"Email provider error: {type(exc).__name__}") from exc


def send_push(token: str, title: str, body: str) -> None:
    s = get_settings()
    if s.push_provider == "console":
        return _console("push", token, title, body)
    try:
        # FCM HTTP v1. The OAuth access token is short-lived and supplied by the deployment.
        response = httpx.post(
            f"https://fcm.googleapis.com/v1/projects/{s.fcm_project_id}/messages:send",
            json={"message": {"token": token, "notification": {"title": title, "body": body}}},
            headers={"Authorization": f"Bearer {s.fcm_access_token}"},
            timeout=15,
        )
        response.raise_for_status()
    except httpx.HTTPError as exc:
        raise DeliveryError(f"Push provider error: {type(exc).__name__}") from exc
