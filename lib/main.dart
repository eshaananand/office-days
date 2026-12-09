import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'calendar_page.dart';
import 'home_page.dart';
import 'reminder.dart';
import 'store.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = OfficeDaysStore();
  final reminder = ReminderStore()..attach(store);
  store.load();
  reminder.load();
  runApp(OfficeDaysApp(store: store, reminder: reminder));
}

class OfficeDaysApp extends StatelessWidget {
  const OfficeDaysApp({super.key, required this.store, required this.reminder});
  final OfficeDaysStore store;
  final ReminderStore reminder;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Office Days',
      debugShowCheckedModeBanner: false,
      // Dark only, by choice: the light palette still exists in theme.dart
      // if a toggle is ever wanted.
      theme: buildTheme(Brightness.dark),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.dark,
      // Let a mouse or trackpad drag swipe between tabs too, not just touch.
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
      ),
      home: Shell(store: store, reminder: reminder),
    );
  }
}

/// Bottom navigation between Home and Calendar. The pages sit in a PageView
/// so a left/right swipe moves between them; tapping a tab animates the
/// same way. Pages keep their state (year box, calendar month) off-screen.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.store, required this.reminder});
  final OfficeDaysStore store;
  final ReminderStore reminder;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _pager = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    if (i == _index) return;
    setState(() => _index = i);
    _pager.animateToPage(
      i,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 452),
            child: ListenableBuilder(
              listenable: widget.store,
              builder: (context, _) {
                if (!widget.store.loaded) return const SizedBox.shrink();
                return PageView(
                  controller: _pager,
                  physics: const PageScrollPhysics(parent: BouncingScrollPhysics()),
                  onPageChanged: (i) {
                    if (i != _index) setState(() => _index = i);
                  },
                  children: [
                    HomePage(store: widget.store, reminder: widget.reminder),
                    CalendarPage(store: widget.store, reminder: widget.reminder),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.muted.withValues(alpha: 0.25))),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _goTo,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded),
              label: 'Calendar',
            ),
          ],
        ),
      ),
    );
  }
}

