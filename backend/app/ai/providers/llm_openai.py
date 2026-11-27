"""OpenAI Chat Completions (or a compatible endpoint set with LLM_BASE_URL)."""

import httpx

from app.ai.providers.llm import LLMError, LLMRequest, LLMResult, _parse
from app.core.config import get_settings


class OpenAIProvider:
    name = "openai"

    def __init__(self) -> None:
        self.settings = get_settings()

    def complete(self, request: LLMRequest) -> LLMResult:
        model = request.model or self.settings.llm_model
        if not model:
            raise LLMError("configuration", "Set LLM_MODEL for the OpenAI provider.")
        body = {
            "model": model,
            "messages": [{"role": "system", "content": request.system}, *request.messages],
            "max_completion_tokens": request.max_tokens,
            "response_format": {
                "type": "json_schema",
                "json_schema": {"name": "consultation", "schema": request.schema, "strict": True},
            },
        }
        if request.temperature is not None:
            body["temperature"] = request.temperature
        if request.top_p is not None:
            body["top_p"] = request.top_p
        base = (self.settings.llm_base_url or "https://api.openai.com/v1").rstrip("/")
        try:
            response = httpx.post(
                f"{base}/chat/completions",
                json=body,
                headers={"Authorization": f"Bearer {self.settings.llm_api_key}"},
                timeout=60,
            )
            response.raise_for_status()
            payload = response.json()
            message = payload["choices"][0]["message"]
        except httpx.TimeoutException as exc:
            raise LLMError("timeout", "The AI service took too long.") from exc
        except httpx.HTTPStatusError as exc:
            kind = "rate_limit" if exc.response.status_code == 429 else "model_error"
            raise LLMError(kind, f"The AI service returned {exc.response.status_code}.") from exc
        except httpx.HTTPError as exc:
            raise LLMError("network", "The AI service could not be reached.") from exc
        except (ValueError, KeyError, IndexError) as exc:
            raise LLMError("invalid_response", "Unexpected response from the AI service.") from exc
        if message.get("refusal"):
            raise LLMError("refusal", "The assistant cannot help with that request.")
        usage = payload.get("usage", {})
        return LLMResult(
            data=_parse(message.get("content") or ""),
            model=payload.get("model", model),
            input_tokens=usage.get("prompt_tokens", 0),
            output_tokens=usage.get("completion_tokens", 0),
        )
