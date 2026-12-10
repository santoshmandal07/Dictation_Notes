import 'package:material_ui/material_ui.dart';

import '../models/note_line.dart';
import 'transcript_line_tile.dart';

class TranscriptFeed extends StatefulWidget {
  const TranscriptFeed({
    super.key,
    required this.lines,
    required this.partialText,
    required this.fontSize,
    required this.autoScroll,
    this.onToggleReview,
    this.onEdit,
    this.onDelete,
    this.emptyWidget,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24),
  });

  final List<NoteLine> lines;
  final String partialText;
  final double fontSize;
  final bool autoScroll;
  final void Function(NoteLine line)? onToggleReview;
  final void Function(NoteLine line)? onEdit;
  final void Function(NoteLine line)? onDelete;
  final Widget? emptyWidget;
  final EdgeInsets padding;

  @override
  State<TranscriptFeed> createState() => _TranscriptFeedState();
}

class _TranscriptFeedState extends State<TranscriptFeed> {
  final ScrollController _controller = ScrollController();

  @override
  void didUpdateWidget(TranscriptFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.autoScroll) {
      return;
    }
    final bool changed = widget.lines.length != oldWidget.lines.length ||
        widget.partialText != oldWidget.partialText;
    if (changed) {
      _scrollToEnd();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) {
        return;
      }
      _controller.animateTo(
        _controller.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool hasPartial = widget.partialText.trim().isNotEmpty;
    final int itemCount = widget.lines.length + (hasPartial ? 1 : 0);

    if (itemCount == 0 && widget.emptyWidget != null) {
      return widget.emptyWidget!;
    }

    return ListView.builder(
      controller: _controller,
      padding: widget.padding,
      itemCount: itemCount,
      itemBuilder: (BuildContext context, int index) {
        if (index >= widget.lines.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 5, right: 8),
                  child: Icon(
                    Icons.graphic_eq_rounded,
                    size: 16,
                    color: scheme.primary,
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.partialText,
                    style: TextStyle(
                      fontSize: widget.fontSize,
                      height: 1.45,
                      fontStyle: FontStyle.italic,
                      color: scheme.primary.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final NoteLine line = widget.lines[index];
        return TranscriptLineTile(
          line: line,
          fontSize: widget.fontSize,
          onTap: widget.onToggleReview == null
              ? null
              : () => widget.onToggleReview!(line),
          onEdit: widget.onEdit == null ? null : () => widget.onEdit!(line),
          onDelete:
              widget.onDelete == null ? null : () => widget.onDelete!(line),
        );
      },
    );
  }
}
