# feat(reports): area comparison, weekly report, area report and content pages

## Context / why

Planning and trust: compare two areas, review the week, read an area profile, and understand what
the app does and does not claim.

## Goal

Reports render real aggregates from the database, and the content pages state the product's limits
exactly.

## Scope

- In: `/areas/compare`, `/reports/weekly`, `/reports/area/{id}`, Flutter compare/weekly/area pages, how-it-works and about-data content
- Out: PDF export, scheduled reports

## Acceptance criteria

1. Compare returns a winner and a percentage-point delta.
2. Weekly counts equal the user's completed trips in the period.
3. Area report matches collisions aggregates; empty period → empty state.
4. How-it-works contains the exact disclaimer; about-data lists source, licence, coverage, limits.
5. Every number is localized (dates + percent formatting).

## Tasks

- [ ] `modules/reports/` (weekly, area)
- [ ] Flutter `compare`, `weekly`, `area_report`, `content` features
- [ ] tests: aggregates, authorization, widgets

## Affected areas

backend, mobile

## Test plan

- Unit: aggregation math, empty period
- API: weekly auth, area public
- Widget: report states

## Documentation to update

- `docs/features/11-reports.md`, `docs/features/13-settings.md`

## References

- Feature pages: 11, 13. Part of #1
- Branch: `dev/12-<slug>`
