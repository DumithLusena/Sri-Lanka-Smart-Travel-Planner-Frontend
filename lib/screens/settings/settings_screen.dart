import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/storage/image_cache_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/local/local_database.dart';
import '../../providers/auth_provider.dart';
import '../../providers/destination_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/section_header.dart';
import 'server_settings_sheet.dart';
import '../profile/edit_profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int? _imageBytes;
  int? _destinationCount;

  @override
  void initState() {
    super.initState();
    _loadStorage();
  }

  Future<void> _loadStorage() async {
    final images = context.read<ImageCacheService>();
    final local = context.read<LocalDatabase>();
    final bytes = await images.sizeBytes();
    final count = await local.destinations.count();
    if (mounted) {
      setState(() {
        _imageBytes = bytes;
        _destinationCount = count;
      });
    }
  }

  String _size(int? bytes) {
    if (bytes == null) return '…';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final connectivity = context.watch<ConnectivityService>();
    final destinations = context.watch<DestinationProvider>();
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final avatarUrl = user?.avatarUrl;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Spacing.screen, 0, Spacing.screen, Spacing.xxl),
        children: [
          if (!auth.isGuest)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.warmAmber,
                  backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                      ? NetworkImage(avatarUrl)
                      : null,
                  child: avatarUrl == null || avatarUrl.isEmpty
                      ? Text(
                          user?.initials ?? '?',
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
                title: Text(user?.fullName ?? ''),
                subtitle: Text(user?.email ?? ''),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const EditProfileScreen(),
                )),
              ),
            ),
          const SectionHeader(
              title: 'Appearance',
              padding: EdgeInsets.only(top: Spacing.md, bottom: Spacing.md)),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light')),
              ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark')),
              ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('System')),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (s) => settings.setThemeMode(s.first),
          ),
          if (auth.isGuest) ...[
            const SizedBox(height: Spacing.lg),
            Card(
              child: ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('Server connection'),
                subtitle: const Text('Configure the travel planner server'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showServerSettingsSheet(context),
              ),
            ),
          ],
          const SectionHeader(
              title: 'Storage',
              padding: EdgeInsets.only(top: Spacing.xl, bottom: Spacing.md)),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.travel_explore),
                  title: const Text('Cached destinations'),
                  subtitle: Text('${_destinationCount ?? '…'} destinations'
                      '${destinations.lastUpdated == null ? '' : ' · updated ${Formatters.relative(destinations.lastUpdated!)}'}'),
                  trailing: TextButton(
                    onPressed: connectivity.isOnline
                        ? () async {
                            await destinations.load();
                            await _loadStorage();
                            if (context.mounted)
                              showAppSnack(context, 'Destinations refreshed');
                          }
                        : null,
                    child: const Text('Refresh'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: const Text('Offline image cache'),
                  subtitle: Text(_size(_imageBytes)),
                  trailing: TextButton(
                    onPressed: () async {
                      await context.read<ImageCacheService>().clear();
                      await _loadStorage();
                      if (context.mounted)
                        showAppSnack(context, 'Image cache cleared');
                    },
                    child: const Text('Clear'),
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader(
              title: 'About',
              padding: EdgeInsets.only(top: Spacing.xl, bottom: Spacing.md)),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text(AppConfig.appName),
                  subtitle: const Text('Version ${AppConfig.appVersion}'),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.auto_awesome_outlined),
                  title: Text('About AI suggestions'),
                  subtitle: Text(
                    'Itineraries are generated by a large language model via our server, grounded in the app\'s destination '
                    'guide. They are suggestions only - times, prices and conditions are estimates and not verified.',
                  ),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.photo_library_outlined),
                  title: Text('Photos & data'),
                  subtitle: Text(
                      'Destination photos are sourced from Wikimedia Commons where available. '
                      'Destination costs are indicative planning estimates.'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
