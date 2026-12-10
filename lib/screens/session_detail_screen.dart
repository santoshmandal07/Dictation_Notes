import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../controllers/settings_controller.dart';
import '../core/date_formats.dart';
import '../models/note_line.dart';
import '../models/note_session.dart';
import '../services/export_service.dart';
import '../services/llm_service.dart';
import '../services/notes_repository.dart';
import '../widgets/empty_state.dart';
import '../widgets/review_badge.dart';
import '../widgets/transcript_feed.dart';
import 'settings_screen.dart';

class SessionDetailScreen extends StatefulWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  final Uuid _uuid = const Uuid();
  NoteSession? _session;
  bool _loading = true;
  bool _cleaning = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final NoteSession? session =
          await context.read<NotesRepository>().loadSession(widget.sessionId);
      if (!mounted) {
        return;
      }
      setState(() {
        _session = session;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Could not load this session: $error';
        _loading = false;
      });
    }
  }

  Future<void> _persist(NoteSession session) async {
    await context.read<NotesRepository>().updateSession(session);
    if (mounted) {
      setState(() => _session = session);
    }
  }

  Future<void> _toggleReview(NoteLine line) async {
    final NoteSession? session = _session;
    if (session == null) {
      return;
    }
    final NoteLine updated = line.copyWith(isReview: !line.isReview);
    final List<NoteLine> lines = session.lines
        .map((NoteLine item) => item.id == line.id ? updated : item)
        .toList(growable: false);
    final NoteSession next = session.copyWith(
      lines: lines,
      updatedAt: DateTime.now(),
    );
    setState(() => _session = next);
    try {
      await context.read<NotesRepository>().updateLine(updated);
      await _persist(next);
    } catch (error) {
      _showError('Could not update the review flag', error);
      await _load();
    }
  }

  Future<void> _editLine(NoteLine line) async {
    final TextEditingController controller =
        TextEditingController(text: line.text);
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Edit line'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Transcript line',
            alignLabelWithHint: true,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || !mounted) {
      return;
    }
    final NoteSession? session = _session;
    if (session == null) {
      return;
    }
    final NoteLine updated = line.copyWith(text: text.trimRight());
    final List<NoteLine> lines = session.lines
        .map((NoteLine item) => item.id == line.id ? updated : item)
        .toList(growable: false);
    final NoteSession next = session.copyWith(
      lines: lines,
      updatedAt: DateTime.now(),
    );
    setState(() => _session = next);
    try {
      await context.read<NotesRepository>().updateLine(updated);
      await _persist(next);
    } catch (error) {
      _showError('Could not save the line', error);
      await _load();
    }
  }

  Future<void> _deleteLine(NoteLine line) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Delete this line?'),
        content: Text(
          line.text.trim().isEmpty
              ? 'This blank line will be removed.'
              : '“${line.text}” will be removed from the transcript.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final NoteSession? session = _session;
    if (session == null) {
      return;
    }
    final List<NoteLine> lines = session.lines
        .where((NoteLine item) => item.id != line.id)
        .toList(growable: false);
    final NoteSession next = session.copyWith(
      lines: lines,
      updatedAt: DateTime.now(),
    );
    setState(() => _session = next);
    try {
      await context.read<NotesRepository>().deleteLine(line.id);
      await _persist(next);
    } catch (error) {
      _showError('Could not delete the line', error);
      await _load();
    }
  }

  Future<void> _deleteSession() async {
    final NoteSession? session = _session;
    if (session == null) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Delete this session?'),
        content: Text(
          '“${session.title}” and all of its transcript will be permanently '
          'removed.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await context.read<NotesRepository>().deleteSession(session.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      _showError('Could not delete the session', error);
    }
  }

  Future<void> _copy(NoteSession session) async {
    try {
      await context.read<ExportService>().copyToClipboard(session);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transcript copied to clipboard.')),
        );
      }
    } catch (error) {
      _showError('Could not copy the transcript', error);
    }
  }

  Future<void> _shareTxt(NoteSession session) async {
    try {
      await context.read<ExportService>().shareTxt(context, session);
    } catch (error) {
      _showError('Could not share text', error);
    }
  }

  Future<void> _sharePdf(NoteSession session) async {
    try {
      await context.read<ExportService>().sharePdf(context, session);
    } catch (error) {
      _showError('Could not create the PDF', error);
    }
  }

  Future<void> _cleanUpWithAi() async {
    final NoteSession? session = _session;
    if (session == null) {
      return;
    }
    final String text = session.lines
        .map((NoteLine line) => line.text)
        .where((String line) => line.trim().isNotEmpty)
        .join('\n');
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There is no transcript to clean up yet.')),
      );
      return;
    }
    final SettingsController settings = context.read<SettingsController>();
    final String? apiKey = await settings.readApiKey();
    if (!mounted) {
      return;
    }
    if (apiKey == null || apiKey.trim().isEmpty) {
      final bool? openSettings = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Add an AI cleanup key'),
          content: const Text(
            'Add an OpenAI-compatible endpoint, model, and API key in Settings '
            'to fix punctuation with AI.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Open settings'),
            ),
          ],
        ),
      );
      if (openSettings == true && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => const SettingsScreen(),
          ),
        );
      }
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Clean up with AI?'),
        content: Text(
          'The transcript will be sent to ${settings.settings.llmModel} at the '
          'endpoint configured in Settings. Review flags on individual lines '
          'will be reset.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clean up'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    final LlmService llm = context.read<LlmService>();
    final NotesRepository repository = context.read<NotesRepository>();
    setState(() => _cleaning = true);
    try {
      final String cleaned = await llm.cleanUp(
            text: text,
            settings: settings.settings,
            apiKey: apiKey,
          );
      final DateTime now = DateTime.now();
      final List<String> segments = cleaned
          .replaceAll('\r\n', '\n')
          .split('\n')
          .map((String line) => line.trim())
          .toList(growable: false);
      final List<NoteLine> replacement = <NoteLine>[
        for (int index = 0; index < segments.length; index++)
          if (segments[index].isNotEmpty || index > 0)
            NoteLine(
              id: _uuid.v4(),
              sessionId: session.id,
              text: segments[index],
              sortOrder: index,
              createdAt: now,
            ),
      ];
      await repository.replaceLines(session.id, replacement);
      if (!mounted) {
        return;
      }
      setState(() {
        _session = session.copyWith(
          lines: replacement,
          updatedAt: now,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transcript cleaned up.')),
      );
    } on LlmException catch (error) {
      _showError('Cleanup failed', error.message);
    } catch (error) {
      _showError('Cleanup failed', error);
    } finally {
      if (mounted) {
        setState(() => _cleaning = false);
      }
    }
  }

  void _showError(String title, Object error) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$title: $error')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NoteSession? session = _session;
    final ThemeData theme = Theme.of(context);
    final double fontSize = context.watch<SettingsController>().settings.fontScale;

    return Scaffold(
      appBar: AppBar(
        title: Text(session?.title ?? 'Session'),
        actions: <Widget>[
          if (session != null)
            PopupMenuButton<String>(
              tooltip: 'Session options',
              onSelected: (String value) {
                switch (value) {
                  case 'copy':
                    _copy(session);
                    break;
                  case 'txt':
                    _shareTxt(session);
                    break;
                  case 'pdf':
                    _sharePdf(session);
                    break;
                  case 'cleanup':
                    _cleanUpWithAi();
                    break;
                  case 'delete':
                    _deleteSession();
                    break;
                }
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'copy',
                  child: ListTile(
                    leading: Icon(Icons.copy_rounded),
                    title: Text('Copy transcript'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'txt',
                  child: ListTile(
                    leading: Icon(Icons.description_outlined),
                    title: Text('Share as text'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'pdf',
                  child: ListTile(
                    leading: Icon(Icons.picture_as_pdf_outlined),
                    title: Text('Share as PDF'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'cleanup',
                  child: ListTile(
                    leading: Icon(Icons.auto_fix_high_rounded),
                    title: Text('Clean up with AI'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete_outline_rounded),
                    title: Text('Delete session'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not open this session',
                  message: _error!,
                  action: FilledButton(
                    onPressed: _load,
                    child: const Text('Try again'),
                  ),
                )
              : session == null
                  ? EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Session not found',
                      message: 'This session may have been deleted.',
                      action: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Go back'),
                      ),
                    )
                  : SafeArea(
                      child: Column(
                        children: <Widget>[
                          if (_cleaning)
                            const LinearProgressIndicator(minHeight: 2),
                          _SessionHeader(session: session),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 4, 18, 6),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.touch_app_outlined,
                                  size: 14,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    'Tap a line to flag it for review. Use the '
                                    'icons to edit or delete.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: theme.colorScheme.outlineVariant
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: TranscriptFeed(
                                lines: session.lines,
                                partialText: '',
                                fontSize: fontSize,
                                autoScroll: false,
                                onToggleReview: _toggleReview,
                                onEdit: _editLine,
                                onDelete: _deleteLine,
                                emptyWidget: EmptyState(
                                  compact: true,
                                  icon: Icons.notes_rounded,
                                  title: 'No transcript yet',
                                  message: 'This session has no saved lines. '
                                      'Return home and start a new dictation.',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
    );
  }
}

class _SessionHeader extends StatelessWidget {
  const _SessionHeader({required this.session});

  final NoteSession session;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  session.subject.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 0.9,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
              const Spacer(),
              if (session.reviewCount > 0)
                const ReviewBadge(),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            session.title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _HeaderMeta(
                icon: Icons.event_outlined,
                label: AppDateFormats.full(session.createdAt),
              ),
              if (session.duration > Duration.zero)
                _HeaderMeta(
                  icon: Icons.timer_outlined,
                  label: AppDateFormats.duration(session.duration),
                ),
              _HeaderMeta(
                icon: Icons.format_list_bulleted_rounded,
                label: session.lines.length == 1
                    ? '1 line'
                    : '${session.lines.length} lines',
              ),
              if (session.reviewCount > 0)
                _HeaderMeta(
                  icon: Icons.flag_outlined,
                  label: '${session.reviewCount} to review',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderMeta extends StatelessWidget {
  const _HeaderMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: scheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
