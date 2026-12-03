import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pin_code_fields/pin_code_fields.dart';

import '../../services/auth_service.dart';
import '../../shared/ui/app_snackbars.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/widgets/logo_mark.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    this.nextLocation,
    this.navigateOnSuccess = true,
  });

  final String? nextLocation;
  final bool navigateOnSuccess;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _auth = AuthService();

  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _otpSent = false;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();

    super.dispose();
  }

  void _showToast({required String message, ToastType type = ToastType.info}) {
    if (!mounted) return;
    context.showTopRightSnackBar(message, type: type);
  }

  Future<void> _sendOtp() async {
    if (_loading) return;

    final email = _emailCtrl.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      _showToast(
        message: 'Please enter a valid email address.',
        type: ToastType.error,
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
    });

    try {
      await _auth.sendOtp(email);

      if (!mounted) return;

      setState(() {
        _loading = false;
        _otpSent = true;
        _otpCtrl.clear();
      });

      _showToast(
        message: 'Code sent. Check your spam folder if you don\'t see it.',
        type: ToastType.success,
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      _showToast(
        message: 'We could not send the code. Please try again.',
        type: ToastType.error,
      );
    }
  }

  Future<void> _verifyOtp() async {
    if (_loading) return;

    final email = _emailCtrl.text.trim();
    final token = _otpCtrl.text.trim();

    if (token.length != 8) {
      _showToast(message: 'The code must be 8 digits.', type: ToastType.error);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
    });

    try {
      await _auth.verifyOtp(email: email, token: token);

      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      if (widget.navigateOnSuccess) {
        context.go('/');
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      _showToast(message: 'Incorrect or expired code.', type: ToastType.error);
    }
  }

  void _resetEmail() {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _otpSent = false;
      _otpCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: fvTheme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: Colors.white,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 980;
              final pad = constraints.maxWidth >= 600 ? 48.0 : 20.0;

              final form = _AuthPanel(
                wide: wide,
                otpSent: _otpSent,
                loading: _loading,
                emailCtrl: _emailCtrl,
                otpCtrl: _otpCtrl,
                onSendOtp: _sendOtp,
                onVerifyOtp: _verifyOtp,
                onResetEmail: _resetEmail,
              );

              if (!wide) {
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(pad, 28, pad, 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          form,
                          const SizedBox(height: 40),
                          const _Showcase(compact: true),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return Padding(
                padding: EdgeInsets.fromLTRB(pad, 0, pad, 0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1240),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 10,
                          child: SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 40,
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 500),
                              child: form,
                            ),
                          ),
                        ),
                        const SizedBox(width: 36),
                        const Expanded(
                          flex: 9,
                          child: SingleChildScrollView(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 40,
                            ),
                            child: _Showcase(compact: false),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Form side

class _AuthPanel extends StatelessWidget {
  const _AuthPanel({
    required this.wide,
    required this.otpSent,
    required this.loading,
    required this.emailCtrl,
    required this.otpCtrl,
    required this.onSendOtp,
    required this.onVerifyOtp,
    required this.onResetEmail,
  });

  final bool wide;
  final bool otpSent;
  final bool loading;
  final TextEditingController emailCtrl;
  final TextEditingController otpCtrl;
  final VoidCallback onSendOtp;
  final VoidCallback onVerifyOtp;
  final VoidCallback onResetEmail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FvReveal(
          child: Row(
            children: [
              const LogoMark(size: 44),
              const SizedBox(width: 12),
              Text(
                'MyPhotoQR',
                style: fvFont(
                  size: 21,
                  weight: FontWeight.w600,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        FvReveal(
          delay: 60,
          child: FvEyebrow(otpSent ? 'Check your email' : 'Sign in'),
        ),
        const SizedBox(height: 24),
        FvReveal(
          delay: 120,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Text(
              otpSent ? 'Verify your access.' : 'Welcome back.',
              key: ValueKey(otpSent),
              style: fvFont(
                size: wide ? 56 : 40,
                weight: FontWeight.w500,
                height: 1.1,
                letterSpacing: wide ? -1.6 : -1,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FvReveal(
          delay: 160,
          child: Text(
            otpSent
                ? 'Enter the 8-digit code we sent to your email.'
                : 'Enter your email and we will send you a temporary code. '
                      'No password needed.',
            style: fvFont(size: 18, color: FvColors.muted, height: 1.5),
          ),
        ),
        const SizedBox(height: 32),
        FvReveal(
          delay: 220,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SizeTransition(
                sizeFactor: animation,
                axisAlignment: -1,
                child: child,
              ),
            ),
            child: otpSent
                ? _OtpForm(
                    key: const ValueKey('otp-form'),
                    loading: loading,
                    emailCtrl: emailCtrl,
                    otpCtrl: otpCtrl,
                    onVerifyOtp: onVerifyOtp,
                    onResetEmail: onResetEmail,
                    onResendOtp: onSendOtp,
                  )
                : _EmailForm(
                    key: const ValueKey('email-form'),
                    loading: loading,
                    emailCtrl: emailCtrl,
                    onSendOtp: onSendOtp,
                  ),
          ),
        ),
      ],
    );
  }
}

class _EmailForm extends StatelessWidget {
  const _EmailForm({
    super.key,
    required this.loading,
    required this.emailCtrl,
    required this.onSendOtp,
  });

  final bool loading;
  final TextEditingController emailCtrl;
  final VoidCallback onSendOtp;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Label('Email'),
        const SizedBox(height: 8),
        TextField(
          controller: emailCtrl,
          enabled: !loading,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          cursorColor: FvColors.ink,
          style: fvFont(size: 16),
          decoration: const InputDecoration(
            hintText: 'name@company.com',
            prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
          ),
          onSubmitted: (_) {
            if (!loading) onSendOtp();
          },
        ),
        const SizedBox(height: 22),
        FvSolidButton(label: 'Send code', loading: loading, onTap: onSendOtp),
        const SizedBox(height: 22),
        const _Note(
          icon: Icons.lock_outline_rounded,
          text: 'Secure email access. We never ask for a password.',
        ),
      ],
    );
  }
}

class _OtpForm extends StatelessWidget {
  const _OtpForm({
    super.key,
    required this.loading,
    required this.emailCtrl,
    required this.otpCtrl,
    required this.onVerifyOtp,
    required this.onResetEmail,
    required this.onResendOtp,
  });

  final bool loading;
  final TextEditingController emailCtrl;
  final TextEditingController otpCtrl;
  final VoidCallback onVerifyOtp;
  final VoidCallback onResetEmail;
  final VoidCallback onResendOtp;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: _Label('Email')),
            FvLink(
              label: 'Change email',
              onTap: loading ? () {} : onResetEmail,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: FvColors.soft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.mail_outline_rounded,
                size: 20,
                color: FvColors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  emailCtrl.text.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: fvFont(size: 16, weight: FontWeight.w600),
                ),
              ),
              const Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: FvColors.green,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const _Label('Verification code'),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 8.0;
            final cell = ((c.maxWidth - gap * 7) / 8).clamp(30.0, 56.0);
            return PinCodeTextField(
              appContext: context,
              controller: otpCtrl,
              autoDisposeControllers: false,
              length: 8,
              enabled: !loading,
              keyboardType: TextInputType.number,
              animationType: AnimationType.scale,
              animationDuration: const Duration(milliseconds: 180),
              enableActiveFill: true,
              autoFocus: true,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              cursorColor: FvColors.ink,
              textStyle: fvFont(
                size: cell >= 44 ? 24 : 18,
                weight: FontWeight.w600,
              ),
              pinTheme: PinTheme(
                shape: PinCodeFieldShape.box,
                borderRadius: BorderRadius.circular(10),
                fieldHeight: cell * 1.2,
                fieldWidth: cell,
                borderWidth: 1.4,
                activeBorderWidth: 1.4,
                selectedBorderWidth: 1.8,
                inactiveBorderWidth: 1.2,
                activeFillColor: FvColors.soft,
                selectedFillColor: Colors.white,
                inactiveFillColor: Colors.white,
                activeColor: FvColors.ink,
                selectedColor: FvColors.indigo,
                inactiveColor: FvColors.line,
                disabledColor: FvColors.line,
              ),
              onChanged: (_) {},
              onCompleted: (_) {
                if (!loading) onVerifyOtp();
              },
            );
          },
        ),
        const SizedBox(height: 14),
        FvSolidButton(
          label: 'Verify code',
          loading: loading,
          onTap: onVerifyOtp,
        ),
        const SizedBox(height: 18),
        const _Note(
          icon: Icons.mark_email_unread_outlined,
          text: "Can't find it? Check your spam or junk folder.",
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Didn’t receive the code?',
              style: fvFont(size: 15, color: FvColors.muted),
            ),
            const SizedBox(width: 8),
            FvLink(label: 'Resend', onTap: loading ? () {} : onResendOtp),
          ],
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: fvFont(size: 15, weight: FontWeight.w600));
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: FvColors.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: FvColors.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: fvFont(size: 14.5, color: FvColors.muted, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Showcase side: colored metric cards, same as Pricing.

class _Showcase extends StatelessWidget {
  const _Showcase({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cards = [
      FvMetricCard(
        label: 'Share',
        icon: Icons.qr_code_2_rounded,
        color: FvColors.blue,
        text: 'QR',
        caption: 'guests join with one scan, no app',
        height: compact ? 190 : 230,
      ),
      FvMetricCard(
        label: 'Uploads',
        icon: Icons.all_inclusive_rounded,
        color: FvColors.green,
        text: '∞',
        caption: 'photos, notes and audio',
        height: compact ? 190 : 230,
      ),
      FvMetricCard(
        label: 'Live',
        icon: Icons.slideshow_rounded,
        color: FvColors.orange,
        text: '24/7',
        caption: 'slideshow updates in real time',
        height: compact ? 190 : 230,
      ),
      FvMetricCard(
        label: 'Forever',
        icon: Icons.shield_outlined,
        color: FvColors.charcoal,
        value: 2.99,
        prefix: '\$',
        decimals: 2,
        caption: 'a month to keep memories for good',
        height: compact ? 190 : 230,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FvReveal(delay: 200, child: FvEyebrow('Why MyPhotoQR')),
        const SizedBox(height: 20),
        FvGridRow(
          maxColumns: 2,
          minItemWidth: 150,
          baseDelay: 260,
          children: cards,
        ),
      ],
    );
  }
}
