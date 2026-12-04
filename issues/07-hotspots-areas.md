# feat(hotspots): GeoJSON layer, cell detail, timeline and areas API

## Context / why

The map and place details need a precomputed, stable hotspot layer and area aggregates.

## Goal

`GET /hotspots` serves GeoJSON cells; cell detail and timeline explain them; `/areas` provides search
and aggregates.

## Scope

- In: hotspot build + load, GeoJSON endpoint, detail/timeline, areas list/detail/compare, band thresholds in meta
- Out: live clustering per request, external GIS

## Acceptance criteria

1. `/hotspots?year=2025` returns a valid FeatureCollection within `limit`.
2. `bbox` and `min_risk` filter correctly; invalid values → 422.
3. Cell detail aggregates equal the stored row values.
4. `/areas` matches EN and AR names; compare returns a winner.
5. Loading time is O(1) from the in-memory layer (no per-request file read).

## Tasks

- [ ] `modules/hotspots/` (loader, repo, service, routes)
- [ ] `modules/areas/` (repo, service, routes)
- [ ] `ml/build_hotspots.py` output committed + loader validation
- [ ] tests: geojson shape, filters, aggregates

## Affected areas

backend

## Test plan

- Unit: scoring + band mapping
- API: geojson, filters, detail, timeline, areas
- Manual: open the map after seeding

## Documentation to update

- `docs/features/03-map.md`, `docs/features/07-place-details.md`, `docs/06-api-reference.md`, ADR-0003

## References

- Feature pages: 03, 07. Part of #1
- Branch: `dev/7-<slug>`
