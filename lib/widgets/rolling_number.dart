import 'package:flutter/material.dart';

/// A number that rolls from its previous value to the new one instead of
/// jumping. Built on TweenAnimationBuilder, which restarts from the current
/// in-flight value whenever `value` changes.
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.value, {super.key, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}', style: style),
    );
  }
}
