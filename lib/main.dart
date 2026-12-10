import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'controllers/sessions_controller.dart';
import 'controllers/settings_controller.dart';
import 'services/database_service.dart';
import 'services/export_service.dart';
import 'services/llm_service.dart';
import 'services/notes_repository.dart';
import 'services/permission_service.dart';
import 'services/settings_service.dart';
import 'services/speech_recognizer.dart';
import 'services/speech_to_text_recognizer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final SettingsController settingsController =
      SettingsController(SettingsService());
  try {
    await settingsController.load();
  } catch (_) {
    // Defaults keep the app usable if preferences cannot be read.
  }

  final DatabaseService databaseService =
      DatabaseService(factory: databaseFactory);
  final NotesRepository repository = SqfliteNotesRepository(databaseService);
  final SpeechRecognizer recognizer = SpeechToTextRecognizer();
  final PermissionService permissions = PermissionService();

  runApp(
    MultiProvider(
      providers: [
        Provider<NotesRepository>.value(value: repository),
        Provider<PermissionService>.value(value: permissions),
        Provider<SpeechRecognizer>.value(value: recognizer),
        Provider<ExportService>(create: (_) => ExportService()),
        Provider<LlmService>(create: (_) => LlmService()),
        ChangeNotifierProvider<SettingsController>.value(
          value: settingsController,
        ),
        ChangeNotifierProvider<SessionsController>(
          lazy: false,
          create: (_) => SessionsController(repository)..load(),
        ),
      ],
      child: const DictationNotesApp(),
    ),
  );
}
