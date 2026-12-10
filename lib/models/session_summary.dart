class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.title,
    required this.subject,
    required this.createdAt,
    required this.updatedAt,
    required this.duration,
    required this.lineCount,
    required this.reviewCount,
  });

  final String id;
  final String title;
  final String subject;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Duration duration;
  final int lineCount;
  final int reviewCount;

  factory SessionSummary.fromMap(Map<String, Object?> map) {
    return SessionSummary(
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
      lineCount: (map['line_count'] as num?)?.toInt() ?? 0,
      reviewCount: (map['review_count'] as num?)?.toInt() ?? 0,
    );
  }
}
