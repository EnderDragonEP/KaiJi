/// The app: its theme, the first-run setup, and the five pages behind the navigation bar.
/// Settings isn't one of them: it opens from the gear in their app bars.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../app_state.dart';
import '../dates.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr;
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
  Object _spoken = (lang.code, lang.numbers); // what the screens are written in

  /// The name for the app's language and the languages the phone has now.
  static String _title() => appTitle([
        lang.locale.toLanguageTag(),
        ...WidgetsBinding.instance.platformDispatcher.locales.map((locale) => locale.toLanguageTag()),
      ]);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.state.addListener(_translate);
  }

  @override
  void didUpdateWidget(KaijiApp old) {
    super.didUpdateWidget(old);
    if (old.state == widget.state) return;
    old.state.removeListener(_translate);
    widget.state.addListener(_translate);
  }

  @override
  void dispose() {
    widget.state.removeListener(_translate);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => widget.state.languagesChanged();

  /// When the language changed, every widget is built again: a text comes from lang.dart, not
  /// from something above it in the tree, so nothing else would tell a const one.
  void _translate() {
    if (_spoken == (lang.code, lang.numbers)) return;
    _spoken = (lang.code, lang.numbers);
    void again(Element element) {
      element.markNeedsBuild();
      element.visitChildren(again);
    }

    (context as Element).visitChildren(again);
  }

  @override
  Widget build(BuildContext context) => KaijiScope(
        state: widget.state,
        child: ListenableBuilder(
          listenable: widget.state,
          builder: (context, _) {
            final state = widget.state, title = _title();
            final seed = state.wallpaperColors ? state.wallpaper ?? kaijiGreen : kaijiGreen;
            return AppTitle(
              title: title,
              child: MaterialApp(
                title: title, // the name in the list of recent apps
                locale: lang.locale,
                supportedLocales: lang.languages.keys.map(lang.localeOf),
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                debugShowCheckedModeBanner: false,
                scaffoldMessengerKey: messengerKey,
                themeMode: state.themeMode,
                theme: kaijiTheme(ColorScheme.fromSeed(seedColor: seed)),
                darkTheme: kaijiTheme(ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark)),
                home: const _Start(),
              ),
            );
          },
        ),
      );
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

  /// The words of the navigation bar, smaller when the longest is too wide for its fifth of it (a
  /// narrow phone, a language of long words), rather than broken in two; null: as they are.
  static WidgetStateProperty<TextStyle?>? _labels(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium!, scheme = Theme.of(context).colorScheme;
    final words = [
      tr('Today##page'), tr('Calendar##page'), tr('Statistics##page'), tr('Repeating##page'), tr('Estimator##page'), //
    ];
    final widest = words.map((word) {
      final painter = TextPainter(
          text: TextSpan(text: word, style: style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))
        ..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }).reduce(math.max);
    final room = MediaQuery.sizeOf(context).width / words.length - 4;
    if (widest <= room) return null;
    return WidgetStateProperty.resolveWith((states) => style.copyWith(
        fontSize: style.fontSize! * room / widest,
        color: states.contains(WidgetState.selected) ? scheme.onSurface : scheme.onSurfaceVariant));
  }

  @override
  Widget build(BuildContext context) {
    final Widget? add = switch (page) {
      0 || 1 => FloatingActionButton(
          tooltip: tr('Add an entry'),
          onPressed: () => addEntry(context, day: page == 1 ? day : today()),
          child: const Icon(Icons.add),
        ),
      3 => FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: Text(tr('Repeating##button beside a plus: adds a repeating entry')),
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
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(labelTextStyle: _labels(context)),
          child: NavigationBar(
            selectedIndex: page,
            onDestinationSelected: (i) {
              FocusManager.instance.primaryFocus?.unfocus(); // a box left on the page: what's in it is kept
              setState(() => page = i);
            },
            destinations: [
              NavigationDestination(
                  icon: const Icon(Icons.today_outlined),
                  selectedIcon: const Icon(Icons.today),
                  label: tr('Today##page')),
              NavigationDestination(
                  icon: const Icon(Icons.calendar_month_outlined),
                  selectedIcon: const Icon(Icons.calendar_month),
                  label: tr('Calendar##page')),
              NavigationDestination(
                  icon: const Icon(Icons.insert_chart_outlined),
                  selectedIcon: const Icon(Icons.insert_chart),
                  label: tr('Statistics##page')),
              NavigationDestination(
                  icon: const Icon(Icons.event_repeat_outlined),
                  selectedIcon: const Icon(Icons.event_repeat),
                  label: tr('Repeating##page')),
              NavigationDestination(
                  icon: const Icon(Icons.calculate_outlined),
                  selectedIcon: const Icon(Icons.calculate),
                  label: tr('Estimator##page')),
            ],
          ),
        ),
      ),
    );
  }
}
