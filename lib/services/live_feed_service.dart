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
}
