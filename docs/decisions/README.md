# Architecture decisions (ADR)

One file per decision that is expensive to reverse.

| ADR | Decision | Status |
|---|---|---|
| [0001](ADR-0001-local-ml-artifact.md) | Local ML artifact with pure-Python inference | accepted |
| [0002](ADR-0002-openrouter-text-only.md) | OpenRouter for text only, never for numbers | accepted |
| [0003](ADR-0003-hotspot-index.md) | Severity-weighted hex cell index instead of live clustering | accepted |

## When to write one

- database/access layer · auth scheme · payment model · AI/ML policy · bilingual strategy ·
  file storage · deployment.

## Rules

- Number sequentially: `ADR-000N-<kebab-slug>.md`.
- Never edit an accepted ADR to change its meaning; supersede it with a new one.
- Link the ADR from the affected docs page and the PR.
