import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dates.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets/common.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.store});
  final OfficeDaysStore store;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> with AutomaticKeepAliveClientMixin {
  late DateTime _view = DateTime(today().year, today().month);

  @override
  bool get wantKeepAlive => true;

  void _shiftMonth(int by) => setState(() => _view = DateTime(_view.year, _view.month + by));

  void _toggle(String key) {
    final added = widget.store.toggle(key);
    showToast(context, added ? 'Added' : 'Removed');
  }

  Future<void> _backup() async {
    await Clipboard.setData(ClipboardData(text: widget.store.backupJson()));
    if (mounted) showToast(context, 'Copied to clipboard');
  }

  Future<void> _restore() async {
    final c = context.colors;
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Restore', style: TextStyle(color: c.text)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 5,
          minLines: 3,
          style: TextStyle(color: c.text, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Paste your backup text',
            hintStyle: TextStyle(color: c.muted),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    widget.store.restore(text);
    showToast(context, 'Restored');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.colors;
    final now = today();
    final todayKey = keyOf(now);
    final nextMonth = DateTime(_view.year, _view.month + 1);
    final canGoNext = !nextMonth.isAfter(now);
    final offset = (DateTime(_view.year, _view.month, 1).weekday - 1) % 7;
    final daysInMonth = DateTime(_view.year, _view.month + 1, 0).day;
    final prefix = '${_view.year}-${pad2(_view.month)}';

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 48),
        children: [
          Text('Office Days',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.text)),
          const SizedBox(height: 2),
          Text(longDate(now), style: TextStyle(color: c.muted, fontSize: 14)),
          const SizedBox(height: 14),
          OfficeCard(
            child: Column(
              children: [
                NavHeader(
                  title: '${monthNames[_view.month - 1]} ${_view.year}',
                  onPrev: () => _shiftMonth(-1),
                  onNext: canGoNext ? () => _shiftMonth(1) : null,
                  prevLabel: 'Previous month',
                  nextLabel: 'Next month',
                ),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, if (current != null) current],
                  ),
                  transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
                  child: GridView.count(
                    key: ValueKey(prefix),
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    children: [
                      for (final d in const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'])
                        Center(child: Text(d, style: TextStyle(fontSize: 11, color: c.muted))),
                      for (var i = 0; i < offset; i++) const SizedBox.shrink(),
                      for (var d = 1; d <= daysInMonth; d++)
                        _DayCell(
                          day: d,
                          on: widget.store.has('$prefix-${pad2(d)}'),
                          isToday: '$prefix-${pad2(d)}' == todayKey,
                          enabled: '$prefix-${pad2(d)}'.compareTo(todayKey) <= 0,
                          onTap: () => _toggle('$prefix-${pad2(d)}'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text('Tap a day to add or remove it.',
                    style: TextStyle(fontSize: 12, color: c.muted)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _FooterLink('Backup', onTap: _backup),
              const SizedBox(width: 16),
              _FooterLink('Restore', onTap: _restore),
            ],
          ),
          const SizedBox(height: 12),
          const VersionLabel(),
        ],
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink(this.text, {required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: c.muted,
        textStyle: const TextStyle(fontSize: 13, decoration: TextDecoration.underline),
      ),
      child: Text(text),
    );
  }
}

/// A calendar day. The fill colour animates in and the cell gives a small
/// pop when toggled.
class _DayCell extends StatefulWidget {
  const _DayCell({
    required this.day,
    required this.on,
    required this.isToday,
    required this.enabled,
    required this.onTap,
  });
  final int day;
  final bool on;
  final bool isToday;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_DayCell> createState() => _DayCellState();
}

class _DayCellState extends State<_DayCell> with SingleTickerProviderStateMixin {
  late final AnimationController _pop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void didUpdateWidget(covariant _DayCell old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedBuilder(
      animation: _pop,
      builder: (context, child) {
        // 1 → 1.18 → 1, a quick pop.
        final scale = 1 + 0.18 * math.sin(math.pi * Curves.easeOut.transform(_pop.value));
        return Transform.scale(scale: scale, child: child);
      },
      child: Opacity(
        opacity: widget.enabled ? 1 : 0.35,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.enabled ? widget.onTap : null,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: widget.on ? c.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: widget.isToday ? Border.all(color: c.accent, width: 2) : null,
              ),
              alignment: Alignment.center,
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 260),
                style: TextStyle(
                  fontSize: 14,
                  color: widget.on ? c.ink : c.text,
                  fontWeight: widget.on ? FontWeight.w700 : FontWeight.w400,
                ),
                child: Text('${widget.day}'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
