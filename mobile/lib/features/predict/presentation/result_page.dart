import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/utils/risk.dart';
import '../../map/domain/area.dart';
import '../../trips/domain/trip.dart';
import 'bloc/predict_bloc.dart';

/// The mockups leave `line-height` at `normal`, i.e. the font's own metrics: the hhea ascent
/// plus descent, 1.2099609375 for Inter (.96875 + .2412109375) and exactly 1.5 for IBM Plex
/// Sans Arabic (1.085 + .415). Flutter inherits 1.45 from `bodyMedium`, which makes every line
/// a few pixels too tall, and its own default box is taller still.
double _designLineHeight(bool isArabic) => isArabic ? 1.5 : 1.2099609375;

/// The mockups' own `<svg>` bodies (`width="20" height="20" viewBox="0 0 24 24"` with a round
/// line cap). Material's equivalents sit on a different grid with a different stroke weight,
/// which reads as a halo of wrong pixels around every icon.
class _DesignIcon extends StatelessWidget {
  const _DesignIcon({
    required this.body,
    required this.colour,
    this.size = 20,
    this.strokeWidth = 2.2,
  });

  final String body;
  final Color colour;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final hex =
        '#${(colour.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" width="$size" height="$size" '
        'viewBox="0 0 24 24" fill="none" stroke="$hex" '
        'stroke-width="$strokeWidth" stroke-linecap="round">$body</svg>',
        width: size,
        height: size,
      ),
    );
  }
}

/// Port of `design/en/Result.html` — risk hero, "why" card, safer-time tip.
///
/// The hero number blends the destination's recorded place risk (its worst cell's index)
/// with the trip-conditions model score: `0.6 * place + 0.4 * conditions`. `/predict` itself
/// keeps its contract (no place feature) — the blend is this screen's presentation.
class ResultPage extends StatefulWidget {
  const ResultPage({
    super.key,
    required this.plan,
    required this.hour,
    required this.dayOfWeek,
    required this.month,
    required this.mode,
    this.destLat,
    this.destLng,
    this.destName,
    this.originName,
    this.destAreaId,
  });

  final TripPlan plan;
  final int hour;
  final int dayOfWeek;
  final int month;
  final String mode;
  final double? destLat;
  final double? destLng;
  final String? destName;
  final String? originName;
  final int? destAreaId;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  Area? _area;

  @override
  void initState() {
    super.initState();
    _loadArea();
  }

