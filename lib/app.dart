import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'controllers/settings_controller.dart';
import 'core/app_theme.dart';
import 'screens/home_screen.dart';

class DictationNotesApp extends StatelessWidget {
  const DictationNotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsController>(
      builder: (BuildContext context, SettingsController settings, Widget? child) {
        return MaterialApp(
          title: 'Dictation Notes',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: settings.settings.materialThemeMode,
          home: const HomeScreen(),
        );
      },
    );
  }
}
