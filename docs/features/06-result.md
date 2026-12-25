# 06 — Result and explanation

## Purpose

The user must understand the number: one clear band, the percentage, up to three reasons in plain
words, one actionable tip, and an optional natural-language explanation.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `ResultPage` | band circle (safe/caution/danger) for the trip's current conditions, KSI %, top-3 reason rows, destination place-risk card (risk index, recorded collisions, KSI rate from `/areas/{id}`), one tip, best-time link, model version footnote |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key. The band and percentage answer "how risky is this trip now"
(hour, mode, weather); the place card answers "how dangerous is this destination" from recorded
collisions. Factor rows are localized per tag family (`factor.transport`, `factor.road`,
`factor.light`, `factor.surface`, `factor.weather`, `factor.speed`, `factor.age`, `factor.hour`,
`factor.day`) so raw feature tags never appear on the AR screen.

## Screen logic (BLoC)

`ResultBloc`
- Events: `ResultStarted(prediction)`, `ExplanationRequested(locale)`, `BestTimeTapped`
- States: `ResultReady(prediction)`, `ExplanationLoading`, `ExplanationReady(text, fallback)`, `ExplanationFailure`
- The number is rendered from the prediction payload only; explanation text never replaces it

## Backend logic

| POST | `/ai/explain` | public, rate-limited | text + `fallback` flag |
| GET | `/predict/best-time` | public | tip link |

`/ai/explain` receives the computed probability + factors, is cached by prompt hash, and returns
template text with `fallback: true` when the provider is unavailable. LLM output is rejected if it
contains a number that contradicts the payload.

## Data

`predictions`, `ai_usage`; nothing new stored on the app side.

## Acceptance criteria

1. Band colour and label match the probability/threshold from the API, scored on the trip's
   current conditions (`hour`, `day_of_week`, `month`, `transport_mode`, profile `age_band`).
2. Exactly 1–3 factors, sorted by absolute contribution, with direction arrows.
3. Tip text is one sentence and never promises safety.
4. With no API key the screen still shows the reason rows and the template sentence.
5. RTL: arrows and layout mirror correctly.

## Tests

| Unit | `backend/tests/unit/test_explanation.py` | template selection, number guard |
| API | `backend/tests/api/test_ai.py` | mocked provider, 429, empty content, fallback |
| Widget | `mobile/test/features/result/result_page_test.dart` | three bands, fallback text |

## Status

⬜ not started — issue #9

Related: #9
