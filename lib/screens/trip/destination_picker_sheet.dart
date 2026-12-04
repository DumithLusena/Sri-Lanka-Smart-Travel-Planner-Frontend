import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../providers/destination_provider.dart';
import '../../widgets/search_bar.dart';

Future<List<int>?> showDestinationPicker(BuildContext context,
    {required List<int> selected}) {
  return showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FractionallySizedBox(
        heightFactor: 0.9, child: _Picker(initial: selected)),
  );
}

class _Picker extends StatefulWidget {
  const _Picker({required this.initial});

  final List<int> initial;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late final List<int> _selected = [...widget.initial];
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = context
        .watch<DestinationProvider>()
        .all
        .where((d) => d.matches(_query))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
          child: Row(
            children: [
              Expanded(
                  child: Text('Choose destinations',
                      style: theme.textTheme.titleLarge)),
              FilledButton(
                onPressed: () => Navigator.pop(context, _selected),
                child: Text('Done (${_selected.length})'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Spacing.screen),
          child: AppSearchBar(
              onChanged: (v) => setState(() => _query = v),
              hint: 'Search destinations'),
        ),
        Expanded(
          child: all.isEmpty
              ? const Center(
                  child: Text(
                      'No destinations found. Connect once to download them.'))
              : ListView.builder(
                  itemCount: all.length,
                  itemBuilder: (context, i) {
                    final d = all[i];
                    final order = _selected.indexOf(d.id);
                    final isSelected = order >= 0;
                    return CheckboxListTile(
                      value: isSelected,
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _selected.add(d.id);
                        } else {
                          _selected.remove(d.id);
                        }
                      }),
                      secondary: CircleAvatar(
                        backgroundColor:
                            theme.colorScheme.primary.withValues(alpha: 0.12),
                        child: isSelected
                            ? Text('${order + 1}',
                                style: TextStyle(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w700))
                            : Icon(AppIcons.category(d.category.icon),
                                color: theme.colorScheme.primary, size: 20),
                      ),
                      title: Text(d.name),
                      subtitle: Text('${d.category.name} · ${d.locationLabel}'),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
