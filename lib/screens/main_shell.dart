import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/destination_provider.dart';
import '../providers/trip_provider.dart';
import '../widgets/custom_bottom_navigation.dart';
import '../widgets/login_required_view.dart';
import '../widgets/offline_indicator.dart';
import 'ai/ai_planner_screen.dart';
import 'explore/explore_screen.dart';
import 'profile/profile_screen.dart';
import 'saved/saved_screen.dart';
import 'settings/offline_data_screen.dart';
import 'trip/my_trips_screen.dart';

class ShellController extends ChangeNotifier {
  int _index = 0;

  int get index => _index;

  void go(int index) {
    if (index == _index) return;
    _index = index;
    notifyListeners();
  }

  static const explore = 0;
  static const trips = 1;
  static const planner = 2;
  static const saved = 3;
  static const profile = 4;
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final _controller = ShellController();
  final _navigatorKeys = List.generate(5, (_) => GlobalKey<NavigatorState>());

  static const _tabs = <Widget>[
    ExploreScreen(),
    MyTripsScreen(),
    AiPlannerScreen(),
    SavedScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DestinationProvider>().load();
      if (context.read<AuthProvider>().canUseAccountFeatures) {
        context.read<TripProvider>().load();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTap(int i) {
    if (i == _controller.index) {
      _navigatorKeys[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      _controller.go(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = context.watch<AuthProvider>().isGuest;
    return ChangeNotifierProvider<ShellController>.value(
      value: _controller,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final nav = _navigatorKeys[_controller.index].currentState;
          if (nav != null && nav.canPop()) {
            nav.pop();
          } else if (_controller.index != ShellController.explore) {
            _controller.go(ShellController.explore);
          } else {
            await SystemNavigator.pop();
          }
        },
        child: Scaffold(
          body: IndexedStack(
            index: _controller.index,
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Navigator(
                  key: _navigatorKeys[i],
                  onGenerateRoute: (settings) => MaterialPageRoute(
                      builder: (_) =>
                          _GuestTabGate(index: i, child: _tabs[i]),
                      settings: settings),
                ),
            ],
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OfflineIndicator(
                onTap: isGuest
                    ? () => showGuestLoginPrompt(context)
                    : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const OfflineDataScreen(),
                        )),
              ),
              CustomBottomNavigation(
                  currentIndex: _controller.index, onTap: _onTap),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuestTabGate extends StatelessWidget {
  const _GuestTabGate({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isGuest = context.watch<AuthProvider>().isGuest;
    if (isGuest &&
        (index == ShellController.trips ||
            index == ShellController.planner ||
            index == ShellController.saved)) {
      return const LoginRequiredView();
    }
    return child;
  }
}
