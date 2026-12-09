import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dates.dart';
import 'push/push.dart';
import 'push/push_config.dart';
import 'store.dart';
import 'theme.dart';

/// When the "log your office day" reminder should fire: on/off, a time, the
/// weekdays (1 = Monday … 7 = Sunday) and, per month (1–12), either nothing
/// or a range of dates such as 1–31 or 15–30. Saved as JSON next to the
/// office days.
///
/// The phone cannot schedule the notification itself, so while the reminder
/// is on, this also keeps the reminder service (see `server/`) up to date
/// with the schedule and with whether today is already logged.
class ReminderStore extends ChangeNotifier {
  static const storageKey = 'officeDays.reminder.v1';
  static const _monthDays = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

  /// Last date a month can have (February counts 29).
  static int maxDay(int month) => _monthDays[month - 1];

  SharedPreferences? _prefs;
  bool _enabled = false;
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  final Set<int> _weekdays = {1, 2, 3, 4, 5};

  /// Month → [from, to]. A month that is missing is switched off.
  final Map<int, List<int>> _months = {for (var m = 1; m <= 12; m++) m: [1, maxDay(m)]};

  OfficeDaysStore? _days;
  Timer? _syncTimer;
  String? _lastSynced;
  String? _notice;

  bool get enabled => _enabled;

  /// Why notifications are not working, if they are not: 'unsupported',
  /// 'denied', 'default' (the prompt was dismissed) or 'error'.
  String? get notice => _notice;

  TimeOfDay get time => _time;
  Set<int> get weekdays => Set.unmodifiable(_weekdays);

  bool monthOn(int m) => _months.containsKey(m);
  int monthFrom(int m) => _months[m]?[0] ?? 1;
  int monthTo(int m) => _months[m]?[1] ?? maxDay(m);
  bool monthIsFull(int m) => monthOn(m) && monthFrom(m) == 1 && monthTo(m) == maxDay(m);

  /// "15–30", or just "15" for a single date.
  String monthRangeLabel(int m) =>
      monthFrom(m) == monthTo(m) ? '${monthFrom(m)}' : '${monthFrom(m)}–${monthTo(m)}';

  /// Lets the service know when today gets logged, so it can skip the
  /// reminder for a day that is already counted.
  void attach(OfficeDaysStore days) {
    _days = days..addListener(_scheduleSync);
  }

