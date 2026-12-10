import 'package:path/path.dart' as p;
import 'package:sqflite_common/sqlite_api.dart';

import '../core/app_constants.dart';

class DatabaseService {
  DatabaseService({
    required this.factory,
    String? customDatabasePath,
  }) : _databasePath = customDatabasePath;

  final DatabaseFactory factory;
  final String? _databasePath;
  Database? _database;

  Future<Database> get database async {
    return _database ??= await _open();
  }

  Future<Database> _open() async {
    final String path = _databasePath ??
        p.join(await factory.getDatabasesPath(), AppConstants.databaseName);

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: AppConstants.databaseVersion,
        onConfigure: (Database db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (Database db, int version) async {
          await db.execute('''
            CREATE TABLE sessions (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              subject TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              duration_ms INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE note_lines (
              id TEXT PRIMARY KEY,
              session_id TEXT NOT NULL
                REFERENCES sessions(id) ON DELETE CASCADE,
              text TEXT NOT NULL,
              is_review INTEGER NOT NULL DEFAULT 0,
              sort_order INTEGER NOT NULL,
              created_at INTEGER NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_sessions_subject_created '
            'ON sessions(subject, created_at DESC)',
          );
          await db.execute(
            'CREATE INDEX idx_lines_session_order '
            'ON note_lines(session_id, sort_order)',
          );
        },
      ),
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
