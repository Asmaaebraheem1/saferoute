import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import 'bloc/auth_bloc.dart';

/// Log in — port of `design/en/Login.html`.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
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
    if (!_email.text.contains('@')) {
      _toast(l.t('auth.email'));
      return;
    }
    if (_password.text.length < 6) {
      _toast(l.t('auth.password'));
      return;
    }
    setState(() => _busy = true);
    context.read<AuthBloc>().add(
          AuthLoginRequested(
              email: _email.text.trim(), password: _password.text),
        );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.isLoggedIn && _busy) {
          setState(() => _busy = false);
          context.go('/home');
        }
        if (state.status == AuthStatus.failure) {
          setState(() => _busy = false);
          _toast(state.error ?? l.t('common.error.generic'));
        }
      },
      child: Scaffold(
        backgroundColor: Tokens.surfaceAlt,
        body: DefaultTextStyle.merge(
          // The mockup leaves `line-height` at `normal` (the font's own metrics:
          // Inter 1.21, IBM Plex Sans Arabic 1.5); Material's 1.43 inflates
          // the heading, the caption and every label.
          style: TextStyle(
            height: Localizations.localeOf(context).languageCode == 'ar'
                ? 1.5
                : 1.21,
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Tokens.primaryTint2, Tokens.surfaceAlt],
                stops: [0, 0.34],
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 72, 24, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ---- header ------------------------------------
                          // The mockup's 60x60 tile is inline, so it must not stretch.
                          const Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: _BrandMark(size: 60, iconSize: 32),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l.t('auth.login.title'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: Tokens.ink,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l.t('auth.login.sub'),
                            style: const TextStyle(
                              fontSize: 15,
                              color: Tokens.muted,
                            ),
                          ),
                          const SizedBox(height: 22),
                          // ---- email -------------------------------------
                          const _FieldLabel('auth.email'),
                          const SizedBox(height: 8),
                          _AuthField(
                            controller: _email,
                            icon: Icons.mail_outline_rounded,
                            hint: l.t('auth.field.emailPh'),
                            keyboardType: TextInputType.emailAddress,
                            textDirection: TextDirection.ltr,
                          ),
                          const SizedBox(height: 22),
                          // ---- password ----------------------------------
                          const _FieldLabel('auth.password'),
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
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: GestureDetector(
                              onTap: () => context.push('/forgot'),
                              child: Text(
                                l.t('auth.forgot.link'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Tokens.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          // ---- log in ------------------------------------
                          SizedBox(
                            height: 58,
                            child: FilledButton(
                              onPressed: _busy ? null : _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: Tokens.primary,
                                disabledBackgroundColor: Tokens.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(Tokens.r2xl),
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
                                      l.t('auth.login.action'),
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: Tokens.surface,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          // ---- or ----------------------------------------
                          _OrDivider(label: l.t('auth.or')),
                          const SizedBox(height: 22),
                          // ---- guest -------------------------------------
                          _GuestButton(
                            label: l.t('auth.login.guest'),
                            onTap: () => context.go('/home'),
                          ),
                          const Spacer(),
                          // ---- footer ------------------------------------
                          const SizedBox(height: 22),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: [
                              Text(
                                l.t('auth.login.noAccount'),
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Tokens.muted,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => context.push('/signup'),
                                child: Text(
                                  l.t('auth.login.signup'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Tokens.primary,
                                  ),
                                ),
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

/// 60 × 60 brand tile with the shield mark and the page heading.
class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.size, required this.iconSize});

  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Tokens.primary,
        borderRadius: BorderRadius.circular(Tokens.r3xl),
      ),
      child: Center(
        child: CustomPaint(
          size: Size(iconSize, iconSize),
          painter: const _ShieldMark(),
        ),
      ),
    );
  }
}

/// The `.lb` label above every input: 14 / w600 / #3D4A5C.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.keyName);

  final String keyName;

  @override
  Widget build(BuildContext context) {
    return Text(
      AppLocalizations.of(context).t(keyName),
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Tokens.body,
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
              // The mockup's inputs are `dir="ltr"` and flush left even on the
              // Arabic page; without this the hint follows the ambient RTL start.
              textAlign: textDirection == TextDirection.ltr
                  ? TextAlign.left
                  : TextAlign.start,
              style: const TextStyle(fontSize: 16, color: Tokens.ink),
              cursorColor: Tokens.primary,
              decoration: InputDecoration(
                isCollapsed: true,
                // The card already draws the surface, the radius and the border; the theme's
                // `filled: true` would paint a second white box inside it and the two rounded
                // corners show up as a doubled edge, worst on a narrow screen.
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: hint,
                hintStyle: const TextStyle(
                  fontSize: 16,
                  color: Tokens.subtle,
                ),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: _HairLine()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: Tokens.subtle),
          ),
        ),
        const Expanded(child: _HairLine()),
      ],
    );
  }
}

class _HairLine extends StatelessWidget {
  const _HairLine();

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: Tokens.lineMid);
  }
}

class _GuestButton extends StatelessWidget {
  const _GuestButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        // The mockup's guest button is `height:56px` plus a 1.5px border drawn
        // outside it (content-box), so it occupies 59px.
        height: 59,
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
          border: Border.all(color: Tokens.lineBlue, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.person_outline_rounded,
              size: 20,
              color: Tokens.body,
            ),
            const SizedBox(width: 10),
            // `Flexible` + ellipsis: at a large OS font scale the label is wider than the
            // button, and a bare `Text` in a Row overflows by a pixel instead of fitting.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Tokens.ink,
                ),
              ),
            ),
          ],
        ),
      ),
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
