# 11 — Best time to leave, weekly report, area report

## Purpose

Turn the same model and aggregates into planning: the safest hour, a weekly personal report, and an
area profile for authorities.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `BestTimePage` | date picker, hour rows (band, %), reminder toggle |
| `WeeklyReportPage` | trips, safe/caution/danger counts, trend arrow, top hotspots |
| `AreaReportPage` | area header, KSI rate, worst cells, yearly trend, top conditions |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`BestTimeBloc`, `WeeklyBloc`, `AreaReportBloc` — each `initial → loading → ready/failure`, cached per
period.

## Backend logic

| GET | `/predict/best-time` | public | 24 hours ranked |
| GET | `/reports/weekly?week_of=` | JWT | personal aggregate |
| GET | `/reports/area/{id}?year=` | public | area aggregate |

## Data

`predictions` (best time is computed, not stored), `trips`, `reports`, `hotspots`, `collisions`, `areas`.

## Acceptance criteria

1. Best time returns 24 hours, sorted safest first, same threshold mapping.
2. Weekly report counts match the user's trips in the period.
3. Area report numbers match the collisions aggregates.
4. Period with no data shows a meaningful empty state.
5. Reports render in EN/AR with localized dates.

## Tests

| Unit | `backend/tests/unit/test_reports.py` | aggregates, empty period |
| API | `backend/tests/api/test_reports.py` | weekly auth, area public |
| Widget | `mobile/test/features/reports/weekly_page_test.dart` | ready/empty |

## Weekly report data loading

`WeeklyReportPage` loads `/reports/weekly` for the selected week and also reads the user's
trips via `TripsRepository.list()`. The repository walks all pages (`per_page=50`) until a
short page, so the trip counts and safe/caution/danger breakdown are no longer capped at the
API's default 20 rows.

## Status

Working: weekly report (all trip pages), best time, area report.

Related: #9, #12, #8
