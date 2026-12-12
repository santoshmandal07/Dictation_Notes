import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dictation_notes/models/classroom_profile.dart';
import 'package:dictation_notes/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('persists the selected classroom profile', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SettingsService service = SettingsService(existingPreferences: prefs);

    await service.saveClassroomProfile(ClassroomProfile.farLectureHall);

    expect(
      prefs.getString('settings.classroom_profile'),
      ClassroomProfile.farLectureHall.name,
    );
  });

  test('keeps the previous profile when the stored id is unknown', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings.classroom_profile': 'removedProfile',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SettingsService service = SettingsService(existingPreferences: prefs);

    final settings = await service.load();

    expect(settings.classroomProfile, ClassroomProfile.standardDesk);
  });
}
