# feat(ml): local severity model, artifact loader, /predict and /ai/explain

## Context / why

The product's core is a trustworthy, explainable severity number. The LLM must never produce it.

## Goal

`POST /predict` returns a deterministic KSI probability, band and top factors from the loaded
artifact; `/ai/explain` adds optional natural language with a template fallback.

## Scope

- In: `ml/` pipeline (dataset, features, train, export), artifact + metadata, pure-Python inference, best-time endpoint, OpenRouter client with cache/budget/usage, explanation guard
- Out: hosted inference, retraining endpoints, tree models beyond the optional joblib path

## Acceptance criteria

1. `ml\train_severity.py` on the demo sample writes `severity_ksi.json` + `metadata.json`.
2. `/predict` output is deterministic and identical for identical input.
3. Missing artifact → `503 model_unavailable` (or `source: fallback` when enabled).
4. `/ai/explain` returns template text with `fallback: true` when the key is blank, 429 or empty.
5. `ai_usage` rows are written without prompt/response text.
6. Contract test (`tests/unit/test_feature_contract.py`): every artifact term exists in `features.json`, every declared one-hot value has a term, the term count equals the declared design width, metadata and artifact versions agree.

## Tasks

- [ ] `ml/dataset.py`, `ml/features.py`, `ml/train_severity.py`, `ml/build_hotspots.py`; contract in `backend/models/features.json`
- [ ] `backend/app/modules/predict/` (loader, engine, service, routes, schemas)
- [ ] `backend/app/modules/ai/` (client, prompt, cache, guard, routes)
- [ ] `model_versions` activation CLI
- [ ] tests: engine, prediction api, ai fallback, feature contract

## Affected areas

backend, ai

## Test plan

- Unit: engine math, band edges, contributions, number guard
- API: predict, best-time, ai explain, rate limit, model missing
- Manual: Swagger call with and without an API key

## Documentation to update

- `docs/features/05-check-trip.md`, `docs/features/06-result.md`, `docs/04-architecture.md`, `docs/02-configuration.md`, ADR-0001, ADR-0002

## References

- Feature pages: 05, 06. Part of #1
- Branch: `dev/6-<slug>`
