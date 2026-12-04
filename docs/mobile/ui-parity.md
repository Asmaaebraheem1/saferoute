# UI parity — how the app matches the HTML mockups

The 26 screens come from the HTML mockups in `screens/{en,ar}/`. Those files are bundler
artifacts (React runtime + base64 manifest), so they are decoded once into plain templates and
then rendered:

```
screens/{en,ar}/*.dc.html      raw export (bundler artifact)
        │  scripts/extract/decoded once
        ▼
design/{en,ar}/*.html          decoded template (inline styles, <sc-for>, {{t.*}})
        │  python scripts/render_design.py --shots
        ▼
design/rendered/{en,ar}/…      standalone HTML with every value resolved
design/preview/{en,ar}/…png    390 × 844 screenshots (2× scale)
```

Everything the app draws is defined in those files: colours, radii, font sizes, weights,
spacings, element order and copy in English and Arabic. `design/PORTING.md` holds the rules and
the colour/radius token map used while porting.

## Tokens

`mobile/lib/core/theme/app_tokens.dart` is the single source of truth in the app. It contains every
hex value and every radius that appears in the mockups (50 colours, 20 radii) plus the type scale
and the four shadows. Pages never hardcode a colour or a radius:

```dart
Container(
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    color: Tokens.surface,
    borderRadius: BorderRadius.circular(Tokens.rSheet), // 28px, as in Search.dc.html
    boxShadow: Tokens.shadowSheet,
  ),
)
```

Fonts: **Inter** for Latin, **IBM Plex Sans Arabic** for Arabic, registered in `pubspec.yaml` and
selected by `AppTheme.forLocale(lang)`, so neither script falls back to a system font.

## Frozen geometry

Mockups are 390 × 844 with absolute positions. Two helpers keep that exact geometry on any device:

- `DesignFrame` — lays a screen out in design units and scales it to the device width (used by the
  map screen, where the mockup positions overlays at fixed coordinates).
- `DesignScroll` — same, for mockups taller than one screen.

Content screens use normal Flutter layout with the mockup's paddings and gaps (the mockup's own
`padding: 54px 20px 28px` rhythm), which keeps long content scrollable and still matches the design.

## Fonts

Type is the one part of the port that cannot be faked with tokens, so the app ships the real
faces and the theme picks one per locale: **Inter** for English, **IBM Plex Sans Arabic** for
Arabic (see `AppTheme.forLocale`).

Both are static instances cut from the upstream files in `google/fonts` and subset to the
characters the app can show:

| File | Weights | Glyphs | Size |
|---|---|---|---|
| `assets/fonts/Inter-{400..800}.ttf` | 400 500 600 700 800 | 214 (Latin + punctuation) | ~84 KB each |
| `assets/fonts/IBMPlexSansArabic-{400..700}.ttf` | 400 500 600 700 | 890 (252 Arabic + presentation forms) | ~180 KB each |

Check a font before shipping it — a Latin-only file with an Arabic-sounding name renders every
Arabic string as empty boxes, and no test catches it:

```bash
python3 - <<'EOF'
from fontTools.ttLib import TTFont
import pathlib
for path in sorted(pathlib.Path("assets/fonts").glob("*.ttf")):
    cmap = TTFont(str(path), lazy=True).getBestCmap()
    arabic = sum(1 for cp in cmap if 0x600 <= cp <= 0x6FF)
    print(f"{path.name:32s} glyphs={len(cmap):5d} arabic={arabic:4d}")
EOF
```

## Map art

The map is the one part of the mockups that cannot be expressed as tokens: it is a hand-drawn
390 × 844 SVG (roads, park, water, four radial hotspot glows, route line). Instead of redrawing it
in Dart, the app ships the mockup's own vector:

| Asset | Taken from | Used by |
|---|---|---|
| `assets/map/main.svg` | `design/rendered/en/Main.html` | the map/home screen (`RiskMap`) |
| `assets/map/drive.svg` | `design/rendered/en/Drive.html` | the drive screen, with the live route and position painted on top |
| `assets/map/route.svg` | `design/rendered/en/Route.html` (cropped viewBox) | route screen |
| `assets/map/place.svg` | `design/rendered/en/Place.html` (cropped viewBox) | place details |

Ids inside each file are prefixed (`main-gR`, `drive-gA`, …) so two maps on screen never share a
gradient id. `verify_ui_parity.py` counts these files when checking a screen's colours, because
that is where the map palette is delivered.

## Rendering the app at the mockup's exact size

`test/design/design_surface_test.dart` renders every screen at **390 × 844 with pixel ratio 2**
(the mockup frame, no device status bar, mocked API data) and writes one PNG per screen and
language to `mobile/build/design-shots/`. Those images are pixel-comparable with
`design/preview/{en,ar}/*.png`, and the test fails on any overflow or exception, so a layout
regression cannot pass CI silently.

