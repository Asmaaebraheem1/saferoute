# feat(admin): login, shell and dashboard

## Context / why

Operators need a trustworthy back-office. Start with authentication (cookie + CSRF), the shell and a
dashboard that proves the data is real.

## Goal

`/admin/login` authenticates an admin; the shell and dashboard show seeded KPIs and the active model
version.

## Scope

- In: admin auth, session, CSRF, base template + nav, dashboard KPIs, request-id error page, audit on login
- Out: domain CRUD pages (issue #14)

## Acceptance criteria

1. Unauthenticated `/admin/` redirects to login; login sets a session cookie.
2. A POST without CSRF returns 400.
3. Dashboard KPIs match the seed counts; active model version is shown.
4. Logout clears the session.
5. No JWT is accepted on admin routes; no cookie on `/api/v1`.

## Tasks

- [ ] `modules/admin/auth.py` + forms + CSRF
- [ ] `templates/admin/base.html`, `login.html`, `dashboard.html`
- [ ] static admin CSS (no CDN)
- [ ] audit on login
- [ ] tests: auth flow, CSRF rejection, dashboard numbers

## Affected areas

admin

## Test plan

- Integration: login, redirect, CSRF
- Unit: KPI queries
- Manual: browser login

## Documentation to update

- `docs/features/14-admin.md`, `docs/04-architecture.md`

## References

- Feature page: 14. Part of #1
- Branch: `dev/13-<slug>`
