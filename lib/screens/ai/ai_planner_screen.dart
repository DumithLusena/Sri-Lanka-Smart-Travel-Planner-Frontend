import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../data/models/ai_plan.dart';
import '../../data/models/destination.dart';
import '../../data/models/trip.dart';
import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/trip_repository.dart';
import '../../providers/ai_planner_provider.dart';
import '../../providers/destination_provider.dart';
import '../trip/destination_picker_sheet.dart';
import '../trip/trip_form_screen.dart';
import 'ai_plan_result_screen.dart';

class PlannerPrefill {
  const PlannerPrefill({this.trip, this.destination});

  final Trip? trip;
  final Destination? destination;
}

const _regions = <String, String>{
  'Anywhere': '',
  'Cultural Triangle': 'North Central',
  'Hill Country': 'Central',
  'South Coast': 'Southern',
  'East Coast': 'Eastern',
  'Uva & Ella': 'Uva',
  'Colombo & West': 'Western',
  'North & Jaffna': 'Northern',
};

const _startPoints = [
  'Colombo',
  'Katunayake Airport',
  'Kandy',
  'Galle',
  'Negombo'
];

class AiPlannerScreen extends StatelessWidget {
  const AiPlannerScreen({super.key, this.prefill});

  final PlannerPrefill? prefill;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AiPlannerProvider>(
      create: (ctx) => AiPlannerProvider(
        aiRepository: ctx.read<AiRepository>(),
        tripRepository: ctx.read<TripRepository>(),
      ),
      child: _PlannerView(prefill: prefill),
    );
  }
}

class _PlannerView extends StatefulWidget {
  const _PlannerView({this.prefill});

  final PlannerPrefill? prefill;

  @override
  State<_PlannerView> createState() => _PlannerViewState();
}

