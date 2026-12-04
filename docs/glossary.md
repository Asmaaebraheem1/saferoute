# Glossary

Domain and project terms used in this repo. Keep it short and exact.

| Term | Meaning |
|---|---|
| **KSI** | Killed or Seriously Injured — the binary model target (`ksi` vs `slight`) |
| **STATS19** | The UK police road-collision dataset published by DfT (collision / vehicle / casualty files) |
| **Severity adjustment** | DfT correction applied when a police force changed its injury-recording method |
| **Hotspot** | A map cell whose collisions are weighted by severity into a risk index (0–100) |
| **Cell** | Stable hex-cell key `lat_bin:lng_bin` (~0.46 km²) used for hotspots and caching |
| **Risk band** | `safe` / `caution` / `danger` derived from the KSI probability and the model threshold |
| **Contribution** | Per-feature linear contribution to the model score, shown as "why" |
| **Artifact** | `backend/models/severity_ksi.json` — coefficients + preprocessing + threshold |
| **Model registry** | `model_versions` table: version, metrics, checksum, active flag |
| **Fallback** | Documented rules used when no artifact is loaded, or template text when AI is unavailable |
| **Strings table** | `AppStrings.en` / `AppStrings.ar` maps inside `app_localizations.dart` (replaces ARB + codegen) |
| **BLoC** | Business Logic Component; events in, states out |
| **JWT** | JSON Web Token; access + refresh for the API |
| **RTL** | Right-to-left layout for Arabic |
| **Seed** | Deterministic demo data created by `flask seed` |
| **ADR** | Architecture Decision Record in `docs/decisions/` |
| **Demo city** | London / Manchester / Birmingham — the UK-only demo anchor |

Related: #1
