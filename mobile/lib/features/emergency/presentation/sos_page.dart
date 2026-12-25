import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/location/location_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../domain/emergency_contact.dart';

/// Port of `design/en/SOS.html` — the SOS ring, the location card, the contacts
/// card with its switches and the "calling" banner.
class SosPage extends StatefulWidget {
  const SosPage({super.key});

  @override
  State<SosPage> createState() => _SosPageState();
}

class _SosPageState extends State<SosPage> {
  List<EmergencyContact> _contacts = List.of(defaultSosContacts);
  List<bool> _enabled = List.filled(defaultSosContacts.length, true);

  bool _calling = false;
  List<String> _dial = const ['999', '112'];
  DeviceLocation? _position;
  String? _nearAreaName;

  int get _enabledCount => _enabled.where((value) => value).length;

  String get _primaryDial => _dial.isEmpty ? '999' : _dial.first;

  @override
  void initState() {
    super.initState();
    final stored = EmergencyContact.decodeEach(
      ServiceLocator.instance.preferences.sosContacts,
    );
    if (stored.isNotEmpty) {
      _contacts = stored;
      _enabled = List.filled(stored.length, true);
    }
    _loadLocation();
  }

  /// Reads the device GPS once; keeps the "not available" copy on failure.
  Future<void> _loadLocation() async {
    final location = await ServiceLocator.instance.locationService.current();
    if (!mounted || location == null) return;
    String? areaName;
    try {
      final areas = await ServiceLocator.instance.hotspotsRepository.areas();
      if (areas.isNotEmpty) {
        final nearest = areas.reduce((a, b) {
          final da = (a.lat - location.lat) * (a.lat - location.lat) +
              (a.lng - location.lng) * (a.lng - location.lng);
          final db = (b.lat - location.lat) * (b.lat - location.lat) +
              (b.lng - location.lng) * (b.lng - location.lng);
          return da <= db ? a : b;
        });
        areaName = nearest.name;
      }
    } catch (_) {
      // Area label is optional; the coordinates are still real.
    }
    if (!mounted) return;
    setState(() {
      _position = location;
      _nearAreaName = areaName;
    });
  }

  String _locationText(AppLocalizations l) {
    final pos = _position;
    if (pos == null) return l.t('sos.location.unknown');
    // Isolate the Latin digits so RTL does not reorder the comma/signs.
    final coords =
        '\u2066${pos.lat.toStringAsFixed(4)}, ${pos.lng.toStringAsFixed(4)}\u2069';
    final name = _nearAreaName;
    return name == null || name.isEmpty ? coords : '$name · $coords';
  }

  /// Records the press (so the event is auditable) and opens the dialer.
  Future<void> _toggleCall() async {
    if (_calling) {
      setState(() => _calling = false);
      return;
    }
    setState(() => _calling = true);
    try {
      final dial = await ServiceLocator.instance.alertsRepository.sos(
        lat: _position?.lat,
        lng: _position?.lng,
      );
      if (!mounted) return;
      setState(() => _dial = dial);
    } catch (_) {
      // The dialer still opens with the local default when the API is down.
    }
    await _openDialer(_primaryDial);
  }

  Future<void> _addContact() async {
    final contact = await showDialog<EmergencyContact>(
      context: context,
      builder: (_) => const _AddContactDialog(),
    );
    if (contact == null || !mounted) return;
    final updated = [..._contacts, contact];
    setState(() {
      _contacts = updated;
      _enabled = [..._enabled, true];
    });
    await ServiceLocator.instance.preferences.saveSosContacts(
      EmergencyContact.encodeEach(updated),
    );
  }

