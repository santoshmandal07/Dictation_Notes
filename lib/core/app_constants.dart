class AppConstants {
  const AppConstants._();

  static const String appName = 'Dictation Notes';
  static const String defaultSubject = 'General';
  static const String databaseName = 'dictation_notes.db';
  static const int databaseVersion = 1;

  static const double minFontScale = 14.0;
  static const double maxFontScale = 30.0;
  static const double defaultFontScale = 19.0;

  static const String defaultLlmBaseUrl =
      'https://api.openai.com/v1/chat/completions';
  static const String defaultLlmModel = 'gpt-4o-mini';

  static const String microphoneUsageDescription =
      'Dictation Notes needs microphone access to transcribe spoken dictation.';
}
