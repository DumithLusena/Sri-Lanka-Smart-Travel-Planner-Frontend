import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/section_header.dart';
import '../settings/server_settings_sheet.dart';
import 'auth_widgets.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      auth.clearError();
      final notice = auth.takeNotice();
      if (notice != null) showAppSnack(context, notice, error: true);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    await context.read<AuthProvider>().login(_email.text, _password.text);
  }

  Future<void> _forgotPassword() async {
    final email = await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(initialEmail: _email.text)));
    if (email == null || !mounted) return;
    _email.text = email;
    _password.clear();
    context.read<AuthProvider>().clearError();
    showAppSnack(context, 'Password updated. Please log in.');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            const AuthHeader(
                title: 'Welcome back',
                subtitle:
                    'Log in to continue planning your Sri Lanka adventure.'),
            Padding(
              padding: const EdgeInsets.all(Spacing.screen),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (auth.error != null) ...[
                        FormErrorBanner(message: auth.error!),
                        const SizedBox(height: Spacing.lg),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: Validators.email,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          prefixIcon: const Icon(Icons.mail_outline),
                          errorText: auth.fieldErrors['email'],
                        ),
                      ),
                      const SizedBox(height: Spacing.lg),
                      PasswordField(
                        controller: _password,
                        validator: (v) => Validators.required(v, 'Password'),
                        errorText: auth.fieldErrors['password'],
                        onSubmitted: (_) => _submit(),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: auth.busy ? null : _forgotPassword,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                      const SizedBox(height: Spacing.sm),
                      FilledButton(
                        onPressed: auth.busy ? null : _submit,
                        child: auth.busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.5))
                            : const Text('Log in'),
                      ),
                      const SizedBox(height: Spacing.md),
                      OutlinedButton(
                        onPressed: auth.busy
                            ? null
                            : () => auth.continueAsGuest(),
                        child: const Text('Continue as guest'),
                      ),
                      const SizedBox(height: Spacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('New here?', style: theme.textTheme.bodyMedium),
                          TextButton(
                            onPressed: auth.busy
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const RegisterScreen())),
                            child: const Text('Create an account'),
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.xl),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
