import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/content_item.dart';

class DoiMetadata {
  final String doi;
  final String title;
  final String journal;
  final String authors;
  final String? year;
  final String? abstractText;

  const DoiMetadata({
    required this.doi,
    required this.title,
    required this.journal,
    required this.authors,
    this.year,
    this.abstractText,
  });
}

class ExternalSearchService {
  Future<List<ContentItem>> searchCrossRef(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    try {
      final uri = Uri.parse(
        'https://api.crossref.org/works?query=${Uri.encodeQueryComponent(q)}&rows=5',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final items = (data['message']?['items'] as List<dynamic>? ?? []);
      return items.map((raw) {
        final doi = raw['DOI'] as String? ?? '';
        final titles = raw['title'] as List<dynamic>? ?? [];
        final title = titles.isNotEmpty ? titles.first.toString() : 'Untitled Paper';
        final container = raw['container-title'] as List<dynamic>? ?? [];
        final source = container.isNotEmpty ? container.first.toString() : 'CrossRef';
        final abstractText = (raw['abstract'] as String? ?? '')
            .replaceAll(RegExp(r'<[^>]*>'), '')
            .trim();

        return ContentItem(
          id: 'doi-$doi',
          title: title,
          url: 'https://doi.org/$doi',
          sourceName: source,
          type: ContentType.research,
          doi: doi,
          contentText: abstractText.isNotEmpty
              ? '## Abstract\n$abstractText'
              : '## DOI Reference\nDOI: $doi',
          keywords: [q],
          createdAt: DateTime.now(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<DoiMetadata?> fetchByDoi(String doi) async {
    final clean = doi.trim();
    if (clean.isEmpty) return null;
    try {
      final uri = Uri.parse(
        'https://api.crossref.org/works/${Uri.encodeComponent(clean)}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final msg = data['message'] as Map<String, dynamic>?;
      if (msg == null) return null;

      final titles = msg['title'] as List<dynamic>? ?? [];
      final title = titles.isNotEmpty ? titles.first.toString() : clean;
      final container = msg['container-title'] as List<dynamic>? ?? [];
      final journal = container.isNotEmpty ? container.first.toString() : 'CrossRef';
      final authorList = msg['author'] as List<dynamic>? ?? [];
      final authors = authorList
          .take(4)
          .map((a) => '${a['given'] ?? ''} ${a['family'] ?? ''}'.trim())
          .where((s) => s.isNotEmpty)
          .join(', ');
      final issued = msg['issued']?['date-parts'] as List<dynamic>?;
      final year = (issued != null && issued.isNotEmpty && (issued.first as List).isNotEmpty)
          ? issued.first.first.toString()
          : null;
      final abstractRaw = msg['abstract'] as String?;
      final abstractText = abstractRaw
          ?.replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();

      return DoiMetadata(
        doi: clean,
        title: title,
        journal: journal,
        authors: authors.isEmpty ? 'Unknown' : authors,
        year: year,
        abstractText: abstractText,
      );
    } catch (_) {
      return null;
    }
  }
}