  Future<void> _openDialer(String number) async {
    final uri = Uri.parse('tel:$number');
    if (!await launchUrl(uri)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(number)));
    }
  }

  void _toggleContact(int index) {
    setState(() => _enabled[index] = !_enabled[index]);
  }

  String _initial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final rtl = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: DefaultTextStyle.merge(
        // The mockups leave `line-height` at `normal` (the font's own metrics:
        // Inter 1.21, IBM Plex Sans Arabic 1.5); Material's 1.43 inflates them.
        // The 0.05 on the Arabic side is Flutter's line-box rounding, which would
        // otherwise sit every Arabic baseline half a pixel above the mockup.
        style: TextStyle(height: rtl ? 1.55 : 1.21),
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
              // ---- header ---------------------------------------------------
              Row(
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
                      l.t('sos.title'),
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

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ---- SOS ring --------------------------------------
                      Padding(
                        // Mockup: `padding: 6px 0 2px`. Its 3-line caption is
                        // 3 x 19.5 = 58.5px; Flutter rounds each line box up to
                        // 20, so the tail gives the 1.5px back and the location
                        // card below stays on the design's grid.
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          0,
                          Tokens.s3,
                          0,
                          0.5,
                        ),
                        child: Column(
                          children: [
                            _SosButton(
                              calling: _calling,
                              title: l.t('sos.short'),
                              subtitle: _calling
                                  ? l.t('sos.tap.cancel')
                                  : l.t('sos.press'),
                              onTap: _toggleCall,
                            ),
                            const SizedBox(height: Tokens.s6),
                            SizedBox(
                              width: 290,
                              child: Text(
                                l.t('sos.help'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: Tokens.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Tokens.s7),

                      // ---- where you are --------------------------------
                      Container(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          Tokens.s8,
                          Tokens.rLg,
                          Tokens.s8,
                          Tokens.rLg,
                        ),
                        decoration: BoxDecoration(
                          color: Tokens.surface,
                          borderRadius: BorderRadius.circular(Tokens.r3xl),
                          border: Border.all(color: Tokens.line),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Tokens.primaryTint3,
                                borderRadius: BorderRadius.circular(Tokens.rLg),
                              ),
                              child: const Icon(
                                Icons.place_outlined,
                                size: 22,
                                color: Tokens.primary,
                              ),
                            ),
                            const SizedBox(width: Tokens.s6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l.t('sos.location.label'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Tokens.subtle,
                                    ),
                                  ),
                                  const SizedBox(height: Tokens.s1),
                                  Text(
                                    _locationText(l),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Tokens.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Tokens.s7),

                      // ---- contacts caption -----------------------------
                      Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: Tokens.s3,
                        ),
                        child: Text(
                          l.t('sos.contacts.title'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Tokens.subtle,
                          ),
                        ),
                      ),
                      const SizedBox(height: Tokens.s7),

                      // ---- contacts -------------------------------------
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Tokens.surface,
                          borderRadius: BorderRadius.circular(Tokens.r3xl),
                          border: Border.all(color: Tokens.line),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < _contacts.length; i++)
                              _ContactRow(
                                initial: _initial(
                                  _contacts[i].displayName(l),
                                ),
                                name: _contacts[i].displayName(l),
                                relation: _contacts[i].subtitle(l),
                                accent: i.isOdd,
                                enabled: _enabled[i],
                                showDivider: true,
                                onTap: () => _toggleContact(i),
                              ),
                            GestureDetector(
                              onTap: _addContact,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 54,
                                ),
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: Tokens.s8,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.add_rounded,
                                      size: 18,
                                      color: Tokens.primary,
                                    ),
                                    const SizedBox(width: Tokens.s5),
                                    Expanded(
                                      child: Text(
                                        l.t('sos.contact.add'),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: Tokens.ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ---- calling banner -------------------------------
                      if (_calling) ...[
                        const SizedBox(height: Tokens.s7),
                        Container(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            Tokens.s8,
                            Tokens.rLg,
                            Tokens.s8,
                            Tokens.rLg,
                          ),
                          decoration: BoxDecoration(
                            color: Tokens.dangerTint,
                            borderRadius: BorderRadius.circular(Tokens.r2xl),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.phone_in_talk_outlined,
                                size: 20,
                                color: Tokens.dangerInk,
                              ),
                              const SizedBox(width: Tokens.s5),
                              Expanded(
                                child: Text(
                                  l.t(
                                    _enabledCount == 1
                                        ? 'sos.calling.one'
                                        : 'sos.calling.other',
                                    {
                                      'number': _primaryDial,
                                      'count': '$_enabledCount',
                                    },
                                  ),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    height: 1.4,
                                    color: Tokens.dangerInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
          // 48px chip + 1px border on each side: the mockup's border is drawn
          // outside the box, so the header row is 50px tall.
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

class _SosButton extends StatelessWidget {
  const _SosButton({
    required this.calling,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool calling;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'SOS',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 196,
          height: 196,
          decoration: BoxDecoration(
            color: calling ? Tokens.dangerLine : Tokens.dangerTint,
            shape: BoxShape.circle,
          ),
          child: Stack(
            // The mockup's shadow spills past the pale pink disc.
            clipBehavior: Clip.none,
            children: [
              // Mockup: `box-shadow: 0 14px 30px rgba(229,72,77,.35)`.
              _SoftDiscGlow(
                diameter: 150,
                blur: 30,
                offsetY: 14,
                color: Tokens.danger.withValues(alpha: 0.35),
                area: 196,
              ),
              Center(
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    color: calling ? Tokens.dangerInk : Tokens.danger,
                    shape: BoxShape.circle,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                          color: Tokens.surface,
                          fontFamily: Tokens.fontLatin,
                        ),
                      ),
                      const SizedBox(height: Tokens.s1),
                      Opacity(
                        opacity: 0.95,
                        child: Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Tokens.surface,
                          ),
                        ),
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

/// A soft drop shadow behind a disc, drawn as a radial gradient.
///
/// The mockups express these glows as CSS `box-shadow` (a Gaussian blur of the
/// disc). Flutter's `BoxShadow` reproduces that on a device, but the software
/// renderer the design harness uses ignores the blur mask filter and paints a
/// hard disc instead, which is nothing like the design. Sampling the same
/// Gaussian into a gradient looks identical on both.
class _SoftDiscGlow extends StatelessWidget {
  const _SoftDiscGlow({
    required this.diameter,
    required this.blur,
    required this.offsetY,
    required this.color,
    required this.area,
  });

  /// Diameter of the disc that casts the shadow, in design pixels.
  final double diameter;

  /// CSS blur radius (its standard deviation is half of it).
  final double blur;
  final double offsetY;
  final Color color;

  /// Side of the square the shadow lives in, so it can be centred on the disc.
  final double area;

  @override
  Widget build(BuildContext context) {
    final radius = diameter / 2;
    final sigma = blur / 2;
    final extent = radius + 3 * sigma;
    final side = extent * 2;
    const steps = 14;
    final colors = <Color>[];
    final stops = <double>[];
    for (var i = 0; i <= steps; i++) {
      final distance = extent * i / steps;
      // Fraction of the disc's opacity still in shadow at this distance.
      final coverage =
          0.5 * (1 + _erf((radius - distance) / (sigma * 1.41421356)));
      colors.add(color.withValues(alpha: color.a * coverage));
      stops.add(i / steps);
    }
    return Positioned(
      left: (area - side) / 2,
      top: (area - side) / 2 + offsetY,
      width: side,
      height: side,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors, stops: stops),
        ),
      ),
    );
  }
}

class _AddContactDialog extends StatefulWidget {
  const _AddContactDialog();

  @override
  State<_AddContactDialog> createState() => _AddContactDialogState();
}

class _AddContactDialogState extends State<_AddContactDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, EmergencyContact(name: name, phone: phone));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.t('sos.contact.add')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: l.t('sos.contact.name')),
          ),
          const SizedBox(height: Tokens.s4),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(labelText: l.t('sos.contact.phone')),
          ),
          if (_invalid) ...[
            const SizedBox(height: Tokens.s3),
            Text(
              l.t('sos.contact.error'),
              style: const TextStyle(fontSize: 12, color: Tokens.dangerInk),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.t('common.cancel')),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(l.t('common.save')),
        ),
      ],
    );
  }
}

