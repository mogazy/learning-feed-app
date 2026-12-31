import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/diagram_item.dart';

class DiagramService {
  DiagramService._();
  static final DiagramService instance = DiagramService._();

  static const Duration _timeout = Duration(seconds: 9);
  static const Duration _downloadTimeout = Duration(seconds: 25);
  static const Map<String, String> _headers = {
    'User-Agent': 'LAVEXA-Educational-App/1.0 (https://lavexa.app)',
    'Accept': 'application/json',
  };
  static const Map<String, String> _imageHeaders = {
    'User-Agent': 'LAVEXA-Educational-App/1.0 (https://lavexa.app)',
    'Accept': 'image/*,*/*;q=0.8',
  };
  static const MethodChannel _mediaStoreChannel =
      MethodChannel('com.lavexa.app/media_store');

  static const String _likedPrefsKey = 'lavexa_liked_diagrams';
  static const String _savedPrefsKey = 'lavexa_saved_diagrams';
  static const String _downloadedPrefsKey = 'lavexa_downloaded_diagrams';
  static const String _persistedItemsPrefsKey = 'lavexa_persisted_diagrams_v1';

  final Map<bool, List<DiagramSeries>> _seriesCache = {};
  final Set<String> _failedUrls = {};
  final List<String> _likedIds = [];
  final List<String> _savedIds = [];
  final List<String> _downloadedIds = [];
  final Map<String, DiagramItem> _persistedItems = {};
  bool _prefsLoaded = false;

  static const List<({
    String id,
    String query,
    String topicAr,
    String topicEn,
    List<String> conceptsAr,
    List<String> conceptsEn,
  })> _topicCatalog = [
    (
      id: 'wiki-cell-biology',
      query: 'mitochondria cell structure diagram',
      topicAr: 'علم الأحياء الخلوي',
      topicEn: 'Cell Biology',
      conceptsAr: ['الميتوكوندريا', 'غشاء الخلية', 'الفسفرة التأكسدية', 'النواة'],
      conceptsEn: ['ATP Synthase', 'Cristae', 'Phospholipid Bilayer', 'Organelles'],
    ),
    (
      id: 'wiki-chemistry-lab',
      query: 'distillation laboratory apparatus diagram',
      topicAr: 'الكيمياء المخبرية',
      topicEn: 'Lab Chemistry',
      conceptsAr: ['التقطير التجزيئي', 'المكثف الزجاجي', 'نقطة الغليان', 'المعايرة'],
      conceptsEn: ['Fractional Distillation', 'Liebig Condenser', 'Titration', 'Reflux'],
    ),
    (
      id: 'wiki-neuroanatomy',
      query: 'human neuron synapse anatomy diagram',
      topicAr: 'التشريح والأعصاب',
      topicEn: 'Neuroanatomy',
      conceptsAr: ['غمد الميالين', 'المحور العصبي', 'عقد رانفييه', 'المشبك العصبي'],
      conceptsEn: ['Myelin Sheath', 'Axon Terminal', 'Nodes of Ranvier', 'Synapse'],
    ),
    (
      id: 'wiki-optics-physics',
      query: 'electromagnetic spectrum refraction physics diagram',
      topicAr: 'الفيزياء والبصريات',
      topicEn: 'Physics & Optics',
      conceptsAr: ['معامل الانكسار', 'طول الموجة', 'التشتت اللوني', 'قانون سنيل'],
      conceptsEn: ['Refractive Index', 'Wavelength', 'Chromatic Dispersion', "Snell's Law"],
    ),
    (
      id: 'wiki-molecular-bio',
      query: 'DNA replication transcription diagram',
      topicAr: 'البيولوجيا الجزيئية',
      topicEn: 'Molecular Biology',
      conceptsAr: ['إنزيم الهيليكاز', 'بوليميراز DNA', 'النسخ الجيني', 'الريبوسوم'],
      conceptsEn: ['Helicase', 'DNA Polymerase', 'Transcription', 'Ribosome'],
    ),
    (
      id: 'wiki-geology-earth',
      query: 'plate tectonics volcano cross section diagram',
      topicAr: 'علوم الأرض والجيولوجيا',
      topicEn: 'Earth & Geology',
      conceptsAr: ['الصفائح التكتونية', 'الوشاح الأرضي', 'منطقة الاندساس', 'الصهارة'],
      conceptsEn: ['Tectonic Plates', 'Subduction Zone', 'Mantle Convection', 'Lithosphere'],
    ),
    (
      id: 'wiki-microbiology',
      query: 'bacteriophage virus structure diagram',
      topicAr: 'علم الأحياء الدقيقة',
      topicEn: 'Microbiology',
      conceptsAr: ['العاثيات البكتيرية', 'الغلاف البروتيني', 'دورة التحلل', 'البلازميد'],
      conceptsEn: ['Bacteriophage', 'Capsid', 'Lytic Cycle', 'Plasmid'],
    ),
    (
      id: 'wiki-cardiology',
      query: 'human heart circulation anatomy diagram',
      topicAr: 'تشريح القلب والدوران',
      topicEn: 'Cardiovascular Anatomy',
      conceptsAr: ['الشريان الأورطي', 'الصمام التاجي', 'البطين الأيسر', 'الدورة الصغرى'],
      conceptsEn: ['Aorta', 'Mitral Valve', 'Left Ventricle', 'Pulmonary Circuit'],
    ),
  ];

