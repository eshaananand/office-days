import 'package:flutter/material.dart';

import 'dates.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/rolling_number.dart';
import 'widgets/thumb_button.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});
  final OfficeDaysStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with AutomaticKeepAliveClientMixin {
  bool _yearOpen = false;
  int _yearView = today().year;

  @override
  bool get wantKeepAlive => true;

  bool _tapThumb() {
    final added = widget.store.toggle(keyOf(today()));
    showToast(context, added ? 'Made it to office 🎉' : 'Undone, not in office today');
    return added;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.colors;
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final now = today();
        final on = widget.store.has(keyOf(now));
        final stats = computeStats(widget.store.days, now);
        return ListView(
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
                  ThumbButton(on: on, onTap: _tapThumb),
                  const SizedBox(height: 12),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(
                      on ? 'Made it to office today ✓ · tap again to undo' : 'Tap when you reach office',
                      key: ValueKey(on),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: on ? c.accent : c.muted,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _StatTile(value: stats.week, label: 'This week')),
                const SizedBox(width: 10),
                Expanded(child: _StatTile(value: stats.month, label: 'This month')),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(value: stats.quarter, label: quarterLabel(quarterOf(now.month))),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: () => setState(() => _yearOpen = !_yearOpen),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.text,
                  side: BorderSide(color: c.muted),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(_yearOpen ? 'Hide year' : 'Show year'),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: _yearOpen ? 0.5 : 0,
                      duration: const Duration(milliseconds: 300),
                      child: const Icon(Icons.expand_more, size: 20),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: _yearOpen
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _YearSummary(
                        days: widget.store.days,
                        year: _yearView,
                        onPrev: () => setState(() => _yearView--),
                        onNext: _yearView >= now.year ? null : () => setState(() => _yearView++),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 20),
            const VersionLabel(),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OfficeCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          RollingNumber(value,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c.text, height: 1.2)),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: c.muted, letterSpacing: 0.3),
          ),
        ],
      ),
    );
  }
}

class _YearSummary extends StatelessWidget {
  const _YearSummary({
    required this.days,
    required this.year,
    required this.onPrev,
    required this.onNext,
  });
  final Set<String> days;
  final int year;
  final VoidCallback onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final counts = monthCounts(days, year);
    final total = counts.fold(0, (a, b) => a + b);
    return OfficeCard(
      child: Column(
        children: [
          NavHeader(
            title: '$year',
            onPrev: onPrev,
            onNext: onNext,
            prevLabel: 'Previous year',
            nextLabel: 'Next year',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      children: [
                        RollingNumber(counts[i * 3] + counts[i * 3 + 1] + counts[i * 3 + 2],
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.text, height: 1.2)),
                        Text('Q${i + 1}', style: TextStyle(fontSize: 10, color: c.muted)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 6,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.35,
            children: [
              for (var i = 0; i < 12; i++)
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    RollingNumber(counts[i],
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text, height: 1.2)),
                    Text(monthNames[i].substring(0, 3), style: TextStyle(fontSize: 11, color: c.muted)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$total day${total == 1 ? '' : 's'} in $year',
            style: TextStyle(fontWeight: FontWeight.w600, color: c.text, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
