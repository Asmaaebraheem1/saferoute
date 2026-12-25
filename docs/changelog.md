# Changelog

User-visible changes, newest first. Link the issue and PR.

## Unreleased

- **fix(sos, saved, reports)**: second review pass (issue #8):
  - SOS "Add a contact" no longer jumps to the profile: it opens a name + phone dialog and appends
    the contact, persisted in `Preferences` (`sos.contacts`); the default localized contacts stay.
  - SOS now reads the device GPS (`geolocator`, Android location permissions added), shows the
    nearest area + coordinates in the location card, and sends `lat`/`lng` with `POST /sos`.
  - `TripsRepository.list()` loops through all pages (`per_page=50`), so the weekly report and saved
    trips tab show every trip instead of freezing at the first 20.
  - Saved places: the add dialog asks for an area or uses the current location instead of writing
    hardcoded Camden coordinates; `POST`/`GET /saved-places` resolve the nearest active area when
    `area_id` is missing (including legacy rows), and unknown area ids return `422`.
  - New strings in EN + AR (`saved.add.*`, `sos.contact.name/phone/error`, `sos.location.locating`).
- **fix(map)**: the home sheet's "Your area right now" card was static — it always showed the
  single highest-risk cell in the whole country (Birmingham) and printed its raw English condition
  (`danger · wet road`) on the Arabic UI. Now:
  - `GET /areas` list items include the same `stats` block as `/areas/{id}` (collisions, KSI rate,
    night/rain, `dangerous_cells`, `worst_cell`, `worst_risk_index`, `last_year`), so search rows
    and the home card have real per-area bands without extra requests.
  - `ApiClient` sends `X-Locale` from the saved locale on every request; `/hotspots`/`/areas`
    return Arabic conditions/names, and `conditionLabel` localizes cached English condition
    strings (`condition.clear/fog/poor/snow/wet/wind` keys added in EN + AR).
  - `home_area_id` from the user profile is persisted in `Preferences` on login/refresh/profile
    update; `MapState.focusArea`/`focusCell` pick the tapped cell → area filter → saved home area →
    area of the worst filtered cell → first area. The card shows the area name, the focused band
    (or the area's `worst_risk_index`), the localized condition (or danger-spot count), updates
    when a marker is tapped or the map filter changes, and taps through to the place screen.
  - `MapFilter` rain matching also recognises the Arabic condition labels; tests added for
    condition localization, `X-Locale`, focus priority and Arabic rain filtering. Issue #6.
- **feat(map, result, compare)**: user review found most screens static (same picture and numbers
  everywhere). Fixed with the approved plan:
  - The map is now the real OpenStreetMap (`flutter_map` + `latlong2`) instead of the fixed SVG
    illustration: hotspot cells sit at their real coordinates, route `geometry` is drawn as
    polylines (route page: selected solid, alternatives dashed; drive page: route + position dot
    moving with elapsed time), and place details map is centred on the cell. The home map has a
    "show route" button that draws the last planned route (`ServiceLocator.lastRoute`) or opens
    the trip check when no route exists. OSM tiles require a data connection; widget tests run
    tile-free.
  - Map filter is real: `Preferences.saveFilter` persists mode/when/serious, `MapFilter` filters
    cells (serious = KSI casualties, night = `top_hour`, rain = wet/poor `top_condition`) and the
    home map reloads it on return. Transport mode seeds the trip check's default mode (hotspots
    carry no per-mode split).
  - Compare page renders the real `/areas/compare` stats: cards show the mode KSI rate and count,
    rows show danger spots (`dangerous_cells`), night and rain KSI rates/counts, and switching
    car/walking re-queries the backend. Backend `GET /areas/compare` and `GET /areas/{id}` accept
    `?mode=car|motorcycle|bicycle|walking` and return `night_*`, `rain_*`, `dangerous_cells`,
    `mode_*` stats; the verdict uses the mode rate (`basis: "mode_ksi_rate"`).
  - Result hero blends place risk with trip conditions (`0.6 * area.worst_risk_index + 0.4 *
    prediction.risk_score`), labelled "Combined: 60% place risk + 40% trip conditions", and the
    "why" rows add place reasons (risk index, KSI share). The place card also shows danger spots
    and night/rain KSI rates. `/predict` keeps its no-location contract.
  - New EN/AR strings (`home.show.route`, `home.hide.route`, `result.blended.note`,
    `result.reason.place.*`, `result.place.night/rain/spots`), synced to `strings_source.json`.
  - Tests: backend `test_area_compare_with_mode_uses_mode_rates`, `test_area_detail_accepts_mode`,
    `test_area_compare_rejects_unknown_mode` + extended compare stats assertions; mobile
    `MapBloc` filter test, `MapFilter`/area-stats parsing tests, fixture geometry fixed to
    GeoJSON `[lng, lat]`. Issue #4.
- **fix(auth)**: the check-trip button no longer fails with `Request failed` once the 30-minute
  access token expires. Two bugs met: `ApiClient._refreshToken()` saved the refreshed pair but never
  re-attached the new access token to the Dio header, so the single retry sent the expired token
  again (the nginx log showed `/trips/plan 401 → /auth/refresh 200 → /trips/plan 401`); and the
  public endpoints using `verify_jwt_in_request(optional=True)` (`/trips/plan`, `/predict`,
  `/ai/explain`, `/sos`) returned 401/422 for any stale or malformed bearer header, even though
  they are guest-allowed. Added `app/core/security.optional_identity()` (valid token → user id,
  anything else → guest) and used it in the four endpoints; the client now attaches the refreshed
  token before retrying, clears the header when the refresh fails, and retries once as a guest when
  a 401 arrives with no refresh token. Required-auth endpoints still return 401/422 for a bad
  token. New tests: `test_public_endpoints_treat_a_stale_token_as_guest` and
  `mobile/test/core/api_client_test.dart` (3 cases). Issue #2.
- **ci**: the backend and mobile workflows now pass again. Backend lint fixed two pre-existing
  findings in `app/modules/predict/weather.py` (line length, `isinstance(wind, int | float)`) and
  `black` was applied; the mobile workflow no longer runs `flutter gen-l10n` (the app uses the
  hand-written `AppLocalizations` delegate, so the step always failed before reaching the tests),
  and `dart format` was applied to `lib` and `test` so the format gate is clean.
- **fix(trips)**: the trip screens now ask where the trip starts and score the trip's own
  conditions, not only the history of the road. Two bugs fell out of user review: the check screen
  had no origin field (it silently used the profile area, shown as "My location"), and every
  destination came back with the same number (0.1148) because the model's contract takes no
  location feature — only hour, day, month, transport, age and the weather/light/surface. The
  check screen now has four steps (origin, destination, when, how), the pickers hide the other
  endpoint, and the same point twice is blocked with a message. `POST /trips/plan` accepts the trip
  conditions (`hour`, `day_of_week`, `month`, `age_band`, `road_type`, `junction_detail`,
  `speed_limit`), scores them with the severity model at the destination coordinates (weather,
  light and surface filled from the forecast when absent), and returns
  `risk_score = 0.6 * hotspot_risk + 0.4 * condition_risk` per route plus a top-level `condition`
  block and `weights`; without `hour` it still returns the hotspot-only score. The result screen
  says the band is about the trip's current conditions and adds a destination place-risk card
  (risk index, recorded collisions, KSI rate from `/areas/{id}`) so different destinations read
  differently; every model factor tag is now localized (EN + AR) instead of falling back to raw
  English. Issue #3.
- **docs**: added `docs/project-full-ar.md` and `deliverables/docs-pdf/project-full-ar.pdf`, a
  single Arabic explanation of the whole project - the Flutter app (26 screens, responsive
  frame, 219 tests), the Flask backend (72 modules, 34 routes, 18 tables, the /admin panel),
  the DfT STATS19 data (581,176 casualties, 2021-2025), the severity model (46 terms, recall
  0.9084, calibration ECE 0.0103, the 77.8% accuracy ceiling, weather weights and the live
  forecast), the test results and the shipped deliverables. `docs/build_pdf.py` now builds
  three PDFs instead of two.
- **feat(predict)**: the journey check now scores the real sky, not an assumed one. The model
  has always had `weather_conditions`, `road_surface_conditions` and `light_conditions`, but
  the client never sent them, so every request arrived as `fine` / `dry` / `daylight` - a 22:00
  trip told the model it was daylight. The server now reads the forecast for the route's
  coordinates and hour from Open-Meteo (no API key) and fills whichever of the three the
  client left empty; an explicit value from the client still wins, so the API is unchanged for
  callers that send one. The response carries `conditions_source` (`forecast` / `request` /
  `default`) so the provenance of each value is visible, the forecast is cached per cell and
  day for 15 minutes, and any failure falls back to the old defaults rather than failing the
  request. WMO codes map onto the training enums; strong wind (>= 40 km/h on a clear sky)
  becomes `wind`, and night becomes `dark_unknown` since the forecast knows the sun but not
  street lighting. Settings: `WEATHER_LOOKUP_ENABLED`, `WEATHER_TIMEOUT_SECONDS`,
  `WEATHER_CACHE_SECONDS`.
  Measured on 581,176 casualties: rain 21.17% KSI against 21.90% for fine - rain raises the
  number of crashes, not their severity, and its weight is only -0.038 against -0.953 for a
  car. Wind (25.59%) and fog (24.53%) are the conditions that actually move the score.
- **fix(mobile)**: the screens now fit every phone instead of only a 390 x 844 one.
  `DesignFrame` scaled its canvas twice (it was laid out at the device width and then scaled
  again), so on a 320 px phone every block came out at 0.37 of the design instead of 0.82; it now
  fits both the width and the height (no more clipped bottoms on a 320 x 480 or in landscape),
  caps at 480 px so a tablet does not stretch a phone layout, and clamps the OS text scale so a
  large-font preference cannot overflow the fixed-height pills. `DesignLayout.topGap`/`bottomGap`
  convert the notch and gesture bar from logical to design pixels, so the five pages that
  hardcoded `fromLTRB(20, 54, 20, 28)` no longer draw under them. Two login bugs fell out of the
  new tests: the guest button overflowed by 0.9 px at a 2x font scale, and the fields inherited
  the theme's `filled: true`, painting a white box inside the card's own box.
  New: `test\layout` (70 tests over eight device sizes, both languages, three text scales) and
  [`docs/responsive-layout.md`](responsive-layout.md).
- **feat(ml)**: the shipped model now pins recall at 90% (`--target-recall 0.90`, threshold 0.12)
  instead of 80%: it flags 90.8% of serious/fatal casualties on the untouched 2025 test year
  (24,267 of 26,715) and misses 2,448 instead of 5,008. Precision drops to 0.269 and accuracy to
  0.396 - documented on purpose, because 76.5% of casualties are slight, so "never serious" already
  scores 0.765 and the best accuracy this feature set can reach (0.769) costs a recall of 0.098.
- **feat(ml)**: `ml/evaluate_splits.py` compares 70/30 vs 80/20 and random vs time-ordered splits and
  prints accuracy, balanced accuracy, precision, recall, F1, ROC-AUC and PR-AUC for each. Result:
  70/30 and 80/20 land within 0.0001 of each other, so the split is not the bottleneck. The pipeline
  keeps the time-ordered split because it is the only one that proves the model generalises to a
  year it never saw.
- **feat(ml)**: the served model is now trained on real UK data instead of the synthetic generator.
  Which DfT files and why: [`docs/ml-training-data.md`](ml-training-data.md) - collision CSV for the
  conditions, casualty CSV for the target and for `transport_mode` / `age_band`, vehicle CSV only as a
  fallback. 581,176 casualties (2021-2025), time split 2021-23 / 2024 / 2025: recall 0.813 at
  threshold 0.16, precision 0.297, PR-AUC 0.398 (random forest benchmark 0.412).
- **fix(ml)**: the loader could not read 2021+ files correctly - it used the retired
  `junction_detail` codebook (so T-junctions and crossroads all became `other`), mapped
  `vehicle_type` 1 (pedal cycle) to `car` and 19 (van) to `bicycle`, hardcoded `age_band` to
  `25-34`, and sent the "high winds" weather codes to `fine`/`rain`/`snow` so `wind` was unreachable.
  It now reads the 2024 junction codebook with a historic fallback, builds one row per casualty, and
  accepts per-year files, lists or globs.
- **feat(ml)**: `ml/download_stats19.py` fetches exactly the three CSVs the pipeline needs.
- **feat(mobile)**: pixel-parity pass — the app now draws edge to edge and every page starts on
  the mockup's 54px rhythm, so screens no longer sit ~24px high; the map painter gained the four
  radial hotspot glows from the mockups; block structure now measures **0.94 mean, 48/52 renders
  >= 0.90** (`scripts/ui_blueprint.py`), with a side-by-side review gallery
  (`scripts/ui_gallery.py` -> `design/gallery/index.html`).
- **fix(mobile)**: the shipped fonts were Latin-only subsets — the "IBM Plex Sans Arabic" files
  contained zero Arabic glyphs, so every Arabic screen rendered tofu boxes. Replaced with the real
  faces from `google/fonts` (890 glyphs, 252 Arabic) plus static Inter instances cut from the
  variable font.
- **fix(mobile)**: `app_localizations.dart` had 34 duplicate keys (a line-inserting merge ran
  twice) which stopped the app from compiling; both maps are now generated from
  `strings_source.json` (379 keys), and `scripts/merge_pending_strings.py` regenerates them instead
  of inserting lines, so it cannot corrupt them again.
- **test(mobile)**: render harness now feeds the mockups' own sample data (five best hours, a
  24-minute arrival past two danger spots) so the parity score measures layout, not fixtures;
  118 tests pass, `flutter analyze` clean.
