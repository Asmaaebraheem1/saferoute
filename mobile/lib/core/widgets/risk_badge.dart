import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../utils/risk.dart';

class RiskBadge extends StatelessWidget {
  const RiskBadge({
    super.key,
    required this.band,
    this.score,
    this.compact = false,
  });

  final String band;
  final num? score;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = riskColor(band);
    final label = AppLocalizations.of(context).riskBand(band);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 3 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withAlpha(31),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(64)),
      ),
      child: Text(
        score == null ? label : '$label · ${score!.round()}',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: compact ? 11 : 13,
        ),
      ),
    );
  }
}

/// Small coloured dot used in legends and lists.
class RiskDot extends StatelessWidget {
  const RiskDot({super.key, required this.band, this.size = 10});

  final String band;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: riskColor(band), shape: BoxShape.circle),
    );
  }
}
