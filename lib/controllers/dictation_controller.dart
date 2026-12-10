import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/classroom_profile.dart';
import '../models/dictation_status.dart';
import '../models/note_line.dart';
import '../models/note_session.dart';
import '../services/notes_repository.dart';
import '../services/permission_service.dart';
import '../services/speech_recognizer.dart';
import '../utils/spoken_punctuation_parser.dart';

class DictationController extends ChangeNotifier {
  DictationController({
    required NotesRepository notesRepository,
    required SpeechRecognizer speechRecognizer,
    required PermissionService permissionService,
    required NoteSession initialSession,
    bool initialAutoScroll = true,
    String? speechLocaleId,
    ClassroomProfile initialClassroomProfile = ClassroomProfile.standardDesk,
  })  : _repository = notesRepository,
        _recognizer = speechRecognizer,
        _permissions = permissionService,
        _session = initialSession,
        _autoScroll = initialAutoScroll,
        _localeId = speechLocaleId,
        _classroomProfile = initialClassroomProfile {
    _statusSubscription = _recognizer.statusStream.listen(_handleStatus);
    _failureSubscription = _recognizer.failureStream.listen(_handleFailure);
  }

  final NotesRepository _repository;
  final SpeechRecognizer _recognizer;
  final PermissionService _permissions;
  final Uuid _uuid = const Uuid();
  final List<NoteLine> _lines = <NoteLine>[];

  StreamSubscription<SpeechStatusEvent>? _statusSubscription;
  StreamSubscription<SpeechFailure>? _failureSubscription;
  Timer? _restartTimer;
  Timer? _elapsedTimer;
  Future<void> _commitChain = Future<void>.value();

  NoteSession _session;
  String _partialText = '';
  String _partialRaw = '';
  String _lastCommittedRaw = '';
  DateTime? _lastCommittedAt;
  DictationStatus _status = DictationStatus.idle;
  String? _message;
  double _soundLevel = 0;
  Duration _elapsed = Duration.zero;
  bool _autoScroll;
  bool _active = false;
  bool _manualPaused = false;
  bool _backgrounded = false;
  bool _resumeAfterBackground = false;
  bool _starting = false;
  bool _listeningRequest = false;
  bool _disposed = false;
  int _restartAttempts = 0;
  final String? _localeId;
  ClassroomProfile _classroomProfile;

  NoteSession get session => _session.copyWith(
        lines: List<NoteLine>.unmodifiable(_lines),
        duration: _elapsed,
        updatedAt: DateTime.now(),
      );

  List<NoteLine> get lines => List<NoteLine>.unmodifiable(_lines);

  String get partialText => _partialText;

  DictationStatus get status => _status;

  String? get message => _message;

  double get soundLevel => _soundLevel;

  Duration get elapsed => _elapsed;

  bool get autoScroll => _autoScroll;

  ClassroomProfile get classroomProfile => _classroomProfile;

  bool get isActive => _active;

  bool get isPaused => _manualPaused || _status == DictationStatus.paused;

  int get reviewCount => _lines.where((NoteLine line) => line.isReview).length;

  bool get hasTranscript => _lines.any((NoteLine line) => line.text.isNotEmpty);

