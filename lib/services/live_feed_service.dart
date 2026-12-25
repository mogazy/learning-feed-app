import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/content_item.dart';

class DoiMetadata {
  final String doi;
  final String title;
  final String journal;
  final String authors;
  final String? year;
  final String? publishedDate;
  final String? abstractText;
  final String? url;

  const DoiMetadata({
    required this.doi,
    required this.title,
    required this.journal,
    required this.authors,
    this.year,
    this.publishedDate,
    this.abstractText,
    this.url,
  });
}

class LiveFeedService {
  static const Duration _timeout = Duration(seconds: 12);

  /// Fetches live academic papers (OpenAlex + CrossRef) and educational articles (Wikipedia)
  /// matching [queries]. Gracefully handles partial failures and deduplicates by DOI/URL.
  Future<List<ContentItem>> fetchLiveFeed({
    required List<String> queries,
    required bool isArabic,
    int page = 1,
  }) async {
    final cleanQueries =
        queries.map((q) => q.trim()).where((q) => q.isNotEmpty).toList();
    final combinedQuery =
        cleanQueries.isEmpty ? 'Artificial Intelligence' : cleanQueries.take(3).join(' ');
    final primaryQuery =
        cleanQueries.isEmpty ? 'Science' : cleanQueries[(page - 1) % cleanQueries.length];

    final results = await Future.wait([
      _fetchOpenAlex(primaryQuery, page: page),
      _fetchCrossRef(combinedQuery, page: page),
      _fetchWikipedia(primaryQuery, isArabic: isArabic, page: page),
      if (isArabic) _fetchWikipedia(primaryQuery, isArabic: false, page: page),
    ]);

    final merged = <ContentItem>[];
    for (final list in results) {
      merged.addAll(list);
    }

    return _deduplicate(merged);
  }

