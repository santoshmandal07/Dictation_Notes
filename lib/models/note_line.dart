class NoteLine {
  const NoteLine({
    required this.id,
    required this.sessionId,
    required this.text,
    required this.sortOrder,
    required this.createdAt,
    this.isReview = false,
  });

  final String id;
  final String sessionId;
  final String text;
  final int sortOrder;
  final DateTime createdAt;
  final bool isReview;

  NoteLine copyWith({
    String? text,
    int? sortOrder,
    bool? isReview,
  }) {
    return NoteLine(
      id: id,
      sessionId: sessionId,
      text: text ?? this.text,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      isReview: isReview ?? this.isReview,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'session_id': sessionId,
      'text': text,
      'sort_order': sortOrder,
      'created_at': createdAt.millisecondsSinceEpoch,
      'is_review': isReview ? 1 : 0,
    };
  }

  factory NoteLine.fromMap(Map<String, Object?> map) {
    return NoteLine(
      id: map['id']! as String,
      sessionId: map['session_id']! as String,
      text: (map['text'] as String?) ?? '',
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
      isReview: ((map['is_review'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}