  /// The destination's recorded-collision stats (`GET /areas/{id}`), used both by the
  /// place card and to blend place risk into the hero score.
  Future<void> _loadArea() async {
    final id = widget.destAreaId;
    if (id == null) return;
    try {
      final area = await ServiceLocator.instance.hotspotsRepository.area(id);
      if (mounted) setState(() => _area = area);
    } on ApiException {
      // The page still works from the plan when the area lookup fails.
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return BlocProvider(
      create: (_) {
        final bloc = PredictBloc(ServiceLocator.instance.predictRepository);
        // The prediction is about the destination; when the caller could not hand one over
        // (deep link, restored plan) fall back to the end point of the planned route so the
        // "why" card is never empty.
        final end = w.plan.safest.geometry.isNotEmpty
            ? w.plan.safest.geometry.last
            : const <double>[];
        final lat = w.destLat ?? (end.length > 1 ? end[1] : null);
        final lng = w.destLng ?? (end.length > 1 ? end[0] : null);
        if (lat != null && lng != null) {
          bloc.add(
            PredictRequested(
              lat: lat,
              lng: lng,
              hour: w.hour,
              dayOfWeek: w.dayOfWeek,
              month: w.month,
              transportMode: w.mode,
              ageBand: ServiceLocator.instance.preferences.ageBand,
            ),
          );
        }
        return bloc;
      },
      child: _ResultView(
        plan: w.plan,
        hour: w.hour,
        dayOfWeek: w.dayOfWeek,
        mode: w.mode,
        destLat: w.destLat,
        destLng: w.destLng,
        destName: w.destName,
        originName: w.originName,
        destAreaId: w.destAreaId,
        area: _area,
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.plan,
    required this.hour,
    required this.dayOfWeek,
    required this.mode,
    required this.destName,
    this.destLat,
    this.destLng,
    this.originName,
    this.destAreaId,
    this.area,
  });

  final TripPlan plan;
  final int hour;
  final int dayOfWeek;
  final String mode;
  final String? destName;
  final double? destLat;
  final double? destLng;
  final String? originName;
  final int? destAreaId;
  final Area? area;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final route = plan.safest;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Tokens.cautionTint3, Tokens.surfaceAlt],
            stops: [0, 0.46],
          ),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(height: _designLineHeight(isArabic)),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                Tokens.s10,
                DesignLayout.topGap(context),
                Tokens.s10,
                Tokens.s14,
              ),
              child: BlocBuilder<PredictBloc, PredictState>(
                builder: (context, state) {
                  final prediction = state.prediction;
                  final modelScore = prediction?.riskScore ?? route.riskScore;
                  final placeScore = area?.worstRiskIndex;
                  final blended = placeScore != null;
                  final score = blended
                      ? 0.6 * placeScore + 0.4 * modelScore
                      : modelScore;
                  final band = blended
                      ? riskBandForScore(score)
                      : (prediction?.riskBand ?? route.riskBand);
                  final probability = blended
                      ? (score / 100).clamp(0.0, 1.0)
                      : (prediction?.probability ??
                          (score / 100).clamp(0.0, 1.0));
                  final factors = prediction?.factors ?? const [];
                  final reasons = <String>[
                    if (placeScore != null)
                      l.t('result.reason.place.index', {
                        'score': '${placeScore.round()}',
                      }),
                    if (area?.ksiRate != null)
                      l.t('result.reason.place.ksi', {
                        'percent': '${(area!.ksiRate! * 100).round()}%',
                      }),
                    ...factors
                        .take(blended ? 1 : 2)
                        .map((factor) => _reasonLabel(l, factor.feature)),
                  ].take(3).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ---- header ------------------------------------------
                      Row(
                        children: [
                          _BackChip(
                            onTap: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/home');
                              }
                            },
                          ),
                          const SizedBox(width: Tokens.s6),
                          Expanded(
                            child: Text(
                              [
                                if (originName != null &&
                                    originName!.isNotEmpty &&
                                    destName != null &&
                                    destName!.isNotEmpty)
                                  l.t('result.route', {
                                    'from': originName!,
                                    'to': destName!,
                                  })
                                else if (destName != null &&
                                    destName!.isNotEmpty)
                                  destName!,
                                l.t(_periodKey(hour)),
                                // The mockup writes this line in lower case
                                // ("Station Road · tonight · car").
                                l.transport(mode).toLowerCase(),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Tokens.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Tokens.s9),

                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: Tokens.s3),

                              // ---- risk hero -------------------------------
                              _RiskHero(
                                band: band,
                                level: l.riskBand(band),
                                sentence: l.t('result.sentence.$band'),
                                pct: l.t('result.pct', {
                                  'pct': percentLabel(probability),
                                }),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                l.t(blended
                                    ? 'result.blended.note'
                                    : 'result.conditions.note'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Tokens.muted,
                                ),
                              ),
                              const SizedBox(height: Tokens.s9),

                              // ---- why -------------------------------------
                              _WhyCard(
                                title: l.t('result.why'),
                                explainLabel: l.t('result.explain'),
                                onExplain: prediction == null
                                    ? null
                                    : () => context.read<PredictBloc>().add(
                                          ExplanationRequested(
                                            locale: Localizations.localeOf(
                                              context,
                                            ).languageCode,
                                            hour: hour,
                                            dayOfWeek: dayOfWeek,
                                          ),
                                        ),
                                busy: state.explaining,
                                aiText: state.aiText,
                                reasons: reasons,
                              ),
                              const SizedBox(height: Tokens.s9),

                              // ---- place risk (recorded collisions) --------
                              if (destAreaId != null && area != null) ...[
                                _PlaceRiskCard(
                                  area: area!,
                                  destName: destName,
                                ),
                                const SizedBox(height: Tokens.s9),
                              ],

                              // ---- safer-time tip --------------------------
                              _TipCard(
                                title: l.t('result.tip.title'),
                                body: l.t('result.compare.time'),
                                onTap: () => context.push(
                                  '/best-time',
                                  extra: {'lat': destLat, 'lng': destLng},
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: Tokens.s9),
                      Row(
                        // The mockup's 58 px ghost button is 60 px once its 1 px CSS border
                        // is added, and both buttons are top aligned in the row.
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _GhostButton(
                              label: l.t('result.map'),
                              onTap: () => context.push(
                                '/route',
                                extra: {
                                  'plan': plan,
                                  'selected': route,
                                  'destName': destName,
                                  'originName': originName,
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: Tokens.s5),
                          Expanded(
                            child: _PrimaryButton(
                              label: l.t('common.done'),
                              onTap: () => context.go('/home'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _periodKey(int hour) {
  if (hour < 5 || hour >= 17) return 'result.part.tonight';
  if (hour < 12) return 'result.part.morning';
  return 'result.part.afternoon';
}

/// The model reports its factors as raw feature tags (`light_conditions=dark_unlit`,
/// `speed_limit=60`, `transport_mode=car`). Every tag family is mapped to a localized sentence
/// so the Arabic screen never shows raw English; an unknown tag falls back to readable words.
String _reasonLabel(AppLocalizations l, String feature) {
  final parts = feature.split('=');
  final tag = parts.first.trim().toLowerCase();
  final value = parts.length > 1 ? parts.sublist(1).join('=').trim() : '';
  final lower = value.toLowerCase();

  switch (tag) {
    case 'transport_mode':
      return l.t('factor.transport', {'value': l.transport(lower)});
    case 'road_type':
      return _localizedValue(l, 'factor.road', lower);
    case 'junction_detail':
      return _localizedValue(l, 'factor.junction', lower);
    case 'light_conditions':
      return _localizedValue(l, 'factor.light', lower);
    case 'weather_conditions':
      return _localizedValue(l, 'factor.weather', lower);
    case 'road_surface_conditions':
      return _localizedValue(l, 'factor.surface', lower);
    case 'speed_limit':
      final limit = RegExp(r'\d+').firstMatch(value)?.group(0) ?? value;
      return l.t('factor.speed', {'limit': limit});
    case 'age_band':
      return l.t('factor.age', {'band': value});
    case 'hour':
      final hour = RegExp(r'\d+').firstMatch(value)?.group(0) ?? value;
      return l.t('factor.hour', {'hour': hour});
    case 'day_of_week':
      return l.t('factor.day', {'day': value});
  }

  final words = feature.replaceAll('_', ' ').replaceAll('=', ': ').trim();
  if (words.isEmpty) return feature;
  return words[0].toUpperCase() + words.substring(1);
}

/// `prefix.value` when the translation table knows the value; otherwise the raw value is shown
/// rather than the localization key.
String _localizedValue(AppLocalizations l, String prefix, String value) {
  final key = '$prefix.$value';
  final text = l.t(key);
  return text == key ? value.replaceAll('_', ' ') : text;
}

/// Place risk from recorded collisions (`GET /areas/{id}`): the "where" half of the answer,
/// shown next to the conditions-based probability so each place reads differently.
class _PlaceRiskCard extends StatelessWidget {
  const _PlaceRiskCard({required this.area, this.destName});

  final Area area;
  final String? destName;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final index = area.worstRiskIndex;
    final band = index == null ? null : riskBandForScore(index);
    final extra = <String>[
      if (area.dangerousCells != null)
        l.t('result.place.spots', {'count': '${area.dangerousCells}'}),
      if (area.nightKsiRate != null)
        l.t('result.place.night', {
          'percent': '${(area.nightKsiRate! * 100).round()}',
        }),
      if (area.rainKsiRate != null)
        l.t('result.place.rain', {
          'percent': '${(area.rainKsiRate! * 100).round()}',
        }),
    ];
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Tokens.s9,
        Tokens.s8,
        Tokens.s9,
        Tokens.s8,
      ),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.t('result.place.title'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Tokens.ink,
                  ),
                ),
              ),
              if (band != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Tokens.r12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Tokens.bandTint(band),
                    borderRadius: BorderRadius.circular(Tokens.rPill),
                  ),
                  child: Text(
                    l.riskBand(band),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Tokens.bandInk(band),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Tokens.s5),
          Text(
            [
              if (area.name.isNotEmpty)
                destName == null || destName!.isEmpty ? area.name : destName!,
              if (index != null)
                l.t('result.place.index', {'score': '${index.round()}'}),
            ].join(' · '),
            style: const TextStyle(fontSize: 14, color: Tokens.ink),
          ),
          if (area.collisions != null) ...[
            const SizedBox(height: 4),
            Text(
              [
                l.t('result.place.collisions', {
                  'count': '${area.collisions}',
                }),
                if (area.ksiRate != null)
                  l.t('result.place.ksi', {
                    'percent': '${(area.ksiRate! * 100).round()}',
                  }),
              ].join(' · '),
              style: const TextStyle(fontSize: 13.5, color: Tokens.muted),
            ),
          ],
          if (extra.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              extra.join(' · '),
              style: const TextStyle(fontSize: 13, color: Tokens.muted),
            ),
          ],
        ],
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
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).t('common.back'),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          // CSS content-box: the mockup's chip is 48 px of content plus the 1 px border on
          // each side, i.e. a 50 px box — the header row below it starts 2 px lower.
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.cautionLine3),
          ),
          // The mockup mirrors the chevron in Arabic (`transform:scaleX(-1)`).
          child: Directionality.of(context) == TextDirection.rtl
              ? Transform.flip(
                  flipX: true,
                  child: const _DesignIcon(
                    body: 'M15 18 9 12l6-6',
                    colour: Tokens.ink,
                    strokeWidth: 2.4,
                  ),
                )
              : const _DesignIcon(
                  body: 'M15 18 9 12l6-6',
                  colour: Tokens.ink,
                  strokeWidth: 2.4,
                ),
        ),
      ),
    );
  }
}

