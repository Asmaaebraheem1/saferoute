# ADR-0002 — OpenRouter for text only, never for numbers

- **Status:** accepted
- **Date:** 2026-12-03
- **Deciders:** owner + agent

## Context

The kit allows one AI provider: OpenRouter `openrouter/free`, backend-only key, no paid fallback.
The product needs human language ("why is this dangerous?") but its core value is a trustworthy
number.

## Decision

Use OpenRouter **only** in `POST /api/v1/ai/explain` and the admin assistant. The request contains the
already-computed probability and the factor list. The response is free text, validated to contain no
number that contradicts the supplied ones, cached by prompt hash, rate-limited and budgeted. If the
provider fails, times out, returns empty content or the key is unset, the endpoint returns the
template text with `fallback: true` and HTTP 200.

## Consequences

### Positive
- No single point of failure for the core feature.
- No prompt can invent a probability; the number's provenance is always the ML artifact.
- Tests never touch the network (provider mocked, key blanked in `TestingConfig`).

### Negative / trade-offs
- Two explanation paths to maintain (template + model text).
- Adds latency and a token budget to the explain call only.

### Follow-ups
- Add the local Arabic template set to parity with English.
- Record `ai_usage.status` distribution in the admin dashboard.

## Alternatives considered

| Alternative | Why not |
|---|---|
| Let the LLM grade severity directly | hallucination; unexplainable; forbidden |
| Skip AI text entirely | the design's "why" copy is better with natural language; kit provides the provider |
| Paid model for better copy | forbidden by the stack rules |

Related: #6
