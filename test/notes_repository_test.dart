import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:test/test.dart';

import 'package:dictation_notes/models/note_line.dart';
import 'package:dictation_notes/models/note_session.dart';
import 'package:dictation_notes/models/session_summary.dart';
import 'package:dictation_notes/services/database_service.dart';
import 'package:dictation_notes/services/notes_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late DatabaseService databaseService;
  late SqfliteNotesRepository repository;

  setUp(() {
    databaseService = DatabaseService(
      factory: databaseFactoryFfi,
      customDatabasePath: inMemoryDatabasePath,
    );
    repository = SqfliteNotesRepository(databaseService);
  });

  tearDown(() async {
    await databaseService.close();
  });

  NoteSession buildSession({String id = 'session-1'}) {
    final DateTime now = DateTime(2026, 1, 12, 9, 30);
    return NoteSession(
      id: id,
      title: 'Fractions review',
      subject: 'Mathematics',
      createdAt: now,
      updatedAt: now,
      duration: const Duration(minutes: 12, seconds: 5),
    );
  }

  NoteLine buildLine({
    required String id,
    required int order,
    required String text,
    bool isReview = false,
  }) {
    return NoteLine(
      id: id,
      sessionId: 'session-1',
      text: text,
      sortOrder: order,
      createdAt: DateTime(2026, 1, 12, 9, 30).add(Duration(seconds: order)),
      isReview: isReview,
    );
  }

  test('creates a session and returns a summary with counts', () async {
    await repository.createSession(buildSession());
    await repository.insertLine(
      buildLine(id: 'line-1', order: 0, text: 'First line'),
    );
    await repository.insertLine(
      buildLine(id: 'line-2', order: 1, text: ''),
    );
    await repository.insertLine(
      buildLine(id: 'line-3', order: 2, text: 'Review me', isReview: true),
    );

    final List<SessionSummary> summaries =
        await repository.loadSessionSummaries();
    expect(summaries, hasLength(1));
    expect(summaries.first.title, 'Fractions review');
    expect(summaries.first.subject, 'Mathematics');
    expect(summaries.first.lineCount, 3);
    expect(summaries.first.reviewCount, 1);
    expect(summaries.first.duration, const Duration(minutes: 12, seconds: 5));

    final List<String> subjects = await repository.loadSubjects();
    expect(subjects, <String>['Mathematics']);
  });

  test('loads session lines in sort order', () async {
    await repository.createSession(buildSession());
    await repository.insertLine(
      buildLine(id: 'line-2', order: 1, text: 'Second'),
    );
    await repository.insertLine(
      buildLine(id: 'line-1', order: 0, text: 'First'),
    );

    final NoteSession? session = await repository.loadSession('session-1');
    expect(session, isNotNull);
    expect(
      session!.lines.map((NoteLine line) => line.text).toList(),
      <String>['First', 'Second'],
    );
  });

  test('updates review flags and replaces all lines', () async {
    await repository.createSession(buildSession());
    await repository.insertLine(
      buildLine(id: 'line-1', order: 0, text: 'First'),
    );

    final NoteSession? session = await repository.loadSession('session-1');
    final NoteLine first = session!.lines.first;
    await repository.updateLine(first.copyWith(isReview: true));

    final List<SessionSummary> flagged =
        await repository.loadSessionSummaries();
    expect(flagged.first.reviewCount, 1);

    final NoteLine replacement = buildLine(
      id: 'line-9',
      order: 0,
      text: 'Cleaned up line',
    );
    await repository.replaceLines('session-1', <NoteLine>[replacement]);

    final NoteSession? replaced = await repository.loadSession('session-1');
    expect(replaced!.lines, hasLength(1));
    expect(replaced.lines.first.text, 'Cleaned up line');
  });

  test('deleting a session removes its lines', () async {
    await repository.createSession(buildSession());
    await repository.insertLine(
      buildLine(id: 'line-1', order: 0, text: 'First'),
    );

    await repository.deleteSession('session-1');

    final List<SessionSummary> summaries =
        await repository.loadSessionSummaries();
    expect(summaries, isEmpty);
    final database = await databaseService.database;
    final List<Map<String, Object?>> lines =
        await database.query('note_lines');
    expect(lines, isEmpty);
  });
}
