"""Claude through the official SDK.

Sampling parameters are not sent: current Claude models reject them. A safety refusal is retried
server-side through `fallbacks`, and surfaced as an error if the whole chain declines.
"""

import anthropic

from app.ai.providers.llm import LLMError, LLMRequest, LLMResult, _parse
from app.core.config import get_settings

DEFAULT_MODEL = "claude-opus-5-5"


class AnthropicProvider:
    name = "anthropic"

    def __init__(self) -> None:
        settings = get_settings()
        self.client = anthropic.Anthropic(
            api_key=settings.llm_api_key, base_url=settings.llm_base_url, timeout=60.0, max_retries=1
        )
        self.default_model = settings.llm_model or DEFAULT_MODEL

    def complete(self, request: LLMRequest) -> LLMResult:
        try:
            response = self.client.beta.messages.create(
                model=request.model or self.default_model,
                max_tokens=max(request.max_tokens, 4000),  # leaves room for adaptive thinking
                system=request.system,
                messages=request.messages,
                output_config={"format": {"type": "json_schema", "schema": request.schema}},
                betas=["server-side-fallback-2026-07-01"],
                fallbacks="default",
            )
        except anthropic.RateLimitError as exc:
            raise LLMError("rate_limit", "The AI service is busy.") from exc
        except anthropic.APITimeoutError as exc:
            raise LLMError("timeout", "The AI service took too long.") from exc
        except anthropic.APIConnectionError as exc:
            raise LLMError("network", "The AI service could not be reached.") from exc
        except anthropic.APIStatusError as exc:
            raise LLMError("model_error", f"The AI service returned {exc.status_code}.") from exc
        if response.stop_reason == "refusal":
            raise LLMError("refusal", "The assistant cannot help with that request.")
        if response.stop_reason == "max_tokens":
            raise LLMError("invalid_response", "The reply was cut off.")
        text = next((block.text for block in response.content if block.type == "text"), "")
        return LLMResult(
            data=_parse(text),
            model=response.model,
            input_tokens=response.usage.input_tokens,
            output_tokens=response.usage.output_tokens,
        )