  Future<void> load() async {
    Push.configure(kReminderApi, kVapidPublicKey);
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(storageKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _enabled = j['enabled'] == true;
        _time = TimeOfDay(hour: (j['hour'] as int?) ?? 10, minute: (j['minute'] as int?) ?? 0);
        _weekdays
          ..clear()
          ..addAll(((j['weekdays'] as List?) ?? const []).whereType<int>());
        _months.clear();
        final rawMonths = j['months'];
        if (rawMonths is Map) {
          rawMonths.forEach((key, value) {
            final m = int.tryParse('$key');
            if (m == null || m < 1 || m > 12 || value is! List || value.length != 2) return;
            final from = (value[0] as num).toInt().clamp(1, maxDay(m));
            final to = (value[1] as num).toInt().clamp(from, maxDay(m));
            _months[m] = [from, to];
          });
        } else if (rawMonths is List) {
          // Earlier shape: a plain list of whole months.
          for (final m in rawMonths.whereType<int>()) {
            if (m >= 1 && m <= 12) _months[m] = [1, maxDay(m)];
          }
        }
      } catch (_) {
        // Ignore a corrupt value; keep the defaults.
      }
    }
    // "On" only means something where notifications are allowed. Elsewhere
    // (permission taken away, another browser) show it honestly as off.
    if (_enabled && Push.status() != 'granted') {
      _enabled = false;
      _save();
    }
    notifyListeners();
    _scheduleSync();
  }

  /// Switching on asks the phone for notification permission first, and
  /// only turns on if it is given. Call it straight from the tap.
  Future<void> setEnabled(bool value) async {
    if (!value) {
      _notice = null;
      _syncTimer?.cancel();
      _lastSynced = null;
      _change(() => _enabled = false);
      await Push.disable();
      return;
    }
    final result = await Push.enable();
    if (result == 'granted') {
      _notice = null;
      _change(() => _enabled = true);
    } else {
      _notice = result;
      notifyListeners();
    }
  }

  /// Asks the service to push to this device now. True when it was sent.
  Future<bool> sendTest() async {
    await _sync(); // the service only pushes to a device it knows
    return await Push.test() == 'ok';
  }

  void setTime(TimeOfDay value) => _change(() => _time = value);
  void toggleWeekday(int d) => _change(() => _weekdays.remove(d) || _weekdays.add(d));

  /// Switching a month on starts it as the whole month.
  void setMonthEnabled(int m, bool on) => _change(() {
        if (on) {
          _months.putIfAbsent(m, () => [1, maxDay(m)]);
        } else {
          _months.remove(m);
        }
      });

  void setMonthRange(int m, int from, int to) => _change(() => _months[m] = [from, to]);

  void _change(void Function() apply) {
    apply();
    _save();
    notifyListeners();
    _scheduleSync();
  }

  Map<String, dynamic> _json() {
    final monthKeys = _months.keys.toList()..sort();
    return {
      'enabled': _enabled,
      'hour': _time.hour,
      'minute': _time.minute,
      'weekdays': _weekdays.toList()..sort(),
      'months': {for (final m in monthKeys) '$m': _months[m]},
    };
  }

  void _save() => _prefs?.setString(storageKey, jsonEncode(_json()));

  /// Waits for a pause in the tapping, then sends one update.
  void _scheduleSync() {
    if (!_enabled) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 1500), _sync);
  }

  Future<void> _sync() async {
    _syncTimer?.cancel();
    if (!_enabled) return;
    final todayKey = keyOf(today());
    final payload = jsonEncode({
      'schedule': _json(),
      'tz': Push.timeZone(),
      'loggedDate': (_days?.has(todayKey) ?? false) ? todayKey : null,
    });
    if (payload == _lastSynced) return;
    final result = await Push.sync(payload);
    if (result == 'ok') {
      _lastSynced = payload;
      if (_notice != null) {
        _notice = null;
        notifyListeners();
      }
    } else if (_enabled && _notice != 'error') {
      _notice = 'error';
      notifyListeners();
    }
  }

  /// "10:00 AM"
  String get timeLabel {
    final h = _time.hourOfPeriod == 0 ? 12 : _time.hourOfPeriod;
    return '$h:${pad2(_time.minute)} ${_time.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  /// "Weekdays at 10:00 AM · all year"
  String get summary {
    final String days;
    if (_weekdays.isEmpty) {
      days = 'No days picked';
    } else if (_weekdays.length == 7) {
      days = 'Every day';
    } else if (_weekdays.length == 5 && !_weekdays.contains(6) && !_weekdays.contains(7)) {
      days = 'Weekdays';
    } else {
      days = (_weekdays.toList()..sort()).map((d) => weekdayNames[d - 1].substring(0, 3)).join(', ');
    }
    String short(int m) => monthNames[m - 1].substring(0, 3);
    final on = [for (var m = 1; m <= 12; m++) if (monthOn(m)) m];
    final off = [for (var m = 1; m <= 12; m++) if (!monthOn(m)) m];
    final partial = [for (final m in on) if (!monthIsFull(m)) m];
    final String span;
    if (on.isEmpty) {
      span = 'no months picked';
    } else if (on.length >= 8) {
      // Mostly on: shorter to name what is skipped or trimmed.
      span = [
        off.isEmpty ? 'all year' : 'except ${off.map(short).join(', ')}',
        if (partial.isNotEmpty) partial.map((m) => '${short(m)} ${monthRangeLabel(m)}').join(', '),
      ].join(' · ');
    } else {
      span = on.map((m) => monthIsFull(m) ? short(m) : '${short(m)} ${monthRangeLabel(m)}').join(', ');
    }
    return '$days at $timeLabel · $span';
  }
}

/// Bell in the page header. Filled and teal when the reminder is on.
class ReminderBell extends StatelessWidget {
  const ReminderBell({super.key, required this.reminder});
  final ReminderStore reminder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: reminder,
      builder: (context, _) => IconButton(
        tooltip: 'Reminder',
        onPressed: () => showReminderSheet(context, reminder),
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            reminder.enabled ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
            key: ValueKey(reminder.enabled),
            color: reminder.enabled ? c.accent : c.muted,
            size: 24,
          ),
        ),
      ),
    );
  }
}

