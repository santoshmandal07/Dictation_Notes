import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/sessions_controller.dart';
import '../controllers/settings_controller.dart';
import '../core/app_constants.dart';
import '../models/note_session.dart';
import '../models/session_summary.dart';
import '../widgets/empty_state.dart';
import '../widgets/session_card.dart';
import 'dictation_screen.dart';
import 'session_detail_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _startDictation() async {
    final SessionsController sessions = context.read<SessionsController>();
    final _SessionDraft? draft = await showModalBottomSheet<_SessionDraft>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) => _NewSessionSheet(
        subjects: sessions.subjects,
      ),
    );
    if (draft == null || !mounted) {
      return;
    }
    try {
      final NoteSession session = await sessions.createSession(
        title: draft.title,
        subject: draft.subject,
      );
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => DictationScreen(session: session),
        ),
      );
      if (mounted) {
        await sessions.load();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start a session: $error')),
        );
      }
    }
  }

  Future<void> _openSession(SessionSummary summary) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            SessionDetailScreen(sessionId: summary.id),
      ),
    );
    if (mounted) {
      await context.read<SessionsController>().load();
    }
  }

  Future<void> _deleteSession(SessionSummary summary) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Delete session?'),
        content: Text(
          '“${summary.title}” and all of its transcript will be removed. '
          'This cannot be undone.',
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
      await context.read<SessionsController>().deleteSession(summary.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Session deleted.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete the session: $error')),
        );
      }
    }
  }

  List<SessionSummary> _filtered(List<SessionSummary> sessions) {
    final String query = _query.trim().toLowerCase();
    if (query.isEmpty) {
      return sessions;
    }
    return sessions.where((SessionSummary summary) {
      return summary.title.toLowerCase().contains(query) ||
          summary.subject.toLowerCase().contains(query);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final SessionsController controller = context.watch<SessionsController>();
    final SettingsController settings = context.watch<SettingsController>();
    final ThemeData theme = Theme.of(context);
    final List<SessionSummary> filtered = _filtered(controller.sessions);
    final Map<String, List<SessionSummary>> groups =
        <String, List<SessionSummary>>{};
    for (final SessionSummary summary in filtered) {
      groups.putIfAbsent(summary.subject, () => <SessionSummary>[]).add(summary);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: <Widget>[
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const SettingsScreen(),
              ),
            ),
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startDictation,
        icon: const Icon(Icons.mic_rounded),
        label: const Text('Start dictation'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: <Widget>[
              _WelcomeCard(
                fontSize: settings.settings.fontScale,
                onStart: _startDictation,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                onChanged: (String value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search notes by title or subject',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              if (controller.error != null)
                _ErrorBanner(message: controller.error!),
              if (controller.isLoading && controller.sessions.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                EmptyState(
                  icon: _query.isEmpty
                      ? Icons.auto_stories_outlined
                      : Icons.search_off_rounded,
                  title: _query.isEmpty
                      ? 'No dictation notes yet'
                      : 'Nothing matches “$_query”',
                  message: _query.isEmpty
                      ? 'Start a dictation session and your spoken notes will '
                          'appear here, grouped by subject.'
                      : 'Try another title or subject, or clear the search.',
                  action: _query.isEmpty
                      ? FilledButton.icon(
                          onPressed: _startDictation,
                          icon: const Icon(Icons.mic_rounded),
                          label: const Text('Start your first session'),
                        )
                      : OutlinedButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          child: const Text('Clear search'),
                        ),
                )
              else
                for (final MapEntry<String, List<SessionSummary>> group
                    in groups.entries) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.folder_copy_outlined,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          group.key.toUpperCase(),
                          style: theme.textTheme.labelLarge?.copyWith(
                            letterSpacing: 0.9,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${group.value.length}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final SessionSummary summary in group.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SessionCard(
                        summary: summary,
                        onTap: () => _openSession(summary),
                        onDelete: () => _deleteSession(summary),
                      ),
                    ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.fontSize, required this.onStart});

  final double fontSize;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF006B5B),
            Color(0xFF1F9D6B),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Speak. Review. Share.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Dictate continuously, say punctuation out loud, and flag lines '
            'to revisit later. Everything stays on this device.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: fontSize * 0.74,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onStart,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: scheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            icon: const Icon(Icons.mic_rounded),
            label: const Text('Start dictation'),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewSessionSheet extends StatefulWidget {
  const _NewSessionSheet({required this.subjects});

  final List<String> subjects;

  @override
  State<_NewSessionSheet> createState() => _NewSessionSheetState();
}

class _NewSessionSheetState extends State<_NewSessionSheet> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController(
    text: AppConstants.defaultSubject,
  );

  @override
  void dispose() {
    _titleController.dispose();
    _subjectController.dispose();
    super.dispose();
  }

  void _submit() {
    final String subject = _subjectController.text.trim();
    final String title = _titleController.text.trim();
    Navigator.of(context).pop(
      _SessionDraft(
        title: title.isEmpty ? 'Class notes' : title,
        subject: subject.isEmpty ? AppConstants.defaultSubject : subject,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'New dictation session',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose a subject so notes stay organised, then start talking.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Title (optional)',
              hintText: 'e.g. Fractions review',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _subjectController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Subject',
              hintText: 'e.g. Mathematics',
            ),
          ),
          if (widget.subjects.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String subject in widget.subjects)
                  ActionChip(
                    label: Text(subject),
                    onPressed: () {
                      _subjectController.text = subject;
                      setState(() {});
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.mic_rounded),
                  label: const Text('Start listening'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionDraft {
  const _SessionDraft({required this.title, required this.subject});

  final String title;
  final String subject;
}
