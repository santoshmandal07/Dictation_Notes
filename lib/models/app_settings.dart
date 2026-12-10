import 'package:material_ui/material_ui.dart';

import 'classroom_profile.dart';

class AppSettings {
  const AppSettings({
    this.fontScale = 19.0,
    this.themeMode = 0,
    this.autoScroll = true,
    this.localeId,
    this.classroomProfile = ClassroomProfile.standardDesk,
    this.llmBaseUrl = 'https://api.openai.com/v1/chat/completions',
    this.llmModel = 'gpt-4o-mini',
    this.hasApiKey = false,
  });

  final double fontScale;

  /// 0 = system, 1 = light, 2 = dark.
  final int themeMode;
  final bool autoScroll;
  final String? localeId;
  final ClassroomProfile classroomProfile;
  final String llmBaseUrl;
  final String llmModel;
  final bool hasApiKey;

  ThemeMode get materialThemeMode {
    switch (themeMode) {
      case 1:
        return ThemeMode.light;
      case 2:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  AppSettings copyWith({
    double? fontScale,
    int? themeMode,
    bool? autoScroll,
    String? localeId,
    bool clearLocale = false,
    ClassroomProfile? classroomProfile,
    String? llmBaseUrl,
    String? llmModel,
    bool? hasApiKey,
  }) {
    return AppSettings(
      fontScale: fontScale ?? this.fontScale,
      themeMode: themeMode ?? this.themeMode,
      autoScroll: autoScroll ?? this.autoScroll,
      localeId: clearLocale ? null : (localeId ?? this.localeId),
      classroomProfile: classroomProfile ?? this.classroomProfile,
      llmBaseUrl: llmBaseUrl ?? this.llmBaseUrl,
      llmModel: llmModel ?? this.llmModel,
      hasApiKey: hasApiKey ?? this.hasApiKey,
    );
  }
}