Future<void> showReminderSheet(BuildContext context, ReminderStore reminder) {
  final c = context.colors;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.card,
    constraints: const BoxConstraints(maxWidth: 452),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _ReminderSheet(reminder: reminder),
  );
}

class _ReminderSheet extends StatelessWidget {
  const _ReminderSheet({required this.reminder});
  final ReminderStore reminder;

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimePicker(context: context, initialTime: reminder.time);
    if (picked != null) reminder.setTime(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: reminder,
      builder: (context, _) {
        final on = reminder.enabled;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.muted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Reminder',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.text)),
                          const SizedBox(height: 2),
                          Text('A quiet nudge to log your office day.',
                              style: TextStyle(fontSize: 13, color: c.muted)),
                        ],
                      ),
                    ),
                    Switch(
                      value: on,
                      onChanged: (v) => reminder.setEnabled(v),
                      activeThumbColor: c.ink,
                      activeTrackColor: c.accent,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Everything below dims and locks while the reminder is off.
                AnimatedOpacity(
                  opacity: on ? 1 : 0.4,
                  duration: const Duration(milliseconds: 200),
                  child: IgnorePointer(
                    ignoring: !on,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _Label('Time'),
                        Material(
                          color: c.bg,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _pickTime(context),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              child: Row(
                                children: [
                                  Icon(Icons.schedule_rounded, size: 18, color: c.muted),
                                  const SizedBox(width: 10),
                                  Text(reminder.timeLabel,
                                      style: TextStyle(
                                          fontSize: 16, fontWeight: FontWeight.w600, color: c.text)),
                                  const Spacer(),
                                  Icon(Icons.chevron_right_rounded, size: 20, color: c.muted),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const _Label('Days'),
                        Row(
                          children: [
                            for (var d = 1; d <= 7; d++) ...[
                              if (d > 1) const SizedBox(width: 6),
                              Expanded(
                                child: _Chip(
                                  text: weekdayNames[d - 1].substring(0, 1),
                                  semanticLabel: weekdayNames[d - 1],
                                  selected: reminder.weekdays.contains(d),
                                  round: true,
                                  onTap: () => reminder.toggleWeekday(d),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 18),
                        const _Label('Months'),
                        GridView.count(
                          crossAxisCount: 6,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                          childAspectRatio: 1.25,
                          children: [
                            for (var m = 1; m <= 12; m++) _MonthChip(reminder: reminder, month: m),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Tap a month to pick its dates.',
                            style: TextStyle(fontSize: 12, color: c.muted)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      on ? reminder.summary : 'Reminder is off',
                      key: ValueKey(on ? reminder.summary : 'off'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: on ? c.accent : c.muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    _noticeText(reminder.notice) ?? 'No sound. Just a notification to tap.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: reminder.notice == null ? c.muted : const Color(0xFFFBBF24),
                    ),
                  ),
                ),
                if (on) Center(child: _TestButton(reminder: reminder)),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Plain words for [ReminderStore.notice].
String? _noticeText(String? notice) => switch (notice) {
      null => null,
      'unsupported' =>
        'Notifications only work from the Home Screen app. Add Office Days to your Home Screen and switch this on there.',
      'denied' => 'Notifications are blocked. Allow them for Office Days in your phone Settings.',
      'default' => 'Notifications were not allowed, so the reminder stays off.',
      _ => 'Could not reach the reminder service. Check your connection and try again.',
    };

/// "Send a test notification", with the result shown in place.
class _TestButton extends StatefulWidget {
  const _TestButton({required this.reminder});
  final ReminderStore reminder;

  @override
  State<_TestButton> createState() => _TestButtonState();
}

class _TestButtonState extends State<_TestButton> {
  String _label = 'Send a test notification';
  bool _busy = false;

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _label = 'Sending…';
    });
    final ok = await widget.reminder.sendTest();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _label = ok ? 'Sent. It should arrive in a few seconds.' : 'Could not send. Tap to try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: _busy ? null : _send,
      style: TextButton.styleFrom(
        foregroundColor: context.colors.accent,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      child: Text(_label),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 11, letterSpacing: 0.6, color: context.colors.muted),
      ),
    );
  }
}

/// A pick-many chip: teal when selected, flat when not.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.text,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
    this.round = false,
  });
  final String text;
  final String semanticLabel;
  final bool selected;
  final bool round;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(round ? 100 : 10);
    final chip = Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: selected ? c.accent : c.bg, borderRadius: radius),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? c.ink : c.muted,
              ),
            ),
          ),
        ),
      ),
    );
    return round ? AspectRatio(aspectRatio: 1, child: chip) : chip;
  }
}