/// A paragraph whose box is the mockup's own line grid.
///
/// Chrome lays a `line-height: 1.5` paragraph out on 25.5 px lines; Flutter rounds each line
/// to a whole pixel, so two lines end up a pixel taller and everything below drifts down.
/// The line count is measured and the block pinned to `lines * lineHeight * fontSize`.
class _CssParagraph extends StatelessWidget {
  const _CssParagraph({
    required this.text,
    required this.fontSize,
    required this.lineHeight,
    required this.style,
    this.textAlign,
  });

  final String text;
  final double fontSize;
  final double lineHeight;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    // Measure with the inherited style merged in: the page sets the font family and the
    // mockup's line height on a DefaultTextStyle above this block.
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: text, style: resolved),
      textDirection: direction,
      textAlign: textAlign ?? TextAlign.start,
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: 310);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return SizedBox(
      height: lines * fontSize * lineHeight,
      child: Align(
          alignment: AlignmentDirectional.topStart,
          child: Text(
            text,
            textAlign: textAlign,
            style: style,
          )),
    );
  }
}

class _RiskHero extends StatelessWidget {
  const _RiskHero({
    required this.band,
    required this.level,
    required this.sentence,
    required this.pct,
  });

  final String band;
  final String level;
  final String sentence;
  final String pct;

