import 'package:test/test.dart';

import 'package:dictation_notes/models/classroom_profile.dart';

void main() {
  group('ClassroomProfile', () {
    test('fromId resolves every known profile id', () {
      for (final ClassroomProfile profile in ClassroomProfile.values) {
        expect(ClassroomProfile.fromId(profile.name), profile);
      }
    });

    test('fromId falls back to standard desk for unknown or missing ids', () {
      expect(ClassroomProfile.fromId(null), ClassroomProfile.standardDesk);
      expect(ClassroomProfile.fromId(''), ClassroomProfile.standardDesk);
      expect(
        ClassroomProfile.fromId('neverHeardOfIt'),
        ClassroomProfile.standardDesk,
      );
    });

    test('distant and soft profiles wait longer than the standard desk', () {
      expect(
        ClassroomProfile.farLectureHall.pauseFor,
        greaterThan(ClassroomProfile.standardDesk.pauseFor),
      );
      expect(
        ClassroomProfile.quietSoftVoice.pauseFor,
        greaterThan(ClassroomProfile.standardDesk.pauseFor),
      );
      expect(
        ClassroomProfile.farLectureHall.listenFor,
        greaterThan(ClassroomProfile.standardDesk.listenFor),
      );
    });

    test('each profile has a readable label and description', () {
      for (final ClassroomProfile profile in ClassroomProfile.values) {
        expect(profile.label, isNotEmpty);
        expect(profile.shortLabel, isNotEmpty);
        expect(profile.description, isNotEmpty);
        expect(profile.pauseFor, greaterThan(Duration.zero));
        expect(profile.listenFor, greaterThan(Duration.zero));
      }
    });
  });
}