class _PlannerViewState extends State<_PlannerView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _start;
  final _budget = TextEditingController();
  final _notes = TextEditingController();
  String _region = '';
  late DateTime _startDate;
  late DateTime _endDate;
  int _travellers = 2;
  final Set<String> _interests = {'culture', 'nature'};
  String _style = 'comfort';
  List<int> _destinationIds = [];
  String? _formError;

  @override
  void initState() {
    super.initState();
    final trip = widget.prefill?.trip;
    final dest = widget.prefill?.destination;
    _start = TextEditingController(text: trip?.startLocation ?? 'Colombo');
    final today = Formatters.dateOnly(DateTime.now());
    if (trip != null) {
      _startDate = trip.startDate;
      final days = Formatters.daysInclusive(trip.startDate, trip.endDate);
      _endDate = days > 14
          ? trip.startDate.add(const Duration(days: 13))
          : trip.endDate;
      _travellers = trip.travellers.clamp(1, 20).toInt();
      if (trip.budget > 0) _budget.text = trip.budget.toStringAsFixed(0);
      _destinationIds = [...trip.destinationIds.take(10)];
    } else {
      _startDate = today.add(const Duration(days: 14));
      _endDate = _startDate.add(const Duration(days: 3));
    }
    if (dest != null && !_destinationIds.contains(dest.id))
      _destinationIds.add(dest.id);
  }

  @override
  void dispose() {
    _start.dispose();
    _budget.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: Formatters.dateOnly(now),
      lastDate: DateTime(now.year + 2),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      helpText: 'Travel dates (max 14 days)',
    );
    if (range != null) {
      setState(() {
        _startDate = range.start;
        _endDate = range.end;
        _formError = Validators.dateRange(_startDate, _endDate, maxDays: 14);
      });
    }
  }

  AiPlanRequest? _buildRequest() {
    final valid = _formKey.currentState!.validate();
    String? error = Validators.dateRange(_startDate, _endDate, maxDays: 14);
    if (_interests.isEmpty) error ??= 'Choose at least one interest';
    setState(() => _formError = error);
    if (!valid || error != null) return null;
    return AiPlanRequest(
      startLocation: _start.text.trim(),
      preferredRegion: _region.isEmpty ? null : _region,
      destinationIds: _destinationIds,
      startDate: _startDate,
      endDate: _endDate,
      travellers: _travellers,
      budget: _budget.text.trim().isEmpty
          ? 0
          : Validators.parseAmount(_budget.text),
      interests: _interests.toList(),
      travelStyle: _style,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
  }

  Future<void> _generate({bool template = false}) async {
    FocusScope.of(context).unfocus();
    final planner = context.read<AiPlannerProvider>();
    if (template) {
      await planner.generateTemplate();
    } else {
      final request = _buildRequest();
      if (request == null) return;
      await planner.generate(request);
    }
    if (!mounted || planner.status != PlannerStatus.ready) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider<AiPlannerProvider>.value(
        value: planner,
        child: AiPlanResultScreen(targetTrip: widget.prefill?.trip),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final planner = context.watch<AiPlannerProvider>();
    final online = context.watch<ConnectivityService>().isOnline;
    final destinations =
        context.watch<DestinationProvider>().byIds(_destinationIds);
    final theme = Theme.of(context);
    final generating = planner.status == PlannerStatus.generating;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: canPop,
        title: const Text('AI Trip Planner'),
      ),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.screen, 0, Spacing.screen, 140),
              children: [
                _IntroCard(tripTitle: widget.prefill?.trip?.title),
                if (!online) ...[
                  const SizedBox(height: Spacing.md),
                  const _OfflineNotice(),
                ],
                const SizedBox(height: Spacing.xl),
                _Label('Starting from'),
                TextFormField(
                  controller: _start,
                  validator: (v) =>
                      Validators.length(v, 2, 120, 'Starting location'),
                  decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.trip_origin),
                      hintText: 'City or airport'),
                ),
                const SizedBox(height: Spacing.sm),
                Wrap(
                  spacing: Spacing.sm,
                  children: [
                    for (final s in _startPoints)
                      ActionChip(
                          label: Text(s),
                          onPressed: () => setState(() => _start.text = s)),
                  ],
                ),
                const SizedBox(height: Spacing.xl),
                _Label('Where would you like to go?'),
                Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.sm,
                  children: [
                    for (final entry in _regions.entries)
                      ChoiceChip(
                        label: Text(entry.key),
                        selected: _region == entry.value,
                        labelStyle: TextStyle(
                            color: _region == entry.value
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface),
                        onSelected: (_) =>
                            setState(() => _region = entry.value),
                      ),
                  ],
                ),
                const SizedBox(height: Spacing.md),
                Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final d in destinations)
                      InputChip(
                        label: Text(d.name),
                        avatar:
                            Icon(AppIcons.category(d.category.icon), size: 16),
                        onDeleted: () =>
                            setState(() => _destinationIds.remove(d.id)),
                      ),
                    ActionChip(
                      avatar:
                          const Icon(Icons.add_location_alt_outlined, size: 18),
                      label: Text(destinations.isEmpty
                          ? 'Must-see destinations (optional)'
                          : 'Add'),
                      onPressed: () async {
                        final result = await showDestinationPicker(context,
                            selected: _destinationIds);
                        if (result != null)
                          setState(
                              () => _destinationIds = result.take(10).toList());
                      },
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.xl),
                _Label('When?'),
                InkWell(
                  onTap: _pickDates,
                  borderRadius: BorderRadius.circular(Radii.sm + 4),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.date_range_outlined),
                        suffixIcon: Icon(Icons.expand_more)),
                    child: Text(
                        '${Formatters.dateRange(_startDate, _endDate)} · ${Formatters.daysInclusive(_startDate, _endDate)} days'),
                  ),
                ),
                const SizedBox(height: Spacing.xl),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Label('Total budget (LKR)'),
                          TextFormField(
                            controller: _budget,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? null
                                : Validators.amount(v,
                                    allowZero: true, label: 'Budget'),
                            decoration: const InputDecoration(
                                prefixIcon:
                                    Icon(Icons.account_balance_wallet_outlined),
                                hintText: 'e.g. 150000'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Spacing.md),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Label('Travellers'),
                        TravellerStepper(
                            value: _travellers,
                            max: 20,
                            onChanged: (v) => setState(() => _travellers = v)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.xl),
                _Label('Interests'),
                Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.sm,
                  children: [
                    for (final i in kTravelInterests)
                      FilterChip(
                        avatar: Icon(AppIcons.interest(i),
                            size: 16,
                            color: _interests.contains(i)
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.primary),
                        label: Text(titleCase(i)),
                        selected: _interests.contains(i),
                        labelStyle: TextStyle(
                            color: _interests.contains(i)
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            if (_interests.length < 8) _interests.add(i);
                          } else {
                            _interests.remove(i);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: Spacing.xl),
                _Label('Travel style'),
                Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.sm,
                  children: [
                    for (final s in kTravelStyles)
                      ChoiceChip(
                        label: Text(titleCase(s)),
                        selected: _style == s,
                        labelStyle: TextStyle(
                            color: _style == s
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface),
                        onSelected: (_) => setState(() => _style = s),
                      ),
                  ],
                ),
                const SizedBox(height: Spacing.xl),
                _Label('Anything else? (optional)'),
                TextFormField(
                  controller: _notes,
                  maxLines: 2,
                  maxLength: 500,
                  decoration: const InputDecoration(
                      hintText:
                          'e.g. travelling with kids, prefer trains, vegetarian'),
                ),
                if (_formError != null) ...[
                  const SizedBox(height: Spacing.sm),
                  Text(_formError!,
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
                if (planner.status == PlannerStatus.error &&
                    planner.error != null) ...[
                  const SizedBox(height: Spacing.lg),
                  _ErrorPanel(
                    message: planner.error!.message,
                    canUseTemplate: planner.canOfferTemplate,
                    onRetry: () => _generate(),
                    onTemplate: () => _generate(template: true),
                  ),
                ],
              ],
            ),
          ),
          if (generating) const Positioned.fill(child: _GeneratingOverlay()),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              Spacing.screen, Spacing.sm, Spacing.screen, Spacing.md),
          child: FilledButton.icon(
            onPressed: generating ? null : () => _generate(),
            icon: const Icon(Icons.auto_awesome),
            label: Text(generating ? 'Generating…' : 'Generate itinerary'),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Spacing.sm),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({this.tripTitle});

  final String? tripTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.lg),
        gradient: const LinearGradient(
            colors: [AppColors.warmAmber, Color(0xFFF2C27A)]),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 24,
            backgroundColor: Colors.white,
            child: Icon(Icons.auto_awesome, color: AppColors.deepTeal),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    tripTitle == null
                        ? 'Your personal itinerary'
                        : 'Plan "$tripTitle"',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: AppColors.ink)),
                Text(
                    'Answer a few questions and get a day-by-day plan built from our destination guide.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Spacing.md),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: const Row(
          children: [
            Icon(Icons.cloud_off_outlined),
            SizedBox(width: Spacing.sm),
            Expanded(
                child: Text(
                    'You are offline. AI planning needs a connection; your saved trips still work.')),
          ],
        ),
      );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel(
      {required this.message,
      required this.canUseTemplate,
      required this.onRetry,
      required this.onTemplate});

  final String message;
  final bool canUseTemplate;
  final VoidCallback onRetry;
  final VoidCallback onTemplate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(Spacing.lg),
        decoration: BoxDecoration(
          color: scheme.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: scheme.error),
                const SizedBox(width: Spacing.sm),
                const Expanded(
                    child: Text('Could not generate an AI itinerary',
                        style: TextStyle(fontWeight: FontWeight.w600))),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            Text(message),
            const SizedBox(height: Spacing.md),
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again')),
                if (canUseTemplate)
                  FilledButton.icon(
                    onPressed: onTemplate,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Create a basic plan'),
                  ),
              ],
            ),
            if (canUseTemplate)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.sm),
                child: Text(
                    'A basic plan is built from the app\'s destination data without AI.',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

class _GeneratingOverlay extends StatefulWidget {
  const _GeneratingOverlay();

  @override
  State<_GeneratingOverlay> createState() => _GeneratingOverlayState();
}

class _GeneratingOverlayState extends State<_GeneratingOverlay> {
  static const _messages = [
    'Reading our destination guide…',
    'Balancing travel times between regions…',
    'Fitting activities to your budget…',
    'Adding meals, rest and scenic stops…',
  ];
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3),
        (_) => setState(() => _i = (_i + 1) % _messages.length));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.scaffoldBackgroundColor.withValues(alpha: 0.88),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
                width: 56,
                height: 56,
                child: CircularProgressIndicator(strokeWidth: 4)),
            const SizedBox(height: Spacing.xl),
            Text('Creating your itinerary', style: theme.textTheme.titleLarge),
            const SizedBox(height: Spacing.sm),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(_messages[_i],
                  key: ValueKey(_i), style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
      ),
    );
  }
}