- **feat(mobile)**: every screen rebuilt 1:1 from the HTML mockups — design tokens (50 colours,
  20 radii, Inter + IBM Plex Sans Arabic), the map screen redrawn from the mockup SVG, and the
  mockups rendered to HTML/PNG (`scripts/render_design.py`) as the comparison target.
- **test(mobile)**: 100 % design-token parity per screen (`scripts/verify_ui_parity.py`), a device
  screenshot harness for all 26 screens in EN + AR (`integration_test/screens_test.dart`), and
  widget render tests that lifted coverage to 67 %.
- **feat(admin)**: admin panel rebuilt on AdminLTE 4 (vendored) with SafeRoute theming.
- **fix(mobile)**: `Localizations.localeOf` called from `initState` (alerts, weekly report, trip
  summary) and an infinite-height `Row` in the compare screen — both found by the device harness.
- **fix(mobile)**: ISO dates kept ASCII digits under the Arabic locale, so `/predict/best-time`
  no longer returns 422.
- **Docs**: rules, skills, INTAKE, 35-page documentation set, issue map.
- **Chore**: CI workflows, issue/PR templates, secret + coverage + smoke scripts.
- **feat(ml)**: training pipeline (`ml/`), model contract, artifact export, hotspot builder.
- **feat(backend)**: Flask app factory, auth, predict, hotspots, trips, admin panel.
- **feat(mobile)**: Flutter app with 26 screens, EN + AR, BLoC, offline cache.

## 1.0.0 — 2026-12-03

- Repository created from the app-bootstrap kit (v1.0.0).
- Status: scaffold + documentation; feature issues #2–#16 open.
