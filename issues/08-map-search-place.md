# feat(mobile): home map, search, place details and map filter

## Context / why

The map is the home screen and the main discovery path for a guest.

## Goal

A guest can open the app, see coloured cells, filter them, search a place and open its details.

## Scope

- In: HomePage with map layer, MapFilterSheet, SearchPage, PlaceDetailsPage, offline cache for cells and areas
- Out: routing to a real provider, turn-by-turn

## Acceptance criteria

1. Cells render for the seeded year, coloured by band, from the cache when offline.
2. Filter changes refetch and keep camera position.
3. Search matches EN and AR names; selecting returns to the caller.
4. Place details show risk index, worst hour, victims, trend, alert-me-here.
5. All four screens in EN + AR, RTL verified.

## Tasks

- [ ] `features/map` (bloc, page, layer widget, filter sheet)
- [ ] `features/search`
- [ ] `features/place`
- [ ] cache reads/writes for hotspots + areas
- [ ] tests: bloc + widget

## Affected areas

mobile

## Test plan

- BLoC: map load/filter/empty, search debounce
- Widget: home renders cells, place details states
- Manual: emulator with backend seeded

## Documentation to update

- `docs/features/03-map.md`, `docs/features/04-search.md`, `docs/features/07-place-details.md`

## References

- Feature pages: 03, 04, 07. Part of #1
- Branch: `dev/8-<slug>`
