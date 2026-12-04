import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import 'bloc/auth_bloc.dart';

/// Profile setup — port of `design/en/Setup.html`.
class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  static const _modes = ['car', 'motorcycle', 'bicycle', 'walking'];
  static const _modeIcons = [
    Icons.directions_car_outlined,
    Icons.two_wheeler_outlined,
    Icons.pedal_bike_outlined,
    Icons.directions_walk_rounded,
  ];

  /// The API stores five-year bands, the mockup shows four wider groups, so each
  /// chip covers the stored bands in its range and saves the first of them.
  static const _ageChips = [
    ('setup.age.1', '16-24', ['16-24']),
    ('setup.age.2', '25-34', ['25-34', '35-44']),
    ('setup.age.3', '45-54', ['45-54', '55-64']),
    ('setup.age.4', '65+', ['65+']),
  ];

  late String _mode;
  late String _band;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final prefs = ServiceLocator.instance.preferences;
    _mode = prefs.transportMode;
    _band = prefs.ageBand;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await ServiceLocator.instance.preferences.saveProfile(
      transportMode: _mode,
      ageBand: _band,
    );
    if (!mounted) return;
    if (ServiceLocator.instance.preferences.isLoggedIn) {
      context.read<AuthBloc>().add(
            AuthProfileUpdated(transportMode: _mode, ageBand: _band),
          );
    }
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 64, 24, 32),
                // The mockup leaves line-height at `normal` (1.21 for Inter, 1.5 for
                // IBM Plex Sans Arabic); the inherited 1.45 makes every line box
                // taller and pushes the whole form down.
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    height: Localizations.localeOf(context).languageCode == 'ar'
                        ? 1.5
                        : 1.21,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ---- progress -------------------------------------
                      const Row(
                        children: [
                          Expanded(child: _ProgressBar()),
                          SizedBox(width: 6),
                          Expanded(child: _ProgressBar()),
                        ],
                      ),
                      const SizedBox(height: 22),
                      // ---- heading --------------------------------------
                      Text(
                        l.t('setup.about.title'),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: Tokens.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l.t('setup.about.sub'),
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.55,
                          color: Tokens.muted,
                        ),
                      ),
                      const SizedBox(height: 22),
                      // ---- travel mode ----------------------------------
                      Text(
                        l.t('setup.mode.q'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Tokens.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _ModeTile(
                              label: l.transport(_modes[0]),
                              icon: _modeIcons[0],
                              selected: _mode == _modes[0],
                              onTap: () => setState(() => _mode = _modes[0]),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ModeTile(
                              label: l.transport(_modes[1]),
                              icon: _modeIcons[1],
                              selected: _mode == _modes[1],
                              onTap: () => setState(() => _mode = _modes[1]),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _ModeTile(
                              label: l.transport(_modes[2]),
                              icon: _modeIcons[2],
                              selected: _mode == _modes[2],
                              onTap: () => setState(() => _mode = _modes[2]),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ModeTile(
                              label: l.transport(_modes[3]),
                              icon: _modeIcons[3],
                              selected: _mode == _modes[3],
                              onTap: () => setState(() => _mode = _modes[3]),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      // ---- age group ------------------------------------
                      Text(
                        l.t('setup.age.q'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Tokens.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (var i = 0; i < _ageChips.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: _AgeChip(
                                label: l.t(_ageChips[i].$1),
                                selected: _ageChips[i].$3.contains(_band),
                                onTap: () => setState(
                                  () => _band = _ageChips[i].$2,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l.t('setup.age.why'),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Tokens.subtle,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 22),
                      // ---- start ----------------------------------------
                      SizedBox(
                        height: 58,
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: Tokens.primary,
                            disabledBackgroundColor: Tokens.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(Tokens.r2xl),
                            ),
                          ),
                          child: Text(
                            l.t('setup.start'),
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
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------
// Widgets below mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

class _ProgressBar extends StatelessWidget {
  const _ProgressBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 5,
      decoration: BoxDecoration(
        color: Tokens.primary,
        borderRadius: BorderRadius.circular(Tokens.r9),
      ),
    );
  }
}

/// 96-tall travel-mode tile: icon over label, 2px border, primary tint when picked.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Tokens.primary : Tokens.ink;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 96,
        decoration: BoxDecoration(
          color: selected ? Tokens.primaryTint2 : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.line,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: ink),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 48-tall age chip: 14 radius, 2px border, solid blue when picked.
class _AgeChip extends StatelessWidget {
  const _AgeChip({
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
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Tokens.primary : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.rLg),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.line,
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? Tokens.surface : Tokens.ink,
          ),
        ),
      ),
    );
  }
}
