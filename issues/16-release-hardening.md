# chore(release): coverage ≥ 50%, docs sync, demo script and smoke test

## Context / why

Nothing ships unless the documented promises are measured: coverage, smoke, demo reproducibility and
docs that match the code.

## Goal

A clean clone can install, seed, run, test and demo in under 10 minutes, with CI green and coverage
≥ 50% on both sides.

## Scope

- In: coverage uplift, smoke script, demo script, status/changelog sync, CI proof run, handover notes
- Out: new features

## Acceptance criteria

1. `pytest --cov --cov-fail-under=50` passes; `check_lcov.py coverage/lcov.info 50` passes.
2. `scripts\smoke.cmd` prints `SMOKE OK` against a seeded server.
3. `docs/demo-script.md` logins work exactly as written.
4. Every doc page matches the code (no stale endpoint/table).
5. Both CI workflows are green on a PR.

## Tasks

- [ ] coverage pass: fill the thinnest modules first
- [ ] `scripts/smoke.py` wired to the real endpoints
- [ ] demo script verified end-to-end
- [ ] docs sync + status numbers
- [ ] handover summary

## Affected areas

test, docs, chore

## Test plan

- Full suites both sides + smoke + demo rehearsal

## Documentation to update

- all `docs/` pages, `docs/status.md`, `docs/changelog.md`

## References

- Part of #1
- Branch: `dev/16-<slug>`
