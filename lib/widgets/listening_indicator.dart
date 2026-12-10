import 'package:material_ui/material_ui.dart';

import '../models/dictation_status.dart';

class ListeningIndicator extends StatelessWidget {
  const ListeningIndicator({
    super.key,
    required this.status,
    this.compact = false,
  });

  final DictationStatus status;
  final bool compact;

  Color _color(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    switch (status) {
      case DictationStatus.listening:
        return const Color(0xFF1F9D6B);
      case DictationStatus.initializing:
        return scheme.primary;
      case DictationStatus.paused:
        return const Color(0xFFB07A12);
      case DictationStatus.unavailable:
      case DictationStatus.error:
        return scheme.error;
      case DictationStatus.idle:
        return scheme.outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color color = _color(context);
    final bool pulsing = status == DictationStatus.listening ||
        status == DictationStatus.initializing;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Dot(color: color, pulsing: pulsing),
          const SizedBox(width: 7),
          Text(
            status.label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: compact ? 11 : 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({required this.color, required this.pulsing});

  final Color color;
  final bool pulsing;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.pulsing) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(_Dot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulsing && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.pulsing && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double opacity =
            widget.pulsing ? 0.45 + (_controller.value * 0.55) : 1;
        return Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: opacity),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }
}
