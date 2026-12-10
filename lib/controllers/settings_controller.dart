import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/classroom_profile.dart';
import '../services/settings_service.dart';

class SettingsController extends ChangeNotifier {
  SettingsController(this._service);

  final SettingsService _service;
  AppSettings _settings = const AppSettings();
  bool _loaded = false;

  AppSettings get settings => _settings;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    _settings = await _service.load();
    _loaded = true;
    notifyListeners();
  }

  Future<void> setFontScale(double value) async {
    _settings = _settings.copyWith(
      fontScale: value.clamp(14.0, 30.0),
    );
    notifyListeners();
    await _service.saveFontScale(_settings.fontScale);
  }

  Future<void> setThemeMode(int mode) async {
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    await _service.saveThemeMode(mode);
  }

  Future<void> setAutoScroll(bool value) async {
    _settings = _settings.copyWith(autoScroll: value);
    notifyListeners();
    await _service.saveAutoScroll(value);
  }

  Future<void> setLocaleId(String? localeId) async {
    _settings = _settings.copyWith(
      localeId: localeId,
      clearLocale: localeId == null,
    );
    notifyListeners();
    await _service.saveLocaleId(localeId);
  }

  Future<void> setClassroomProfile(ClassroomProfile profile) async {
    if (_settings.classroomProfile == profile) {
      return;
    }
    _settings = _settings.copyWith(classroomProfile: profile);
    notifyListeners();
    await _service.saveClassroomProfile(profile);
  }

  Future<void> saveLlmSettings({
    required String baseUrl,
    required String model,
    String? apiKey,
  }) async {
    final String cleanedBaseUrl = baseUrl.trim();
    final String cleanedModel = model.trim();
    _settings = _settings.copyWith(
      llmBaseUrl: cleanedBaseUrl,
      llmModel: cleanedModel,
    );
    notifyListeners();
    await _service.saveLlmBaseUrl(cleanedBaseUrl);
    await _service.saveLlmModel(cleanedModel);
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      await _service.saveApiKey(apiKey.trim());
      _settings = _settings.copyWith(hasApiKey: true);
      notifyListeners();
    }
  }

  Future<String?> readApiKey() => _service.readApiKey();

  Future<void> clearApiKey() async {
    await _service.clearApiKey();
    _settings = _settings.copyWith(hasApiKey: false);
    notifyListeners();
  }
}
