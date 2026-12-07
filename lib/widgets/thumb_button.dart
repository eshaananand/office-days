import 'package:flutter/material.dart';

import '../theme.dart';
import 'confetti_burst.dart';

/// The emoji on the big button. Change it here to swap in 🫡, 🏢, 🙌 …
const kThumbEmoji = '👍';

/// The big 👍 button. On tap it squashes and springs back, and when a day is
/// being logged (not undone) it fires a short confetti burst.
///
/// Kept deliberately cheap for phones: one transform, the emoji glyph is
/// cached in its own RepaintBoundary so it is not re-rasterised every frame,
/// and the confetti is a small burst over the button only.
class ThumbButton extends StatefulWidget {
  const ThumbButton({super.key, required this.on, required this.onTap});

  /// Whether today is already logged.
  final bool on;

  /// Called on tap; returns true when the tap logged a day (fires confetti).
  final bool Function() onTap;

  @override
  State<ThumbButton> createState() => _ThumbButtonState();
}

class _ThumbButtonState extends State<ThumbButton> with SingleTickerProviderStateMixin {
  late final AnimationController _squash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 0.88).chain(CurveTween(curve: Curves.easeOut)),
      weight: 20,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 0.88, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)),
      weight: 80,
    ),
  ]).animate(_squash);
  final _confetti = ConfettiBurstController();

  @override
  void dispose() {
    _squash.dispose();
    _confetti.dispose();
    super.dispose();
  }

  void _handleTap() {
    // Update data first so the UI reflects the tap immediately, then animate.
    final logged = widget.onTap();
    _squash.forward(from: 0);
    if (logged) _confetti.play();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Semantics(
          button: true,
          label: widget.on ? 'Undo today' : 'Made it to office',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleTap,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: ScaleTransition(
                scale: _scale,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOut,
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: widget.on ? c.soft : c.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const RepaintBoundary(
                    child: Text(
                      kThumbEmoji,
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 60, height: 1.1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(child: ConfettiBurst(controller: _confetti)),
      ],
    );
  }
}