```bash
cd mobile
flutter test test/design/design_surface_test.dart
```

## Seeing it side by side

```bash
python scripts/ui_gallery.py
```

Writes `design/gallery/index.html`: every screen and language as mockup | app | difference, sorted
worst first, each with its band score. It is the fastest way for a reviewer to judge the port
without running the app — open the file in any browser.

## Pixel parity (the strict check)

Block structure says the cards are in the right order; it does not say the screen looks the same.
`scripts/ui_pixels.py` compares the two images pixel by pixel at the mockup's own size:

```bash
python scripts/ui_pixels.py                  # every render: match % and mean channel error
python scripts/ui_pixels.py settings --worst 15   # the rows with the largest error
python scripts/ui_pixels.py --report          # writes design/PIXELS.md
```

`match` is the share of pixels within 18/255 of the mockup colour per channel. Text is the usual
reason a screen sits below 100 %: a line placed two pixels lower, or a paraphrase, moves every
glyph. Differences of this kind are real work — fix the leading (a forced `StrutStyle`, see below)
or the wording, not the score.

Two findings worth keeping in mind when chasing the last percent:

* **Leading.** The mockups leave `line-height: normal`, i.e. the font's own metrics (~1.20 for
  Inter, ~1.33 for IBM Plex Sans Arabic). Flutter's Material default is 1.45, and
  `TextStyle.height` cannot shrink a line below the font's natural line box — only
  `strutStyle: StrutStyle(fontSize: s, height: h, forceStrutHeight: true)` can. Measured example:
  the best-time hero card is 131 px tall in English and 133 px in Arabic in both images once the
  strut is forced.
* **Copy.** `scripts/verify_copy.py` compares every visible run in the resolved mockup with
  `strings_source.json`; anything reported as missing is either a word we paraphrased (fix it) or
  the design's sample data — street names, clock times — which the app replaces with live data by
  design.

## Parity gate

`scripts/verify_ui_parity.py` extracts every colour, radius, font size and font weight from each
mockup and checks it appears in the corresponding Dart page (directly or via a `Tokens.*` constant,
including the dynamic `bandColor` / `bandTint` helpers). It is the objective definition of "looks
the same":

```bash
python scripts/verify_ui_parity.py            # per-screen table
python scripts/verify_ui_parity.py --missing  # punch list of what is not ported yet
python scripts/verify_ui_parity.py --min 100  # CI-style gate
```

A screen is done when it reports **100 %**, which means: same palette, same corner radii, same type
sizes and weights as the mockup — the remaining difference can only be real data instead of sample
data.

Token parity says *all the design values are present*; it does not say *they are in the right
place*. That is measured separately, per screen, by turning both images into a vertical
"blueprint":

```bash
python scripts/ui_blueprint.py main --lang en   # mockup bands vs app bands, side by side
python scripts/ui_blueprint.py --report         # design/PARITY.md: every screen, every language
```

Each image is reduced to horizontal bands (a run of rows sharing a dominant colour family) and the
app's bands are matched against the mockup's, weighted by height. `1.00` = every block sits where
the mockup puts it; `0.4x` = blocks are missing, reordered or shifted by a whole card. The report
also names the biggest unaccounted block (e.g. `y452-753 bg (211px unaccounted)`), which is the
punch list for that screen.

## Screen map

| Mockup | Flutter page |
|---|---|
| Splash | `features/splash/presentation/splash_page.dart` |
| Onboarding | `features/onboarding/presentation/onboarding_page.dart` |
| Login / Signup / Forgot / Setup | `features/auth/presentation/*` |
| Profile | `features/auth/presentation/profile_page.dart` |
| Main | `features/map/presentation/home_page.dart` |
| Search / Place / Filter | `features/map/presentation/*` |
| Alerts | `features/alerts/presentation/alerts_page.dart` |
| Saved | `features/saved/presentation/saved_page.dart` |
| Check / Result / BestTime | `features/predict/presentation/*` |
| Route / Drive / TripSummary | `features/route/presentation/*` |
| ShareTrip | `features/trips/presentation/share_trip_page.dart` |
| Weekly / Compare | `features/reports/presentation/*` |
| Settings / HowItWorks / Permissions | `features/settings/presentation/*` |
| SOS | `features/emergency/presentation/sos_page.dart` |

## Copy

Wording is taken from the mockups' own translation table (`const T = { en: …, ar: … }`), so the
Arabic is the design's Arabic, not a paraphrase. Parallel work drops new keys into
`design/pending_strings/*.json`, and

```bash
python scripts/merge_pending_strings.py
```

regenerates `mobile/lib/core/localization/strings_source.json` (the single source of truth, sorted
by key) and rebuilds both maps in `app_localizations.dart` from it — so a merge can never leave a
duplicate or half-inserted key. Two people can port two screens without touching the same file.