  static Color _ring(String band) => switch (band) {
        'danger' => Tokens.dangerTint,
        'caution' => Tokens.cautionTint4,
        _ => Tokens.safeTint,
      };

  static Color _ink(String band) => switch (band) {
        'danger' => Tokens.dangerInk,
        'caution' => Tokens.cautionInk,
        _ => Tokens.safeInk,
      };

  @override
  Widget build(BuildContext context) {
    final accent = Tokens.bandColor(band);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Column(
      children: [
        SizedBox(
          width: 176,
          height: 176,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _ring(band),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              // The mockup's `0 14px 30px rgba(245,165,36,.35)` glow: a 30 px gaussian
              // falloff 14 px below the disc. Blurred shadows are flattened to a hard disc
              // whenever shadows are disabled (widget tests), so the falloff is drawn as a
              // radial gradient with the same profile — identical on device, and it keeps
              // the mockup's band of amber under the hero. `Positioned` (not a plain child)
              // so the 222 px box can overflow the 176 px ring.
              Positioned(
                left: -23,
                top: -9,
                width: 222,
                height: 222,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        accent.withAlpha(89),
                        accent.withAlpha(74),
                        accent.withAlpha(45),
                        accent.withAlpha(14),
                        accent.withAlpha(2),
                        accent.withAlpha(0),
                      ],
                      stops: const [0, 0.46, 0.595, 0.73, 0.865, 1],
                    ),
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const _DesignIcon(
                        body: 'M12 3 2 20h20zM12 10v4M12 17h.01',
                        colour: Tokens.surface,
                        size: 34,
                        strokeWidth: 2.4,
                      ),
                      const SizedBox(height: Tokens.s1),
                      Text(
                        level,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Tokens.surface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 310),
          child: _CssParagraph(
            text: sentence,
            fontSize: 17,
            lineHeight: 1.5,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              height: 1.5,
              fontWeight: FontWeight.w500,
              color: Tokens.ink,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          // CSS: 6 px padding + 1 px border above and below the 13 px line box, which is
          // 15.73 px tall — Flutter rounds it to 16, so the box is pinned to keep the hero
          // (and every card under it) on the mockup's sub-pixel grid.
          height: 14 + 13 * _designLineHeight(isArabic),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: Tokens.rLg),
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rPill),
            border: Border.all(color: Tokens.cautionLine3),
          ),
          child: Text(
            pct,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _ink(band),
            ),
          ),
        ),
      ],
    );
  }
}

