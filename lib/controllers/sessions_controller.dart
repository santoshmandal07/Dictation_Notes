import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/app_constants.dart';
import '../models/note_session.dart';
import '../models/session_summary.dart';
import '../services/notes_repository.dart';

class SessionsController extends ChangeNotifier {
  SessionsController(this._repository);

  final NotesRepository _repository;
  final Uuid _uuid = const Uuid();

  List<SessionSummary> _sessions = <SessionSummary>[];
  List<String> _subjects = <String>[];
  bool _loading = false;
  String? _error;

  List<SessionSummary> get sessions => List<SessionSummary>.unmodifiable(_sessions);

  List<String> get subjects => List<String>.unmodifiable(_subjects);

  bool get isLoading => _loading;

  String? get error => _error;

  Map<String, List<SessionSummary>> get groupedSessions {
    final Map<String, List<SessionSummary>> grouped =
        <String, List<SessionSummary>>{};
    for (final SessionSummary session in _sessions) {
      grouped.putIfAbsent(session.subject, () => <SessionSummary>[]).add(session);
    }
    return grouped;
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _sessions = await _repository.loadSessionSummaries();
      _subjects = await _repository.loadSubjects();
      _loading = false;
      notifyListeners();
    } catch (error) {
      _loading = false;
      _error = 'Could not load saved notes: $error';
      notifyListeners();
    }
  }

  Future<NoteSession> createSession({
    required String title,
    required String subject,
  }) async {
    final DateTime now = DateTime.now();
    final NoteSession session = NoteSession(
      id: _uuid.v4(),
      title: title.trim().isEmpty ? 'Class notes' : title.trim(),
      subject: subject.trim().isEmpty
          ? AppConstants.defaultSubject
          : subject.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await _repository.createSession(session);
    await load();
    return session;
  }

  Future<void> deleteSession(String id) async {
    await _repository.deleteSession(id);
    await load();
  }

  Future<void> refresh() => load();
}
