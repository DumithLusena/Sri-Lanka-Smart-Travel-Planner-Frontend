import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/section_header.dart';

Future<void> showServerSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _ServerSettingsSheet(),
  );
}

class _ServerSettingsSheet extends StatefulWidget {
  const _ServerSettingsSheet();

  @override
  State<_ServerSettingsSheet> createState() => _ServerSettingsSheetState();
}

class _ServerSettingsSheetState extends State<_ServerSettingsSheet> {
  late final TextEditingController _url =
      TextEditingController(text: context.read<SettingsProvider>().apiBaseUrl);
  final _formKey = GlobalKey<FormState>();
  bool _testing = false;
  bool? _reachable;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _save({bool reset = false}) async {
    if (!reset && !_formKey.currentState!.validate()) return;
    setState(() {
      _testing = true;
      _reachable = null;
    });
    final settings = context.read<SettingsProvider>();
    final ok = await settings.setApiBaseUrl(reset ? null : _url.text);
    if (!mounted) return;
    if (reset) _url.text = settings.apiBaseUrl;
    setState(() {
      _testing = false;
      _reachable = ok;
    });
    if (ok) showAppSnack(context, 'Connected to the server');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(Spacing.screen, 0, Spacing.screen,
          MediaQuery.of(context).viewInsets.bottom + Spacing.xl),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Server connection', style: theme.textTheme.titleLarge),
            const SizedBox(height: Spacing.xs),
            Text(
              'The address of the Sri Lanka Smart Travel Planner API, ending in /api. '
              'Android emulator: http://10.0.2.2:3000/api · Physical phone: use your computer\'s LAN IP.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.lg),
            TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              validator: (v) =>
                  Validators.url(v) ?? Validators.required(v, 'Server URL'),
              decoration: InputDecoration(
                labelText: 'API base URL',
                prefixIcon: const Icon(Icons.dns_outlined),
                helperText: 'Default: ${AppConfig.defaultApiBaseUrl}',
              ),
            ),
            if (_reachable != null) ...[
              const SizedBox(height: Spacing.md),
              Row(
                children: [
                  Icon(_reachable! ? Icons.check_circle : Icons.error_outline,
                      color: _reachable!
                          ? theme.colorScheme.primary
                          : theme.colorScheme.error),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(_reachable!
                        ? 'Server reachable.'
                        : 'Could not reach the server at this address. It has been saved; the app will keep retrying.'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: Spacing.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _testing ? null : () => _save(reset: true),
                    child: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: FilledButton(
                    onPressed: _testing ? null : _save,
                    child: _testing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('Save & test'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
