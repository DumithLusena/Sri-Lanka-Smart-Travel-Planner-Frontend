import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/destination_provider.dart';
import '../../widgets/destination_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../explore/destination_details_screen.dart';
import '../main_shell.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DestinationProvider>();
    final saved = provider.saved;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved')),
      body: saved.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border,
              title: 'No saved places yet',
              message:
                  'Tap the heart on any destination to keep it here - even offline.',
              actionLabel: 'Explore destinations',
              onAction: () =>
                  context.read<ShellController>().go(ShellController.explore),
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: SectionHeader(
                    title:
                        '${saved.length} saved destination${saved.length == 1 ? '' : 's'}',
                    subtitle: 'Most recently saved first',
                    padding: const EdgeInsets.fromLTRB(
                        Spacing.screen, Spacing.sm, Spacing.screen, Spacing.md),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                      Spacing.screen, 0, Spacing.screen, 100),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 240,
                      mainAxisExtent: 236,
                      crossAxisSpacing: Spacing.md,
                      mainAxisSpacing: Spacing.md,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final d = saved[i];
                        return DestinationCard(
                          destination: d,
                          isSaved: true,
                          onTap: () => openDestination(context, d),
                          onToggleSaved: () async {
                            await provider.toggleSaved(d.id);
                            if (context.mounted) {
                              showAppSnack(
                                context,
                                'Removed ${d.name}',
                                action: SnackBarAction(
                                    label: 'Undo',
                                    onPressed: () =>
                                        provider.toggleSaved(d.id)),
                              );
                            }
                          },
                        );
                      },
                      childCount: saved.length,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
