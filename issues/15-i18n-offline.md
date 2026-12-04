# chore(i18n): RTL sweep, offline cache and error states

## Context / why

The design is bilingual and the app must survive a flaky network; both are easy to get 90% right and
wrong on the last screen.

## Goal

No hardcoded user-facing string remains, every screen is verified in AR/RTL, and offline/failed states
are explicit everywhere.

## Scope

- In: ARB completeness test, RTL screenshots per screen, cache-first map and search, retry widgets, offline banner, snake_case audit
- Out: new features

## Acceptance criteria

1. `grep` for user-facing literals in `lib/features/**` returns nothing.
2. EN and AR key sets are identical (test).
3. Every screen has loading, empty and failure states.
4. Airplane mode: map/search/predict show cached or explicit offline messages.
5. No screen overflows in AR at 390×844.

## Tasks

- [ ] ARB parity test + literal scanner
- [ ] cache-first reads for areas/hotspots/meta
- [ ] shared error/offline widgets wired into every bloc
- [ ] manual RTL pass on 26 screens

## Affected areas

mobile

## Test plan

- Unit: arb parity, cache repo
- Widget: failure/offline states
- Manual: RTL device pass

## Documentation to update

- `docs/mobile/README.md`, `docs/features/*.md`, `docs/status.md`

## References

- All feature pages. Part of #1
- Branch: `dev/15-<slug>`
