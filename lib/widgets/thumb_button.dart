import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// The emoji on the big button. Change it here to swap in 🫡, 🏢, 🙌 …
const kThumbEmoji = '👍';

/// The big 👍 button. On tap it squashes and springs back, and when a day is
/// being logged (not undone) it fires a short confetti burst.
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
    duration: const Duration(milliseconds: 650),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 0.84).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 22,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 0.84, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)),
      weight: 78,
    ),
  ]).animate(_squash);
  late final ConfettiController _confetti =
      ConfettiController(duration: const Duration(milliseconds: 500));
  bool _pressed = false;

  @override
  void dispose() {
    _squash.dispose();
    _confetti.dispose();
    super.dispose();
  }

  void _handleTap() {
    _squash.forward(from: 0);
    final logged = widget.onTap();
    if (logged) _confetti.play();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = MediaQuery.sizeOf(context);
    final confettiColors = [c.accent, const Color(0xFFF59E0B), const Color(0xFFEC4899), const Color(0xFF3B82F6), const Color(0xFF22C55E)];
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Semantics(
          button: true,
          label: widget.on ? 'Undo today' : 'Made it to office',
          child: GestureDetector(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapCancel: () => setState(() => _pressed = false),
            onTapUp: (_) => setState(() => _pressed = false),
            onTap: _handleTap,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: AnimatedScale(
                scale: _pressed ? 0.95 : 1,
                duration: const Duration(milliseconds: 90),
                child: ScaleTransition(
                  scale: _scale,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOut,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      color: widget.on ? c.soft : c.accent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      kThumbEmoji,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 64, height: 1.1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            emissionFrequency: 0.08,
            numberOfParticles: 18,
            maxBlastForce: 18,
            minBlastForce: 6,
            gravity: 0.45,
            particleDrag: 0.08,
            shouldLoop: false,
            colors: confettiColors,
            minimumSize: const Size(6, 4),
            maximumSize: const Size(12, 7),
            canvas: Size(size.width, size.height),
          ),
        ),
      ],
    );
  }
}
