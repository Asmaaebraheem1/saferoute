import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';

/// Forgot password — port of `design/en/Forgot.html`.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email = TextEditingController();
  bool _sent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _backToLogin() {
    if (context.canPop()) {
      context.pop();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await ServiceLocator.instance.authRepository.forgotPassword(
        _email.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _sent = true;
        _busy = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: SingleChildScrollView(
        child: Padding(
          // Mockup: `padding:54px 24px 32px` (the 54 already includes the status bar).
          padding: EdgeInsetsDirectional.fromSTEB(
            24,
            DesignLayout.topGap(context),
            24,
            32,
          ),
          // The mockup leaves `line-height` at `normal` (1.21 for Inter, 1.5 for
          // IBM Plex Sans Arabic); the inherited 1.45 makes every block taller.
          child: DefaultTextStyle.merge(
            style: TextStyle(height: isArabic ? 1.5 : 1.21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---- back chip --------------------------------------------
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _BackChip(
                    semantic: l.t('common.back'),
                    onTap: _backToLogin,
                  ),
                ),
                const SizedBox(height: 22),
                if (_sent)
                  _SentBlock(
                    title: l.t('auth.forgot.done.title'),
                    body: l.t('auth.forgot.done.body'),
                    cta: l.t('auth.forgot.backLogin'),
                    resend: l.t('auth.forgot.resend'),
                    onBack: _backToLogin,
                    onResend: () => setState(() => _sent = false),
                  )
                else
                  _FormBlock(
                    email: _email,
                    busy: _busy,
                    onSend: _submit,
                  ),
              ],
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

/// 48 × 48 white chip with the back chevron (mirrored in Arabic).
class _BackChip extends StatelessWidget {
  const _BackChip({required this.semantic, required this.onTap});

  final String semantic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: semantic,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        // Mockup: `width:48px;height:48px` with a 1px border and no
        // `box-sizing:border-box`, so the chip occupies 50 × 50.
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          child: Transform.scale(
            scaleX: rtl ? -1 : 1,
            child: const Icon(
              Icons.chevron_left_rounded,
              size: 20,
              color: Tokens.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _FormBlock extends StatelessWidget {
  const _FormBlock({
    required this.email,
    required this.busy,
    required this.onSend,
  });

  final TextEditingController email;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- lock tile -----------------------------------------------
        // `Align` keeps the 64px tile at its own size: the column stretches
        // its children, which would otherwise blow the tile up to full width.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Tokens.primaryTint3,
              borderRadius: BorderRadius.circular(Tokens.r3xl),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.lock_outline_rounded,
              size: 30,
              color: Tokens.primary,
            ),
          ),
        ),
        const SizedBox(height: 22),
        // ---- heading -------------------------------------------------
        Text(
          l.t('auth.forgot.heading'),
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: Tokens.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.t('auth.forgot.sub'),
          style: const TextStyle(
            fontSize: 15,
            height: 1.55,
            color: Tokens.muted,
          ),
        ),
        const SizedBox(height: 22),
        // ---- email ---------------------------------------------------
        Text(
          l.t('auth.email'),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Tokens.body,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.lineBlue, width: 1.5),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.mail_outline_rounded,
                size: 20,
                color: Tokens.subtle,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 16, color: Tokens.ink),
                  cursorColor: Tokens.primary,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: l.t('auth.field.emailPh'),
                    hintStyle: const TextStyle(
                      fontSize: 16,
                      color: Tokens.subtle,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        // ---- send ----------------------------------------------------
        SizedBox(
          height: 58,
          child: FilledButton(
            onPressed: busy ? null : onSend,
            style: FilledButton.styleFrom(
              backgroundColor: Tokens.primary,
              disabledBackgroundColor: Tokens.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Tokens.r2xl),
              ),
            ),
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Tokens.surface,
                    ),
                  )
                : Text(
                    l.t('auth.forgot.send'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Tokens.surface,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _SentBlock extends StatelessWidget {
  const _SentBlock({
    required this.title,
    required this.body,
    required this.cta,
    required this.resend,
    required this.onBack,
    required this.onResend,
  });

  final String title;
  final String body;
  final String cta;
  final String resend;
  final VoidCallback onBack;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(
              color: Tokens.safeTint,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.check_rounded,
              size: 42,
              color: Tokens.safe,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Tokens.ink,
            ),
          ),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                height: 1.55,
                color: Tokens.muted,
              ),
            ),
          ),
          const SizedBox(height: 30),
          SizedBox(
            height: 58,
            width: double.infinity,
            child: FilledButton(
              onPressed: onBack,
              style: FilledButton.styleFrom(
                backgroundColor: Tokens.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Tokens.r2xl),
                ),
              ),
              child: Text(
                cta,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Tokens.surface,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: onResend,
            child: Text(
              resend,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Tokens.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
