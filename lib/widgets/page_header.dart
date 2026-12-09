import 'package:flutter/material.dart';

import '../dates.dart';
import '../reminder.dart';
import '../theme.dart';

/// "Office Days" + today's date on the left, the reminder bell on the right.
/// Shared by both tabs.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.reminder});
  final ReminderStore reminder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Office Days',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.text)),
              const SizedBox(height: 2),
              Text(longDate(today()), style: TextStyle(color: c.muted, fontSize: 14)),
            ],
          ),
        ),
        ReminderBell(reminder: reminder),
      ],
    );
  }
}
