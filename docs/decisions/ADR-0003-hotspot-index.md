# ADR-0003 — Severity-weighted hex cell index

- **Status:** accepted
- **Date:** 2026-12-03
- **Deciders:** owner + agent

## Context

The map must show where accidents cluster, on a phone, offline-friendly, without recomputing
clustering per request. The stack allows only SQLite and no background workers.

## Decision

Precompute a stable square-cell lattice (~0.43 km², key `lat_bin:lng_bin` from
`backend/app/modules/hotspots/grid.py`) offline with `flask hotspots-rebuild`
(`ml\build_hotspots.py` is a thin wrapper for the same job). Each cell stores collision count, KSI count, a severity-weighted
`risk_index` (0–100), top hour/day/condition, and year-over-year `trend_delta`. Options DBSCAN
clusters are computed in the same run. The result is written to `backend/data/hotspots.geojson` and
mirrored into the `hotspots` table for querying and the admin.

## Consequences

### Positive
- One immutable file serves the whole map; filtering is in-memory, fast, offline-safe.
- Stable cell ids let the app cache cells between releases.
- Same numbers for app, admin and reports (one source).

### Negative / trade-offs
- Rebuilding requires a command (`flask hotspots-rebuild`, `ml\build_hotspots.py`) or the admin button,
  which runs the same aggregation synchronously.
- Cell size is a compromise between resolution and noise; documented in the UI copy.

### Follow-ups
- Optional H3 library swap behind the same `cell_id` contract (today: plain lat/lng lattice, no geo dependency).
- Add per-year comparison endpoint when the trend column is populated for more years.

## Alternatives considered

| Alternative | Why not |
|---|---|
| DBSCAN per request | too slow for a phone map, non-deterministic ordering |
| Cluster only, no grid | no stable key for caching or for "tap a cell" |
| External GIS service | forbidden stack; network dependency |

Related: #7
