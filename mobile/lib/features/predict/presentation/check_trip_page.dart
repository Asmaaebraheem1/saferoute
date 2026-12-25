import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/widgets/async_view.dart';
import '../../map/domain/area.dart';

/// Port of `design/en/Check.html` — 3 numbered questions, one destination field.
class CheckTripPage extends StatefulWidget {
  const CheckTripPage({
    super.key,
    this.initialCellId,
    this.initialAreaId,
    this.initialLat,
    this.initialLng,
  });

  final String? initialCellId;
  final int? initialAreaId;
  final double? initialLat;
  final double? initialLng;

  @override
  State<CheckTripPage> createState() => _CheckTripPageState();
}

class _CheckTripPageState extends State<CheckTripPage> {
  /// Travel modes, in mockup order (car, motorbike, bicycle, walking).
  static const _modes = ['car', 'motorcycle', 'bicycle', 'walking'];

  /// Hour each "Later" slot leaves at.
  static const _slotHours = [8, 12, 18, 21];

  static const _modeIcons = <String, IconData>{
    'car': Icons.directions_car_outlined,
    'motorcycle': Icons.two_wheeler_outlined,
    'bicycle': Icons.directions_bike_outlined,
    'walking': Icons.directions_walk_outlined,
  };

  List<Area> _areas = const [];
  Area? _origin;
  Area? _destination;
  String _mode = 'car';

  /// The mockup opens on "Later · Night": the four time slots are visible and Night is picked.
  bool _leaveNow = false;
  int _slot = 3;
  bool _busy = false;
  bool _loadingAreas = true;

  @override
  void initState() {
    super.initState();
    // The map filter's travel mode (falling back to the profile's) seeds the default.
    _mode = ServiceLocator.instance.preferences.filterMode;
    _loadAreas();
  }

