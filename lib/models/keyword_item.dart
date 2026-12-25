class KeywordItem {
  final int? id;
  final String term;
  final String termAr;
  final double weight;
  final bool muted;
  final String category;

  const KeywordItem({
    this.id,
    required this.term,
    required this.termAr,
    this.weight = 1.0,
    this.muted = false,
    this.category = 'general',
  });

  KeywordItem copyWith({
    int? id,
    String? term,
    String? termAr,
    double? weight,
    bool? muted,
    String? category,
  }) {
    return KeywordItem(
      id: id ?? this.id,
      term: term ?? this.term,
      termAr: termAr ?? this.termAr,
      weight: weight ?? this.weight,
      muted: muted ?? this.muted,
      category: category ?? this.category,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'term': term,
      'term_ar': termAr,
      'weight': weight,
      'muted': muted ? 1 : 0,
      'category': category,
    };
  }

  factory KeywordItem.fromMap(Map<String, dynamic> map) {
    return KeywordItem(
      id: map['id'] as int?,
      term: map['term'] as String,
      termAr: map['term_ar'] as String? ?? map['term'] as String,
      weight: (map['weight'] as num?)?.toDouble() ?? 1.0,
      muted: (map['muted'] ?? 0) == 1 || map['muted'] == true,
      category: map['category'] as String? ?? 'general',
    );
  }
}
