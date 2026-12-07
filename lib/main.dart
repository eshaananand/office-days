import 'package:flutter/material.dart';

import 'calendar_page.dart';
import 'home_page.dart';
import 'store.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = OfficeDaysStore();
  store.load();
  runApp(OfficeDaysApp(store: store));
}

class OfficeDaysApp extends StatelessWidget {
  const OfficeDaysApp({super.key, required this.store});
  final OfficeDaysStore store;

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
      home: Shell(store: store),
    );
  }
}

/// Bottom navigation between Home and Calendar. Both pages stay mounted so
/// the calendar keeps its month; the switch is a fade plus a short slide.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.store});
  final OfficeDaysStore store;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pages = [HomePage(store: widget.store), CalendarPage(store: widget.store)];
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
                return Stack(
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      _TabPage(
                        visible: i == _index,
                        fromLeft: i < _index,
                        child: pages[i],
                      ),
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
          onDestinationSelected: (i) => setState(() => _index = i),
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

class _TabPage extends StatelessWidget {
  const _TabPage({required this.visible, required this.fromLeft, required this.child});
  final bool visible;
  final bool fromLeft;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 260);
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : Offset(fromLeft ? -0.06 : 0.06, 0),
          duration: duration,
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: duration,
            curve: Curves.easeOut,
            child: child,
          ),
        ),
      ),
    );
  }
}
