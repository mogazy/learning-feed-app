class DiagramItem {
  final String id;
  final String title;
  final String imageUrl;
  final String? thumbnailUrl;
  final String sourceName;
  final String? sourceAvatarUrl;
  final String? sourceUrl;
  final String topicTitle;
  final String? englishSubject;
  final List<String> relatedConcepts;
  final String licenseName;
  final String? licenseUrl;
  final bool allowsDownload;
  final String? description;

  const DiagramItem({
    required this.id,
    required this.title,
    required this.imageUrl,
    this.thumbnailUrl,
    required this.sourceName,
    this.sourceAvatarUrl,
    this.sourceUrl,
    required this.topicTitle,
    this.englishSubject,
    this.relatedConcepts = const [],
    required this.licenseName,
    this.licenseUrl,
    required this.allowsDownload,
    this.description,
  });

  /// Returns keywords with the exact diagram title/subject fixed first
  /// (preferring English when available), followed by new related concepts.
  List<String> get orderedKeywords {
    final seen = <String>{};
    final result = <String>[];
    final primary = (englishSubject != null && englishSubject!.trim().isNotEmpty)
        ? englishSubject!.trim()
        : title.trim();
    if (primary.isNotEmpty) {
      seen.add(primary.toLowerCase());
      result.add(primary);
    }
    for (final concept in relatedConcepts) {
      final clean = concept.trim();
      if (clean.isEmpty) continue;
      if (seen.add(clean.toLowerCase())) {
        result.add(clean);
      }
    }
    return result;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'imageUrl': imageUrl,
      'thumbnailUrl': thumbnailUrl,
      'sourceName': sourceName,
      'sourceAvatarUrl': sourceAvatarUrl,
      'sourceUrl': sourceUrl,
      'topicTitle': topicTitle,
      'englishSubject': englishSubject,
      'relatedConcepts': relatedConcepts,
      'licenseName': licenseName,
      'licenseUrl': licenseUrl,
      'allowsDownload': allowsDownload,
      'description': description,
    };
  }

  factory DiagramItem.fromJson(Map<String, dynamic> json) {
    final rawConcepts = json['relatedConcepts'];
    final concepts = rawConcepts is List
        ? rawConcepts.map((e) => e.toString()).toList()
        : const <String>[];

    return DiagramItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      thumbnailUrl: json['thumbnailUrl'] as String?,
      sourceName: json['sourceName'] as String? ?? '',
      sourceAvatarUrl: json['sourceAvatarUrl'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
      topicTitle: json['topicTitle'] as String? ?? '',
      englishSubject: json['englishSubject'] as String?,
      relatedConcepts: concepts,
      licenseName: json['licenseName'] as String? ?? '',
      licenseUrl: json['licenseUrl'] as String?,
      allowsDownload: json['allowsDownload'] as bool? ?? false,
      description: json['description'] as String?,
    );
  }
}

class DiagramSeries {
  final String id;
  final String topicTitle;
  final String publisherName;
  final String? publisherAvatarUrl;
  final List<DiagramItem> items;

  const DiagramSeries({
    required this.id,
    required this.topicTitle,
    required this.publisherName,
    this.publisherAvatarUrl,
    required this.items,
  });
}
