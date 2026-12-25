import 'dart:convert';

enum ContentType {
  video,
  short,
  research,
  article,
  book;

  String get dbValue => name;

  static ContentType fromDb(String value) {
    return ContentType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ContentType.article,
    );
  }

  bool get isYouTube => this == ContentType.video || this == ContentType.short;
  bool get isReadable =>
      this == ContentType.research ||
      this == ContentType.article ||
      this == ContentType.book;
}

class ContentItem {
  final String id;
  final String title;
  final String url;
  final String? pdfUrl;
  final String? thumbnailUrl;
  final String sourceName;
  final ContentType type;
  final String? doi;
  final String? authors;
  final String? publishedDate;
  final String? contentText;
  final String? aiSummary;
  final String? aiExplanation;
  final String? notes;
  final List<String> keywords;
  final bool isSaved;
  final bool isDownloaded;
  final bool isLiked;
  final bool isViewed;
  final DateTime? viewedAt;
  final DateTime createdAt;

  const ContentItem({
    required this.id,
    required this.title,
    required this.url,
    this.pdfUrl,
    this.thumbnailUrl,
    required this.sourceName,
    required this.type,
    this.doi,
    this.authors,
    this.publishedDate,
    this.contentText,
    this.aiSummary,
    this.aiExplanation,
    this.notes,
    this.keywords = const [],
    this.isSaved = false,
    this.isDownloaded = false,
    this.isLiked = false,
    this.isViewed = false,
    this.viewedAt,
    required this.createdAt,
  });

  int get estimatedReadingMinutes {
    final text = contentText ?? '';
    if (text.trim().isEmpty) return 2;
    final words = text.trim().split(RegExp(r'\s+')).length;
    return (words / 180).ceil().clamp(1, 30);
  }

  ContentItem copyWith({
    String? id,
    String? title,
    String? url,
    String? pdfUrl,
    String? thumbnailUrl,
    String? sourceName,
    ContentType? type,
    String? doi,
    String? authors,
    String? publishedDate,
    String? contentText,
    String? aiSummary,
    String? aiExplanation,
    String? notes,
    List<String>? keywords,
    bool? isSaved,
    bool? isDownloaded,
    bool? isLiked,
    bool? isViewed,
    DateTime? viewedAt,
    DateTime? createdAt,
  }) {
    return ContentItem(
      id: id ?? this.id,
      title: title ?? this.title,
      url: url ?? this.url,
      pdfUrl: pdfUrl ?? this.pdfUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      sourceName: sourceName ?? this.sourceName,
      type: type ?? this.type,
      doi: doi ?? this.doi,
      authors: authors ?? this.authors,
      publishedDate: publishedDate ?? this.publishedDate,
      contentText: contentText ?? this.contentText,
      aiSummary: aiSummary ?? this.aiSummary,
      aiExplanation: aiExplanation ?? this.aiExplanation,
      notes: notes ?? this.notes,
      keywords: keywords ?? this.keywords,
      isSaved: isSaved ?? this.isSaved,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      isLiked: isLiked ?? this.isLiked,
      isViewed: isViewed ?? this.isViewed,
      viewedAt: viewedAt ?? this.viewedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'url': url,
      'pdf_url': pdfUrl,
      'thumbnail_url': thumbnailUrl,
      'source_name': sourceName,
      'type': type.dbValue,
      'doi': doi,
      'authors': authors,
      'published_date': publishedDate,
      'content_text': contentText,
      'ai_summary': aiSummary,
      'ai_explanation': aiExplanation,
      'notes': notes,
      'keywords': jsonEncode(keywords),
      'is_saved': isSaved ? 1 : 0,
      'is_downloaded': isDownloaded ? 1 : 0,
      'is_liked': isLiked ? 1 : 0,
      'is_viewed': isViewed ? 1 : 0,
      'viewed_at': viewedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ContentItem.fromMap(Map<String, dynamic> map) {
    List<String> parsedKeywords = [];
    if (map['keywords'] is String && (map['keywords'] as String).isNotEmpty) {
      try {
        parsedKeywords = List<String>.from(jsonDecode(map['keywords'] as String));
      } catch (_) {}
    } else if (map['keywords'] is List) {
      parsedKeywords = List<String>.from(map['keywords'] as List);
    }

    return ContentItem(
      id: map['id'] as String,
      title: map['title'] as String,
      url: map['url'] as String,
      pdfUrl: map['pdf_url'] as String?,
      thumbnailUrl: map['thumbnail_url'] as String?,
      sourceName: map['source_name'] as String? ?? '',
      type: ContentType.fromDb(map['type'] as String? ?? 'article'),
      doi: map['doi'] as String?,
      authors: map['authors'] as String?,
      publishedDate: map['published_date'] as String?,
      contentText: map['content_text'] as String?,
      aiSummary: map['ai_summary'] as String?,
      aiExplanation: map['ai_explanation'] as String?,
      notes: map['notes'] as String?,
      keywords: parsedKeywords,
      isSaved: (map['is_saved'] ?? 0) == 1 || map['is_saved'] == true,
      isDownloaded: (map['is_downloaded'] ?? 0) == 1 || map['is_downloaded'] == true,
      isLiked: (map['is_liked'] ?? 0) == 1 || map['is_liked'] == true,
      isViewed: (map['is_viewed'] ?? 0) == 1 || map['is_viewed'] == true,
      viewedAt: map['viewed_at'] != null
          ? DateTime.tryParse(map['viewed_at'] as String)
          : null,
      createdAt: map['created_at'] != null
          ? (DateTime.tryParse(map['created_at'] as String) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}
