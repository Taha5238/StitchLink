"""Offline stand-in for development and tests. Refused in production configuration."""

from app.ai.providers.llm import LLMRequest, LLMResult


class MockLLM:
    name = "mock"

    def complete(self, request: LLMRequest) -> LLMResult:
        question = request.messages[-1]["content"]
        data = {
            "reply": f"[Demo assistant] Here is a design idea for: {question[:200]}",
            "designs": [
                {
                    "title": "Classic Embroidered Kurta",
                    "description": "A mandarin collar kurta with fine thread embroidery on the placket.",
                    "fabrics": ["Wash & Wear", "Cotton"],
                    "colors": ["Burgundy", "Beige"],
                    "style_details": "Mandarin collar, front embroidery, cuff detailing",
                    "occasion": "Wedding",
                    "tags": ["Formal", "Wedding"],
                }
            ],
        }
        return LLMResult(data=data, model="mock-llm", input_tokens=len(question) // 4, output_tokens=80)
