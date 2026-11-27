"""LLM provider abstraction for design consultation. Business code sees only `LLMProvider`."""

import json
from dataclasses import dataclass
from typing import Protocol

from app.core.config import get_settings


class LLMError(Exception):
    """`kind` is recorded in AI monitoring (timeout, rate_limit, invalid_response, ...)."""

    def __init__(self, kind: str, message: str):
        super().__init__(message)
        self.kind = kind


@dataclass
class LLMRequest:
    system: str
    messages: list[dict]  # [{"role": "user" | "assistant", "content": str}]
    schema: dict  # JSON schema the reply must follow
    model: str = ""
    max_tokens: int = 4000
    temperature: float | None = None
    top_p: float | None = None


@dataclass
class LLMResult:
    data: dict
    model: str
    input_tokens: int = 0
    output_tokens: int = 0


class LLMProvider(Protocol):
    name: str

    def complete(self, request: LLMRequest) -> LLMResult: ...


def _parse(text: str) -> dict:
    try:
        data = json.loads(text)
    except ValueError as exc:
        raise LLMError("invalid_response", "The model did not return valid JSON.") from exc
    if not isinstance(data, dict):
        raise LLMError("invalid_response", "The model did not return an object.")
    return data


def get_llm() -> LLMProvider:
    provider = get_settings().llm_provider
    if provider == "anthropic":
        from app.ai.providers.llm_anthropic import AnthropicProvider

        return AnthropicProvider()
    if provider == "openai":
        from app.ai.providers.llm_openai import OpenAIProvider

        return OpenAIProvider()
    from app.ai.providers.llm_mock import MockLLM

    return MockLLM()