class _WhyCard extends StatelessWidget {
  const _WhyCard({
    required this.title,
    required this.reasons,
    required this.explainLabel,
    required this.onExplain,
    required this.busy,
    this.aiText,
  });

  final String title;
  final List<String> reasons;
  final String explainLabel;
  final VoidCallback? onExplain;
  final bool busy;
  final String? aiText;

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
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Tokens.ink,
                  ),
                ),
              ),
              if (onExplain != null)
                Semantics(
                  button: true,
                  label: explainLabel,
                  child: GestureDetector(
                    onTap: busy ? null : onExplain,
                    child: const Icon(
                      Icons.auto_awesome_outlined,
                      size: 18,
                      color: Tokens.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Tokens.s7),
          for (var i = 0; i < reasons.length; i++) ...[
            if (i > 0) const SizedBox(height: Tokens.s7),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Tokens.cautionTint,
                    borderRadius: BorderRadius.circular(Tokens.r12),
                  ),
                  child: _DesignIcon(
                    body: i.isEven
                        ? 'M21 12.8A9 9 0 1 1 11.2 3 7 7 0 0 0 21 12.8z'
                        : 'M12 3a9 9 0 1 0 9 9M12 12l5-5',
                    colour: Tokens.cautionInk,
                  ),
                ),
                const SizedBox(width: Tokens.s6),
                Expanded(
                  child: Text(
                    reasons[i],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, color: Tokens.ink),
                  ),
                ),
              ],
            ),
          ],
          if (busy)
            const Padding(
              padding: EdgeInsetsDirectional.only(top: Tokens.s5),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (aiText != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: Tokens.s5),
              child: Text(
                aiText!,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Tokens.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({
    required this.title,
    required this.body,
    required this.onTap,
  });

  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Tokens.safe,
                borderRadius: BorderRadius.circular(Tokens.r12),
              ),
              child: const _DesignIcon(
                body: 'M9 18h6M10 21h4M12 3a6 6 0 0 0-4 10.5c.7.7 1 1.5 1 2.5h6'
                    'c0-1 .3-1.8 1-2.5A6 6 0 0 0 12 3z',
                colour: Tokens.surface,
                strokeWidth: 2.4,
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Tokens.safeInk,
                    ),
                  ),
                  const SizedBox(height: Tokens.s1),
                  Text(
                    body,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Tokens.safeDeep,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Directionality.of(context) == TextDirection.rtl
                ? Transform.flip(
                    flipX: true,
                    child: const _DesignIcon(
                      body: 'm9 6 6 6-6 6',
                      colour: Tokens.safeInk,
                      size: 16,
                      strokeWidth: 2.4,
                    ),
                  )
                : const _DesignIcon(
                    body: 'm9 6 6 6-6 6',
                    colour: Tokens.safeInk,
                    size: 16,
                    strokeWidth: 2.4,
                  ),
          ],
        ),
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
          border: Border.all(color: Tokens.lineStrong),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Tokens.ink,
          ),
        ),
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
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Tokens.surface,
          ),
        ),
      ),
    );
  }
}
