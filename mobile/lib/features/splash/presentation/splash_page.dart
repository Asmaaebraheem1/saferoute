import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_frame.dart';
import '../../settings/presentation/bloc/settings_cubit.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _decide());
  }

  Future<void> _decide() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final onboarded = context.read<SettingsCubit>().state.onboarded;
    context.go(onboarded ? '/home' : '/onboarding');
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Tokens.primaryTint2,
      body: DesignFrame(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Tokens.primaryTint2, Tokens.surfaceAlt],
              stops: [0, 0.62],
            ),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          color: Tokens.primary,
                          borderRadius: BorderRadius.circular(Tokens.r32),
                          boxShadow: [
                            BoxShadow(
                              color: Tokens.primary.withValues(alpha: 0.28),
                              blurRadius: 44,
                              offset: const Offset(0, 20),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: CustomPaint(
                            size: Size(56, 56),
                            painter: _ShieldMark(strokeWidth: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l.t('app.name'),
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: Tokens.ink,
                          letterSpacing: -0.68,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l.t('splash.tag'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Tokens.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Three dots pinned 64 from the bottom of the frame.
              const Positioned(
                left: 0,
                right: 0,
                bottom: 64,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Dot(color: Tokens.primary),
                    SizedBox(width: 6),
                    _Dot(color: Tokens.primaryLight),
                    SizedBox(width: 6),
                    _Dot(color: Tokens.primaryLighter),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// The shield mark used on the splash and auth headers (24 × 24 svg, scaled).
class _ShieldMark extends CustomPainter {
  const _ShieldMark({required this.strokeWidth});

  /// Stroke width in the 24 × 24 svg space, as written in the mockup.
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = Tokens.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final shield = Path()
      ..moveTo(12, 2)
      ..lineTo(21, 7)
      ..lineTo(21, 17)
      ..lineTo(12, 22)
      ..lineTo(3, 17)
      ..lineTo(3, 7)
      ..close();
    canvas.drawPath(shield, stroke);
    canvas.drawLine(const Offset(12, 8), const Offset(12, 13), stroke);
    canvas.drawCircle(
      const Offset(12, 16.5),
      0.6,
      Paint()..color = Tokens.surface,
    );
  }

  @override
  bool shouldRepaint(_ShieldMark oldDelegate) =>
      oldDelegate.strokeWidth != strokeWidth;
}
