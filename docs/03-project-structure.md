# 03 — Project structure

```
saferoute/
├── agent.md                     rules — how we work
├── AGENTS.md                    auto-loaded pointer to agent.md
├── INTAKE.md                    Phase 0 product scope
├── docs/                        what the product is and how it works
├── issues/                      ready-to-create issue bodies (NN-slug.md)
├── .pi/skills/                  github-workflow · project-docs · skill-authoring
├── .github/
│   ├── workflows/               backend.yml · mobile.yml · kit.yml
│   ├── ISSUE_TEMPLATE/          feature.yml · bug.yml · config.yml
│   └── PULL_REQUEST_TEMPLATE.md
├── ml/                          training only — not imported by the backend
│   ├── dataset.py               STATS19 loader + demo sample generator
│   ├── features.py              feature vector builder (shared contract)
│   ├── features.json            the contract consumed by backend + training
│   ├── train_severity.py        train + evaluate + export artifact
│   ├── build_hotspots.py        severity-weighted cells → GeoJSON
│   └── requirements-ml.txt      pandas · numpy · scikit-learn · joblib
├── scripts/                     check_lcov.py · check_secrets.py · smoke.py · smoke.cmd
│                                demo.cmd · gh-setup.cmd
├── backend/
│   ├── .venv/                   local only, git-ignored
│   ├── app/
│   │   ├── __init__.py          create_app()
│   │   ├── core/                config · db · errors · logging · security · responses
│   │   │                        extensions · pagination · rate_limit
│   │   ├── cli.py               seed · seed-info · hotspots-rebuild · model-reload · model-activate
│   │   ├── modules/
│   │   │   ├── auth/            register, login, refresh, me
│   │   │   ├── areas/           list, detail, compare
│   │   │   ├── collisions/      read-only aggregates + admin CRUD
│   │   │   ├── hotspots/        grid.py (cell keys) + aggregation + GeoJSON + detail + timeline
│   │   │   ├── predict/         engine.py (pure-Python scoring) + routes + history + best-time
│   │   │   ├── trips/           plan, start, complete, history, summary, sos
│   │   │   ├── saved/           saved places
│   │   │   ├── alerts/          list + read
│   │   │   ├── reports/         weekly + area
│   │   │   ├── ai/              OpenRouter client + prompt + cache + usage
│   │   │   └── admin/           Jinja back-office · seed.py (deterministic demo data) · services
│   │   ├── api/                 /api/v1 registration + OpenAPI
│   │   ├── templates/           Jinja admin (base + pages + partials)
│   │   ├── static/              admin css/js + uploads
│   │   └── models.py            single import surface for Alembic
│   ├── models/                  severity_ksi.json · metadata.json · features.json (contract)
│   ├── data/                    hotspots.geojson
│   ├── migrations/              Alembic (render_as_batch=True)
│   ├── tests/                   unit · api · admin (conftest seeds one database per session)
│   ├── run.py                   entry point (`python run.py`; CLI commands live in app/cli.py)
│   ├── requirements.txt
│   ├── requirements-dev.txt
│   └── .env.example
└── mobile/
    ├── lib/
    │   ├── main.dart            bootstrap: ServiceLocator.init() then runApp
    │   ├── app.dart             MaterialApp.router + providers (AuthBloc, SettingsCubit)
    │   ├── core/
    │   │   ├── config/          AppConfig (API base URL, bands, locales)
    │   │   ├── di/              ServiceLocator (prefs, db, ApiClient, repositories)
    │   │   ├── localization/    app_localizations.dart (EN+AR map, no codegen)
    │   │   ├── network/         ApiClient (Dio, refresh-once) · ApiException
    │   │   ├── router/          app_router.dart (26 routes)
    │   │   ├── storage/         Preferences (shared_preferences) · AppDatabase (sqflite v1)
    │   │   ├── theme/           AppTheme (light/dark tokens)
    │   │   ├── utils/           risk.dart (bands/colours) · formatters.dart
    │   │   └── widgets/         hotspot_map · risk_badge · section_card · async_view · app_scaffold
    │   └── features/<feature>/{data,domain,presentation}
    ├── test/                    core · models · bloc · widget tests
    ├── l10n_notes.md            how to add a string
    └── pubspec.yaml
```

## Ownership rules

| Path | Owns | Must not |
|---|---|---|
| `backend/app/core` | infrastructure (config, db, errors, security, rate limit) | feature logic |
| `backend/app/modules/<x>` | one feature, its routes/services/repos/models | import another module's repository |
| `backend/app/templates` | presentation for the admin | SQL, business rules |
| `backend/models`, `backend/data` | frozen runtime artifacts | be written at request time |
| `ml/` | offline training and export | be imported by `backend/` |
| `mobile/lib/core` | cross-cutting client infrastructure | feature UI |
| `mobile/lib/features/<x>` | one feature's data/domain/presentation | call Dio/sqflite directly from widgets |
| `docs/` | describe the code | become a second source of behaviour |

## Naming conventions

- Python: `snake_case` modules, `PascalCase` classes, one blueprint per module (`bp`).
- Dart: `snake_case.dart` files, `PascalCase` widgets, `camelCase` members, feature folder = snake.
- SQL: `snake_case`, plural tables, `created_at`/`updated_at` on every mutable table.
- API: kebab-free paths (`/saved-places`), plural resources, verbs only as sub-resources
  (`/alerts/{id}/read`, `/trips/{id}/summary`).
- Issue branches: `dev/<issue>-<slug>`; commits: Conventional Commits with `Refs #n`.

Related: #2, #3
