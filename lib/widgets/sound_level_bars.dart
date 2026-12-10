import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class SoundLevelBars extends StatelessWidget {
  const SoundLevelBars({
    super.key,
    required this.level,
    required this.active,
    this.barCount = 9,
    this.height = 30,
  });

  final double level;
  final bool active;
  final int barCount;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double clamped = level.clamp(0.0, 1.0);
    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          for (int index = 0; index < barCount; index++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.6),
              child: _Bar(
                height: _barHeight(index, clamped),
                color: active
                    ? Color.lerp(
                        scheme.primary,
                        const Color(0xFF1F9D6B),
                        index / barCount,
                      )!
                    : scheme.outline.withValues(alpha: 0.35),
                totalHeight: height,
              ),
            ),
        ],
      ),
    );
  }

  double _barHeight(int index, double level) {
    final double center = (barCount - 1) / 2;
    final double distance = (index - center).abs() / math.max(center, 1);
    final double shape = 1 - (distance * 0.65);
    final double jitter =
        0.78 + (math.sin(index * 1.7) + 1) * 0.11;
    final double base = active ? 0.14 : 0.08;
    return (base + level * shape * jitter).clamp(0.08, 1.0);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.height,
    required this.color,
    required this.totalHeight,
  });

  final double height;
  final Color color;
  final double totalHeight;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      width: 4,
      height: totalHeight * height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}
