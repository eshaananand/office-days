import 'package:flutter/material.dart';

import '../theme.dart';

/// Rounded card with the HTML app's 18px radius and padding.
class OfficeCard extends StatelessWidget {
  const OfficeCard({super.key, required this.child, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: context.colors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

/// Title row with ‹ › arrows, used by the calendar and the year summary.
class NavHeader extends StatelessWidget {
  const NavHeader({
    super.key,
    required this.title,
    required this.onPrev,
    required this.onNext,
    this.prevLabel = 'Previous',
    this.nextLabel = 'Next',
  });
  final String title;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final String prevLabel;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(anim),
              child: child,
            ),
          ),
          child: Text(
            title,
            key: ValueKey(title),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: c.text),
          ),
        ),
        Row(
          children: [
            _ArrowButton(icon: Icons.chevron_left, onTap: onPrev, label: prevLabel),
            const SizedBox(width: 6),
            _ArrowButton(icon: Icons.chevron_right, onTap: onNext, label: nextLabel),
          ],
        ),
      ],
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.icon, required this.onTap, required this.label});
  final IconData icon;
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    return Tooltip(
      message: label,
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.35,
        duration: const Duration(milliseconds: 200),
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: c.muted),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(icon, size: 20, color: c.text, semanticLabel: label),
            ),
          ),
        ),
      ),
    );
  }
}

/// The dark pill toast the HTML app shows at the bottom.
void showToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, textAlign: TextAlign.center),
      duration: const Duration(milliseconds: 1800),
      width: 300,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    ));
}

/// Set at build time by tool/build_web.sh (--dart-define). A plain
/// `flutter run` shows "vdev · local".
const kAppVersion = String.fromEnvironment('APP_VERSION', defaultValue: 'dev');
const kBuildId = String.fromEnvironment('BUILD_ID', defaultValue: 'local');

/// Small "v1.1.0 · 20261207.2140" line at the bottom of each tab, so it is
/// obvious which build a phone is running.
class VersionLabel extends StatelessWidget {
  const VersionLabel({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'v$kAppVersion · $kBuildId',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 11, color: context.colors.muted.withValues(alpha: 0.7)),
    );
  }
}
