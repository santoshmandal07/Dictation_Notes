import 'package:sqflite_common/sqlite_api.dart';

import '../models/note_line.dart';
import '../models/note_session.dart';
import '../models/session_summary.dart';
import 'database_service.dart';

abstract class NotesRepository {
  Future<List<SessionSummary>> loadSessionSummaries();

  Future<List<String>> loadSubjects();

  Future<NoteSession?> loadSession(String id);

  Future<void> createSession(NoteSession session);

  Future<void> updateSession(NoteSession session);

  Future<void> deleteSession(String id);

  Future<void> insertLine(NoteLine line);

  Future<void> updateLine(NoteLine line);

  Future<void> deleteLine(String id);

  Future<void> replaceLines(String sessionId, List<NoteLine> lines);
}

class SqfliteNotesRepository implements NotesRepository {
  SqfliteNotesRepository(this._databaseService);

  final DatabaseService _databaseService;

  @override
  Future<List<SessionSummary>> loadSessionSummaries() async {
    final Database db = await _databaseService.database;
    final List<Map<String, Object?>> rows = await db.rawQuery('''
      SELECT s.id, s.title, s.subject, s.created_at, s.updated_at,
             s.duration_ms,
             (SELECT COUNT(*) FROM note_lines l
                WHERE l.session_id = s.id) AS line_count,
             (SELECT COUNT(*) FROM note_lines l
                WHERE l.session_id = s.id AND l.is_review = 1) AS review_count
      FROM sessions s
      ORDER BY s.updated_at DESC
    ''');
    return rows.map(SessionSummary.fromMap).toList(growable: false);
  }

  @override
  Future<List<String>> loadSubjects() async {
    final Database db = await _databaseService.database;
    final List<Map<String, Object?>> rows = await db.rawQuery('''
      SELECT DISTINCT subject FROM sessions
      WHERE TRIM(subject) != ''
      ORDER BY subject COLLATE NOCASE ASC
    ''');
    return rows
        .map((Map<String, Object?> row) => row['subject']! as String)
        .toList(growable: false);
  }

  @override
  Future<NoteSession?> loadSession(String id) async {
    final Database db = await _databaseService.database;
    final List<Map<String, Object?>> sessionRows = await db.query(
      'sessions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (sessionRows.isEmpty) {
      return null;
    }
    final List<Map<String, Object?>> lineRows = await db.query(
      'note_lines',
      where: 'session_id = ?',
      whereArgs: <Object?>[id],
      orderBy: 'sort_order ASC, created_at ASC',
    );
    final List<NoteLine> lines =
        lineRows.map(NoteLine.fromMap).toList(growable: false);
    return NoteSession.fromMap(sessionRows.first, lines: lines);
  }

  @override
  Future<void> createSession(NoteSession session) async {
    final Database db = await _databaseService.database;
    await db.insert(
      'sessions',
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateSession(NoteSession session) async {
    final Database db = await _databaseService.database;
    await db.update(
      'sessions',
      session.copyWith(updatedAt: DateTime.now()).toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[session.id],
    );
  }

  @override
  Future<void> deleteSession(String id) async {
    final Database db = await _databaseService.database;
    await db.delete(
      'sessions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  @override
  Future<void> insertLine(NoteLine line) async {
    final Database db = await _databaseService.database;
    await db.insert(
      'note_lines',
      line.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateLine(NoteLine line) async {
    final Database db = await _databaseService.database;
    await db.update(
      'note_lines',
      line.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[line.id],
    );
  }

  @override
  Future<void> deleteLine(String id) async {
    final Database db = await _databaseService.database;
    await db.delete(
      'note_lines',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  @override
  Future<void> replaceLines(String sessionId, List<NoteLine> lines) async {
    final Database db = await _databaseService.database;
    await db.transaction((Transaction txn) async {
      await txn.delete(
        'note_lines',
        where: 'session_id = ?',
        whereArgs: <Object?>[sessionId],
      );
      final Batch batch = txn.batch();
      for (final NoteLine line in lines) {
        batch.insert(
          'note_lines',
          line.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
      await txn.update(
        'sessions',
        <String, Object?>{'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: <Object?>[sessionId],
      );
    });
  }
}
