import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/dictation_controller.dart';
import '../controllers/settings_controller.dart';
import '../core/date_formats.dart';
import '../models/classroom_profile.dart';
import '../models/dictation_status.dart';
import '../models/note_line.dart';
import '../models/note_session.dart';
import '../services/export_service.dart';
import '../services/llm_service.dart';
import '../services/notes_repository.dart';
import '../services/permission_service.dart';
import '../services/speech_recognizer.dart';
import '../widgets/empty_state.dart';
import '../widgets/listening_indicator.dart';
import '../widgets/permission_dialog.dart';
import '../widgets/sound_level_bars.dart';
import '../widgets/transcript_feed.dart';
import 'settings_screen.dart';

class DictationScreen extends StatelessWidget {
  const DictationScreen({super.key, required this.session});

  final NoteSession session;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<DictationController>(
      lazy: false,
      create: (BuildContext context) {
        final SettingsController settings = context.read<SettingsController>();
        return DictationController(
          notesRepository: context.read<NotesRepository>(),
          speechRecognizer: context.read<SpeechRecognizer>(),
          permissionService: context.read<PermissionService>(),
          initialSession: session,
          initialAutoScroll: settings.settings.autoScroll,
          speechLocaleId: settings.settings.localeId,
          initialClassroomProfile: settings.settings.classroomProfile,
        );
      },
      child: const _DictationView(),
    );
  }
}

class _DictationView extends StatefulWidget {
  const _DictationView();

  @override
  State<_DictationView> createState() => _DictationViewState();
}

