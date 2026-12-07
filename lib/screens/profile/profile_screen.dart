import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/trip.dart';
import '../../data/sync/sync_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/destination_provider.dart';
import '../../providers/trip_provider.dart';
import '../../widgets/section_header.dart';
import '../auth/register_screen.dart';
import '../settings/offline_data_screen.dart';
import '../settings/settings_screen.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _avatarBusy = false;

  Future<void> _logout(BuildContext context) async {
    final sync = context.read<SyncService>();
    final pending = sync.pendingCount;
    final ok = await confirmDialog(
      context,
      title: 'Log out?',
      message: pending > 0
          ? 'You have $pending change${pending == 1 ? '' : 's'} that have not synced yet. Logging out will discard them from this device.'
          : 'Your trips stay safe on the server. Offline copies on this device will be removed.',
      confirmLabel: 'Log out',
      destructive: pending > 0,
    );
    if (ok && context.mounted) await context.read<AuthProvider>().logout();
  }

  Future<void> _deleteAccount() async {
    final pending = context.read<SyncService>().pendingCount;
    final confirmed = await confirmDialog(
      context,
      title: 'Delete account permanently?',
      message:
          'This permanently deletes your account, trips, itineraries, expenses, saved destinations and offline data. This cannot be undone.'
          '${pending > 0 ? '\n\nYou also have $pending unsynced change${pending == 1 ? '' : 's'} that will be discarded.' : ''}',
      confirmLabel: 'Delete account',
    );
    if (!confirmed || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<AuthProvider>().deleteAccount();
    if (error != null) {
      if (mounted) showAppSnack(context, error, error: true);
      return;
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('Your account has been deleted.')),
    );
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
    final image = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 800,
    );
    if (image == null || !mounted) return;

    setState(() => _avatarBusy = true);
    final error = await context.read<AuthProvider>().uploadAvatar(File(image.path));
    if (!mounted) return;
    setState(() => _avatarBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Profile photo updated')),
    );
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Profile photo removed')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    if (auth.isGuest) return _guestView(context);
    final user = auth.user;
    final avatarUrl = user?.avatarUrl;
    final trips = context.watch<TripProvider>();
    final savedCount = context.watch<DestinationProvider>().saved.length;
    final completed = trips.byStatus(TripStatus.completed).length;
    final sync = context.watch<SyncService>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding:
            const EdgeInsets.fromLTRB(Spacing.screen, 0, Spacing.screen, 100),
        children: [
          Container(
            padding: const EdgeInsets.all(Spacing.xl),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.lg),
              gradient: const LinearGradient(
                  colors: [AppColors.tealDark, AppColors.deepTeal]),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _avatarBusy
                      ? null
                      : () => _showAvatarOptions(avatarUrl),
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: AppColors.warmAmber,
                        backgroundImage:
                            avatarUrl != null && avatarUrl.isNotEmpty
                            ? NetworkImage(avatarUrl)
                            : null,
                        child: avatarUrl == null || avatarUrl.isEmpty
                            ? Text(user?.initials ?? '?',
                                style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink))
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 12,
                          backgroundColor: AppColors.deepTeal,
                          child: _avatarBusy
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt,
                                  size: 14,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Spacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.fullName ?? '',
                          style: theme.textTheme.titleLarge
                              ?.copyWith(color: Colors.white)),
                      Text(user?.email ?? '',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: Colors.white70)),
                      if (user?.country != null)
                        Text(user!.country!,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.lg),
          Row(
            children: [
              _Stat(value: '${trips.trips.length}', label: 'Trips'),
              const SizedBox(width: Spacing.md),
              _Stat(value: '$completed', label: 'Completed'),
              const SizedBox(width: Spacing.md),
              _Stat(value: '$savedCount', label: 'Saved'),
            ],
          ),
          if (user?.bio != null) ...[
            const SizedBox(height: Spacing.lg),
            Text(user!.bio!, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: Spacing.lg),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Edit profile'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const EditProfileScreen())),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Settings'),
                  subtitle: const Text('Theme, storage, about'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const SettingsScreen())),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cloud_sync_outlined),
                  title: const Text('Offline data & sync'),
                  subtitle: Text(sync.pendingCount > 0
                      ? '${sync.pendingCount} pending change${sync.pendingCount == 1 ? '' : 's'}'
                      : (sync.lastSyncAt == null
                          ? 'Not synced yet'
                          : 'Synced ${Formatters.relative(sync.lastSyncAt!)}')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const OfflineDataScreen())),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.lg),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error),
            onPressed: auth.busy ? null : () => _logout(context),
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
          const SizedBox(height: Spacing.md),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error),
            onPressed: auth.busy ? null : _deleteAccount,
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete account'),
          ),
          const SizedBox(height: Spacing.lg),
          Center(
              child: Text('${AppConfig.appName} · v${AppConfig.appVersion}',
                  style: theme.textTheme.labelSmall)),
        ],
      ),
    );
  }

  Widget _guestView(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Spacing.screen, Spacing.lg, Spacing.screen, 100),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Column(
                children: [
                  Icon(Icons.travel_explore,
                      size: 44, color: theme.colorScheme.primary),
                  const SizedBox(height: Spacing.md),
                  Text("You're browsing as a guest",
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center),
                  const SizedBox(height: Spacing.sm),
                  Text(
                    'Log in or create an account to save places and plan trips.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: Spacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => context.read<AuthProvider>().logout(),
                      child: const Text('Log in'),
                    ),
                  ),
                  const SizedBox(height: Spacing.sm),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const RegisterScreen()),
                      ),
                      child: const Text('Create account'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Spacing.lg),
          child: Column(
            children: [
              Text(value,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(color: theme.colorScheme.primary)),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
