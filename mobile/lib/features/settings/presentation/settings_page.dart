import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import 'bloc/settings_cubit.dart';

/// Port of `design/en/Settings.html` — language segment, the account card, the
/// tools card and the logout card.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  /// Danger alerts switch; kept on the page until the settings model owns it.
  bool _alerts = true;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final prefs = ServiceLocator.instance.preferences;
    // Which pill is lit follows the language the app is currently showing, not the
    // stored preference (they agree in the real app; the locale is the source of truth).
    final arabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: DefaultTextStyle.merge(
        // The mockups leave `line-height` at `normal`, i.e. the font's own metrics
        // (Inter 1.21, IBM Plex Sans Arabic 1.5). Material's default 1.43 inflates
        // every line box and pulls the whole page out of the design's rhythm.
        // The small surcharge is Flutter's own rounding: it truncates a line box
        // to a whole pixel and sits the baseline ~0.5px higher than the browser
        // for the same box, so 1.24 (Inter) / 1.55 (Arabic) land on the mockup.
        style: TextStyle(height: arabic ? 1.55 : 1.24),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            Tokens.s10,
            DesignLayout.topGap(context),
            Tokens.s10,
            Tokens.s12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- header ---------------------------------------------------
              Row(
                children: [
                  _BackChip(onTap: () => _back(context)),
                  const SizedBox(width: Tokens.s6),
                  Expanded(
                    child: Text(
                      l.t('settings.title'),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Tokens.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Tokens.s7),

              // ---- language ------------------------------------------------
              Container(
                padding: const EdgeInsets.all(Tokens.s2),
                decoration: BoxDecoration(
                  color: Tokens.fillTint,
                  borderRadius: BorderRadius.circular(Tokens.rXl),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _LanguagePill(
                        label: 'English',
                        family: Tokens.fontLatin,
                        selected: !arabic,
                        onTap: () => context.read<SettingsCubit>().setLocale(
                              const Locale('en'),
                            ),
                      ),
                    ),
                    Expanded(
                      child: _LanguagePill(
                        label: 'العربية',
                        family: Tokens.fontArabic,
                        selected: arabic,
                        onTap: () => context.read<SettingsCubit>().setLocale(
                              const Locale('ar'),
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Tokens.s7),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ---- account ------------------------------------------
                      _Card(
                        children: [
                          _Row(
                            leading: const _Tile(
                              background: Tokens.primaryTint3,
                              foreground: Tokens.primary,
                              icon: Icons.person_outline_rounded,
                            ),
                            label: l.t('settings.profile'),
                            value: l.transport(prefs.transportMode),
                            onTap: () => context.push('/profile'),
                          ),
                          _Row(
                            leading: const _Tile(
                              background: Tokens.primaryTint3,
                              foreground: Tokens.primary,
                              icon: Icons.place_outlined,
                            ),
                            label: l.t('settings.city'),
                            value: l.t('settings.city.value'),
                            onTap: () => context.go('/home'),
                          ),
                          _Row(
                            leading: const _Tile(
                              background: Tokens.cautionTint,
                              foreground: Tokens.cautionInk,
                              icon: Icons.warning_amber_rounded,
                            ),
                            label: l.t('settings.alerts'),
                            showChevron: false,
                            trailing: _Switch(
                              value: _alerts,
                              onTap: () => setState(() => _alerts = !_alerts),
                            ),
                            onTap: () => setState(() => _alerts = !_alerts),
                          ),
                        ],
                      ),
                      const SizedBox(height: Tokens.s7),

                      // ---- tools --------------------------------------------
                      _Card(
                        children: [
                          _Row(
                            leading: const _Tile(
                              background: Tokens.primaryTint3,
                              foreground: Tokens.primary,
                              icon: Icons.bookmark_border_rounded,
                            ),
                            label: l.t('settings.saved'),
                            onTap: () => context.push('/saved'),
                          ),
                          _Row(
                            leading: const _Tile(
                              background: Tokens.safeTint,
                              foreground: Tokens.safeInk,
                              icon: Icons.bar_chart_rounded,
                            ),
                            label: l.t('settings.weekly'),
                            onTap: () => context.push('/weekly'),
                          ),
                          _Row(
                            leading: const _Tile(
                              background: Tokens.safeTint,
                              foreground: Tokens.safeInk,
                              icon: Icons.compare_arrows_rounded,
                            ),
                            label: l.t('settings.compare'),
                            onTap: () => context.push('/compare'),
                          ),
                          _Row(
                            leading: const _Tile(
                              background: Tokens.dangerTint,
                              foreground: Tokens.dangerInk,
                              icon: Icons.phone_in_talk_outlined,
                            ),
                            label: l.t('settings.sos'),
                            onTap: () => context.push('/sos'),
                          ),
                          _Row(
                            leading: const _Tile(
                              background: Tokens.fillQuiet,
                              foreground: Tokens.muted,
                              icon: Icons.info_outline_rounded,
                            ),
                            label: l.t('settings.how.plain'),
                            last: true,
                            onTap: () => context.push('/how-it-works'),
                          ),
                        ],
                      ),
                      const SizedBox(height: Tokens.s7),

                      // ---- logout ------------------------------------------
                      _Card(
                        children: [
                          _Row(
                            leading: Icon(
                              Icons.logout_rounded,
                              size: 20,
                              color: Tokens.dangerInk,
                              semanticLabel: l.t('auth.logout'),
                            ),
                            label: l.t('auth.logout'),
                            color: Tokens.dangerInk,
                            last: true,
                            onTap: () {
                              context.read<AuthBloc>().add(
                                    const AuthLogoutRequested(),
                                  );
                              context.go('/login');
                            },
                          ),
                        ],
                      ),
                    ],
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

class _BackChip extends StatelessWidget {
  const _BackChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          // The mockup's 48px chip carries a 1px border *outside* it, so it
          // occupies 50px in the layout (and sets the header row's height).
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          child: Icon(
            rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
            size: 20,
            color: Tokens.ink,
          ),
        ),
      ),
    );
  }
}

class _LanguagePill extends StatelessWidget {
  const _LanguagePill({
    required this.label,
    required this.family,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String family;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Semantics(
        selected: selected,
        button: true,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Tokens.surface : null,
            borderRadius: BorderRadius.circular(Tokens.r13),
            boxShadow: selected ? Tokens.shadowSoft : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: family,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: selected ? Tokens.ink : Tokens.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r3xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(children: children),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.label,
    required this.onTap,
    this.value,
    this.trailing,
    this.showChevron = true,
    this.color,
    this.last = false,
  });

  final Widget leading;
  final String label;
  final VoidCallback onTap;
  final String? value;
  final Widget? trailing;
  final bool showChevron;
  final Color? color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsetsDirectional.fromSTEB(
          Tokens.s8,
          0,
          Tokens.s8,
          0,
        ),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Tokens.lineSoft)),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: color ?? Tokens.ink,
                ),
              ),
            ),
            if (value != null) ...[
              Text(
                value!,
                style: const TextStyle(fontSize: 14, color: Tokens.muted),
              ),
              const SizedBox(width: Tokens.s6),
            ],
            if (trailing != null) trailing!,
            if (showChevron)
              Icon(
                rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                size: 16,
                color: Tokens.subtle,
              ),
          ],
        ),
      ),
    );
  }
}

/// 36 × 36 rounded icon tile in front of a settings row.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.background,
    required this.foreground,
    required this.icon,
  });

  final Color background;
  final Color foreground;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(Tokens.rMd),
      ),
      child: Icon(icon, size: 19, color: foreground),
    );
  }
}

/// 52 × 32 pill switch drawn exactly like the mockup track + thumb.
class _Switch extends StatelessWidget {
  const _Switch({required this.value, required this.onTap});

  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 32,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? Tokens.primary : Tokens.lineStrong,
          borderRadius: BorderRadius.circular(Tokens.r99),
        ),
        child: Row(
          mainAxisAlignment:
              value ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: Tokens.surface,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
