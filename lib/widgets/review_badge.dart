import 'package:material_ui/material_ui.dart';

class ReviewBadge extends StatelessWidget {
  const ReviewBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color background = isDark
        ? const Color(0xFF4A3510)
        : const Color(0xFFFFF0C7);
    final Color foreground =
        isDark ? const Color(0xFFFFD37A) : const Color(0xFF6B4400);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: foreground.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.flag_outlined,
            size: compact ? 10 : 12,
            color: foreground,
          ),
          const SizedBox(width: 3),
          Text(
            'Review',
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}
