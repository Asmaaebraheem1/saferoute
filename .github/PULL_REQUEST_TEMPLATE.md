## What changed

<!-- Group by layer: backend / mobile / admin / docs / ci. -->

## Why

<!-- One paragraph. Link the issue. -->

Closes #<n>

## How it was tested

- `cd backend` → `.venv\Scripts\activate` → `python -m pytest --cov=app --cov-fail-under=50`
- `cd mobile` → `flutter analyze` → `flutter test --coverage`
- Manual: <steps + expected result>

| Check | Result |
|---|---|
| Backend tests | _ passed, _% |
| Mobile tests | _ passed, _% |
| Ruff / Black | _ |
| Flutter analyze | _ |
| CI | _ |

## Screenshots / evidence

<!-- Redact tokens, keys and personal data. -->

## Documentation

<!-- Which docs/ pages were created or updated. -->

## Risks / notes

<!-- Migrations, breaking changes, follow-up issues. -->

## Checklist

- [ ] Linked to an issue (`Closes #n` or `Part of #n`)
- [ ] Tests added/updated for every acceptance criterion
- [ ] Coverage ≥ 50% on both sides
- [ ] Docs updated in this PR
- [ ] EN + AR strings added; RTL checked
- [ ] No secrets, no debug code, no dead code
- [ ] `main` is not the source branch
