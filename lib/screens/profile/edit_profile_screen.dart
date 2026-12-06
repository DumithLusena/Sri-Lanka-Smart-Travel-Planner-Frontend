import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/section_header.dart';
import '../auth/auth_widgets.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _country;
  late final TextEditingController _bio;
  final ImagePicker _picker = ImagePicker();
  bool _saving = false;
  bool _avatarBusy = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _name = TextEditingController(text: user?.fullName ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
    _country = TextEditingController(text: user?.country ?? '');
    _bio = TextEditingController(text: user?.bio ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _country.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final error = await context.read<AuthProvider>().updateProfile({
      'fullName': _name.text.trim(),
      'phone': _phone.text.trim(),
      'country': _country.text.trim(),
      'bio': _bio.text.trim(),
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (error == null) {
      showAppSnack(context, 'Profile updated');
      Navigator.of(context).pop();
    } else {
      showAppSnack(context, error, error: true);
    }
  }

  Future<void> _showAvatarOptions(String? avatarUrl) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(sheetContext);
                _selectAvatar(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(sheetContext);
                _selectAvatar(ImageSource.camera);
              },
            ),
            if (avatarUrl != null && avatarUrl.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove profile photo'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _removeAvatar();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectAvatar(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 800,
      );
      if (image == null || !mounted) return;

      setState(() => _avatarBusy = true);
      final error =
          await context.read<AuthProvider>().uploadAvatar(File(image.path));
      if (!mounted) return;
      setState(() => _avatarBusy = false);
      showAppSnack(context, error ?? 'Profile photo updated',
          error: error != null);
    } catch (error) {
      if (!mounted) return;
      setState(() => _avatarBusy = false);
      showAppSnack(context, 'Could not select the image: $error', error: true);
    }
  }

  Future<void> _removeAvatar() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Remove profile photo?',
      message: 'Your profile will show your initials instead.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _avatarBusy = true);
    final error = await context.read<AuthProvider>().deleteAvatar();
    if (!mounted) return;
    setState(() => _avatarBusy = false);
    showAppSnack(context, error ?? 'Profile photo removed',
        error: error != null);
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    final key = GlobalKey<FormState>();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: Form(
          key: key,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PasswordField(
                    controller: current,
                    label: 'Current password',
                    validator: (v) =>
                        Validators.required(v, 'Current password')),
                const SizedBox(height: Spacing.md),
                PasswordField(
                    controller: next,
                    label: 'New password',
                    validator: Validators.password),
                const SizedBox(height: Spacing.md),
                PasswordField(
                  controller: confirm,
                  label: 'Confirm new password',
                  validator: (v) => Validators.confirmPassword(v, next.text),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (submitted == true && mounted) {
      final error = await context
          .read<AuthProvider>()
          .changePassword(current.text, next.text);
      if (mounted)
        showAppSnack(context, error ?? 'Password changed',
            error: error != null);
    }
    current.dispose();
    next.dispose();
    confirm.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final avatarUrl = user?.avatarUrl;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(Spacing.screen),
          children: [
            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _avatarBusy
                        ? null
                        : () => _showAvatarOptions(user?.avatarUrl),
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 52,
                          backgroundColor:
                              Theme.of(context).colorScheme.primaryContainer,
                          backgroundImage:
                              avatarUrl != null && avatarUrl.isNotEmpty
                              ? NetworkImage(avatarUrl)
                              : null,
                          child: avatarUrl == null || avatarUrl.isEmpty
                              ? Text(
                                  user?.initials ?? '?',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium,
                                )
                              : null,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 17,
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            child: _avatarBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Spacing.sm),
                  Text(
                    'Tap to add or change your profile photo',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: Spacing.xl),
                ],
              ),
            ),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              validator: Validators.fullName,
              decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline)),
            ),
            const SizedBox(height: Spacing.lg),
            TextFormField(
              initialValue: user?.email ?? '',
              enabled: false,
              decoration: const InputDecoration(
                  labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
            ),
            const SizedBox(height: Spacing.lg),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: Validators.phone,
              decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  prefixIcon: Icon(Icons.phone_outlined)),
            ),
            const SizedBox(height: Spacing.lg),
            TextFormField(
              controller: _country,
              validator: (v) => Validators.optionalMax(v, 80, 'Country'),
              decoration: const InputDecoration(
                  labelText: 'Country (optional)',
                  prefixIcon: Icon(Icons.public)),
            ),
            const SizedBox(height: Spacing.lg),
            TextFormField(
              controller: _bio,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                  labelText: 'About you (optional)', alignLabelWithHint: true),
            ),
            const SizedBox(height: Spacing.lg),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Save profile'),
            ),
            const SizedBox(height: Spacing.md),
            OutlinedButton.icon(
                onPressed: _changePassword,
                icon: const Icon(Icons.lock_reset),
                label: const Text('Change password')),
          ],
        ),
      ),
    );
  }
}