  Future<void> _loadAreas() async {
    try {
      final areas = await ServiceLocator.instance.hotspotsRepository.areas();
      if (!mounted) return;
      setState(() {
        _areas = areas;
        _loadingAreas = false;
        _origin = widget.initialAreaId == null
            ? (areas.isEmpty ? null : areas.first)
            : areas
                .where((area) => area.id == widget.initialAreaId)
                .firstOrNull;
        _origin ??= areas.isEmpty ? null : areas.first;
        _destination =
            areas.where((area) => area.id != _origin?.id).firstOrNull;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingAreas = false);
    }
  }

  Future<void> _pickArea({required bool origin}) async {
    final l = AppLocalizations.of(context);
    if (_areas.isEmpty) return;
    final excludeId = origin ? _destination?.id : _origin?.id;
    final choices = _areas.where((area) => area.id != excludeId).toList();
    final picked = await showModalBottomSheet<Area>(
      context: context,
      backgroundColor: Tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Tokens.rSheet),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: Tokens.s8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Tokens.s9,
                Tokens.s4,
                Tokens.s9,
                Tokens.s6,
              ),
              child: Text(
                l.t(origin ? 'check.q.origin' : 'check.q.dest'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Tokens.ink,
                ),
              ),
            ),
            ...choices.map(
              (area) => ListTile(
                title: Text(
                  area.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Tokens.ink,
                  ),
                ),
                subtitle: Text(
                  area.region,
                  style: const TextStyle(fontSize: 13, color: Tokens.muted),
                ),
                onTap: () => Navigator.of(sheetContext).pop(area),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        if (origin) {
          _origin = picked;
        } else {
          _destination = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    if (widget.initialCellId == null &&
        (_origin == null || _destination == null)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.t('check.need.points'))));
      return;
    }
    if (_origin != null &&
        _destination != null &&
        _origin!.id == _destination!.id) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.t('check.same.points'))));
      return;
    }
    setState(() => _busy = true);
    final now = DateTime.now();
    final departure = _leaveNow
        ? now
        : DateTime(now.year, now.month, now.day, _slotHours[_slot]);
    try {
      final plan = await ServiceLocator.instance.tripsRepository.plan(
        originLat: widget.initialLat ?? _origin!.lat,
        originLng: widget.initialLng ?? _origin!.lng,
        destLat: _destination?.lat ?? widget.initialLat ?? _origin!.lat,
        destLng: _destination?.lng ?? widget.initialLng ?? _origin!.lng,
        originAreaId: _origin?.id,
        destAreaId: _destination?.id,
        transportMode: _mode,
        when: departure.toUtc().toIso8601String(),
        hour: departure.hour,
        dayOfWeek: departure.weekday,
        month: departure.month,
        ageBand: ServiceLocator.instance.preferences.ageBand,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      // The home map's "show route" button draws this route later.
      ServiceLocator.instance.lastRoute.remember(plan.safest);
      await context.push(
        '/result',
        extra: {
          'plan': plan,
          'hour': departure.hour,
          'dayOfWeek': departure.weekday,
          'month': departure.month,
          'mode': _mode,
          'originName': _origin?.name ?? '',
          'destLat': _destination?.lat ?? widget.initialLat,
          'destLng': _destination?.lng ?? widget.initialLng,
          'destAreaId': _destination?.id,
          'destName': _destination?.name ?? '',
        },
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      // The mockups leave `line-height` at `normal` (Inter 1.211, IBM Plex Sans Arabic 1.5).
      // Material 3's typography carries its own (1.43) heights which survive the theme merge and
      // make every text block a few px taller than the design, so the page pins them here.
      body: DefaultTextStyle.merge(
        style: TextStyle(height: isArabic ? 1.5 : 1.211),
        child: SafeArea(
          // The mockup's `padding-top:54px` already covers the status bar; adding the inset here
          // would push every block 24 px down the frame.
          top: false,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              Tokens.s10,
              DesignLayout.topGap(context),
              Tokens.s10,
              Tokens.s14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(title: l.t('check.title')),
                const SizedBox(height: Tokens.s12),
                Expanded(
                  child: _loadingAreas
                      ? const LoadingView()
                      : SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // ---- 1 · origin --------------------------------
                              _Block(
                                label: '1',
                                question: l.t('check.q.origin'),
                                child: _DestinationField(
                                  value: _origin?.name ??
                                      l.t('check.origin.empty'),
                                  onTap: () => _pickArea(origin: true),
                                ),
                              ),
                              const SizedBox(height: Tokens.s12),

                              // ---- 2 · destination ---------------------------
                              _Block(
                                label: '2',
                                question: l.t('check.q.dest'),
                                child: _DestinationField(
                                  value: _destination?.name ??
                                      l.t('check.dest.empty'),
                                  onTap: () => _pickArea(origin: false),
                                ),
                              ),
                              const SizedBox(height: Tokens.s12),

                              // ---- 3 · when ----------------------------------
                              _Block(
                                label: '3',
                                question: l.t('check.q.when'),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _Option(
                                            label: l.t('check.when.now'),
                                            selected: _leaveNow,
                                            height: 56,
                                            onTap: () => setState(
                                                () => _leaveNow = true),
                                          ),
                                        ),
                                        const SizedBox(width: Tokens.s5),
                                        Expanded(
                                          child: _Option(
                                            label: l.t('check.when.later'),
                                            selected: !_leaveNow,
                                            height: 56,
                                            onTap: () => setState(
                                                () => _leaveNow = false),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!_leaveNow) ...[
                                      const SizedBox(height: Tokens.s5),
                                      Row(
                                        children: [
                                          for (var i = 0; i < 4; i++) ...[
                                            if (i > 0)
                                              const SizedBox(width: Tokens.s4),
                                            Expanded(
                                              child: _Option(
                                                label: l.t(_slotKeys[i]),
                                                selected: _slot == i,
                                                height: 46,
                                                radius: Tokens.rLg,
                                                fontSize: 14,
                                                onTap: () =>
                                                    setState(() => _slot = i),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: Tokens.s12),

                              // ---- 4 · how -----------------------------------
                              _Block(
                                label: '4',
                                question: l.t('check.q.mode'),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var row = 0; row < 2; row++) ...[
                                      if (row > 0)
                                        const SizedBox(height: Tokens.s5),
                                      Row(
                                        children: [
                                          for (var col = 0; col < 2; col++) ...[
                                            if (col > 0)
                                              const SizedBox(width: Tokens.s5),
                                            Expanded(
                                              child: _ModeTile(
                                                icon: _modeIcons[_modes[
                                                        row * 2 + col]] ??
                                                    Icons
                                                        .directions_car_outlined,
                                                label: l.transport(
                                                  _modes[row * 2 + col],
                                                ),
                                                selected: _mode ==
                                                    _modes[row * 2 + col],
                                                onTap: () => setState(
                                                  () => _mode =
                                                      _modes[row * 2 + col],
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
                              const SizedBox(height: Tokens.s12),

                              // ---- automatic context note --------------------
                              Row(
                                children: [
                                  const Icon(
                                    Icons.cloud_outlined,
                                    size: 18,
                                    color: Tokens.muted,
                                  ),
                                  const SizedBox(width: Tokens.s5),
                                  Expanded(
                                    child: Text(
                                      l.t('check.auto'),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Tokens.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: Tokens.s12),
                _PrimaryButton(
                  label: l.t('check.go'),
                  busy: _busy,
                  onTap: _busy ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _slotKeys = [
    'check.slot.morning',
    'check.slot.noon',
    'check.slot.evening',
    'check.slot.night',
  ];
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
            context.go('/home');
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
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).t('common.back'),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          // The mockup's chip is `width:48px;height:48px` plus a 1 px border and no
          // `box-sizing:border-box`, so it occupies 50 × 50 in the frame.
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          child: const Icon(
            Icons.chevron_left_rounded,
            size: 20,
            color: Tokens.ink,
          ),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.label,
    required this.question,
    required this.child,
  });

  final String label;
  final String question;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The mockup's question line is one `font-size:15px` line at `line-height:normal`: 18.17 px
    // with Inter, 22.5 px with IBM Plex Sans Arabic. Flutter rounds a line box to whole pixels,
    // and three of them per page turn the Arabic 0.5 px into a 1-2 px drift for every section
    // below, so the Arabic line is pinned to 22 px and its gap absorbs the remaining 0.5 px.
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$label · $question',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: isArabic ? 22 / 15 : null,
            color: Tokens.ink,
          ),
        ),
        SizedBox(height: isArabic ? Tokens.s5 + 0.5 : Tokens.s5),
        child,
      ],
    );
  }
}

class _DestinationField extends StatelessWidget {
  const _DestinationField({required this.value, required this.onTap});

  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 64,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: Tokens.s8,
        ),
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
          border: Border.all(color: Tokens.line, width: 2),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.place_outlined,
              size: 22,
              color: Tokens.primary,
            ),
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Tokens.ink,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: Tokens.subtle,
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.height,
    required this.onTap,
    this.radius = Tokens.r2xl,
    this.fontSize = 16,
  });

  final String label;
  final bool selected;
  final double height;
  final VoidCallback onTap;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: Tokens.s3),
        decoration: BoxDecoration(
          color: selected ? Tokens.primaryTint2 : Tokens.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.line,
            width: 2,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            color: selected ? Tokens.primary : Tokens.ink,
          ),
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Tokens.primary : Tokens.ink;
    return GestureDetector(
      onTap: onTap,
      child: Semantics(
        selected: selected,
        child: Container(
          height: 92,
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
              Icon(icon, size: 30, color: color),
              const SizedBox(height: Tokens.s4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Tokens.primary,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
        ),
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Tokens.surface,
                ),
              )
            : Text(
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
