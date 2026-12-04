# feat(mobile): check a trip, result and best time to leave

## Context / why

The core journey: conditions in, one explainable risk answer out.

## Goal

A guest completes the check-trip form and lands on a result screen with band, percentage, reasons,
one tip and a best-time link, in EN and AR.

## Scope

- In: CheckTripPage with prefill, ResultPage with factors + explanation, BestTimePage, predict repository/bloc
- Out: route planning, drive mode

## Acceptance criteria

1. Form validation blocks a missing destination with a field error.
2. Result band matches the API threshold; 1–3 factors sorted by contribution.
3. Explanation falls back to template text with `fallback: true` and no error dialog.
4. Best time lists 24 hours sorted safest first and links back to the result.
5. RTL: arrows, chips and numbers render correctly.

## Tasks

- [ ] `features/predict` (dto, repo, use cases, blocs)
- [ ] `features/result`
- [ ] `features/best_time`
- [ ] explanation call + fallback handling
- [ ] tests: bloc sequences, widget states

## Affected areas

mobile

## Test plan

- BLoC: submit success/failure, explanation fallback
- Widget: result bands, best-time list
- Manual: end-to-end as guest

## Documentation to update

- `docs/features/05-check-trip.md`, `docs/features/06-result.md`

## References

- Feature pages: 05, 06. Part of #1
- Branch: `dev/9-<slug>`
