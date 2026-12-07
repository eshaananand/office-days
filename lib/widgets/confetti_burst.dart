import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A small, cheap confetti burst: a fixed number of rectangles thrown from
/// the centre that fall, fade and are gone after [duration]. One
/// AnimationController, one CustomPainter, no per-frame allocations.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, required this.controller, this.colors = _defaultColors});

  /// Call [ConfettiBurstController.play] to fire a burst.
  final ConfettiBurstController controller;
  final List<Color> colors;

  static const _defaultColors = [
    Color(0xFF2DD4BF), Color(0xFFF59E0B), Color(0xFFEC4899), Color(0xFF3B82F6), Color(0xFF22C55E),
  ];

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class ConfettiBurstController extends ChangeNotifier {
  void play() => notifyListeners();
}

class _Particle {
  _Particle(this.angle, this.speed, this.size, this.spin, this.color, this.phase);
  final double angle, speed, size, spin, phase;
  final Color color;
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  static const duration = Duration(milliseconds: 900);
  static const count = 16;

  late final AnimationController _anim = AnimationController(vsync: this, duration: duration);
  final _random = math.Random();
  List<_Particle> _particles = const [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_fire);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_fire);
    _anim.dispose();
    super.dispose();
  }

  void _fire() {
    _particles = List.generate(count, (i) {
      final angle = -math.pi / 2 + (_random.nextDouble() - 0.5) * math.pi * 1.4;
      return _Particle(
        angle,
        140 + _random.nextDouble() * 160,
        5 + _random.nextDouble() * 5,
        (_random.nextDouble() - 0.5) * 12,
        widget.colors[i % widget.colors.length],
        _random.nextDouble() * math.pi,
      );
    });
    _anim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) => CustomPaint(
          painter: _anim.isAnimating ? _BurstPainter(_particles, _anim.value) : null,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.particles, this.t);
  final List<_Particle> particles;
  final double t; // 0 → 1

  @override
  void paint(Canvas canvas, Size size) {
    final origin = size.center(Offset.zero);
    final paint = Paint();
    final fade = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
    const gravity = 520.0;
    for (final p in particles) {
      final time = t * 0.9; // seconds
      final dx = math.cos(p.angle) * p.speed * time;
      final dy = math.sin(p.angle) * p.speed * time + 0.5 * gravity * time * time;
      paint.color = p.color.withValues(alpha: fade);
      canvas
        ..save()
        ..translate(origin.dx + dx, origin.dy + dy)
        ..rotate(p.phase + p.spin * t)
        ..drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6), paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t || old.particles != particles;
}
