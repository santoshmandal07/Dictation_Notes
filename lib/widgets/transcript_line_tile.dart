import 'package:material_ui/material_ui.dart';

import '../models/note_line.dart';
import 'review_badge.dart';

class TranscriptLineTile extends StatelessWidget {
  const TranscriptLineTile({
    super.key,
    required this.line,
    required this.fontSize,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final NoteLine line;
  final double fontSize;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool blank = line.text.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: line.isReview
            ? const Color(0xFFFFF4D6).withValues(
                alpha: theme.brightness == Brightness.dark ? 0.08 : 1,
              )
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (line.isReview)
                  const Padding(
                    padding: EdgeInsets.only(right: 8, top: 4),
                    child: ReviewBadge(compact: true),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 8, top: 2),
                    child: Icon(
                      Icons.radio_button_unchecked,
                      size: 13,
                      color: scheme.outline.withValues(alpha: 0.45),
                    ),
                  ),
                Expanded(
                  child: blank
                      ? const SizedBox(height: 10)
                      : Text(
                          line.text,
                          style: TextStyle(
                            fontSize: fontSize,
                            height: 1.45,
                            color: line.isReview
                                ? (theme.brightness == Brightness.dark
                                    ? const Color(0xFFFFE2A6)
                                    : const Color(0xFF5B3A00))
                                : scheme.onSurface,
                          ),
                        ),
                ),
                if (onEdit != null)
                  IconButton(
                    onPressed: onEdit,
                    tooltip: 'Edit line',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                if (onDelete != null)
                  IconButton(
                    onPressed: onDelete,
                    tooltip: 'Delete line',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