/// Abramowitz & Stegun 7.1.26 — plenty for an antialiased glow.
double _erf(double x) {
  final z = x.abs();
  final t = 1 / (1 + 0.3275911 * z);
  final y = 1 -
      (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t -
                      0.284496736) *
                  t +
              0.254829592) *
          t *
          math.exp(-z * z);
  return x >= 0 ? y : -y;
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.initial,
    required this.name,
    required this.relation,
    required this.accent,
    required this.enabled,
    required this.showDivider,
    required this.onTap,
  });

  final String initial;
  final String name;
  final String relation;
  final bool accent;
  final bool enabled;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: Tokens.s8),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: Tokens.lineSoft))
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent ? Tokens.primaryTint3 : Tokens.dangerTint,
                shape: BoxShape.circle,
              ),
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: accent ? Tokens.primary : Tokens.dangerInk,
                ),
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Tokens.ink,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    relation,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Tokens.muted,
                    ),
                  ),
                ],
              ),
            ),
            _TrackSwitch(value: enabled, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

/// 52 × 32 pill switch drawn exactly like the mockup track + thumb.
class _TrackSwitch extends StatelessWidget {
  const _TrackSwitch({required this.value, required this.onTap});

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
          color: value ? Tokens.danger : Tokens.lineStrong,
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