  void markUrlFailed(String url) {
    final clean = url.trim();
    if (clean.isNotEmpty) {
      _failedUrls.add(clean);
    }
  }

  void markDiagramFailed(DiagramItem item) {
    markUrlFailed(item.imageUrl);
    if (item.thumbnailUrl != null) {
      markUrlFailed(item.thumbnailUrl!);
    }
  }

  bool isUrlBlocked(String url) {
    final clean = url.trim();
    return clean.isEmpty || _failedUrls.contains(clean);
  }

  List<DiagramItem> filterValidItems(List<DiagramItem> items) {
    return items
        .where((item) =>
            !isUrlBlocked(item.imageUrl) &&
            (item.thumbnailUrl == null || !isUrlBlocked(item.thumbnailUrl!)))
        .toList();
  }

  List<DiagramSeries> filterValidSeries(List<DiagramSeries> seriesList) {
    return seriesList
        .map((s) => DiagramSeries(
              id: s.id,
              topicTitle: s.topicTitle,
              publisherName: s.publisherName,
              publisherAvatarUrl: s.publisherAvatarUrl,
              items: filterValidItems(s.items),
            ))
        .where((s) => s.items.isNotEmpty)
        .toList();
  }

  Future<void> _ensurePrefs() async {
    if (_prefsLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    _likedIds
      ..clear()
      ..addAll(prefs.getStringList(_likedPrefsKey) ?? const []);
    _savedIds
      ..clear()
      ..addAll(prefs.getStringList(_savedPrefsKey) ?? const []);
    _downloadedIds
      ..clear()
      ..addAll(prefs.getStringList(_downloadedPrefsKey) ?? const []);

    _persistedItems.clear();
    final rawItemsJson = prefs.getString(_persistedItemsPrefsKey);
    if (rawItemsJson != null && rawItemsJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawItemsJson) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          if (entry.value is Map<String, dynamic>) {
            _persistedItems[entry.key] =
                DiagramItem.fromJson(entry.value as Map<String, dynamic>);
          } else if (entry.value is Map) {
            _persistedItems[entry.key] = DiagramItem.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
          }
        }
      } catch (_) {}
    }

    // Backfill any IDs from curated fallback if metadata was not yet stored.
    final allReferencedIds = {..._likedIds, ..._savedIds, ..._downloadedIds};
    if (allReferencedIds.any((id) => !_persistedItems.containsKey(id))) {
      for (final series in _curatedFallbackSeries(isArabic: true)) {
        for (final item in series.items) {
          if (allReferencedIds.contains(item.id)) {
            _persistedItems.putIfAbsent(item.id, () => item);
          }
        }
      }
    }

    _prefsLoaded = true;
  }

  Future<void> _persistAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_likedPrefsKey, _likedIds);
    await prefs.setStringList(_savedPrefsKey, _savedIds);
    await prefs.setStringList(_downloadedPrefsKey, _downloadedIds);

    final keepIds = {..._likedIds, ..._savedIds, ..._downloadedIds};
    _persistedItems.removeWhere((id, _) => !keepIds.contains(id));

    final encoded = <String, dynamic>{
      for (final entry in _persistedItems.entries) entry.key: entry.value.toJson(),
    };
    await prefs.setString(_persistedItemsPrefsKey, jsonEncode(encoded));
  }

  List<DiagramItem> _resolveItemsForIds(List<String> ids) {
    final result = <DiagramItem>[];
    for (final id in ids.reversed) {
      final item = _persistedItems[id];
      if (item != null) {
        result.add(item);
      }
    }
    return result;
  }

  Future<({
    Set<String> liked,
    Set<String> saved,
    Set<String> downloaded,
    List<DiagramItem> likedItems,
    List<DiagramItem> savedItems,
    List<DiagramItem> downloadedItems,
  })> loadPersistedState() async {
    await _ensurePrefs();
    return (
      liked: Set<String>.from(_likedIds),
      saved: Set<String>.from(_savedIds),
      downloaded: Set<String>.from(_downloadedIds),
      likedItems: _resolveItemsForIds(_likedIds),
      savedItems: _resolveItemsForIds(_savedIds),
      downloadedItems: _resolveItemsForIds(_downloadedIds),
    );
  }

  Future<({Set<String> liked, Set<String> saved})> loadUserMarks() async {
    await _ensurePrefs();
    return (
      liked: Set<String>.from(_likedIds),
      saved: Set<String>.from(_savedIds),
    );
  }

  Future<bool> toggleLike(DiagramItem item) async {
    await _ensurePrefs();
    final id = item.id;
    if (_likedIds.contains(id)) {
      _likedIds.remove(id);
    } else {
      _likedIds.add(id);
      _persistedItems[id] = item;
    }
    await _persistAll();
    return _likedIds.contains(id);
  }

  Future<bool> toggleSave(DiagramItem item) async {
    await _ensurePrefs();
    final id = item.id;
    if (_savedIds.contains(id)) {
      _savedIds.remove(id);
    } else {
      _savedIds.add(id);
      _persistedItems[id] = item;
    }
    await _persistAll();
    return _savedIds.contains(id);
  }

  Future<void> markDownloaded(DiagramItem item) async {
    await _ensurePrefs();
    if (!_downloadedIds.contains(item.id)) {
      _downloadedIds.add(item.id);
    }
    _persistedItems[item.id] = item;
    await _persistAll();
  }

  Future<void> clearAllMarks() async {
    await _ensurePrefs();
    _likedIds.clear();
    _savedIds.clear();
    _downloadedIds.clear();
    _persistedItems.clear();
    await _persistAll();
  }

  /// Determines whether an explicit license string permits local device download.
  static bool isLicenseDownloadable(String licenseName) {
    final lower = licenseName.toLowerCase().trim();
    if (lower.isEmpty) return false;
    if (lower.contains('all rights reserved') ||
        lower.contains('fair use') ||
        lower.contains('non-free') ||
        lower.contains('restricted') ||
        lower.contains('copyrighted')) {
      return false;
    }
    return lower.contains('cc0') ||
        lower.contains('cc-by') ||
        lower.contains('cc by') ||
        lower.contains('public domain') ||
        lower.startsWith('pd') ||
        lower.contains('gfdl') ||
        lower.contains('mit') ||
        lower.contains('bsd') ||
        lower.contains('open');
  }

  Future<String?> downloadDiagram(DiagramItem item) async {
    if (!item.allowsDownload) return null;
    final uri = Uri.tryParse(item.imageUrl);
    if (uri == null) return null;

    final res = await http
        .get(uri, headers: _imageHeaders)
        .timeout(_downloadTimeout);
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
      throw Exception('HTTP ${res.statusCode}');
    }

    final safeName = item.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final ext = _inferExtension(item.imageUrl, res.headers['content-type']);
    final fileName = '$safeName$ext';
    final mimeType = _inferMimeType(ext, res.headers['content-type']);

    if (Platform.isAndroid) {
      try {
        final savedPath = await _mediaStoreChannel.invokeMethod<String>(
          'saveImage',
          {
            'bytes': res.bodyBytes,
            'fileName': fileName,
            'mimeType': mimeType,
          },
        );
        if (savedPath != null && savedPath.isNotEmpty) {
          await markDownloaded(item);
          return savedPath;
        }
      } catch (_) {
        // Fall through to app/downloads directory fallback.
      }
    }

    Directory? baseDir;
    try {
      baseDir = await getDownloadsDirectory();
    } catch (_) {}
    baseDir ??= await getApplicationDocumentsDirectory();
    final targetDir = Directory('${baseDir.path}/LAVEXA_Diagrams');
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final file = File('${targetDir.path}/$fileName');
    await file.writeAsBytes(res.bodyBytes, flush: true);
    await markDownloaded(item);
    return file.path;
  }

  String _inferExtension(String url, String? contentType) {
    final ct = (contentType ?? '').toLowerCase();
    if (ct.contains('png')) return '.png';
    if (ct.contains('webp')) return '.webp';
    if (ct.contains('jpeg') || ct.contains('jpg')) return '.jpg';
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    if (path.endsWith('.png')) return '.png';
    if (path.endsWith('.webp')) return '.webp';
    return '.jpg';
  }

  String _inferMimeType(String ext, String? contentType) {
    final ct = (contentType ?? '').split(';').first.trim().toLowerCase();
    if (ct.startsWith('image/')) return ct;
    if (ext == '.png') return 'image/png';
    if (ext == '.webp') return 'image/webp';
    return 'image/jpeg';
  }

  Future<List<DiagramSeries>> fetchDiagramSeries({
    required bool isArabic,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _seriesCache.containsKey(isArabic)) {
      return _seriesCache[isArabic]!
          .map((s) => DiagramSeries(
                id: s.id,
                topicTitle: s.topicTitle,
                publisherName: s.publisherName,
                publisherAvatarUrl: s.publisherAvatarUrl,
                items: filterValidItems(s.items),
              ))
          .where((s) => s.items.isNotEmpty)
          .toList();
    }

    final initialTopics = _topicCatalog.take(3).toList();
    final liveSeries = <DiagramSeries>[];

    try {
      final futures = <Future<DiagramSeries?>>[
        for (final t in initialTopics)
          _fetchWikimediaSeries(
            id: t.id,
            searchQuery: t.query,
            topicTitle: isArabic ? t.topicAr : t.topicEn,
            publisherName: 'Wikimedia Commons · Open Science',
            concepts: isArabic ? t.conceptsAr : t.conceptsEn,
          ).catchError((_) => null),
        if (initialTopics.any((t) => _isSpaceOrAstronomyText(t.query) || _isSpaceOrAstronomyText(t.topicEn)))
          _fetchNasaSeries(
            id: 'nasa-earth-space',
            searchQuery: 'solar system earth atmosphere diagram',
            topicTitle: isArabic ? 'الفضاء وعلوم الأرض' : 'Earth & Space Science',
            publisherName: 'NASA Image Library',
            concepts: isArabic
                ? ['الغلاف المغناطيسي', 'الإشعاع الشمسي', 'المدار الإهليلجي', 'الجاذبية']
                : ['Magnetosphere', 'Solar Irradiance', 'Orbital Mechanics', 'Albedo'],
          ).catchError((_) => null),
      ];

      final results = await Future.wait(futures);
      for (final s in results) {
        if (s != null && s.items.isNotEmpty) {
          liveSeries.add(s);
        }
      }
    } catch (_) {}

    final curated = _curatedFallbackSeries(isArabic: isArabic);
    final byId = <String, DiagramSeries>{};
    for (final s in liveSeries) {
      final valid = filterValidItems(s.items);
      if (valid.isNotEmpty) {
        byId[s.id] = DiagramSeries(
          id: s.id,
          topicTitle: s.topicTitle,
          publisherName: s.publisherName,
          publisherAvatarUrl: s.publisherAvatarUrl,
          items: valid,
        );
      }
    }
    for (final s in curated) {
      final valid = filterValidItems(s.items);
      if (valid.isNotEmpty) {
        byId.putIfAbsent(
          s.id,
          () => DiagramSeries(
            id: s.id,
            topicTitle: s.topicTitle,
            publisherName: s.publisherName,
            publisherAvatarUrl: s.publisherAvatarUrl,
            items: valid,
          ),
        );
      }
    }

    final merged = byId.values.toList();
    _seriesCache[isArabic] = merged;
    return merged;
  }

  /// Fetches additional series for continuous vertical infinite scroll.
  Future<List<DiagramSeries>> fetchMoreSeries({
    required bool isArabic,
    required int page,
  }) async {
    final startIdx = (page * 2) % _topicCatalog.length;
    final offset = (page ~/ (_topicCatalog.length / 2).ceil()) * 8;
    final batch = [
      _topicCatalog[startIdx],
      _topicCatalog[(startIdx + 1) % _topicCatalog.length],
    ];

    final fetched = <DiagramSeries>[];
    try {
      final results = await Future.wait([
        for (final t in batch)
          _fetchWikimediaSeries(
            id: '${t.id}-p$page',
            searchQuery: t.query,
            topicTitle: isArabic ? t.topicAr : t.topicEn,
            publisherName: 'Wikimedia Commons · Open Science',
            concepts: isArabic ? t.conceptsAr : t.conceptsEn,
            offset: offset,
          ).catchError((_) => null),
        if (batch.any((t) => _isSpaceOrAstronomyText(t.query) || _isSpaceOrAstronomyText(t.topicEn)))
          _fetchNasaSeries(
            id: 'nasa-space-p$page',
            searchQuery: page.isEven ? 'galaxy nebula telescope' : 'earth climate atmosphere',
            topicTitle: isArabic ? 'الفضاء وعلوم الأرض' : 'Earth & Space Science',
            publisherName: 'NASA Image Library',
            concepts: isArabic
                ? ['السديم الكوني', 'المجال المغناطيسي', 'الطيف الضوئي', 'الغلاف الجوي']
                : ['Nebula', 'Magnetic Field', 'Optical Spectrum', 'Atmosphere'],
            page: page + 1,
          ).catchError((_) => null),
      ]);

      for (final s in results) {
        if (s != null) {
          final valid = filterValidItems(s.items);
          if (valid.isNotEmpty) {
            fetched.add(DiagramSeries(
              id: s.id,
              topicTitle: s.topicTitle,
              publisherName: s.publisherName,
              publisherAvatarUrl: s.publisherAvatarUrl,
              items: valid,
            ));
          }
        }
      }
    } catch (_) {}

    if (fetched.isNotEmpty) {
      final existing = _seriesCache[isArabic] ?? [];
      final existingIds = existing.map((e) => e.id).toSet();
      _seriesCache[isArabic] = [
        ...existing,
        ...fetched.where((s) => !existingIds.contains(s.id)),
      ];
    }
    return fetched;
  }

  /// Searches diagrams by exact English title, caption/description, and keywords,
  /// combining cached/curated matches with live Wikimedia Commons & NASA results.
  Future<List<DiagramItem>> searchDiagrams(
    String query, {
    required bool isArabic,
    int page = 1,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final terms = q
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final seenIds = <String>{};
    final matches = <DiagramItem>[];

    void addIfValid(DiagramItem item) {
      if (isUrlBlocked(item.imageUrl)) return;
      if (item.thumbnailUrl != null && isUrlBlocked(item.thumbnailUrl!)) return;
      if (seenIds.add(item.id)) {
        matches.add(item);
      }
    }

    if (page <= 1) {
      // 1. Search cached + curated items against title, englishSubject, description, keywords
      final cached = [
        ...?_seriesCache[isArabic],
        ..._curatedFallbackSeries(isArabic: isArabic),
      ];
      for (final series in cached) {
        for (final item in series.items) {
          final haystack = [
            item.title,
            item.englishSubject ?? '',
            item.description ?? '',
            item.topicTitle,
            ...item.relatedConcepts,
          ].join(' ').toLowerCase();
          if (terms.every((t) => haystack.contains(t))) {
            addIfValid(item);
          }
        }
      }
    }

    // 2. Live search Wikimedia Commons & NASA
    try {
      final live = await Future.wait([
        _fetchWikimediaSeries(
          id: 'search-wm-${q.hashCode}-p$page',
          searchQuery: '$q diagram',
          topicTitle: q,
          publisherName: 'Wikimedia Commons',
          concepts: [q, 'Scientific Diagram', 'Educational Reference'],
          offset: (page - 1) * 8,
        ).catchError((_) => null),
        if (_isSpaceOrAstronomyText(q))
          _fetchNasaSeries(
            id: 'search-nasa-${q.hashCode}-p$page',
            searchQuery: q,
            topicTitle: q,
            publisherName: 'NASA Image Library',
            concepts: [q, 'Space Science', 'Imagery'],
            page: page,
          ).catchError((_) => null),
      ]);
      for (final s in live) {
        if (s != null) {
          for (final item in s.items) {
            addIfValid(item);
          }
        }
      }
    } catch (_) {}

    return matches;
  }

  Future<DiagramSeries?> _fetchWikimediaSeries({
    required String id,
    required String searchQuery,
    required String topicTitle,
    required String publisherName,
    required List<String> concepts,
    int offset = 0,
  }) async {
    final uri = Uri.parse(
      'https://commons.wikimedia.org/w/api.php'
      '?action=query'
      '&format=json'
      '&generator=search'
      '&gsrnamespace=6'
      '&gsrsearch=${Uri.encodeQueryComponent(searchQuery)}'
      '&gsrlimit=8'
      '&gsroffset=$offset'
      '&prop=imageinfo'
      '&iiprop=url|extmetadata|mime'
      '&iiurlwidth=960',
    );
    final res = await http.get(uri, headers: _headers).timeout(_timeout);
    if (res.statusCode != 200) return null;

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final pages = data['query']?['pages'] as Map<String, dynamic>? ?? {};
    final items = <DiagramItem>[];

    for (final entry in pages.values) {
      final p = entry as Map<String, dynamic>;
      final infoList = p['imageinfo'] as List<dynamic>? ?? [];
      if (infoList.isEmpty) continue;
      final info = infoList.first as Map<String, dynamic>;
      final mime = (info['mime'] as String? ?? '').toLowerCase();
      if (!mime.startsWith('image/')) continue;

      final displayUrl =
          (info['thumburl'] as String? ?? info['url'] as String? ?? '').trim();
      if (displayUrl.isEmpty || isUrlBlocked(displayUrl)) continue;

      final meta = info['extmetadata'] as Map<String, dynamic>? ?? {};
      final licenseName = _stripHtml(
        meta['LicenseShortName']?['value'] as String? ?? 'CC BY-SA',
      );
      final licenseUrl = (meta['LicenseUrl']?['value'] as String?)?.trim();
      final description = _stripHtml(
        meta['ImageDescription']?['value'] as String? ?? '',
      );
      final rawTitle = (p['title'] as String? ?? '')
          .replaceFirst('File:', '')
          .replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '')
          .replaceAll('_', ' ')
          .trim();

      final cleanTitle = rawTitle.isEmpty ? topicTitle : rawTitle;

      items.add(
        DiagramItem(
          id: 'wm-${p['pageid'] ?? cleanTitle.hashCode}',
          title: cleanTitle,
          imageUrl: displayUrl,
          thumbnailUrl: displayUrl,
          sourceName: publisherName,
          sourceAvatarUrl:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/250px-Commons-logo.svg.png',
          sourceUrl: info['descriptionurl'] as String?,
          topicTitle: topicTitle,
          englishSubject: cleanTitle,
          relatedConcepts: concepts,
          licenseName: licenseName.isEmpty ? 'CC BY-SA' : licenseName,
          licenseUrl: licenseUrl,
          allowsDownload: isLicenseDownloadable(licenseName),
          description: description.isEmpty ? null : description,
        ),
      );
      if (items.length >= 6) break;
    }

    if (items.isEmpty) return null;
    return DiagramSeries(
      id: id,
      topicTitle: topicTitle,
      publisherName: publisherName,
      publisherAvatarUrl: items.first.sourceAvatarUrl,
      items: items,
    );
  }

  bool _isSpaceOrAstronomyText(String text) {
    final lower = text.toLowerCase();
    const spaceTerms = [
      'space', 'astronomy', 'astrophysics', 'nasa', 'planet', 'galaxy',
      'nebula', 'solar', 'cosmos', 'universe', 'telescope', 'orbit',
      'satellite', 'moon', 'mars', 'star', 'exoplanet', 'black hole',
      'فضاء', 'فلك', 'كوكب', 'مجرة', 'شمس', 'قمر', 'تلسكوب', 'كون', 'مريخ', 'نجم',
    ];
    return spaceTerms.any((term) => lower.contains(term));
  }

  Future<DiagramSeries?> _fetchNasaSeries({
    required String id,
    required String searchQuery,
    required String topicTitle,
    required String publisherName,
    required List<String> concepts,
    int page = 1,
  }) async {
    final uri = Uri.parse(
      'https://images-api.nasa.gov/search'
      '?q=${Uri.encodeQueryComponent(searchQuery)}'
      '&media_type=image'
      '&page=$page'
      '&page_size=6',
    );
    final res = await http.get(uri, headers: _headers).timeout(_timeout);
    if (res.statusCode != 200) return null;

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final collection = data['collection']?['items'] as List<dynamic>? ?? [];
    final items = <DiagramItem>[];

    for (final raw in collection) {
      final entry = raw as Map<String, dynamic>;
      final dataList = entry['data'] as List<dynamic>? ?? [];
      final links = entry['links'] as List<dynamic>? ?? [];
      if (dataList.isEmpty || links.isEmpty) continue;

      final meta = dataList.first as Map<String, dynamic>;
      final href = (links.first['href'] as String? ?? '').trim();
      if (href.isEmpty || isUrlBlocked(href)) continue;

      final nasaId = (meta['nasa_id'] as String? ?? href.hashCode.toString()).trim();
      final title = (meta['title'] as String? ?? topicTitle).trim();
      final desc = _stripHtml(meta['description'] as String? ?? '');

      items.add(
        DiagramItem(
          id: 'nasa-$nasaId',
          title: title,
          imageUrl: href,
          thumbnailUrl: href,
          sourceName: publisherName,
          sourceAvatarUrl:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e5/NASA_logo.svg/250px-NASA_logo.svg.png',
          sourceUrl: 'https://images.nasa.gov/details/$nasaId',
          topicTitle: topicTitle,
          englishSubject: title,
          relatedConcepts: concepts,
          licenseName: 'Public Domain (NASA)',
          licenseUrl: 'https://www.nasa.gov/multimedia/guidelines/index.html',
          allowsDownload: true,
          description: desc.isEmpty ? null : desc,
        ),
      );
      if (items.length >= 6) break;
    }

    if (items.isEmpty) return null;
    return DiagramSeries(
      id: id,
      topicTitle: topicTitle,
      publisherName: publisherName,
      publisherAvatarUrl: items.first.sourceAvatarUrl,
      items: items,
    );
  }

  static String _stripHtml(String raw) {
    return raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  List<DiagramSeries> _curatedFallbackSeries({required bool isArabic}) {
    const commonsAvatar =
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/250px-Commons-logo.svg.png';
    return [
      DiagramSeries(
        id: 'curated-cell-bio',
        topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
        publisherName: 'Wikimedia Commons · Biology',
        publisherAvatarUrl: commonsAvatar,
        items: [
          DiagramItem(
            id: 'curated-animal-cell',
            title: isArabic
                ? 'بنية الخلية الحيوانية والعضيات'
                : 'Animal Cell Structure & Organelles',
            englishSubject: 'Animal Cell Organelles',
            imageUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/48/Animal_cell_structure_en.svg/960px-Animal_cell_structure_en.svg.png',
            thumbnailUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/48/Animal_cell_structure_en.svg/500px-Animal_cell_structure_en.svg.png',
            sourceName: 'Wikimedia Commons · Biology',
            sourceAvatarUrl: commonsAvatar,
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:Animal_cell_structure_en.svg',
            topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
            relatedConcepts: isArabic
                ? ['الميتوكوندريا', 'الشبكة الإندوبلازمية', 'جهاز غولجي', 'النواة']
                : ['Mitochondria', 'Endoplasmic Reticulum', 'Golgi Apparatus', 'Ribosomes'],
            licenseName: 'Public Domain',
            allowsDownload: true,
            description: isArabic
                ? 'مخطط تشريحي يوضح العضيات الرئيسية داخل الخلية الحيوانية حقيقية النواة.'
                : 'Annotated diagram illustrating major organelles in a eukaryotic animal cell.',
          ),
          DiagramItem(
            id: 'curated-mitochondrion',
            title: isArabic
                ? 'البنية الدقيقة للميتوكوندريا'
                : 'Mitochondrion Ultrastructure',
            englishSubject: 'Mitochondrion Ultrastructure',
            imageUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0c/Animal_mitochondrion_diagram_en_%28edit%29.svg/960px-Animal_mitochondrion_diagram_en_%28edit%29.svg.png',
            thumbnailUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0c/Animal_mitochondrion_diagram_en_%28edit%29.svg/500px-Animal_mitochondrion_diagram_en_%28edit%29.svg.png',
            sourceName: 'Wikimedia Commons · Biology',
            sourceAvatarUrl: commonsAvatar,
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:Animal_mitochondrion_diagram_en_(edit).svg',
            topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
            relatedConcepts: isArabic
                ? ['الأعراف الميتوكوندرية', 'إنتاج ATP', 'الحشوة', 'سلسلة نقل الإلكترون']
                : ['Cristae', 'ATP Synthase', 'Matrix', 'Electron Transport Chain'],
            licenseName: 'CC BY-SA 4.0',
            allowsDownload: true,
            description: isArabic
                ? 'رسم تفصيلي للغشاء الداخلي والخارجي والأعراف المسؤولة عن إنتاج الطاقة الخلوية.'
                : 'Detailed cross-section of mitochondrial membranes, cristae, and matrix.',
          ),
          DiagramItem(
            id: 'curated-dna-replication',
            title: isArabic
                ? 'شوكة تضاعف الحمض النووي DNA'
                : 'DNA Replication Fork',
            englishSubject: 'DNA Replication Fork',
            imageUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8f/DNA_replication_en.svg/960px-DNA_replication_en.svg.png',
            thumbnailUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8f/DNA_replication_en.svg/500px-DNA_replication_en.svg.png',
            sourceName: 'Wikimedia Commons · Biology',
            sourceAvatarUrl: commonsAvatar,
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:DNA_replication_en.svg',
            topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
            relatedConcepts: isArabic
                ? ['إنزيم الهيليكاز', 'بوليميراز DNA', 'شظايا أوكازاكي', 'الشريط القائد']
                : ['Helicase', 'DNA Polymerase', 'Okazaki Fragments', 'Leading Strand'],
            licenseName: 'Public Domain',
            allowsDownload: true,
            description: isArabic
                ? 'آلية فك اللولب المزدوج وبناء الشريطين القائد والمتأخر أثناء تضاعف DNA.'
                : 'Mechanism of DNA unwinding and synthesis along leading and lagging strands.',
          ),
        ],
      ),
      DiagramSeries(
        id: 'curated-anatomy-neuro',
        topicTitle: isArabic ? 'التشريح والأعصاب' : 'Neuroanatomy',
        publisherName: 'NIH · Wikimedia Medical',
        items: [
          DiagramItem(
            id: 'curated-neuron',
            title: isArabic
                ? 'الخلية العصبية والمشبك العصبي'
                : 'Neuron Structure & Synapse',
            englishSubject: 'Neuron Structure',
            imageUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b5/Neuron.svg/960px-Neuron.svg.png',
            thumbnailUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b5/Neuron.svg/500px-Neuron.svg.png',
            sourceName: 'NIH · Wikimedia Medical',
            sourceUrl: 'https://commons.wikimedia.org/wiki/File:Neuron.svg',
            topicTitle: isArabic ? 'التشريح والأعصاب' : 'Neuroanatomy',
            relatedConcepts: isArabic
                ? ['غمد الميالين', 'المحور العصبي', 'عقد رانفييه', 'الزوائد الشجيرية']
                : ['Myelin Sheath', 'Axon Terminal', 'Nodes of Ranvier', 'Dendrites'],
            licenseName: 'CC BY-SA 3.0',
            allowsDownload: true,
            description: isArabic
                ? 'أجزاء الخلية العصبية ودور غمد الميالين في تسريع انتقال السيال العصبي.'
                : 'Anatomy of a multipolar neuron showing dendrites, soma, axon, and myelin.',
          ),
          DiagramItem(
            id: 'curated-heart-diagram',
            title: isArabic
                ? 'الدورة الدموية في القلب البشري'
                : 'Human Heart Chambers & Valves',
            englishSubject: 'Human Heart Anatomy',
            imageUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e5/Diagram_of_the_human_heart_%28cropped%29.svg/960px-Diagram_of_the_human_heart_%28cropped%29.svg.png',
            thumbnailUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e5/Diagram_of_the_human_heart_%28cropped%29.svg/500px-Diagram_of_the_human_heart_%28cropped%29.svg.png',
            sourceName: 'NIH · Wikimedia Medical',
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:Diagram_of_the_human_heart_(cropped).svg',
            topicTitle: isArabic ? 'التشريح والأعصاب' : 'Neuroanatomy',
            relatedConcepts: isArabic
                ? ['الشريان الأورطي', 'الصمام التاجي', 'البطين الأيسر', 'الشريان الرئوي']
                : ['Aorta', 'Mitral Valve', 'Pulmonary Artery', 'Vena Cava'],
            licenseName: 'CC BY-SA 3.0',
            allowsDownload: true,
            description: isArabic
                ? 'مخطط حجرات القلب الأربع والصمامات ومسار الدم المؤكسج وغير المؤكسج.'
                : 'Diagram of cardiac chambers, valves, and oxygenated blood flow.',
          ),
        ],
      ),
      DiagramSeries(
        id: 'curated-physics-optics',
        topicTitle: isArabic ? 'الفيزياء والبصريات' : 'Physics & Optics',
        publisherName: 'Open Science · Physics',
        publisherAvatarUrl: commonsAvatar,
        items: [
          DiagramItem(
            id: 'curated-em-spectrum',
            title: isArabic
                ? 'الطيف الكهرومغناطيسي والأطوال الموجية'
                : 'Electromagnetic Spectrum',
            englishSubject: 'Electromagnetic Spectrum',
            imageUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cf/EM_Spectrum_Properties_edit.svg/960px-EM_Spectrum_Properties_edit.svg.png',
            thumbnailUrl:
                'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cf/EM_Spectrum_Properties_edit.svg/500px-EM_Spectrum_Properties_edit.svg.png',
            sourceName: 'Open Science · Physics',
            sourceAvatarUrl: commonsAvatar,
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:EM_Spectrum_Properties_edit.svg',
            topicTitle: isArabic ? 'الفيزياء والبصريات' : 'Physics & Optics',
            relatedConcepts: isArabic
                ? ['تردد الفوتون', 'الأشعة فوق البنفسجية', 'طول الموجة', 'طيف الضوء المرئي']
                : ['Wavelength', 'Photon Frequency', 'Ionizing Radiation', 'Visible Band'],
            licenseName: 'CC BY-SA 3.0',
            allowsDownload: true,
            description: isArabic
                ? 'توزيع الموجات الكهرومغناطيسية من الراديو إلى أشعة غاما حسب التردد والطاقة.'
                : 'Distribution of electromagnetic waves by wavelength, frequency, and energy.',
          ),
        ],
      ),
    ];
  }
}
