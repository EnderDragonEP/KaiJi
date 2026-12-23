/// The app: its theme, the first-run setup, and the five pages behind the navigation bar.
/// Settings isn't one of them: it opens from the gear in their app bars.
library;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../name.dart';
import 'actions.dart';
import 'calendar_page.dart';
import 'estimator_page.dart';
import 'look.dart';
import 'repeating_page.dart';
import 'settings_page.dart';
import 'stats_page.dart';
import 'today_page.dart';
import 'widgets.dart';

class KaijiApp extends StatefulWidget {
  const KaijiApp({super.key, required this.state});
  final KaijiState state;

  @override
  State<KaijiApp> createState() => _KaijiAppState();
}

class _KaijiAppState extends State<KaijiApp> with WidgetsBindingObserver {
  late String title = _title();

  /// The name for the languages the phone has now.
  static String _title() =>
      appTitle(WidgetsBinding.instance.platformDispatcher.locales.map((locale) => locale.toLanguageTag()));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => setState(() => title = _title());

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AppTitle(
      title: title,
      child: KaijiScope(
        state: state,
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final seed = state.wallpaperColors ? state.wallpaper ?? kaijiGreen : kaijiGreen;
            return MaterialApp(
              title: title, // the name in the list of recent apps
              debugShowCheckedModeBanner: false,
              scaffoldMessengerKey: messengerKey,
              themeMode: state.themeMode,
              theme: kaijiTheme(ColorScheme.fromSeed(seedColor: seed)),
              darkTheme: kaijiTheme(ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark)),
              home: const _Start(),
            );
          },
        ),
      ),
    );
  }
}

/// The setup the first time, the pages after.
class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) => KaijiScope.of(context).welcomed ? const HomeShell() : const WelcomePage();
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int page = 0;
  DateTime day = today(); // the calendar's selected day; + adds there

  @override
  Widget build(BuildContext context) {
    final Widget? add = switch (page) {
      0 || 1 => FloatingActionButton(
          tooltip: 'Add an entry',
          onPressed: () => addEntry(context, day: page == 1 ? day : today()),
          child: const Icon(Icons.add),
        ),
      3 => FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Repeating'),
          onPressed: () => addEntry(context, repeat: 'month'),
        ),
      _ => null,
    };
    // back goes to Today before it leaves the app
    return PopScope(
      canPop: page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => page = 0);
      },
      child: Scaffold(
        body: IndexedStack(index: page, children: [
          for (final p in [
            const TodayPage(),
            CalendarPage(day: day, onDay: (d) => setState(() => day = d)),
            const StatsPage(),
            const RepeatingPage(),
            const EstimatorPage(),
          ])
            SyncRefresh(child: p),
        ]),
        floatingActionButton: add,
        bottomNavigationBar: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: (i) {
            FocusManager.instance.primaryFocus?.unfocus(); // a box left on the page: what's in it is kept
            setState(() => page = i);
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Today'),
            NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Calendar'),
            NavigationDestination(
                icon: Icon(Icons.insert_chart_outlined), selectedIcon: Icon(Icons.insert_chart), label: 'Statistics'),
            NavigationDestination(icon: Icon(Icons.event_repeat_outlined), selectedIcon: Icon(Icons.event_repeat), label: 'Repeating'),
            NavigationDestination(
                icon: Icon(Icons.calculate_outlined), selectedIcon: Icon(Icons.calculate), label: 'Estimator'),
          ],
        ),
      ),
    );
  }
}