  Future<DictationStartResult> start() async {
    if (_starting) {
      return DictationStartResult.started;
    }
    _starting = true;
    _status = DictationStatus.initializing;
    _message = null;
    _safeNotify();

    final PermissionOutcome permission =
        await _permissions.requestMicrophone();
    if (_disposed) {
      _starting = false;
      return DictationStartResult.error;
    }
    if (permission != PermissionOutcome.granted) {
      _status = DictationStatus.error;
      _message = permission == PermissionOutcome.permanentlyDenied
          ? 'Microphone access is blocked. Open Settings and allow the '
              'microphone, then resume dictation.'
          : 'Microphone access is required to capture dictation.';
      _starting = false;
      _safeNotify();
      return permission == PermissionOutcome.permanentlyDenied
          ? DictationStartResult.permissionPermanentlyDenied
          : DictationStartResult.permissionDenied;
    }

    final bool available = await _recognizer.ensureInitialized();
    if (_disposed) {
      _starting = false;
      return DictationStartResult.error;
    }
    if (!available) {
      _status = DictationStatus.unavailable;
      _message = 'Speech recognition is unavailable on this device. '
          'Install an offline speech pack and check permissions.';
      _starting = false;
      _safeNotify();
      return DictationStartResult.unavailable;
    }

    try {
      final NoteSession? existing = await _repository.loadSession(_session.id);
      if (existing == null) {
        await _repository.createSession(_session);
      } else {
        _session = existing;
        if (existing.lines.isNotEmpty) {
          _lines
            ..clear()
            ..addAll(existing.lines);
        }
        _elapsed = existing.duration;
      }
    } catch (error) {
      _status = DictationStatus.error;
      _message = 'Could not open the notes database: $error';
      _starting = false;
      _safeNotify();
      return DictationStartResult.error;
    }
    if (_disposed) {
      _starting = false;
      return DictationStartResult.error;
    }

    _active = true;
    _manualPaused = false;
    _backgrounded = false;
    _restartAttempts = 0;
    _status = DictationStatus.listening;
    _message = null;
    _starting = false;
    _startElapsedTimer();
    _safeNotify();
    unawaited(_listen());
    return DictationStartResult.started;
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!_active || _disposed) {
        return;
      }
      if (!_manualPaused && !_backgrounded) {
        _elapsed += const Duration(seconds: 1);
        if (_elapsed.inSeconds % 5 == 0) {
          unawaited(_persistSession());
        }
        _safeNotify();
      }
    });
  }

  Future<void> _listen() async {
    if (!_active ||
        _manualPaused ||
        _backgrounded ||
        _listeningRequest ||
        _disposed) {
      return;
    }
    _listeningRequest = true;
    try {
      final bool started = await _recognizer.listen(
        onResult: _handleResult,
        onSoundLevel: _handleSoundLevel,
        localeId: _localeId,
        pauseFor: _classroomProfile.pauseFor,
        listenFor: _classroomProfile.listenFor,
      );
      if (!started && _active && !_manualPaused && !_disposed) {
        _status = DictationStatus.error;
        _message = 'Could not start the microphone. Retrying shortly…';
        _safeNotify();
        _scheduleRestart();
      } else if (started && !_manualPaused && _active) {
        _status = DictationStatus.listening;
        _safeNotify();
      }
    } finally {
      _listeningRequest = false;
    }
  }

  void _handleResult(String words, bool isFinal) {
    if (_disposed) {
      return;
    }
    _restartAttempts = 0;
    if (isFinal) {
      _partialRaw = '';
      _partialText = '';
      _safeNotify();
      unawaited(_enqueueCommit(words));
    } else {
      _partialRaw = words;
      _partialText = SpokenPunctuationParser.format(words);
      _safeNotify();
    }
  }

  void _handleSoundLevel(double level) {
    if (_disposed) {
      return;
    }
    final double normalized = ((level + 2) / 12).clamp(0.0, 1.0);
    if ((normalized - _soundLevel).abs() < 0.02) {
      return;
    }
    _soundLevel = normalized;
    _safeNotify();
  }

  void _handleStatus(SpeechStatusEvent event) {
    if (!_active || _disposed) {
      return;
    }
    switch (event) {
      case SpeechStatusEvent.listening:
        _status = DictationStatus.listening;
        _safeNotify();
        break;
      case SpeechStatusEvent.notListening:
      case SpeechStatusEvent.done:
        if (_manualPaused || _backgrounded) {
          return;
        }
        _soundLevel = 0;
        unawaited(_restartAfterBoundary());
        break;
    }
  }

  void _handleFailure(SpeechFailure failure) {
    if (!_active || _disposed) {
      return;
    }
    if (failure.isTransient) {
      _message = 'Listening again…';
      _safeNotify();
      _scheduleRestart();
      return;
    }
    if (failure.isBusy) {
      _message = failure.friendlyMessage;
      _scheduleRestart();
      return;
    }
    if (failure.isPermission) {
      _manualPaused = true;
      _restartTimer?.cancel();
      _status = DictationStatus.error;
      _message = failure.friendlyMessage;
      _safeNotify();
      return;
    }
    _message = failure.friendlyMessage;
    if (failure.permanent) {
      _manualPaused = true;
      _restartTimer?.cancel();
      _status = DictationStatus.error;
      _soundLevel = 0;
      _safeNotify();
      return;
    }
    _status = DictationStatus.listening;
    _safeNotify();
    _scheduleRestart();
  }

  Future<void> _restartAfterBoundary() async {
    if (!_active || _manualPaused || _backgrounded || _disposed) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!_active || _manualPaused || _backgrounded || _disposed) {
      return;
    }
    await _flushPendingPartial();
    _scheduleRestart();
  }

  void _scheduleRestart() {
    if (!_active || _manualPaused || _backgrounded || _disposed) {
      return;
    }
    if (_restartTimer?.isActive ?? false) {
      return;
    }
    if (_recognizer.isListening) {
      return;
    }
    final int exponent = _restartAttempts.clamp(0, 4);
    final int delay = (350 * (1 << exponent)).clamp(350, 4000);
    _restartAttempts++;
    _restartTimer = Timer(Duration(milliseconds: delay), () {
      _restartTimer = null;
      if (!_active || _manualPaused || _backgrounded || _disposed) {
        return;
      }
      if (_recognizer.isListening) {
        return;
      }
      unawaited(_listen());
    });
  }

  Future<void> _enqueueCommit(String raw) {
    _commitChain = _commitChain
        .then((_) => _commitFinal(raw))
        .catchError((Object error) {
      _message = 'Could not save the latest line: $error';
      _safeNotify();
    });
    return _commitChain;
  }

  Future<void> _commitFinal(String raw) async {
    final String original = raw.trim();
    if (original.isEmpty || _disposed) {
      return;
    }
    final DateTime now = DateTime.now();
    final String normalized =
        original.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

    if (_lastCommittedRaw == normalized &&
        _lastCommittedAt != null &&
        now.difference(_lastCommittedAt!).inSeconds < 4) {
      return;
    }

    String textToFormat = original;
    if (_lastCommittedRaw.isNotEmpty &&
        _lastCommittedAt != null &&
        now.difference(_lastCommittedAt!).inSeconds < 4 &&
        normalized.startsWith('$_lastCommittedRaw ')) {
      final int alreadyCommittedWords = _lastCommittedRaw.split(' ').length;
      final List<String> words = original.split(RegExp(r'\s+'));
      if (words.length <= alreadyCommittedWords) {
        return;
      }
      textToFormat = words.sublist(alreadyCommittedWords).join(' ');
    }

    final String formatted =
        SpokenPunctuationParser.format(textToFormat, isFinal: true);
    if (formatted.trim().isEmpty) {
      return;
    }

    final List<String> segments = formatted.split('\n');
    final List<NoteLine> newLines = <NoteLine>[];
    int order = _lines.length;
    for (final String segment in segments) {
      newLines.add(
        NoteLine(
          id: _uuid.v4(),
          sessionId: _session.id,
          text: segment,
          sortOrder: order,
          createdAt: now,
        ),
      );
      order++;
    }

    for (final NoteLine line in newLines) {
      await _repository.insertLine(line);
    }
    _lines.addAll(newLines);
    _lastCommittedRaw = normalized;
    _lastCommittedAt = now;
    _session = _session.copyWith(
      lines: List<NoteLine>.unmodifiable(_lines),
      duration: _elapsed,
      updatedAt: now,
    );
    _safeNotify();
  }

  Future<void> _flushPendingPartial() async {
    final String raw = _partialRaw;
    _partialRaw = '';
    _partialText = '';
    if (raw.trim().isEmpty) {
      _safeNotify();
      return;
    }
    await _enqueueCommit(raw);
  }

  Future<DictationStartResult> resume() async {
    if (!_active || _disposed) {
      return DictationStartResult.error;
    }
    final PermissionOutcome permission =
        await _permissions.requestMicrophone();
    if (_disposed) {
      return DictationStartResult.error;
    }
    if (permission != PermissionOutcome.granted) {
      _status = DictationStatus.error;
      _message = permission == PermissionOutcome.permanentlyDenied
          ? 'Microphone access is blocked. Open Settings to allow it.'
          : 'Microphone access is required to resume dictation.';
      _safeNotify();
      return permission == PermissionOutcome.permanentlyDenied
          ? DictationStartResult.permissionPermanentlyDenied
          : DictationStartResult.permissionDenied;
    }
    _manualPaused = false;
    _backgrounded = false;
    _resumeAfterBackground = false;
    _restartAttempts = 0;
    _status = DictationStatus.listening;
    _message = null;
    _safeNotify();
    await _listen();
    return DictationStartResult.started;
  }

  Future<void> pause() async {
    if (!_active || _manualPaused) {
      return;
    }
    _manualPaused = true;
    _restartTimer?.cancel();
    _restartTimer = null;
    await _recognizer.stop();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _flushPendingPartial();
    await _commitChain;
    _status = DictationStatus.paused;
    _soundLevel = 0;
    _safeNotify();
    await _persistSession();
  }

  Future<NoteSession> stop() async {
    _active = false;
    _manualPaused = false;
    _backgrounded = false;
    _restartTimer?.cancel();
    _restartTimer = null;
    _elapsedTimer?.cancel();
    await _recognizer.stop();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _flushPendingPartial();
    await _commitChain;
    _status = DictationStatus.idle;
    _soundLevel = 0;
    _safeNotify();
    await _persistSession();
    return _session;
  }

  Future<void> handleAppBackgrounded() async {
    if (!_active || _backgrounded) {
      return;
    }
    _backgrounded = true;
    _resumeAfterBackground = !_manualPaused;
    _restartTimer?.cancel();
    _restartTimer = null;
    await _recognizer.stop();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _flushPendingPartial();
    await _commitChain;
    _status = DictationStatus.paused;
    _soundLevel = 0;
    _safeNotify();
  }

  Future<void> handleAppResumed() async {
    if (!_active || !_backgrounded) {
      return;
    }
    _backgrounded = false;
    if (_resumeAfterBackground && !_manualPaused) {
      _status = DictationStatus.listening;
      _safeNotify();
      unawaited(_listen());
    }
    _resumeAfterBackground = false;
  }

  Future<void> replaceTranscript(String text) async {
    final List<String> segments = <String>[];
    for (final String rawLine in text.replaceAll('\r\n', '\n').split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty && segments.isNotEmpty && segments.last.isEmpty) {
        continue;
      }
      segments.add(line);
    }
    while (segments.isNotEmpty && segments.last.isEmpty) {
      segments.removeLast();
    }
    final DateTime now = DateTime.now();
    final List<NoteLine> replacement = <NoteLine>[
      for (int index = 0; index < segments.length; index++)
        NoteLine(
          id: _uuid.v4(),
          sessionId: _session.id,
          text: segments[index],
          sortOrder: index,
          createdAt: now,
        ),
    ];
    await _repository.replaceLines(_session.id, replacement);
    _lines
      ..clear()
      ..addAll(replacement);
    _session = _session.copyWith(
      lines: List<NoteLine>.unmodifiable(_lines),
      updatedAt: now,
      duration: _elapsed,
    );
    _lastCommittedRaw = '';
    _lastCommittedAt = null;
    _safeNotify();
  }

  Future<void> toggleReview(String lineId) async {
    final int index = _lines.indexWhere((NoteLine line) => line.id == lineId);
    if (index < 0) {
      return;
    }
    final NoteLine updated =
        _lines[index].copyWith(isReview: !_lines[index].isReview);
    _lines[index] = updated;
    _session = _session.copyWith(
      lines: List<NoteLine>.unmodifiable(_lines),
      updatedAt: DateTime.now(),
    );
    _safeNotify();
    try {
      await _repository.updateLine(updated);
      await _repository.updateSession(session);
    } catch (error) {
      _message = 'Could not update the review flag: $error';
      _safeNotify();
    }
  }

  void setAutoScroll(bool value) {
    if (_autoScroll == value) {
      return;
    }
    _autoScroll = value;
    _safeNotify();
  }

  void toggleAutoScroll() => setAutoScroll(!_autoScroll);

  Future<void> setClassroomProfile(ClassroomProfile profile) async {
    if (_classroomProfile == profile) {
      return;
    }
    _classroomProfile = profile;
    _safeNotify();
    if (!_active || _manualPaused || _backgrounded || _disposed) {
      return;
    }
    _restartAttempts = 0;
    if (_recognizer.isListening) {
      await _recognizer.stop();
    }
    _scheduleRestart();
  }

  Future<void> _persistSession() async {
    if (_disposed) {
      return;
    }
    try {
      await _repository.updateSession(session);
    } catch (_) {
      return;
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _statusSubscription?.cancel();
    _failureSubscription?.cancel();
    _restartTimer?.cancel();
    _elapsedTimer?.cancel();
    if (_active) {
      unawaited(_recognizer.stop());
    }
    super.dispose();
  }
}
