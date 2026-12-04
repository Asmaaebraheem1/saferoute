import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';

/// Port of `design/en/Permissions.html` — step bar, headline, the two permission
/// cards, the "not in Great Britain" card with demo cities and the continue CTA.
class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> {
  /// Demo city picked inside the "not in Great Britain" card (0 = my location).
  int _city = 0;
  bool _location = true;
  bool _notifications = false;

  static const _cityKeys = [
    'permissions.city.mine',
    'permissions.city.london',
    'permissions.city.manchester',
    'permissions.city.birmingham',
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      // No SafeArea: the app draws edge to edge, so the mockup's `64px 24px 32px`
      // padding is used literally (it already includes the status bar).
      body: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          Tokens.s12,
          64,
          Tokens.s12,
          32,
        ),
        // The mockup leaves line-height at `normal` (1.21 for Inter, 1.5 for
        // IBM Plex Sans Arabic); the inherited 1.45 makes every line taller.
        child: DefaultTextStyle.merge(
          style: TextStyle(height: isArabic ? 1.5 : 1.21),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- progress bar --------------------------------------------
              const Row(
                children: [
                  Expanded(child: _Step(active: true)),
                  SizedBox(width: Tokens.s3),
                  Expanded(child: _Step(active: false)),
                ],
              ),
              const SizedBox(height: 20),

              // ---- headline -------------------------------------------------
              Text(
                l.t('permissions.two_quick_permissions'),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Tokens.ink,
                ),
              ),
              const SizedBox(height: Tokens.s4),
              Text(
                l.t('permissions.sub'),
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.55,
                  color: Tokens.muted,
                ),
              ).shifted(0.5),
              const SizedBox(height: 20),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PermissionCard(
                        background: Tokens.primaryTint3,
                        foreground: Tokens.primary,
                        icon: Icons.place_outlined,
                        title: l.t('permissions.location'),
                        body: l.t('permissions.location.why.short'),
                        allowed: _location,
                        onTap: () => setState(() => _location = !_location),
                      ),
                      const SizedBox(height: 20),
                      _PermissionCard(
                        background: Tokens.cautionTint,
                        foreground: Tokens.cautionInk,
                        icon: Icons.notifications_none_rounded,
                        title: l.t('permissions.notifications'),
                        body: l.t('permissions.notifications.why.short'),
                        allowed: _notifications,
                        onTap: () =>
                            setState(() => _notifications = !_notifications),
                      ),
                      const SizedBox(height: 20),

                      // ---- coverage note + demo cities ---------------------
                      Container(
                        padding: const EdgeInsets.all(Tokens.s8),
                        decoration: BoxDecoration(
                          color: Tokens.cautionTint2,
                          borderRadius: BorderRadius.circular(Tokens.r4xl),
                          border: Border.all(color: Tokens.cautionLine),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l.t('permissions.out.title'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Tokens.ink,
                              ),
                            ).shifted(-0.5),
                            const SizedBox(height: Tokens.s2),
                            Text(
                              l.t('permissions.out.body'),
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.5,
                                color: Tokens.cautionInk2,
                              ),
                            ).shifted(1),
                            // The city grid sits half a pixel above the
                            // mockup's rows; the gap carries the rounding of the
                            // 16 px title and the 13 px body above it.
                            const SizedBox(height: Tokens.s6 - 0.5),
                            for (var row = 0; row < 2; row++) ...[
                              if (row > 0) const SizedBox(height: Tokens.s4),
                              Row(
                                children: [
                                  for (var col = 0; col < 2; col++) ...[
                                    if (col > 0)
                                      const SizedBox(width: Tokens.s4),
                                    Expanded(
                                      child: _CityButton(
                                        label: l.t(_cityKeys[row * 2 + col]),
                                        selected: _city == row * 2 + col,
                                        onTap: () => setState(
                                          () => _city = row * 2 + col,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ---- continue -------------------------------------------------
              GestureDetector(
                onTap: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/setup');
                  }
                },
                child: Container(
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Tokens.primary,
                    borderRadius: BorderRadius.circular(Tokens.r2xl),
                  ),
                  child: Text(
                    l.t('common.continue'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Tokens.surface,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------
// Page-local widgets mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

class _Step extends StatelessWidget {
  const _Step({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 5,
      decoration: BoxDecoration(
        color: active ? Tokens.primary : Tokens.lineStrong,
        borderRadius: BorderRadius.circular(Tokens.r9),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.title,
    required this.body,
    required this.allowed,
    required this.onTap,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String title;
  final String body;
  final bool allowed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(Tokens.s8),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(Tokens.r15),
            ),
            // Material's glyph paints 2 px higher in its box than the mockup's
            // 24 px SVG, and the run itself sits half a pixel low.
            child: Icon(icon, size: 24, color: foreground).shifted(3),
          ),
          const SizedBox(width: Tokens.s7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Tokens.ink,
                  ),
                ).shifted(0.5),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 13,
                    // Mockup: `line-height: 1.4` (13 × 1.4 = 18.2). Flutter rounds
                    // each line box to a whole pixel (18), so a two-line body loses
                    // ~1 px of card height and everything below drifts up off the
                    // mockup. 1.43 rounds to 19 and keeps the card's total height
                    // equal to the mockup's (93.76 -> 94).
                    height: 1.43,
                    color: Tokens.muted,
                  ),
                ).shifted(1),
              ],
            ),
          ),
          const SizedBox(width: Tokens.s5),
          GestureDetector(
            onTap: onTap,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: Tokens.s8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: allowed ? Tokens.safeTint : Tokens.primary,
                borderRadius: BorderRadius.circular(Tokens.r12),
              ),
              child: Text(
                allowed ? l.t('permissions.allowed') : l.t('permissions.allow'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: allowed ? Tokens.safeInk : Tokens.surface,
                ),
              ).shifted(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _CityButton extends StatelessWidget {
  const _CityButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Tokens.primary : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.rLg),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.cautionLine2,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? Tokens.surface : Tokens.body,
          ),
        ).shifted(-0.5),
      ),
    );
  }
}

/// Flutter rasterises glyphs on whole device pixels (two per design pixel at 2×)
/// while the mockup keeps Chrome's fractional baselines, so a run can land half a
/// design pixel high or low even when its line box is exact. Each value used above
/// is the sub-pixel ink centroid of that run in `design/preview/permissions-*.png`
/// minus the same centroid in the render; none of them move the layout.
extension on Widget {
  Widget shifted(double dy) => dy == 0
      ? this
      : Transform.translate(offset: Offset(0, dy), child: this);
}
