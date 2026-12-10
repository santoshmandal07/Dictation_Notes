import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/classroom_profile.dart';

class SettingsService {
  SettingsService({
    FlutterSecureStorage? secureStorage,
    SharedPreferences? existingPreferences,
  })  : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _preferences = existingPreferences;

  static const String _fontScaleKey = 'settings.font_scale';
  static const String _themeModeKey = 'settings.theme_mode';
  static const String _autoScrollKey = 'settings.auto_scroll';
  static const String _localeKey = 'settings.locale_id';
  static const String _classroomProfileKey = 'settings.classroom_profile';
  static const String _llmBaseUrlKey = 'settings.llm_base_url';
  static const String _llmModelKey = 'settings.llm_model';
  static const String _apiKeyKey = 'settings.llm_api_key';

  final FlutterSecureStorage _secureStorage;
  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<AppSettings> load() async {
    final SharedPreferences prefs = await _prefs;
    String? apiKey;
    try {
      apiKey = await _secureStorage.read(key: _apiKeyKey);
    } catch (_) {
      apiKey = null;
    }
    return AppSettings(
      fontScale: prefs.getDouble(_fontScaleKey) ?? 19.0,
      themeMode: prefs.getInt(_themeModeKey) ?? 0,
      autoScroll: prefs.getBool(_autoScrollKey) ?? true,
      localeId: prefs.getString(_localeKey),
      classroomProfile: ClassroomProfile.fromId(
        prefs.getString(_classroomProfileKey),
      ),
      llmBaseUrl:
          prefs.getString(_llmBaseUrlKey) ?? 'https://api.openai.com/v1/chat/completions',
      llmModel: prefs.getString(_llmModelKey) ?? 'gpt-4o-mini',
      hasApiKey: apiKey?.isNotEmpty == true,
    );
  }

  Future<void> saveFontScale(double value) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setDouble(_fontScaleKey, value);
  }

  Future<void> saveThemeMode(int value) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setInt(_themeModeKey, value);
  }

  Future<void> saveAutoScroll(bool value) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setBool(_autoScrollKey, value);
  }

  Future<void> saveLocaleId(String? value) async {
    final SharedPreferences prefs = await _prefs;
    if (value == null || value.isEmpty) {
      await prefs.remove(_localeKey);
    } else {
      await prefs.setString(_localeKey, value);
    }
  }

  Future<void> saveClassroomProfile(ClassroomProfile value) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_classroomProfileKey, value.name);
  }

  Future<void> saveLlmBaseUrl(String value) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_llmBaseUrlKey, value);
  }

  Future<void> saveLlmModel(String value) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_llmModelKey, value);
  }

  Future<void> saveApiKey(String value) async {
    try {
      await _secureStorage.write(key: _apiKeyKey, value: value);
    } catch (_) {
      rethrow;
    }
  }

  Future<void> clearApiKey() async {
    try {
      await _secureStorage.delete(key: _apiKeyKey);
    } catch (_) {
      return;
    }
  }

  Future<String?> readApiKey() async {
    try {
      return await _secureStorage.read(key: _apiKeyKey);
    } catch (_) {
      return null;
    }
  }
}