  Future<List<ContentItem>> searchLive({
    required String query,
    required bool isArabic,
    ContentType? filterType,
    int page = 1,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    final futures = <Future<List<ContentItem>>>[];
    if (filterType == null || filterType == ContentType.research) {
      futures.add(_fetchOpenAlex(q, page: page));
      futures.add(_fetchCrossRef(q, page: page));
    }
    if (filterType == null || filterType == ContentType.article) {
      futures.add(_fetchWikipedia(q, isArabic: isArabic, page: page));
      if (isArabic) {
        futures.add(_fetchWikipedia(q, isArabic: false, page: page));
      }
    }

    final results = await Future.wait(futures);
    final merged = <ContentItem>[];
    for (final list in results) {
      merged.addAll(list);
    }
    return _deduplicate(merged);
  }

  Future<List<ContentItem>> _fetchOpenAlex(String query, {int page = 1}) async {
    try {
      final uri = Uri.parse(
        'https://api.openalex.org/works'
        '?search=${Uri.encodeQueryComponent(query)}'
        '&sort=publication_date:desc'
        '&per-page=6'
        '&page=$page',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'LAVEXA-App/1.0 (mailto:contact@lavexa.app)'},
      ).timeout(_timeout);
      if (res.statusCode != 200) return [];

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final works = data['results'] as List<dynamic>? ?? [];
      final items = <ContentItem>[];

      for (final raw in works) {
        final title = (raw['title'] as String? ?? '').trim();
        if (title.isEmpty) continue;

        final rawDoi = raw['doi'] as String?;
        final doi = rawDoi?.replaceFirst('https://doi.org/', '').trim();
        final openAlexId = (raw['id'] as String? ?? '').split('/').last;
        final landingUrl =
            raw['primary_location']?['landing_page_url'] as String? ??
                (doi != null ? 'https://doi.org/$doi' : raw['id'] as String? ?? '');
        if (landingUrl.isEmpty) continue;

        final source = raw['primary_location']?['source']?['display_name']
                as String? ??
            'OpenAlex';
        final pubDate = raw['publication_date'] as String?;

        final authorships = raw['authorships'] as List<dynamic>? ?? [];
        final authors = authorships
            .take(3)
            .map((a) => a['author']?['display_name'] as String? ?? '')
            .where((s) => s.isNotEmpty)
            .join(', ');

        final inverted =
            raw['abstract_inverted_index'] as Map<String, dynamic>?;
        final abstractText = _reconstructAbstract(inverted);

        final body = StringBuffer();
        if (abstractText.isNotEmpty) {
          body.writeln('## Abstract\n$abstractText');
        } else {
          body.writeln('## Research Paper\n**$title**');
          if (authors.isNotEmpty) body.writeln('\n**Authors:** $authors');
          if (pubDate != null) body.writeln('\n**Published:** $pubDate');
        }

        items.add(ContentItem(
          id: doi != null && doi.isNotEmpty ? 'doi-$doi' : 'oa-$openAlexId',
          title: title,
          url: landingUrl,
          sourceName: source,
          type: ContentType.research,
          doi: doi,
          authors: authors.isEmpty ? null : authors,
          publishedDate: pubDate,
          contentText: body.toString(),
          keywords: [query],
          createdAt: DateTime.tryParse(pubDate ?? '') ?? DateTime.now(),
        ));
      }
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<List<ContentItem>> _fetchCrossRef(String query, {int page = 1}) async {
    try {
      final offset = (page - 1) * 6;
      final uri = Uri.parse(
        'https://api.crossref.org/works'
        '?query=${Uri.encodeQueryComponent(query)}'
        '&sort=published&order=desc'
        '&rows=6&offset=$offset',
      );
      final res = await http.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return [];

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawItems = data['message']?['items'] as List<dynamic>? ?? [];
      final items = <ContentItem>[];

      for (final raw in rawItems) {
        final doi = (raw['DOI'] as String? ?? '').trim();
        final titles = raw['title'] as List<dynamic>? ?? [];
        final title = titles.isNotEmpty ? titles.first.toString().trim() : '';
        if (title.isEmpty || doi.isEmpty) continue;

        final container = raw['container-title'] as List<dynamic>? ?? [];
        final source =
            container.isNotEmpty ? container.first.toString() : 'CrossRef';

        final authorList = raw['author'] as List<dynamic>? ?? [];
        final authors = authorList
            .take(3)
            .map((a) => '${a['given'] ?? ''} ${a['family'] ?? ''}'.trim())
            .where((s) => s.isNotEmpty)
            .join(', ');

        final issuedParts = raw['issued']?['date-parts'] as List<dynamic>?;
        String? pubDate;
        if (issuedParts != null && issuedParts.isNotEmpty) {
          final parts = issuedParts.first as List<dynamic>;
          pubDate = parts.map((p) => p.toString().padLeft(2, '0')).join('-');
        }

        final abstractText = (raw['abstract'] as String? ?? '')
            .replaceAll(RegExp(r'<[^>]*>'), '')
            .trim();

        final body = abstractText.isNotEmpty
            ? '## Abstract\n$abstractText'
            : '## DOI Reference\n**$title**\n\nDOI: `$doi`';

        items.add(ContentItem(
          id: 'doi-$doi',
          title: title,
          url: 'https://doi.org/$doi',
          sourceName: source,
          type: ContentType.research,
          doi: doi,
          authors: authors.isEmpty ? null : authors,
          publishedDate: pubDate,
          contentText: body,
          keywords: [query],
          createdAt: DateTime.now(),
        ));
      }
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<List<ContentItem>> _fetchWikipedia(
    String query, {
    required bool isArabic,
    int page = 1,
  }) async {
    try {
      final lang = isArabic ? 'ar' : 'en';
      final offset = (page - 1) * 5;
      final searchUri = Uri.parse(
        'https://$lang.wikipedia.org/w/api.php'
        '?action=query&list=search&srsearch=${Uri.encodeQueryComponent(query)}'
        '&srlimit=5&sroffset=$offset&format=json&utf8=1',
      );
      final searchRes = await http.get(searchUri).timeout(_timeout);
      if (searchRes.statusCode != 200) return [];

      final searchData = jsonDecode(searchRes.body) as Map<String, dynamic>;
      final hits = searchData['query']?['search'] as List<dynamic>? ?? [];
      if (hits.isEmpty) return [];

      final pageIds = hits.map((h) => h['pageid'].toString()).join('|');
      final detailUri = Uri.parse(
        'https://$lang.wikipedia.org/w/api.php'
        '?action=query&pageids=$pageIds'
        '&prop=extracts|pageimages|info&inprop=url'
        '&exintro=1&explaintext=1&pithumbsize=600&format=json&utf8=1',
      );
      final detailRes = await http.get(detailUri).timeout(_timeout);
      if (detailRes.statusCode != 200) return [];

      final detailData = jsonDecode(detailRes.body) as Map<String, dynamic>;
      final pages = detailData['query']?['pages'] as Map<String, dynamic>? ?? {};
      final items = <ContentItem>[];

      for (final entry in pages.values) {
        final p = entry as Map<String, dynamic>;
        final title = (p['title'] as String? ?? '').trim();
        final fullUrl = p['fullurl'] as String? ?? '';
        final extract = (p['extract'] as String? ?? '').trim();
        final thumb = p['thumbnail']?['source'] as String?;
        if (title.isEmpty || fullUrl.isEmpty) continue;

        items.add(ContentItem(
          id: 'wiki-$lang-${p['pageid']}',
          title: title,
          url: fullUrl,
          thumbnailUrl: thumb,
          sourceName: isArabic ? 'ويكيبيديا العربية' : 'Wikipedia',
          type: ContentType.article,
          publishedDate: DateTime.now().toIso8601String().split('T').first,
          contentText: extract.isNotEmpty
              ? '## $title\n\n$extract'
              : '## $title\n\n$fullUrl',
          keywords: [query],
          createdAt: DateTime.now(),
        ));
      }
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<DoiMetadata?> fetchByDoi(String doi) async {
    final clean = doi
        .trim()
        .replaceFirst('https://doi.org/', '')
        .replaceFirst('http://doi.org/', '');
    if (clean.isEmpty) return null;

    final uri = Uri.parse(
      'https://api.crossref.org/works/${Uri.encodeComponent(clean)}',
    );
    final res = await http.get(uri).timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('CrossRef HTTP ${res.statusCode}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final msg = data['message'] as Map<String, dynamic>?;
    if (msg == null) return null;

    final titles = msg['title'] as List<dynamic>? ?? [];
    final title = titles.isNotEmpty ? titles.first.toString() : clean;
    final container = msg['container-title'] as List<dynamic>? ?? [];
    final journal =
        container.isNotEmpty ? container.first.toString() : 'CrossRef';
    final authorList = msg['author'] as List<dynamic>? ?? [];
    final authors = authorList
        .take(5)
        .map((a) => '${a['given'] ?? ''} ${a['family'] ?? ''}'.trim())
        .where((s) => s.isNotEmpty)
        .join(', ');
    final issued = msg['issued']?['date-parts'] as List<dynamic>?;
    String? year;
    String? fullDate;
    if (issued != null &&
        issued.isNotEmpty &&
        (issued.first as List).isNotEmpty) {
      final parts = issued.first as List<dynamic>;
      year = parts.first.toString();
      fullDate = parts.map((p) => p.toString().padLeft(2, '0')).join('-');
    }
    final abstractRaw = msg['abstract'] as String?;
    final abstractText =
        abstractRaw?.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    final url = msg['URL'] as String? ?? 'https://doi.org/$clean';

    return DoiMetadata(
      doi: clean,
      title: title,
      journal: journal,
      authors: authors.isEmpty ? 'Unknown' : authors,
      year: year,
      publishedDate: fullDate,
      abstractText: abstractText,
      url: url,
    );
  }

  String _reconstructAbstract(Map<String, dynamic>? inverted) {
    if (inverted == null || inverted.isEmpty) return '';
    final positions = <int, String>{};
    inverted.forEach((word, idxs) {
      if (idxs is List) {
        for (final pos in idxs) {
          if (pos is int) positions[pos] = word;
        }
      }
    });
    if (positions.isEmpty) return '';
    final sortedKeys = positions.keys.toList()..sort();
    return sortedKeys.map((k) => positions[k]!).join(' ');
  }

  List<ContentItem> _deduplicate(List<ContentItem> input) {
    final seenUrls = <String>{};
    final seenDois = <String>{};
    final out = <ContentItem>[];

    for (final item in input) {
      final normUrl = item.url.trim().toLowerCase().replaceAll(RegExp(r'/$'), '');
      final normDoi = item.doi?.trim().toLowerCase();

      if (normDoi != null && normDoi.isNotEmpty) {
        if (seenDois.contains(normDoi)) continue;
        seenDois.add(normDoi);
      }
      if (seenUrls.contains(normUrl)) continue;
      seenUrls.add(normUrl);
      out.add(item);
    }
    return out;
  }
}
