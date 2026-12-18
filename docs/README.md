# SafeRoute — documentation

SafeRoute is a mobile road-safety assistant: it predicts **how severe a road collision would be** at
a given place, time and condition set, and maps where accidents cluster.
Client: Flutter (Android), EN + AR. Admin: Flask + Jinja. API: Flask `/api/v1`, JWT.
Database: SQLite only. ML: local scikit-learn artifact + hotspot GeoJSON. AI text: OpenRouter
`openrouter/free` (optional, never produces numbers).

> Rules for *how we work* live in [`agent.md`](../agent.md), not here.
> This folder answers: **what the product is and how it works.**

## Read in this order (newcomer or agent)

1. [00-overview.md](00-overview.md) — product, actors, journeys, scope
2. [03-project-structure.md](03-project-structure.md) — what lives where
3. [04-architecture.md](04-architecture.md) — layers, flows, ML pipeline
4. [05-data-model.md](05-data-model.md) — 18 tables and their rules
5. [06-api-reference.md](06-api-reference.md) — endpoints, envelopes, errors
6. [features/README.md](features/README.md) — one page per feature
7. [01-installation.md](01-installation.md) · [02-configuration.md](02-configuration.md) — run it
8. [testing/strategy.md](testing/strategy.md) · [workflow/process.md](workflow/process.md) — verified and shipped
9. [status.md](status.md) · [changelog.md](changelog.md) — where we are now
10. [demo-script.md](demo-script.md) — the client demo and fallbacks

## Index

| Page | Content |
|---|---|
| [00-overview.md](00-overview.md) | Vision, actors, journeys, 26 screens, admin pages |
| [01-installation.md](01-installation.md) | Prerequisites, venv, pip, ML, flutter, first run (cmd) |
| [02-configuration.md](02-configuration.md) | Every env var, dart-define and runtime setting |
| [03-project-structure.md](03-project-structure.md) | Repository tree, ownership |
| [04-architecture.md](04-architecture.md) | Backend/mobile layers, ML flow, security, limits |
| [05-data-model.md](05-data-model.md) | All SQLite tables, state machines, seed |
| [06-api-reference.md](06-api-reference.md) | `/api/v1` endpoints, auth, errors |
| [07-roadmap.md](07-roadmap.md) | Milestones M0–M13 and order of work |
| [issues.md](issues.md) | GitHub issue index |
| [mobile/README.md](mobile/README.md) | Flutter structure, 26 routes, l10n, commands |
| [features/](features/) | One page per feature (14) |
| [ml-training-data.md](ml-training-data.md) | Which DfT files train the model, column mapping, codebook traps |
| [results.md](results.md) | Measured scores: recall, lift, calibration, bands, and the accuracy ceiling |
| [responsive-layout.md](responsive-layout.md) | How every screen fits every phone: the frame model, insets, and the layout tests |
| [testing/strategy.md](testing/strategy.md) | Test types, mocks, 50% coverage, ML tests |
| [demo-script.md](demo-script.md) | Client demo, logins, fallbacks |
| [workflow/process.md](workflow/process.md) | Branch/issue/PR flow |
| [decisions/README.md](decisions/README.md) | ADR index (ML artifact, OpenRouter, hotspot index) |
| [glossary.md](glossary.md) | Domain terms |
| [app-overview-ar.md](app-overview-ar.md) | نظرة شاملة بالعربية: المكوّنات، المدخلات، المخرجات، التدريب، مواصفات البيانات، النتائج |
| [model-strengths-ar.md](model-strengths-ar.md) | مميزات نموذج تحليل الخطورة بالعربية، مدعومة بالأرقام |
| [model-inputs-ar.md](model-inputs-ar.md) | خصائص النموذج وما يصل إليه فعلًا عند فحص رحلة (مرجع داخلي) |
| [build_pdf.py](build_pdf.py) | يحوّل ملفات العربية إلى PDF باستخدام Chrome |
| [project-full-ar.md](project-full-ar.md) | شرح المشروع كامل بالعربية: التطبيق والخادم والبيانات والنموذج والاختبارات والتسليمات |

## Facts that must never drift

| Fact | Value |
|---|---|
| Product | Severity prediction for a place/time, plus hotspot map — never "will I crash?" |
| Customer app | Flutter, Android, BLoC + Dio + sqflite, EN + AR (RTL) |
| Admin panel | Flask + Jinja, cookie session + CSRF |
| API | Flask, `/api/v1`, JWT access + refresh, OpenAPI 3 |
| Database | SQLite only |
| ML | local artifact `backend/models/severity_ksi.json`, hotspots `backend/data/hotspots.geojson` |
| AI text | OpenRouter `openrouter/free`, backend only, template fallback |
| Payments | none |
| Screens | 26, each in EN and AR |

Related: #1
