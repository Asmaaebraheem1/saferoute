# Responsive layout

The UI is a port of fixed 390 × 844 HTML mockups, so "responsive" is a deliberate design, not
Fluid layout. This page records what it guarantees, where the code for it lives, and what the
tests enforce.

## The model

`DesignFrame` (`mobile/lib/core/widgets/design_frame.dart`) lays every screen out on the
mockup's 390 × 844 canvas and scales that canvas to the device:

```
scale = min(availableWidth / 390, availableHeight / 844)
```

- **Width alone is not enough.** Using only `width / 390` keeps the proportions right but clips
  the bottom of the design on a short screen (a 320 × 480 phone, a landscape window). Fitting
  both dimensions means the whole screen is always visible.
- **The canvas stays 390 wide.** It is laid out inside an `OverflowBox` sized to the design
  canvas and *then* scaled. Without that box the child would be laid out at the device width and
  then scaled, i.e. scaled twice, and every block would come out ~2× too small.
- **Tablets do not stretch the phone layout.** The frame caps at
  `kDesignMaxFrameWidth = 480` logical px and centres, so body text on an 800 px tablet is not
  56 px tall.
- **The OS text scale is clamped** to `[1.0, 1.15]` (`kDesignMaxTextScale`). The canvas is
  already scaled to the device, so an unbounded accessibility scale would scale type twice and
  overflow every fixed-height pill and button the mockups draw.

## System insets

`DesignLayout.topGap` / `bottomGap` (`mobile/lib/core/widgets/design_layout.dart`) convert
`MediaQuery.padding` — which Flutter reports in **logical** pixels — into **design** pixels by
dividing by the current scale (`DesignScale.scaleOf`). A 47 px notch is 42 design px on a 430 px
device but 57 design px on a 320 px one, and the page must clear it either way.

The mockup's own `54` top padding already accounts for a ~24 logical px status bar, so the gap is
`54 + max(0, (inset - 24 × scale) / scale)`: the reference device lands exactly on the design
baseline, and a deeper notch pushes content just enough to stay visible.

## Which pages are frames and which are flows

| kind | pages | how they fit |
|---|---|---|
| Frame pages (absolute mockup coordinates) | home, map filter, search, place details, saved, alerts, profile | `DesignFrame` + `DesignLayout.pagePadding` |
| Flow pages (natural height, scrollable) | login, signup, forgot password, sos, settings, how-it-works, permissions, onboarding | `SingleChildScrollView` + `ConstrainedBox(minHeight)` + `SafeArea(top: false)` |

Flow pages carry `Expanded`/`Spacer` content, so they scroll instead of being squashed on a
small device. They are the ones that break first when a new block is added.

## What the tests enforce

```cmd
cd mobile
flutter test test\layout
```

`test/layout/responsive_layout_test.dart` (18 tests) — the frame contract itself: eight real
device sizes (320 × 480 through a tablet and a landscape window) must render without a
`RenderFlex` overflow, the scale must be a single factor for width and height, a narrow device
must shrink rather than clip, a tablet must not stretch the canvas, the top/bottom gaps must grow
with the notch, and text scales of 1.0 / 1.3 / 2.0 must stay inside the frame.

`test/layout/responsive_screens_test.dart` (52 tests) — the same devices against the **real
screens** (login, signup, sos, permissions, how-it-works, settings), plus Arabic, plus OS text
scale 1.0 / 1.15 / 2.0. It also writes PNGs to `mobile/build/layout-shots/` for a visual check.

`test/layout/flutter_test_config.dart` loads the app's real fonts, because the engine's fallback
font makes every glyph a full em square — "Continue as guest" measures 272 px instead of ~130 px
and reports overflows that do not exist on a device.

`test/design/design_surface_test.dart` is the opposite check: pixel parity against the mockups at
exactly 390 × 844. Both suites have to pass; one protects the design, the other protects every
device that is not the design.

## Fixed while making this pass

- `DesignFrame` scaled twice, so on any device that is not 390 wide every block came out
  smaller than the design (a 320 px phone drew the canvas at 0.37 instead of 0.82).
- Five pages hardcoded `EdgeInsets.fromLTRB(20, 54, 20, 28)` and so ignored the notch and the
  gesture bar on devices that have one.
- The guest button on login was a bare `Text` in a `Row` and overflowed by 0.9 px at a 2× OS
  font scale.
- The login fields inherited the theme's `filled: true`, painting a white box inside the card's
  own box; on a narrow device the two rounded corners read as a doubled edge.

Related: #4
