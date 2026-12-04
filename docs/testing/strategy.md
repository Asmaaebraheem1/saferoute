# Testing strategy

## Rule

Coverage **≥ 50%** on each side, measured separately. Below 50% = not done. CI enforces it.

## Backend

| Type | Tool | What it proves |
|---|---|---|
| Unit | pytest | services, validators, helpers |
| Integration | pytest + temp SQLite | repositories, transactions, migrations |
| API/contract | Flask test client | status codes, shapes, auth, validation |

- Fresh temporary SQLite per test module; no shared state; no network.
- `TestingConfig` blanks the AI key and mocks the provider.
- Run: `python -m pytest --cov=app --cov-report=term-missing --cov-fail-under=50`.

## Mobile

| Type | Tool | What it proves |
|---|---|---|
| Unit | `bloc_test`, `mocktail` | BLoC sequences, repositories, mappers |
| Widget | `flutter_test` | screens render loading/success/failure |
| Integration | `integration_test` | main flows on a device/emulator |

- No `pumpAndSettle()` while a spinner may run; use explicit `pump()`.
- Tall test surface for lazy scrollable forms.
- Run: `flutter test --coverage` + `python scripts/check_lcov.py coverage/lcov.info 50`.

## Cross-cutting

- Every BLoC: success and failure sequences asserted.
- Every endpoint: one happy path + one error path.
- Bug fix: failing test first, then the fix.
- Manual smoke before "done": `scripts\smoke.cmd`.

## CI

- `backend.yml` and `mobile.yml` run on every PR to `main`/`dev/**`.
- Both must be green before merge.
- Coverage artifacts uploaded for review.

## Anti-patterns

- Tests that only assert "no exception".
- Mocking the code under test.
- Real network calls in tests.
- Ignoring a flaky test instead of fixing it.
