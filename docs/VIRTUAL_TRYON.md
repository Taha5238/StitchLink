# Virtual Try-On and AI Consultation

## Try-on
`POST /files (purpose=tryon)` → `POST /ai/tryon/jobs` (outfit or garment image + consent) → worker →
`ai.tryon` realtime events → result file → save / share / delete / order.

- States `pending → processing → succeeded | failed`; retryable errors back off, 3 attempts.
- Limits: per-customer daily quota and optional monthly cost cap (`admin AI config`).
- Providers (`app/ai/providers/tryon.py`): `http` (generic multipart contract, adapt to the vendor) and
  `mock`, which returns a clearly watermarked demo preview, flags `is_demo`, and is refused in production.

## Consultation
`POST /ai/consultation/messages` keeps history, asks the provider for JSON
(`reply` + up to 3 `designs`), stores designs and logs tokens, latency, cost and errors.

| `LLM_PROVIDER` | Notes |
|---|---|
| `anthropic` | official SDK, default model `claude-opus-5-5`, structured output, server-side refusal fallback |
| `openai` | Chat Completions or compatible `LLM_BASE_URL`; set `LLM_MODEL` |
| `mock` | development only |

A backup model is tried when the primary fails; refusals are not retried. Keys stay on the server.

**Not implemented:** generating design *images* — `ai_designs.image_file_id` stays empty until an image
generation provider is chosen.
