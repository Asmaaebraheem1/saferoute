"""OpenRouter client: free model only, backend key only, always degradable."""

from __future__ import annotations

import time
from dataclasses import dataclass

from flask import current_app


@dataclass
class Completion:
    text: str
    status: str
    error_code: str | None
    prompt_tokens: int | None
    completion_tokens: int | None
    latency_ms: int
    model: str

    @property
    def ok(self) -> bool:
        return self.status == "ok" and bool(self.text.strip())


class AiDisabled(Exception):
    """Raised when AI cannot be attempted at all (feature off, no key, over budget)."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code


def complete(system_prompt: str, user_prompt: str, purpose: str = "explanation") -> Completion:
    """One non-streaming chat completion. Never raises for provider problems."""
    config = current_app.config
    if not config.get("AI_ENABLED", True):
        raise AiDisabled("ai_disabled", "AI text is disabled in configuration")
    api_key = (config.get("OPENROUTER_API_KEY") or "").strip()
    if not api_key:
        raise AiDisabled("ai_no_key", "OPENROUTER_API_KEY is not set")
    if config.get("OPENROUTER_MODEL") != "openrouter/free":
        raise AiDisabled("ai_model_rejected", "Only openrouter/free is allowed")

    from app.modules.ai.services import tokens_used_today

    if tokens_used_today() >= int(config.get("AI_DAILY_TOKEN_BUDGET", 0)):
        raise AiDisabled("budget_exceeded", "Daily token budget is spent")

    import httpx

    started = time.monotonic()
    payload = {
        "model": "openrouter/free",
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": user_prompt},
        ],
        "max_tokens": max(4096, int(config.get("AI_COMPLETION_FLOOR_TOKENS", 4096))),
        "reasoning": {"max_tokens": int(config.get("AI_REASONING_MAX_TOKENS", 1024))},
        "temperature": 0.2,
    }
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
        "HTTP-Referer": "http://127.0.0.1:5000",
        "X-Title": "SafeRoute",
    }
    try:
        with httpx.Client(timeout=float(config.get("AI_TIMEOUT_SECONDS", 20))) as client:
            response = client.post(
                f"{config['OPENROUTER_BASE_URL'].rstrip('/')}/chat/completions",
                json=payload,
                headers=headers,
            )
        latency_ms = int((time.monotonic() - started) * 1000)
        if response.status_code == 429:
            return Completion(
                "", "rate_limited", "provider_429", None, None, latency_ms, "openrouter/free"
            )
        if response.status_code >= 400:
            current_app.logger.warning("openrouter error %s", response.status_code)
            return Completion(
                "",
                "error",
                f"provider_{response.status_code}",
                None,
                None,
                latency_ms,
                "openrouter/free",
            )
        body = response.json()
        choices = body.get("choices") or []
        text = ""
        if choices:
            text = (choices[0].get("message") or {}).get("content") or ""
        usage = body.get("usage") or {}
        status = "ok" if text.strip() else "error"
        return Completion(
            text=text.strip(),
            status=status,
            error_code=None if status == "ok" else "empty_completion",
            prompt_tokens=usage.get("prompt_tokens"),
            completion_tokens=usage.get("completion_tokens"),
            latency_ms=latency_ms,
            model=body.get("model") or "openrouter/free",
        )
    except Exception as exc:  # network, timeout, bad json
        current_app.logger.warning("openrouter call failed: %s", type(exc).__name__)
        return Completion(
            "",
            "error",
            "provider_unreachable",
            None,
            None,
            int((time.monotonic() - started) * 1000),
            "openrouter/free",
        )
