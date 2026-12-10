import 'note_line.dart';

class NoteSession {
  const NoteSession({
    required this.id,
    required this.title,
    required this.subject,
    required this.createdAt,
    required this.updatedAt,
    this.duration = Duration.zero,
    this.lines = const <NoteLine>[],
  });

  final String id;
  final String title;
  final String subject;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Duration duration;
  final List<NoteLine> lines;

  int get reviewCount => lines.where((NoteLine line) => line.isReview).length;

  NoteSession copyWith({
    String? title,
    String? subject,
    DateTime? updatedAt,
    Duration? duration,
    List<NoteLine>? lines,
  }) {
    return NoteSession(
      id: id,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      duration: duration ?? this.duration,
      lines: lines ?? this.lines,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'subject': subject,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'duration_ms': duration.inMilliseconds,
    };
  }

  factory NoteSession.fromMap(
    Map<String, Object?> map, {
    List<NoteLine> lines = const <NoteLine>[],
  }) {
    return NoteSession(
      id: map['id']! as String,
      title: (map['title'] as String?) ?? 'Untitled',
      subject: (map['subject'] as String?) ?? 'General',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as num?)?.toInt() ?? 0,
      ),
      duration: Duration(
        milliseconds: (map['duration_ms'] as num?)?.toInt() ?? 0,
      ),
      lines: lines,
    );
  }
}
