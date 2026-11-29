"""Supabase Client integration for StitchLink."""

import logging

from supabase import Client, create_client

from app.core.config import get_settings

log = logging.getLogger(__name__)

_client: Client | None = None


def get_supabase() -> Client | None:
    """Return an initialized Supabase client singleton using service/secret key or publishable key."""
    global _client
    if _client is not None:
        return _client

    settings = get_settings()
    url = settings.supabase_url
    key = settings.supabase_secret_key or settings.supabase_publishable_key

    if not url or not key:
        log.warning("Supabase URL or Key not set. Supabase client unavailable.")
        return None

    try:
        _client = create_client(url, key)
        return _client
    except Exception as exc:
        log.exception("Failed to initialize Supabase client: %s", exc)
        return None
