enum ClassroomProfile {
  standardDesk(
    label: 'Standard desk',
    shortLabel: 'Desk',
    description: 'Balanced pauses for close, everyday dictation.',
    pauseFor: Duration(seconds: 4),
    listenFor: Duration(minutes: 10),
  ),
  farLectureHall(
    label: 'Far / lecture hall',
    shortLabel: 'Far',
    description: 'Waits longer between phrases for voices across the room.',
    pauseFor: Duration(seconds: 6),
    listenFor: Duration(minutes: 30),
  ),
  quietSoftVoice(
    label: 'Quiet / soft voice',
    shortLabel: 'Soft',
    description: 'Extra patience for quiet speakers and long pauses.',
    pauseFor: Duration(seconds: 5),
    listenFor: Duration(minutes: 20),
  );

  const ClassroomProfile({
    required this.label,
    required this.shortLabel,
    required this.description,
    required this.pauseFor,
    required this.listenFor,
  });

  final String label;
  final String shortLabel;
  final String description;
  final Duration pauseFor;
  final Duration listenFor;

  static ClassroomProfile fromId(String? id) {
    for (final ClassroomProfile profile in values) {
      if (profile.name == id) {
        return profile;
      }
    }
    return standardDesk;
  }
}