/// A month in the reminder sheet. Teal when on; shows its date range under
/// the name when it is not the whole month. Tapping opens [_MonthDialog].
class _MonthChip extends StatelessWidget {
  const _MonthChip({required this.reminder, required this.month});
  final ReminderStore reminder;
  final int month;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = reminder.monthOn(month);
    final partial = on && !reminder.monthIsFull(month);
    final name = monthNames[month - 1];
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      selected: on,
      label: !on
          ? '$name, off'
          : partial
              ? '$name, dates ${reminder.monthFrom(month)} to ${reminder.monthTo(month)}'
              : '$name, whole month',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => _MonthDialog(reminder: reminder, month: month),
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? c.accent : c.bg, borderRadius: radius),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  name.substring(0, 3),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.15,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    color: on ? c.ink : c.muted,
                  ),
                ),
                if (partial)
                  Text(
                    reminder.monthRangeLabel(month),
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      color: c.ink.withValues(alpha: 0.75),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The small page for one month: switch it on or off and drag the two
/// handles to choose which dates of the month get a reminder.
class _MonthDialog extends StatelessWidget {
  const _MonthDialog({required this.reminder, required this.month});
  final ReminderStore reminder;
  final int month;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final max = ReminderStore.maxDay(month);
    return ListenableBuilder(
      listenable: reminder,
      builder: (context, _) {
        final on = reminder.monthOn(month);
        final from = reminder.monthFrom(month);
        final to = reminder.monthTo(month);
        final full = reminder.monthIsFull(month);
        return Dialog(
          backgroundColor: c.card,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(monthNames[month - 1],
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.text)),
                      ),
                      Switch(
                        value: on,
                        onChanged: (v) => reminder.setMonthEnabled(month, v),
                        activeThumbColor: c.ink,
                        activeTrackColor: c.accent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedOpacity(
                    opacity: on ? 1 : 0.4,
                    duration: const Duration(milliseconds: 200),
                    child: IgnorePointer(
                      ignoring: !on,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            !on
                                ? 'No reminders this month'
                                : full
                                    ? 'Whole month'
                                    : from == to
                                        ? 'Only on the $from'
                                        : 'From $from to $to',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.accent),
                          ),
                          const SizedBox(height: 4),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: c.accent,
                              inactiveTrackColor: c.bg,
                              thumbColor: c.accent,
                              overlayColor: c.accent.withValues(alpha: 0.15),
                              rangeValueIndicatorShape: const PaddleRangeSliderValueIndicatorShape(),
                              valueIndicatorColor: c.accent,
                              valueIndicatorTextStyle:
                                  TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                              trackHeight: 6,
                              activeTickMarkColor: Colors.transparent,
                              inactiveTickMarkColor: Colors.transparent,
                            ),
                            child: RangeSlider(
                              values: RangeValues(from.toDouble(), to.toDouble()),
                              min: 1,
                              max: max.toDouble(),
                              divisions: max - 1,
                              labels: RangeLabels('$from', '$to'),
                              onChanged: (v) =>
                                  reminder.setMonthRange(month, v.start.round(), v.end.round()),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('1', style: TextStyle(fontSize: 11, color: c.muted)),
                                Text('$max', style: TextStyle(fontSize: 11, color: c.muted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      TextButton(
                        onPressed: on && !full ? () => reminder.setMonthRange(month, 1, max) : null,
                        style: TextButton.styleFrom(foregroundColor: c.accent),
                        child: const Text('Whole month'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        style: FilledButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.ink),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
