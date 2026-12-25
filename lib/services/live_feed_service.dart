import 'dart:async';
import 'dart:convert';
import 'dart:io';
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
  static const Map<String, String> _defaultHeaders = {
    'User-Agent': 'LAVEXA-App/1.0 (mailto:contact@lavexa.app)',
  };

  bool lastFetchHadNetworkError = false;

  static Future<bool> hasInternetConnection() async {
    try {
      final result = await InternetAddress.lookup('dns.google')
          .timeout(const Duration(seconds: 3));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Fetches live academic papers (OpenAlex + CrossRef), educational articles (Wikipedia),
  /// open books/PDFs (OpenLibrary), and long-form educational videos (YouTube, excluding Shorts).
  Future<List<ContentItem>> fetchLiveFeed({
    required List<String> queries,
    required bool isArabic,
    int page = 1,
  }) async {
    lastFetchHadNetworkError = false;
    int networkErrors = 0;

    final cleanQueries =
        queries.map((q) => q.trim()).where((q) => q.isNotEmpty).toList();
    final combinedQuery =
        cleanQueries.isEmpty ? 'Artificial Intelligence' : cleanQueries.take(3).join(' ');
    final primaryQuery =
        cleanQueries.isEmpty ? 'Science' : cleanQueries[(page - 1) % cleanQueries.length];

    Future<List<ContentItem>> track(Future<List<ContentItem>> future) async {
      try {
        return await future;
      } on SocketException {
        networkErrors++;
        return [];
      } on TimeoutException {
        networkErrors++;
        return [];
      } on http.ClientException {
        networkErrors++;
        return [];
      } catch (_) {
        return [];
      }
    }

    final futures = <Future<List<ContentItem>>>[
      track(_fetchOpenAlex(primaryQuery, page: page)),
      track(_fetchCrossRef(combinedQuery, page: page)),
      track(_fetchWikipedia(primaryQuery, isArabic: isArabic, page: page)),
      if (isArabic) track(_fetchWikipedia(primaryQuery, isArabic: false, page: page)),
      track(_fetchOpenLibrary(primaryQuery, page: page)),
      track(_fetchYouTubeVideos(primaryQuery, isArabic: isArabic)),
    ];

    final results = await Future.wait(futures);
    final interleaved = _interleave(results);

    if (interleaved.isEmpty && networkErrors > 0) {
      lastFetchHadNetworkError = true;
    }

    return _deduplicate(interleaved);
  }

  Future<List<ContentItem>> searchLive({
    required String query,
    required bool isArabic,
    ContentType? filterType,
    int page = 1,
  }) async {
    lastFetchHadNetworkError = false;
    int networkErrors = 0;
    final q = query.trim();
    if (q.isEmpty) return [];

    Future<List<ContentItem>> track(Future<List<ContentItem>> future) async {
      try {
        return await future;
      } on SocketException {
        networkErrors++;
        return [];
      } on TimeoutException {
        networkErrors++;
        return [];
      } on http.ClientException {
        networkErrors++;
        return [];
      } catch (_) {
        return [];
      }
    }

    final futures = <Future<List<ContentItem>>>[];
    if (filterType == null || filterType == ContentType.research) {
      futures.add(track(_fetchOpenAlex(q, page: page)));
      futures.add(track(_fetchCrossRef(q, page: page)));
    }
    if (filterType == null || filterType == ContentType.article) {
      futures.add(track(_fetchWikipedia(q, isArabic: isArabic, page: page)));
      if (isArabic) {
        futures.add(track(_fetchWikipedia(q, isArabic: false, page: page)));
      }
    }
    if (filterType == null || filterType == ContentType.book) {
      futures.add(track(_fetchOpenLibrary(q, page: page)));
    }
    if (filterType == null || filterType == ContentType.video) {
      futures.add(track(_fetchYouTubeVideos(q, isArabic: isArabic)));
    }

    final results = await Future.wait(futures);
    final interleaved = _interleave(results);

    if (interleaved.isEmpty && networkErrors > 0) {
      lastFetchHadNetworkError = true;
    }

    return _deduplicate(interleaved);
  }

  Future<List<ContentItem>> _fetchOpenAlex(String query, {int page = 1}) async {
    final uri = Uri.parse(
      'https://api.openalex.org/works'
      '?search=${Uri.encodeQueryComponent(query)}'
      '&sort=publication_date:desc'
      '&per-page=6'
      '&page=$page',
    );
    final res = await http.get(uri, headers: _defaultHeaders).timeout(_timeout);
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
              (doi != null && doi.isNotEmpty
                  ? 'https://doi.org/$doi'
                  : raw['id'] as String? ?? '');
      if (landingUrl.isEmpty) continue;

      final oaUrl = (raw['open_access']?['oa_url'] as String?)?.trim();
      final bestPdf = (raw['best_oa_location']?['pdf_url'] as String?)?.trim();
      final primaryPdf = (raw['primary_location']?['pdf_url'] as String?)?.trim();
      final pdfUrl = [bestPdf, primaryPdf, oaUrl]
          .firstWhere((u) => u != null && u.isNotEmpty, orElse: () => null);

      final source =
          raw['primary_location']?['source']?['display_name'] as String? ??
              'OpenAlex';
      final pubDate = raw['publication_date'] as String?;

      final authorships = raw['authorships'] as List<dynamic>? ?? [];
      final authors = authorships
          .take(3)
          .map((a) => a['author']?['display_name'] as String? ?? '')
          .where((s) => s.isNotEmpty)
          .join(', ');

      final inverted = raw['abstract_inverted_index'] as Map<String, dynamic>?;
      final abstractText = _reconstructAbstract(inverted);
      final topicName = raw['primary_topic']?['display_name'] as String? ?? '';

      final body = StringBuffer();
      if (abstractText.isNotEmpty) {
        body.writeln('## Abstract\n$abstractText');
      } else {
        body.writeln('## Research Paper\n**$title**');
        if (topicName.isNotEmpty) body.writeln('\n**Topic:** $topicName');
        if (authors.isNotEmpty) body.writeln('\n**Authors:** $authors');
        if (pubDate != null) body.writeln('\n**Published:** $pubDate');
      }

      items.add(ContentItem(
        id: doi != null && doi.isNotEmpty ? 'doi-$doi' : 'oa-$openAlexId',
        title: title,
        url: landingUrl,
        pdfUrl: pdfUrl,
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
  }

  Future<List<ContentItem>> _fetchCrossRef(String query, {int page = 1}) async {
    final offset = (page - 1) * 6;
    final uri = Uri.parse(
      'https://api.crossref.org/works'
      '?query=${Uri.encodeQueryComponent(query)}'
      '&sort=published&order=desc'
      '&rows=6&offset=$offset',
    );
    final res = await http.get(uri, headers: _defaultHeaders).timeout(_timeout);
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

      String? pdfUrl;
      final links = raw['link'] as List<dynamic>? ?? [];
      for (final l in links) {
        if ((l['content-type'] as String? ?? '').contains('pdf')) {
          pdfUrl = l['URL'] as String?;
          break;
        }
      }

      final abstractText = _stripHtml(raw['abstract'] as String? ?? '');

      final body = abstractText.isNotEmpty
          ? '## Abstract\n$abstractText'
          : '## DOI Reference\n**$title**\n\nDOI: `$doi`';

      items.add(ContentItem(
        id: 'doi-$doi',
        title: title,
        url: 'https://doi.org/$doi',
        pdfUrl: pdfUrl,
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
  }

  Future<List<ContentItem>> _fetchWikipedia(
    String query, {
    required bool isArabic,
    int page = 1,
  }) async {
    final lang = isArabic ? 'ar' : 'en';
    final offset = (page - 1) * 5;
    final uri = Uri.parse(
      'https://$lang.wikipedia.org/w/api.php'
      '?action=query&generator=search'
      '&gsrsearch=${Uri.encodeQueryComponent(query)}'
      '&gsrlimit=5&gsroffset=$offset'
      '&prop=pageimages|extracts|info&inprop=url'
      '&piprop=thumbnail&pithumbsize=600'
      '&exintro=1&explaintext=1&redirects=1'
      '&format=json&utf8=1',
    );
    final res = await http.get(uri, headers: _defaultHeaders).timeout(_timeout);
    if (res.statusCode != 200) return [];

    final detailData = jsonDecode(res.body) as Map<String, dynamic>;
    final pages = detailData['query']?['pages'] as Map<String, dynamic>? ?? {};
    final items = <ContentItem>[];

    for (final entry in pages.values) {
      final p = entry as Map<String, dynamic>;
      final title = (p['title'] as String? ?? '').trim();
      String fullUrl = p['fullurl'] as String? ?? '';
      String extract = (p['extract'] as String? ?? '').trim();
      String? thumb = p['thumbnail']?['source'] as String?;
      if (title.isEmpty) continue;

      if (fullUrl.isEmpty) {
        fullUrl = 'https://$lang.wikipedia.org/wiki/${Uri.encodeComponent(title.replaceAll(' ', '_'))}';
      }

      // Fallback to REST summary if extract or thumbnail is missing
      if (extract.isEmpty || thumb == null) {
        try {
          final summaryUri = Uri.parse(
            'https://$lang.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(title)}',
          );
          final sumRes = await http
              .get(summaryUri, headers: _defaultHeaders)
              .timeout(const Duration(seconds: 6));
          if (sumRes.statusCode == 200) {
            final sumData = jsonDecode(sumRes.body) as Map<String, dynamic>;
            if (extract.isEmpty) {
              extract = (sumData['extract'] as String? ?? '').trim();
            }
            thumb ??= sumData['thumbnail']?['source'] as String?;
          }
        } catch (_) {}
      }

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
  }

  Future<List<ContentItem>> _fetchOpenLibrary(
    String query, {
    int page = 1,
  }) async {
    final uri = Uri.parse(
      'https://openlibrary.org/search.json'
      '?q=${Uri.encodeQueryComponent(query)}'
      '&limit=5&page=$page',
    );
    final res = await http.get(uri, headers: _defaultHeaders).timeout(_timeout);
    if (res.statusCode != 200) return [];

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final docs = data['docs'] as List<dynamic>? ?? [];
    final items = <ContentItem>[];

    for (final doc in docs) {
      final title = (doc['title'] as String? ?? '').trim();
      final key = (doc['key'] as String? ?? '').trim();
      if (title.isEmpty || key.isEmpty) continue;

      final coverId = doc['cover_i'];
      final thumbUrl = coverId != null
          ? 'https://covers.openlibrary.org/b/id/$coverId-M.jpg'
          : null;

      final authorNames = (doc['author_name'] as List<dynamic>? ?? [])
          .take(3)
          .map((e) => e.toString())
          .join(', ');
      final firstYear = doc['first_publish_year']?.toString();
      final iaList = doc['ia'] as List<dynamic>? ?? [];
      final iaId = iaList.isNotEmpty ? iaList.first.toString() : null;
      final pdfUrl = iaId != null
          ? 'https://archive.org/download/$iaId/$iaId.pdf'
          : null;
      final bookUrl = iaId != null
          ? 'https://archive.org/details/$iaId'
          : 'https://openlibrary.org$key';

      final firstSentenceRaw = doc['first_sentence'];
      String snippet = '';
      if (firstSentenceRaw is List && firstSentenceRaw.isNotEmpty) {
        snippet = firstSentenceRaw.first.toString();
      } else if (firstSentenceRaw is String) {
        snippet = firstSentenceRaw;
      }

      final subjects = (doc['subject'] as List<dynamic>? ?? [])
          .take(5)
          .map((e) => e.toString())
          .join(' · ');

      final body = StringBuffer('## $title\n\n');
      if (snippet.isNotEmpty) body.writeln('$snippet\n');
      if (authorNames.isNotEmpty) body.writeln('**Authors:** $authorNames\n');
      if (firstYear != null) body.writeln('**First Published:** $firstYear\n');
      if (subjects.isNotEmpty) body.writeln('**Subjects:** $subjects\n');
      if (pdfUrl != null) body.writeln('**PDF / Archive:** $bookUrl');

      items.add(ContentItem(
        id: 'ol-${key.replaceAll('/', '_')}',
        title: title,
        url: bookUrl,
        pdfUrl: pdfUrl,
        thumbnailUrl: thumbUrl,
        sourceName: iaId != null ? 'Internet Archive' : 'Open Library',
        type: ContentType.book,
        authors: authorNames.isEmpty ? null : authorNames,
        publishedDate: firstYear,
        contentText: body.toString(),
        keywords: [query],
        createdAt: DateTime.now(),
      ));
    }
    return items;
  }

  Future<List<ContentItem>> _fetchYouTubeVideos(
    String query, {
    required bool isArabic,
  }) async {
    final uri = Uri.parse(
      'https://www.youtube.com/results'
      '?search_query=${Uri.encodeQueryComponent(query)}'
      '&sp=EgIQAQ%253D%253D',
    );
    final res = await http.get(
      uri,
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept-Language': isArabic ? 'ar,en;q=0.9' : 'en-US,en;q=0.9',
      },
    ).timeout(_timeout);
    if (res.statusCode != 200) return [];

    final match =
        RegExp(r'var ytInitialData = (\{.*?\});</script>').firstMatch(res.body);
    if (match == null) return [];

    final data = jsonDecode(match.group(1)!) as Map<String, dynamic>;
    final renderers = <Map<String, dynamic>>[];
    _collectVideoRenderers(data, renderers);

    final items = <ContentItem>[];
    for (final vr in renderers) {
      if (items.length >= 5) break;

      final videoId = (vr['videoId'] as String? ?? '').trim();
      if (videoId.isEmpty) continue;

      final navUrl = vr['navigationEndpoint']?['commandMetadata']
              ?['webCommandMetadata']?['url'] as String? ??
          '';
      if (navUrl.contains('/shorts/')) continue;

      final lengthStr =
          (vr['lengthText']?['simpleText'] as String? ?? '').trim();
      final durationSeconds = _parseYouTubeDurationSeconds(lengthStr);
      // Exclude Shorts / ultra-short clips (< 90 seconds)
      if (durationSeconds == null || durationSeconds < 90) continue;

      final titleRuns = vr['title']?['runs'] as List<dynamic>? ?? [];
      final title = titleRuns.map((r) => r['text'] ?? '').join().trim();
      if (title.isEmpty) continue;

      final ownerRuns = vr['ownerText']?['runs'] as List<dynamic>? ?? [];
      final channel = ownerRuns.map((r) => r['text'] ?? '').join().trim();
      final published =
          (vr['publishedTimeText']?['simpleText'] as String? ?? '').trim();

      final snippetRuns = vr['detailedMetadataSnippets']?[0]?['snippetText']
              ?['runs'] as List<dynamic>? ??
          [];
      final snippet = snippetRuns.map((r) => r['text'] ?? '').join().trim();

      items.add(ContentItem(
        id: 'yt-$videoId',
        title: title,
        url: 'https://www.youtube.com/watch?v=$videoId',
        thumbnailUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
        sourceName: channel.isNotEmpty ? channel : 'YouTube',
        type: ContentType.video,
        publishedDate: published.isNotEmpty ? published : lengthStr,
        contentText: snippet.isNotEmpty
            ? '## $title\n\n$snippet\n\n**Duration:** $lengthStr'
            : '## $title\n\n**Channel:** ${channel.isNotEmpty ? channel : 'YouTube'}\n**Duration:** $lengthStr',
        keywords: [query],
        createdAt: DateTime.now(),
      ));
    }
    return items;
  }

  void _collectVideoRenderers(
    dynamic node,
    List<Map<String, dynamic>> out,
  ) {
    if (out.length >= 20) return;
    if (node is Map<String, dynamic>) {
      if (node.containsKey('videoRenderer') &&
          node['videoRenderer'] is Map<String, dynamic>) {
        out.add(node['videoRenderer'] as Map<String, dynamic>);
      }
      for (final value in node.values) {
        _collectVideoRenderers(value, out);
      }
    } else if (node is List) {
      for (final item in node) {
        _collectVideoRenderers(item, out);
      }
    }
  }

  int? _parseYouTubeDurationSeconds(String text) {
    if (text.isEmpty) return null;
    final parts = text.split(':').map((p) => int.tryParse(p.trim())).toList();
    if (parts.any((p) => p == null)) return null;
    if (parts.length == 2) {
      return parts[0]! * 60 + parts[1]!;
    }
    if (parts.length == 3) {
      return parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
    }
    return null;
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
    final res = await http.get(uri, headers: _defaultHeaders).timeout(_timeout);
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
        abstractRaw != null ? _stripHtml(abstractRaw) : null;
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

  String _stripHtml(String raw) {
    if (raw.isEmpty) return '';
    return raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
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

  List<ContentItem> _interleave(List<List<ContentItem>> lists) {
    final out = <ContentItem>[];
    int maxLen = 0;
    for (final l in lists) {
      if (l.length > maxLen) maxLen = l.length;
    }
    for (int i = 0; i < maxLen; i++) {
      for (final l in lists) {
        if (i < l.length) out.add(l[i]);
      }
    }
    return out;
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

  static final Map<String, WikiFullArticle> _wikiFullCache = {};
  static final Map<String, List<ArticleReference>> _refCache = {};
  static final Map<String, String> _translationCache = {};

  /// Fetches the full Wikipedia article (without exintro=1), inline explanatory images,
  /// and external references, cached in memory per session.
  Future<WikiFullArticle?> fetchWikipediaFullArticle(
    ContentItem item,
  ) async {
    if (!item.id.startsWith('wiki-')) return null;
    if (_wikiFullCache.containsKey(item.id)) {
      return _wikiFullCache[item.id];
    }

    final parts = item.id.split('-');
    final lang = parts.length >= 3 ? parts[1] : 'en';
    final title = item.title;

    try {
      final extractUri = Uri.parse(
        'https://$lang.wikipedia.org/w/api.php'
        '?action=query&titles=${Uri.encodeQueryComponent(title)}'
        '&prop=extracts|extlinks|info&inprop=url'
        '&explaintext=1&redirects=1&ellimit=15&format=json&utf8=1',
      );
      final imagesUri = Uri.parse(
        'https://$lang.wikipedia.org/w/api.php'
        '?action=query&titles=${Uri.encodeQueryComponent(title)}'
        '&generator=images&gimlimit=12'
        '&prop=imageinfo&iiprop=url&iiurlwidth=800&format=json&utf8=1',
      );

      final responses = await Future.wait([
        http.get(extractUri, headers: _defaultHeaders).timeout(_timeout),
        http.get(imagesUri, headers: _defaultHeaders).timeout(_timeout),
      ]);

      String fullExtract = '';
      final references = <ArticleReference>[];
      if (responses[0].statusCode == 200) {
        final data = jsonDecode(responses[0].body) as Map<String, dynamic>;
        final pages = data['query']?['pages'] as Map<String, dynamic>? ?? {};
        for (final entry in pages.values) {
          final p = entry as Map<String, dynamic>;
          fullExtract = (p['extract'] as String? ?? '').trim();
          final extlinks = p['extlinks'] as List<dynamic>? ?? [];
          for (final link in extlinks) {
            final url = (link['*'] as String? ?? link['url'] as String? ?? '').trim();
            if (url.startsWith('http')) {
              final host = Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? url;
              references.add(ArticleReference(title: host, url: url));
            }
          }
          break;
        }
      }

      final images = <String>[];
      if (responses[1].statusCode == 200) {
        final data = jsonDecode(responses[1].body) as Map<String, dynamic>;
        final pages = data['query']?['pages'] as Map<String, dynamic>? ?? {};
        for (final entry in pages.values) {
          final p = entry as Map<String, dynamic>;
          final info = (p['imageinfo'] as List<dynamic>? ?? []);
          if (info.isEmpty) continue;
          final url = (info.first['thumburl'] as String? ??
                  info.first['url'] as String? ??
                  '')
              .trim();
          final lower = url.toLowerCase();
          if (url.isEmpty ||
              lower.endsWith('.svg') ||
              lower.contains('commons-logo') ||
              lower.contains('wikimedia') ||
              lower.contains('ambox') ||
              lower.contains('padlock') ||
              lower.contains('icon')) {
            continue;
          }
          if (url != item.thumbnailUrl) {
            images.add(url);
          }
        }
      }

      final formatted = _formatWikipediaExtract(fullExtract);
      if (formatted.isEmpty && images.isEmpty && references.isEmpty) {
        return null;
      }

      final result = WikiFullArticle(
        formattedMarkdown: formatted,
        images: images.take(6).toList(),
        references: references,
      );
      _wikiFullCache[item.id] = result;
      if (references.isNotEmpty) {
        _refCache[item.id] = references;
      }
      return result;
    } catch (_) {
      return null;
    }
  }

  String _formatWikipediaExtract(String raw) {
    if (raw.isEmpty) return '';
    final lines = raw.split('\n');
    final out = StringBuffer();
    for (final line in lines) {
      final t = line.trim();
      if (t.isEmpty) {
        continue;
      }
      if (t.startsWith('=== ') && t.endsWith(' ===')) {
        final h = t.substring(4, t.length - 4).trim();
        out.writeln('\n### $h\n');
      } else if (t.startsWith('== ') && t.endsWith(' ==')) {
        final h = t.substring(3, t.length - 3).trim();
        // Skip empty trailing "See also" / "References" / "External links" headers if we show our own accordion
        final lower = h.toLowerCase();
        if (lower == 'references' ||
            lower == 'external links' ||
            lower == 'المراجع' ||
            lower == 'وصلات خارجية' ||
            lower == 'انظر أيضًا' ||
            lower == 'انظر أيضاً') {
          break;
        }
        out.writeln('\n## $h\n');
      } else {
        // Subtly highlight years/dates in parentheses
        var formatted = t.replaceAllMapped(
          RegExp(r'\((\d{4}(?:[–-]\d{4})?)\)'),
          (m) => '(**${m.group(1)}**)',
        );
        // Normalize bullet-like lines into Markdown list items
        if (formatted.startsWith('• ') || formatted.startsWith('* ')) {
          formatted = '- ${formatted.substring(2).trim()}';
          out.writeln(formatted);
        } else if (formatted.startsWith('- ')) {
          out.writeln(formatted);
        } else {
          out.writeln('$formatted\n');
        }
      }
    }
    return out.toString().trim();
  }

  /// Fetches references from Wikipedia, OpenAlex (referenced_works), or CrossRef (reference).
  Future<List<ArticleReference>> fetchReferencesForItem(ContentItem item) async {
    if (_refCache.containsKey(item.id)) {
      return _refCache[item.id]!;
    }

    final refs = <ArticleReference>[];
    try {
      if (item.id.startsWith('wiki-')) {
        final full = await fetchWikipediaFullArticle(item);
        if (full != null) refs.addAll(full.references);
      } else if (item.doi != null && item.doi!.isNotEmpty) {
        // Try OpenAlex referenced_works first
        final oaUri = Uri.parse(
          'https://api.openalex.org/works/https://doi.org/${Uri.encodeComponent(item.doi!)}',
        );
        final oaRes =
            await http.get(oaUri, headers: _defaultHeaders).timeout(_timeout);
        if (oaRes.statusCode == 200) {
          final oaData = jsonDecode(oaRes.body) as Map<String, dynamic>;
          final refIds = (oaData['referenced_works'] as List<dynamic>? ?? [])
              .take(10)
              .map((e) => e.toString().split('/').last)
              .where((id) => id.isNotEmpty)
              .toList();
          if (refIds.isNotEmpty) {
            final batchUri = Uri.parse(
              'https://api.openalex.org/works'
              '?filter=openalex_id:${refIds.join('|')}'
              '&select=id,title,doi,primary_location&per-page=10',
            );
            final batchRes = await http
                .get(batchUri, headers: _defaultHeaders)
                .timeout(_timeout);
            if (batchRes.statusCode == 200) {
              final batchData =
                  jsonDecode(batchRes.body) as Map<String, dynamic>;
              final results = batchData['results'] as List<dynamic>? ?? [];
              for (final r in results) {
                final title = (r['title'] as String? ?? '').trim();
                final rawDoi = r['doi'] as String?;
                final doi = rawDoi?.replaceFirst('https://doi.org/', '').trim();
                final url =
                    r['primary_location']?['landing_page_url'] as String? ??
                        (doi != null ? 'https://doi.org/$doi' : null);
                if (title.isNotEmpty) {
                  refs.add(ArticleReference(title: title, url: url, doi: doi));
                }
              }
            }
          }
        }

        // Fallback to CrossRef references if OpenAlex yielded none
        if (refs.isEmpty) {
          final crUri = Uri.parse(
            'https://api.crossref.org/works/${Uri.encodeComponent(item.doi!)}',
          );
          final crRes =
              await http.get(crUri, headers: _defaultHeaders).timeout(_timeout);
          if (crRes.statusCode == 200) {
            final crData = jsonDecode(crRes.body) as Map<String, dynamic>;
            final refList =
                crData['message']?['reference'] as List<dynamic>? ?? [];
            for (final r in refList.take(12)) {
              final doi = (r['DOI'] as String?)?.trim();
              final title = (r['article-title'] as String? ??
                      r['volume-title'] as String? ??
                      r['unstructured'] as String? ??
                      doi ??
                      '')
                  .trim();
              if (title.isEmpty) continue;
              final url = (r['URL'] as String?)?.trim() ??
                  (doi != null && doi.isNotEmpty ? 'https://doi.org/$doi' : null);
              refs.add(ArticleReference(title: title, url: url, doi: doi));
            }
          }
        }
      }
    } catch (_) {}

    _refCache[item.id] = refs;
    return refs;
  }

  /// Fast non-AI translation using Google Translate public endpoint, cached in memory.
  Future<String> translateTextNonAi(
    String cacheKey,
    String text, {
    required String targetLang,
  }) async {
    final fullKey = '$cacheKey::$targetLang';
    if (_translationCache.containsKey(fullKey)) {
      return _translationCache[fullKey]!;
    }

    final clean = text.trim();
    if (clean.isEmpty) return '';

    // Split into ~1400-char chunks at newline boundaries
    final chunks = <String>[];
    final buffer = StringBuffer();
    for (final line in clean.split('\n')) {
      if (buffer.length + line.length + 1 > 1400 && buffer.isNotEmpty) {
        chunks.add(buffer.toString());
        buffer.clear();
      }
      buffer.writeln(line);
    }
    if (buffer.isNotEmpty) {
      chunks.add(buffer.toString());
    }

    final translatedChunks = <String>[];
    for (final chunk in chunks.take(12)) {
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single'
        '?client=gtx&sl=auto&tl=$targetLang&dt=t&q=${Uri.encodeQueryComponent(chunk)}',
      );
      final res = await http.get(uri, headers: _defaultHeaders).timeout(_timeout);
      if (res.statusCode != 200) {
        throw Exception('Translation HTTP ${res.statusCode}');
      }
      final decoded = jsonDecode(res.body) as List<dynamic>;
      final sentences = decoded.first as List<dynamic>;
      final sb = StringBuffer();
      for (final s in sentences) {
        if (s is List && s.isNotEmpty && s.first != null) {
          sb.write(s.first.toString());
        }
      }
      translatedChunks.add(sb.toString());
    }

    final result = translatedChunks.join('\n').trim();
    _translationCache[fullKey] = result;
    return result;
  }
}

class ArticleReference {
  final String title;
  final String? url;
  final String? doi;

  const ArticleReference({
    required this.title,
    this.url,
    this.doi,
  });
}

class WikiFullArticle {
  final String formattedMarkdown;
  final List<String> images;
  final List<ArticleReference> references;

  const WikiFullArticle({
    required this.formattedMarkdown,
    required this.images,
    required this.references,
  });
}
