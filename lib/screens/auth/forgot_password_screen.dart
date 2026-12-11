import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/section_header.dart';
import 'auth_widgets.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const _codeLifetime = Duration(minutes: 3);
  static const _resendDelay = Duration(seconds: 60);

  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail.trim());
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  Timer? _timer;
  DateTime? _sentAt;
  String? _sentTo;
  String? _resetToken;
  String? _error;
  bool _busy = false;

  bool get _codeSent => _sentTo != null;

  bool get _verified => _resetToken != null;

  int _secondsLeft(Duration limit) {
    final sentAt = _sentAt;
    if (sentAt == null) return 0;
    final left = limit - DateTime.now().difference(sentAt);
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _sentAt = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {});
      if (_secondsLeft(_codeLifetime) == 0) timer.cancel();
    });
  }

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    if (!_codeSent && !_formKey.currentState!.validate()) return;
    final email = _sentTo ?? _email.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    final error =
    await context.read<AuthProvider>().requestPasswordReset(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      if (error == null) {
        _sentTo = email;
        _code.clear();
        _startTimer();
      }
    });
    if (error == null) {
      showAppSnack(context, 'Code sent to $email');
    }
  }

  Future<void> _verifyCode() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await context
        .read<AuthProvider>()
        .verifyResetCode(_sentTo!, _code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.error;
      _resetToken = result.token;
      if (_verified) _timer?.cancel();
    });
  }

  Future<void> _resetPassword() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final email = _sentTo!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context
        .read<AuthProvider>()
        .resetPassword(_resetToken!, _password.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(email);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  void _startAgain() {
    _timer?.cancel();
    _code.clear();
    _password.clear();
    _confirm.clear();
    setState(() {
      _sentTo = null;
      _sentAt = null;
      _resetToken = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            Stack(
              children: [
                AuthHeader(
                  title: _verified
                      ? 'Set a new password'
                      : _codeSent
                      ? 'Verify your email'
                      : 'Forgot password?',
                  subtitle: _verified
                      ? 'Code verified. Choose a new password.'
                      : _codeSent
                      ? 'Enter the 6-digit code sent to $_sentTo.'
                      : 'Enter your email and we will send you a reset code.',
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4, top: 4),
                    child: IconButton(
                      tooltip: 'Back',
                      color: Colors.white,
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(Spacing.screen),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      FormErrorBanner(message: _error!),
                      const SizedBox(height: Spacing.lg),
                    ],
                    if (_verified)
                      ..._passwordFields()
                    else
                      if (_codeSent)
                        ..._codeFields()
                      else
                        ..._emailFields(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _emailFields() =>
      [
        TextFormField(
          key: const ValueKey('email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          validator: Validators.email,
          onFieldSubmitted: (_) {
            if (!_busy) _sendCode();
          },
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.mail_outline),
          ),
        ),
        const SizedBox(height: Spacing.xl),
        _submitButton('Send code', _sendCode),
      ];

  List<Widget> _codeFields() {
    final expiresIn = _secondsLeft(_codeLifetime);
    final resendIn = _secondsLeft(_resendDelay);
    return [
      TextFormField(
        key: const ValueKey('code'),
        controller: _code,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) {
          if (!_busy && _secondsLeft(_codeLifetime) > 0) _verifyCode();
        },
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        validator: (v) =>
        (v ?? '').length == 6 ? null : 'Enter the 6-digit code',
        decoration: const InputDecoration(
          labelText: 'Reset code',
          prefixIcon: Icon(Icons.pin_outlined),
        ),
      ),
      const SizedBox(height: Spacing.sm),
      Text(
        expiresIn > 0
            ? 'Code expires in ${expiresIn ~/ 60}:${(expiresIn % 60)
            .toString()
            .padLeft(2, '0')}'
            : 'This code has expired. Request a new one.',
        textAlign: TextAlign.center,
        style: Theme
            .of(context)
            .textTheme
            .bodySmall,
      ),
      const SizedBox(height: Spacing.xl),
      _submitButton('Verify code', expiresIn > 0 ? _verifyCode : null),
      const SizedBox(height: Spacing.md),
      TextButton(
        onPressed: _busy || resendIn > 0 ? null : _sendCode,
        child:
        Text(resendIn > 0 ? 'Resend code in ${resendIn}s' : 'Resend code'),
      ),
      TextButton(
        onPressed: _busy ? null : _startAgain,
        child: const Text('Use a different email'),
      ),
    ];
  }

  List<Widget> _passwordFields() =>
      [
        PasswordField(
          key: const ValueKey('password'),
          controller: _password,
          label: 'New password',
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          validator: Validators.password,
        ),
        const SizedBox(height: Spacing.lg),
        PasswordField(
          controller: _confirm,
          key: const ValueKey('confirm'),
          label: 'Confirm new password',
          autofillHints: const [AutofillHints.newPassword],
          validator: (v) => Validators.confirmPassword(v, _password.text),
          onSubmitted: (_) {
            if (!_busy) _resetPassword();
          },
        ),
        const SizedBox(height: Spacing.xl),
        _submitButton('Reset password', _resetPassword),
        const SizedBox(height: Spacing.md),
        TextButton(
          onPressed: _busy ? null : _startAgain,
          child: const Text('Start again'),
        ),
      ];

  Widget _submitButton(String label, VoidCallback? onPressed) =>
      FilledButton(
        onPressed: _busy ? null : onPressed,
        child: _busy
            ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5))
            : Text(label),
      );
}
