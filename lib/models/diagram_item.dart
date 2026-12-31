class DiagramItem {
  final String id;
  final String title;
  final String imageUrl;
  final String? thumbnailUrl;
  final String sourceName;
  final String? sourceAvatarUrl;
  final String? sourceUrl;
  final String topicTitle;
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
    this.relatedConcepts = const [],
    required this.licenseName,
    this.licenseUrl,
    required this.allowsDownload,
    this.description,
  });

  /// Returns keywords with the topic title fixed first, followed by new related
  /// concepts/terms without duplicates.
  List<String> get orderedKeywords {
    final seen = <String>{};
    final result = <String>[];
    final topic = topicTitle.trim();
    if (topic.isNotEmpty) {
      seen.add(topic.toLowerCase());
      result.add(topic);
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
