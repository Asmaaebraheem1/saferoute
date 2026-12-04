# Features

One page per feature: **Purpose · UI · screen logic · backend logic · data · acceptance criteria ·
tests · status**.

Status: ⬜ not started · 🟡 in progress · ✅ done (merged).

| # | Feature | Area | Issue | Status |
|---|---|---|---|---|
| 01 | Auth: register / login / refresh / guest | app + api | #5 | ⬜ |
| 02 | Onboarding, permissions, about-you | app | #11 | ⬜ |
| 03 | Home map, hotspot layer, map filter | app + api | #8 | ⬜ |
| 04 | Search places | app + api | #8 | ⬜ |
| 05 | Check a trip (conditions → predict) | app + api | #9 | ⬜ |
| 06 | Result + explanation (ML + OpenRouter) | app + api | #9 | ⬜ |
| 07 | Place details | app + api | #8 | ⬜ |
| 08 | Safest route, compare, share trip | app + api | #10 | ⬜ |
| 09 | Drive mode, trip summary, alerts | app + api | #10 | ⬜ |
| 10 | Saved places & trips | app + api | #11 | ⬜ |
| 11 | Best time, weekly report, area report | app + api | #9, #12 | ⬜ |
| 12 | Emergency SOS | app + api | #11 | ⬜ |
| 13 | Settings, profile, how it works, about data | app | #11, #12 | ⬜ |
| 14 | Admin panel | backend + Jinja | #13, #14 | ⬜ |

## Rules

- One feature = one user-visible capability = one issue.
- Every feature traces to an actor/journey in `00-overview.md`.
- Every endpoint and table is owned by exactly one feature.
- Update the status in the PR that finishes the feature.
