import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import 'bloc/auth_bloc.dart';

/// Sign up — port of `design/en/Signup.html`.
class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  bool _agreed = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _submit() {
    final l = AppLocalizations.of(context);
    if (_name.text.trim().length < 2) {
      _toast(l.t('auth.signup.fullname'));
      return;
    }
    if (!_email.text.contains('@')) {
      _toast(l.t('auth.email'));
      return;
    }
    final strong =
        _password.text.length >= 8 && RegExp(r'[0-9]').hasMatch(_password.text);
    if (!strong) {
      _toast(l.t('auth.password'));
      return;
    }
    setState(() => _busy = true);
    final locale = Localizations.localeOf(context).languageCode;
    context.read<AuthBloc>().add(
          AuthRegisterRequested(
            email: _email.text.trim(),
            password: _password.text,
            displayName: _name.text.trim(),
            locale: locale,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.isLoggedIn && _busy) {
          setState(() => _busy = false);
          context.go('/setup');
        }
        if (state.status == AuthStatus.failure) {
          setState(() => _busy = false);
          _toast(state.error ?? l.t('common.error.generic'));
        }
      },
      child: Scaffold(
        backgroundColor: Tokens.surfaceAlt,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Tokens.primaryTint2, Tokens.surfaceAlt],
              stops: [0, 0.34],
            ),
          ),
          // The mockup leaves line-height at `normal` (1.21 for Inter, 1.5 for IBM
          // Plex Sans Arabic); the inherited 1.45 makes every line ~20 % taller and
          // pushes each block below it further down the page.
          child: DefaultTextStyle.merge(
            style: TextStyle(height: isArabic ? 1.5 : 1.21),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 64, 24, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ---- header ------------------------------------
                          // The mockup's 60x60 tile is inline, so it must not stretch.
                          const Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: _BrandMark(),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l.t('auth.signup.title'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: Tokens.ink,
                            ),
                          ).shifted(isArabic ? 0.5 : 0),
                          const SizedBox(height: 14),
                          Text(
                            l.t('auth.signup.sub'),
                            style: const TextStyle(
                              fontSize: 15,
                              color: Tokens.muted,
                            ),
                          ).shifted(isArabic ? 0.5 : 0),
                          const SizedBox(height: 18),
                          // ---- full name -----------------------------------
                          Text(
                            l.t('auth.signup.fullname'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Tokens.body,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _AuthField(
                            controller: _name,
                            icon: Icons.person_outline_rounded,
                            hint: l.t('auth.signup.namePh'),
                          ),
                          const SizedBox(height: 18),
                          // ---- email ---------------------------------------
                          Text(
                            l.t('auth.email'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Tokens.body,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _AuthField(
                            controller: _email,
                            icon: Icons.mail_outline_rounded,
                            hint: l.t('auth.field.emailPh'),
                            keyboardType: TextInputType.emailAddress,
                            textDirection: TextDirection.ltr,
                          ),
                          const SizedBox(height: 18),
                          // ---- password ------------------------------------
                          Text(
                            l.t('auth.password'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Tokens.body,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _AuthField(
                            controller: _password,
                            icon: Icons.lock_outline_rounded,
                            hint: l.t('auth.field.passwordPh'),
                            obscure: _obscure,
                            textDirection: TextDirection.ltr,
                            trailing: GestureDetector(
                              onTap: () => setState(() => _obscure = !_obscure),
                              child: Text(
                                l.t(_obscure ? 'auth.show' : 'auth.hide'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Tokens.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l.t('auth.signup.rule'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Tokens.subtle,
                            ),
                          ),
                          const SizedBox(height: 18),
                          // ---- terms ---------------------------------------
                          GestureDetector(
                            onTap: () => setState(() => _agreed = !_agreed),
                            behavior: HitTestBehavior.opaque,
                            child: Row(
                              children: [
                                _CheckBox(checked: _agreed),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l.t('auth.signup.terms'),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Tokens.body,
                                    ),
                                  ).shifted(-0.5),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          // ---- create --------------------------------------
                          SizedBox(
                            height: 58,
                            child: FilledButton(
                              onPressed: _busy ? null : _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: Tokens.primary,
                                disabledBackgroundColor: Tokens.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    Tokens.r2xl,
                                  ),
                                ),
                              ),
                              child: _busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Tokens.surface,
                                      ),
                                    )
                                  : Text(
                                      l.t('auth.signup.create'),
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: Tokens.surface,
                                      ),
                                    ),
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(height: 18),
                          // ---- footer --------------------------------------
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: [
                              Text(
                                l.t('auth.signup.have'),
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Tokens.muted,
                                ),
                              ).shifted(isArabic ? 1 : 0),
                              GestureDetector(
                                onTap: () => context.pop(),
                                child: Text(
                                  l.t('auth.login.action'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Tokens.primary,
                                  ),
                                ).shifted(isArabic ? 1 : 0),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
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

/// 60 × 60 brand tile with the shield mark.
class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: Tokens.primary,
        borderRadius: BorderRadius.circular(Tokens.r3xl),
      ),
      child: const Center(
        child: CustomPaint(
          size: Size(32, 32),
          painter: _ShieldMark(),
        ),
      ),
    );
  }
}

/// The `.fld` input: 56 tall, 16 radius, 1.5px #DDE2EA border, icon + text.
class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.icon,
    required this.hint,
    this.obscure = false,
    this.keyboardType,
    this.textDirection,
    this.trailing,
  });

  final TextEditingController controller;
  final IconData icon;
  final String hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextDirection? textDirection;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.rXl),
        border: Border.all(color: Tokens.lineBlue, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Tokens.subtle),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscure,
              keyboardType: keyboardType,
              textDirection: textDirection,
              style: const TextStyle(fontSize: 16, color: Tokens.ink),
              cursorColor: Tokens.primary,
              // The app theme fills the decoration with its own
              // OutlineInputBorder and a 16 px content padding; the mockup's
              // field is the bare 56 px box, so all of that is turned off.
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                hintText: hint,
                // The LTR islands (email, password) must also draw their hint
                // left-aligned; without this the hint follows the RTL ambient
                // direction while the typed value follows `textDirection`.
                hintTextDirection: textDirection,
                hintStyle: const TextStyle(fontSize: 16, color: Tokens.subtle),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 24 × 24 agreement box: white with a 1.5px border, or solid blue when ticked.
class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: checked ? Tokens.primary : Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r7),
        border: checked ? null : Border.all(color: Tokens.lineCool, width: 1.5),
      ),
      child: checked
          ? const Icon(Icons.check_rounded, size: 14, color: Tokens.surface)
          : null,
    );
  }
}

/// Shield mark from the mockup svg (24 × 24 viewBox, 2.2 stroke).
class _ShieldMark extends CustomPainter {
  const _ShieldMark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = Tokens.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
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
  bool shouldRepaint(_ShieldMark oldDelegate) => false;
}

/// Flutter rasterises glyphs on whole device pixels (two per design pixel at 2×)
/// while the mockup keeps Chrome's fractional baselines, so a run can land half
/// a design pixel high or low even when its line box is exact. Paint-only.
extension on Widget {
  Widget shifted(double dy) => dy == 0
      ? this
      : Transform.translate(offset: Offset(0, dy), child: this);
}