class _DictationViewState extends State<_DictationView>
    with WidgetsBindingObserver {
  bool _starting = false;
  bool _navigating = false;
  bool _cleaning = false;
  late final SettingsController _settingsController;
  late ClassroomProfile _lastClassroomProfile;

  @override
  void initState() {
    super.initState();
    _settingsController = context.read<SettingsController>();
    _lastClassroomProfile = _settingsController.settings.classroomProfile;
    _settingsController.addListener(_handleSettingsChanged);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _settingsController.removeListener(_handleSettingsChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handleSettingsChanged() {
    if (!mounted) {
      return;
    }
    final ClassroomProfile profile =
        _settingsController.settings.classroomProfile;
    if (profile == _lastClassroomProfile) {
      return;
    }
    _lastClassroomProfile = profile;
    unawaited(
      context.read<DictationController>().setClassroomProfile(profile),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) {
      return;
    }
    final DictationController controller =
        context.read<DictationController>();
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(controller.handleAppBackgrounded());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(controller.handleAppResumed());
    }
  }

  Future<void> _start() async {
    if (_starting) {
      return;
    }
    _starting = true;
    final DictationController controller =
        context.read<DictationController>();
    final DictationStartResult result = await controller.start();
    _starting = false;
    if (!mounted) {
      return;
    }
    await _handleStartResult(result);
  }

  Future<void> _handleStartResult(DictationStartResult result) async {
    if (result == DictationStartResult.started ||
        result == DictationStartResult.error) {
      return;
    }
    if (result == DictationStartResult.unavailable) {
      await showDialog<void>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Speech recognition unavailable'),
          content: const Text(
            'This device does not have a usable speech recognizer. Install an '
            'offline speech pack from system settings, or choose another '
            'language in Settings.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const SettingsScreen(),
                  ),
                );
              },
              child: const Text('Open settings'),
            ),
          ],
        ),
      );
      return;
    }

    final bool permanent =
        result == DictationStartResult.permissionPermanentlyDenied;
    final bool shouldOpen =
        await showPermissionDialog(context, permanent: permanent);
    if (!mounted) {
      return;
    }
    if (permanent && shouldOpen) {
      await context.read<PermissionService>().openSettings();
    } else if (!permanent && shouldOpen) {
      await _resume();
    }
  }

  Future<void> _resume() async {
    final DictationController controller =
        context.read<DictationController>();
    if (!controller.isActive) {
      await _start();
      return;
    }
    final DictationStartResult result = await controller.resume();
    if (!mounted) {
      return;
    }
    await _handleStartResult(result);
  }

  Future<void> _finish() async {
    if (_navigating) {
      return;
    }
    _navigating = true;
    try {
      await context.read<DictationController>().stop();
    } catch (_) {
      // The session is still closed even if the recognizer fails to stop.
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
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
    final DictationController controller =
        context.read<DictationController>();
    final String text = controller.lines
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
            'Cleanup is optional. Add an OpenAI-compatible endpoint, model, and '
            'API key in Settings to fix punctuation with AI.',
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
          'The transcript will be sent to ${settings.settings.llmModel} at '
          'the endpoint configured in Settings. Only punctuation and '
          'formatting are changed.',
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

    setState(() => _cleaning = true);
    try {
      final String cleaned = await context.read<LlmService>().cleanUp(
            text: text,
            settings: settings.settings,
            apiKey: apiKey,
          );
      await controller.replaceTranscript(cleaned);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transcript cleaned up.')),
        );
      }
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
    final DictationController controller =
        context.watch<DictationController>();
    final SettingsController settings = context.watch<SettingsController>();
    final ThemeData theme = Theme.of(context);
    final NoteSession currentSession = controller.session;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          unawaited(_finish());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                currentSession.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '${currentSession.subject} • ${AppDateFormats.short(currentSession.createdAt)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            IconButton(
              onPressed: () =>
                  controller.setAutoScroll(!controller.autoScroll),
              tooltip: controller.autoScroll ? 'Auto-scroll on' : 'Auto-scroll off',
              icon: Icon(
                controller.autoScroll
                    ? Icons.vertical_align_bottom_rounded
                    : Icons.swap_vert_rounded,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Transcript options',
              onSelected: (String value) {
                switch (value) {
                  case 'copy':
                    unawaited(_copy(currentSession));
                    break;
                  case 'txt':
                    unawaited(_shareTxt(currentSession));
                    break;
                  case 'pdf':
                    unawaited(_sharePdf(currentSession));
                    break;
                  case 'cleanup':
                    unawaited(_cleanUpWithAi());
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
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'cleanup',
                  child: ListTile(
                    leading: Icon(Icons.auto_fix_high_rounded),
                    title: Text('Clean up with AI'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              if (controller.message != null)
                _StatusBanner(
                  message: controller.message!,
                  isError: controller.status == DictationStatus.error ||
                      controller.status == DictationStatus.unavailable,
                  onOpenSettings: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const SettingsScreen(),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: _ControlPanel(
                  controller: controller,
                  onResume: _resume,
                  onFinish: _finish,
                  onClassroomProfileChanged: (ClassroomProfile profile) {
                    unawaited(_settingsController.setClassroomProfile(profile));
                  },
                ),
              ),
              if (_cleaning) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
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
                    lines: controller.lines,
                    partialText: controller.partialText,
                    fontSize: settings.settings.fontScale,
                    autoScroll: controller.autoScroll,
                    onToggleReview: (NoteLine line) =>
                        controller.toggleReview(line.id),
                    emptyWidget: EmptyState(
                      compact: true,
                      icon: controller.status == DictationStatus.error
                          ? Icons.mic_off_rounded
                          : Icons.mic_rounded,
                      title: controller.status == DictationStatus.error
                          ? 'Microphone paused'
                          : 'Ready when you are',
                      message:
                          'Speak naturally. Say “full stop”, “comma”, “question '
                          'mark”, “new line”, or “new paragraph” to shape the '
                          'notes. Tap any line to flag it for review.',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlPanel extends StatelessWidget {
  const _ControlPanel({
    required this.controller,
    required this.onResume,
    required this.onFinish,
    required this.onClassroomProfileChanged,
  });

  final DictationController controller;
  final Future<void> Function() onResume;
  final Future<void> Function() onFinish;
  final ValueChanged<ClassroomProfile> onClassroomProfileChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final ClassroomProfile profile = controller.classroomProfile;
    final bool showResume = controller.isPaused ||
        controller.status == DictationStatus.error ||
        controller.status == DictationStatus.unavailable;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              ListeningIndicator(status: controller.status),
              const Spacer(),
              if (controller.reviewCount > 0) ...<Widget>[
                Icon(
                  Icons.flag_rounded,
                  size: 15,
                  color: scheme.tertiary,
                ),
                const SizedBox(width: 4),
                Text(
                  '${controller.reviewCount}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.tertiary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Icon(Icons.timer_outlined, size: 16, color: scheme.outline),
              const SizedBox(width: 5),
              Text(
                AppDateFormats.stopwatch(controller.elapsed),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              SoundLevelBars(
                level: controller.soundLevel,
                active: controller.status == DictationStatus.listening,
                height: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  controller.status == DictationStatus.listening
                      ? 'Listening continuously — pause or finish when done.'
                      : controller.status == DictationStatus.paused
                          ? 'Paused. Resume to keep dictating.'
                          : 'Dictation is not running right now.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Icon(Icons.school_outlined, size: 16, color: scheme.outline),
              const SizedBox(width: 6),
              Text(
                'Classroom mode',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                profile.label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final ClassroomProfile option in ClassroomProfile.values)
                  ChoiceChip(
                    label: Text(option.shortLabel),
                    selected: profile == option,
                    onSelected: (_) => onClassroomProfileChanged(option),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              profile.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              if (showResume)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => unawaited(onResume()),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      controller.status == DictationStatus.unavailable
                          ? 'Check speech setup'
                          : 'Resume',
                    ),
                  ),
                )
              else
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        unawaited(controller.pause()),
                    icon: const Icon(Icons.pause_rounded),
                    label: const Text('Pause'),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => unawaited(onFinish()),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Finish'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.isError,
    required this.onOpenSettings,
  });

  final String message;
  final bool isError;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: isError ? scheme.errorContainer : scheme.secondaryContainer,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: <Widget>[
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 18,
            color: isError ? scheme.onErrorContainer : scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                color:
                    isError ? scheme.onErrorContainer : scheme.onSecondaryContainer,
              ),
            ),
          ),
          if (isError)
            TextButton(
              onPressed: onOpenSettings,
              child: const Text('Settings'),
            ),
        ],
      ),
    );
  }
}
