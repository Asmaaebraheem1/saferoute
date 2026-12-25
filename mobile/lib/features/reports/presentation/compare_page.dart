import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/widgets/async_view.dart';
import '../../map/domain/area.dart';

/// Port of `design/en/Compare.html` — mode tabs, the two area cards, the 3-row
/// comparison table, the verdict banner, the source note and the save button.
class ComparePage extends StatefulWidget {
  const ComparePage({super.key});

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  static const _modes = ['car', 'walking'];

  List<Area> _areas = const [];
  Area? _a;
  Area? _b;
  AreaComparison? _result;
  String _mode = 'car';
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadAreas();
  }

  Future<void> _loadAreas() async {
    try {
      final areas = await ServiceLocator.instance.hotspotsRepository.areas();
      if (!mounted) return;
      setState(() {
        _areas = areas;
        _a = areas.isNotEmpty ? areas.first : null;
        _b = areas.length > 1 ? areas[1] : null;
        _loading = false;
      });
      await _compare();
    } on ApiException {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _compare() async {
    if (_a == null || _b == null || _a!.id == _b!.id) return;
    setState(() => _busy = true);
    try {
      final comparison = await ServiceLocator.instance.hotspotsRepository
          .compare(_a!.id, _b!.id, mode: _mode);
      if (!mounted) return;
      setState(() {
        _result = comparison;
        _busy = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  /// Swaps the picked area of one side through the area list, then re-compares.
  Future<void> _pick({required bool first}) async {
    if (_areas.isEmpty) return;
    final picked = await showModalBottomSheet<Area>(
      context: context,
      backgroundColor: Tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(Tokens.rSheet)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: Tokens.s8),
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                Tokens.s9,
                Tokens.s4,
                Tokens.s9,
                Tokens.s6,
              ),
              child: Text(
                AppLocalizations.of(context).t('compare.pick'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Tokens.ink,
                ),
              ),
            ),
            ..._areas.map(
              (area) => ListTile(
                title: Text(
                  area.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Tokens.ink,
                  ),
                ),
                onTap: () => Navigator.of(sheetContext).pop(area),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (first) {
        _a = picked;
      } else {
        _b = picked;
      }
      _result = null;
    });
    await _compare();
  }

  /// The stats-bearing area from `/areas/compare`; before the first answer only the
  /// stat-less list entry is known.
  Area? get _areaA => _result?.a ?? _a;
  Area? get _areaB => _result?.b ?? _b;

  /// The comparison rate for the chosen mode (falls back to all-collision KSI).
  double? _rateFor(Area? area) => area?.modeKsiRate ?? area?.ksiRate;

  String _bandFor(Area? area) {
    final rate = _rateFor(area);
    if (rate == null) return 'safe';
    // The API returns a KSI rate; the app's band cut-offs are out of 100.
    if (rate >= AppConfig.dangerAt / 100) return 'danger';
    if (rate >= AppConfig.cautionAt / 100) return 'caution';
    return 'safe';
  }

  String _countFor(Area? area) =>
      area?.dangerousCells == null ? '—' : '${area!.dangerousCells}';

  /// `38% · 162` — the KSI rate and how many collisions it was measured over.
  String _rateLabel(double? rate, int? count) {
    if (rate == null || count == null) return '—';
    return '${(rate * 100).round()}% · $count';
  }

  String _verdictText(AppLocalizations l) {
    final result = _result;
    if (result == null) return l.t('compare.similar');
    if (result.safer == 'similar') return l.t('compare.similar');
    final winner = result.safer == 'a' ? result.a : result.b;
    return l.t(
      _mode == 'walking' ? 'compare.verdict.walking' : 'compare.verdict.car',
      {'area': winner.name},
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      // No SafeArea: the app draws edge to edge, so the mockup's `54px 20px 28px`
      // padding is used literally (it already includes the status bar).
      body: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          Tokens.s10,
          DesignLayout.topGap(context),
          Tokens.s10,
          Tokens.s14,
        ),
        // The mockup leaves line-height at `normal`: the font's own line box, measured
        // against `design/preview` as ~1.211 for Inter and ~1.55 for IBM Plex Sans Arabic.
        child: DefaultTextStyle.merge(
          style: TextStyle(
            height: Localizations.localeOf(context).languageCode == 'ar'
                ? 1.55
                : 1.211,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(title: l.t('compare.title')),
              const SizedBox(height: Tokens.s7),
              _ModeTabs(
                modes: _modes,
                selected: _mode,
                onPick: (mode) {
                  if (mode == _mode) return;
                  setState(() => _mode = mode);
                  _compare();
                },
              ),
              const SizedBox(height: Tokens.s7),
              Expanded(
                child: _loading
                    ? const LoadingView()
                    : SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // IntrinsicHeight keeps both cards the same height inside the
                            // scroll view (a bare `stretch` would ask for infinite height).
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _AreaCard(
                                      caption: l.t('compare.area.a'),
                                      name: _areaA?.name ?? '\u2014',
                                      band: _bandFor(_areaA),
                                      detail: _rateLabel(
                                        _areaA?.modeKsiRate,
                                        _areaA?.modeCollisions,
                                      ),
                                      onTap: () => _pick(first: true),
                                    ),
                                  ),
                                  const SizedBox(width: Tokens.s5),
                                  Expanded(
                                    child: _AreaCard(
                                      caption: l.t('compare.area.b'),
                                      name: _areaB?.name ?? '\u2014',
                                      band: _bandFor(_areaB),
                                      detail: _rateLabel(
                                        _areaB?.modeKsiRate,
                                        _areaB?.modeCollisions,
                                      ),
                                      onTap: () => _pick(first: false),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: Tokens.s7),
                            _CompareTable(
                              rows: [
                                (
                                  l.t('compare.row.spots'),
                                  _countFor(_areaA),
                                  _countFor(_areaB),
                                ),
                                (
                                  l.t('compare.row.night'),
                                  _rateLabel(
                                    _areaA?.nightKsiRate,
                                    _areaA?.nightCollisions,
                                  ),
                                  _rateLabel(
                                    _areaB?.nightKsiRate,
                                    _areaB?.nightCollisions,
                                  ),
                                ),
                                (
                                  l.t('compare.row.rain'),
                                  _rateLabel(
                                    _areaA?.rainKsiRate,
                                    _areaA?.rainCollisions,
                                  ),
                                  _rateLabel(
                                    _areaB?.rainKsiRate,
                                    _areaB?.rainCollisions,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: Tokens.s7),
                            _VerdictBanner(
                              label: l.t('compare.result'),
                              verdict: _verdictText(l),
                              busy: _busy,
                            ),
                            const SizedBox(height: Tokens.s7),
                            Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: Tokens.s3,
                              ),
                              child: Text(
                                l.t('compare.note'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.5,
                                  color: Tokens.subtle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: Tokens.s7),
              _PrimaryButton(
                label: l.t('compare.save'),
                onTap: () => context.push('/saved'),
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

class _Header extends StatelessWidget {
  const _Header({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _BackChip(onTap: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/settings');
          }
        }),
        const SizedBox(width: Tokens.s6),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Tokens.ink,
            ),
          ),
        ),
      ],
    );
  }
}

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
          // Mockup: `48px` plus a 1px border each side (content-box) => 50 x 50.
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

class _ModeTabs extends StatelessWidget {
  const _ModeTabs({
    required this.modes,
    required this.selected,
    required this.onPick,
  });

  final List<String> modes;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(Tokens.s2),
      decoration: BoxDecoration(
        color: Tokens.fillTint,
        borderRadius: BorderRadius.circular(Tokens.rXl),
      ),
      child: Row(
        children: [
          for (final mode in modes)
            Expanded(
              child: GestureDetector(
                onTap: () => onPick(mode),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: mode == selected ? Tokens.surface : null,
                    borderRadius: BorderRadius.circular(Tokens.r13),
                    boxShadow: mode == selected ? Tokens.shadowSoft : null,
                  ),
                  child: Text(
                    l.t(
                      mode == 'walking'
                          ? 'compare.tab.walking'
                          : 'compare.tab.car',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: mode == selected ? Tokens.ink : Tokens.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AreaCard extends StatelessWidget {
  const _AreaCard({
    required this.caption,
    required this.name,
    required this.band,
    required this.onTap,
    this.detail,
  });

  final String caption;
  final String name;
  final String band;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(Tokens.rLg),
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r3xl),
          border: Border.all(color: Tokens.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              caption,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Tokens.subtle,
              ),
            ),
            const SizedBox(height: Tokens.s4),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Tokens.ink,
              ),
            ),
            const SizedBox(height: Tokens.s4),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Tokens.s6,
                vertical: Tokens.s2,
              ),
              decoration: BoxDecoration(
                color: Tokens.bandTint(band),
                borderRadius: BorderRadius.circular(Tokens.rPill),
              ),
              child: Text(
                l.riskBand(band),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Tokens.bandInk(band),
                ),
              ),
            ),
            if (detail != null && detail != '\u2014') ...[
              const SizedBox(height: Tokens.s3),
              Text(
                detail!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Tokens.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompareTable extends StatelessWidget {
  const _CompareTable({required this.rows});

  /// (label, A value, B value)
  final List<(String, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              // Mockup: `min-height:62px` plus a 1px bottom border (content-box) => 63.
              constraints: const BoxConstraints(minHeight: 63),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: Tokens.s8,
              ),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Tokens.lineSoft)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Tokens.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: Tokens.s4),
                  SizedBox(
                    width: 84,
                    child: Text(
                      rows[i].$2,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Tokens.ink,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 84,
                    child: Text(
                      rows[i].$3,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Tokens.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _VerdictBanner extends StatelessWidget {
  const _VerdictBanner({
    required this.label,
    required this.verdict,
    required this.busy,
  });

  final String label;
  final String verdict;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Tokens.s9,
        Tokens.s8,
        Tokens.s9,
        Tokens.s8,
      ),
      decoration: BoxDecoration(
        color: Tokens.safeTint,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Tokens.safe,
              borderRadius: BorderRadius.circular(Tokens.rLg),
            ),
            alignment: Alignment.center,
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Tokens.surface,
                    ),
                  )
                : const Icon(
                    Icons.check_rounded,
                    size: 22,
                    color: Tokens.surface,
                  ),
          ),
          const SizedBox(width: Tokens.s6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Tokens.safeDeep,
                  ),
                ),
                const SizedBox(height: Tokens.s1),
                Text(
                  verdict,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Tokens.safeInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Tokens.primary,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Tokens.surface,
          ),
        ),
      ),
    );
  }
}
