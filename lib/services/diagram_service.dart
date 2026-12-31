import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/diagram_item.dart';

class DiagramService {
  DiagramService._();
  static final DiagramService instance = DiagramService._();

  static const Duration _timeout = Duration(seconds: 9);
  static const Map<String, String> _headers = {
    'User-Agent': 'LAVEXA-Educational-App/1.0 (https://lavexa.app)',
    'Accept': 'application/json',
  };

  static const String _likedPrefsKey = 'lavexa_liked_diagrams';
  static const String _savedPrefsKey = 'lavexa_saved_diagrams';

  final Map<bool, List<DiagramSeries>> _seriesCache = {};
  Set<String> _likedIds = {};
  Set<String> _savedIds = {};
  bool _prefsLoaded = false;

  Future<void> _ensurePrefs() async {
    if (_prefsLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    _likedIds = (prefs.getStringList(_likedPrefsKey) ?? const []).toSet();
    _savedIds = (prefs.getStringList(_savedPrefsKey) ?? const []).toSet();
    _prefsLoaded = true;
  }

  Future<({Set<String> liked, Set<String> saved})> loadUserMarks() async {
    await _ensurePrefs();
    return (liked: Set<String>.from(_likedIds), saved: Set<String>.from(_savedIds));
  }

  Future<bool> toggleLike(String diagramId) async {
    await _ensurePrefs();
    if (_likedIds.contains(diagramId)) {
      _likedIds.remove(diagramId);
    } else {
      _likedIds.add(diagramId);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_likedPrefsKey, _likedIds.toList());
    return _likedIds.contains(diagramId);
  }

  Future<bool> toggleSave(String diagramId) async {
    await _ensurePrefs();
    if (_savedIds.contains(diagramId)) {
      _savedIds.remove(diagramId);
    } else {
      _savedIds.add(diagramId);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_savedPrefsKey, _savedIds.toList());
    return _savedIds.contains(diagramId);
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

    final res = await http.get(uri, headers: _headers).timeout(_timeout);
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
      throw Exception('HTTP ${res.statusCode}');
    }

    Directory? baseDir;
    try {
      baseDir = await getDownloadsDirectory();
    } catch (_) {}
    baseDir ??= await getApplicationDocumentsDirectory();

    final diagramsDir = Directory('${baseDir.path}/LAVEXA_Diagrams');
    if (!await diagramsDir.exists()) {
      await diagramsDir.create(recursive: true);
    }

    final safeName = item.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final ext = _inferExtension(item.imageUrl, res.headers['content-type']);
    final file = File('${diagramsDir.path}/$safeName$ext');
    await file.writeAsBytes(res.bodyBytes, flush: true);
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

  Future<List<DiagramSeries>> fetchDiagramSeries({
    required bool isArabic,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _seriesCache.containsKey(isArabic)) {
      return _seriesCache[isArabic]!;
    }

    final curated = _curatedFallbackSeries(isArabic: isArabic);
    final liveSeries = <DiagramSeries>[];

    try {
      final results = await Future.wait([
        _fetchWikimediaSeries(
          id: 'wiki-cell-biology',
          searchQuery: 'mitochondria cell structure diagram',
          topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
          publisherName: 'Wikimedia Commons · Open Science',
          concepts: isArabic
              ? ['الميتوكوندريا', 'غشاء الخلية', 'الفسفرة التأكسدية', 'النواة']
              : ['ATP Synthase', 'Cristae', 'Phospholipid Bilayer', 'Organelles'],
        ).catchError((_) => null),
        _fetchWikimediaSeries(
          id: 'wiki-chemistry-lab',
          searchQuery: 'distillation laboratory apparatus diagram',
          topicTitle: isArabic ? 'الكيمياء المخبرية' : 'Lab Chemistry',
          publisherName: 'Wikimedia Commons · Lab Diagrams',
          concepts: isArabic
              ? ['التقطير التجزيئي', 'المكثف الزجاجي', 'نقطة الغليان', 'المعايرة']
              : ['Fractional Distillation', 'Liebig Condenser', 'Titration', 'Reflux'],
        ).catchError((_) => null),
        _fetchNasaSeries(
          id: 'nasa-earth-space',
          searchQuery: 'solar system earth atmosphere diagram',
          topicTitle: isArabic ? 'الفضاء وعلوم الأرض' : 'Earth & Space Science',
          publisherName: 'NASA Image & Video Library',
          concepts: isArabic
              ? ['الغلاف المغناطيسي', 'الإشعاع الشمسي', 'المدار الإهليلجي', 'الجاذبية']
              : ['Magnetosphere', 'Solar Irradiance', 'Orbital Mechanics', 'Albedo'],
        ).catchError((_) => null),
      ]);

      for (final s in results) {
        if (s != null && s.items.isNotEmpty) {
          liveSeries.add(s);
        }
      }
    } catch (_) {}

    // Merge live series with curated fallback series so every topic is rich
    final byId = <String, DiagramSeries>{};
    for (final s in liveSeries) {
      byId[s.id] = s;
    }
    for (final s in curated) {
      byId.putIfAbsent(s.id, () => s);
    }

    final merged = byId.values.toList();
    _seriesCache[isArabic] = merged;
    return merged;
  }

  Future<DiagramSeries?> _fetchWikimediaSeries({
    required String id,
    required String searchQuery,
    required String topicTitle,
    required String publisherName,
    required List<String> concepts,
  }) async {
    final uri = Uri.parse(
      'https://commons.wikimedia.org/w/api.php'
      '?action=query'
      '&format=json'
      '&generator=search'
      '&gsrnamespace=6'
      '&gsrsearch=${Uri.encodeQueryComponent(searchQuery)}'
      '&gsrlimit=8'
      '&prop=imageinfo'
      '&iiprop=url|extmetadata|mime'
      '&iiurlwidth=1200',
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
      // Static images/diagrams only (skip video/audio)
      if (!mime.startsWith('image/')) continue;

      final displayUrl =
          (info['thumburl'] as String? ?? info['url'] as String? ?? '').trim();
      if (displayUrl.isEmpty) continue;

      final meta = info['extmetadata'] as Map<String, dynamic>? ?? {};
      final licenseName = _stripHtml(
        meta['LicenseShortName']?['value'] as String? ?? 'CC BY-SA',
      );
      final licenseUrl =
          (meta['LicenseUrl']?['value'] as String?)?.trim();
      final description = _stripHtml(
        meta['ImageDescription']?['value'] as String? ?? '',
      );
      final rawTitle = (p['title'] as String? ?? '')
          .replaceFirst('File:', '')
          .replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '')
          .replaceAll('_', ' ')
          .trim();

      items.add(
        DiagramItem(
          id: 'wm-${p['pageid'] ?? rawTitle.hashCode}',
          title: rawTitle.isEmpty ? topicTitle : rawTitle,
          imageUrl: displayUrl,
          thumbnailUrl: displayUrl,
          sourceName: publisherName,
          sourceAvatarUrl:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
          sourceUrl: info['descriptionurl'] as String?,
          topicTitle: topicTitle,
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

  Future<DiagramSeries?> _fetchNasaSeries({
    required String id,
    required String searchQuery,
    required String topicTitle,
    required String publisherName,
    required List<String> concepts,
  }) async {
    final uri = Uri.parse(
      'https://images-api.nasa.gov/search'
      '?q=${Uri.encodeQueryComponent(searchQuery)}'
      '&media_type=image'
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
      if (href.isEmpty) continue;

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
              'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e5/NASA_logo.svg/120px-NASA_logo.svg.png',
          sourceUrl: 'https://images.nasa.gov/details/$nasaId',
          topicTitle: topicTitle,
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
    return [
      DiagramSeries(
        id: 'curated-cell-bio',
        topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
        publisherName: 'OpenStax · Biology',
        publisherAvatarUrl:
            'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
        items: [
          DiagramItem(
            id: 'curated-animal-cell',
            title: isArabic
                ? 'بنية الخلية الحيوانية والعضيات'
                : 'Animal Cell Structure & Organelles',
            imageUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/1/11/Animal_cell_structure_en.svg/1200px-Animal_cell_structure_en.svg.png',
            thumbnailUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/1/11/Animal_cell_structure_en.svg/600px-Animal_cell_structure_en.svg.png',
            sourceName: 'OpenStax · Biology',
            sourceAvatarUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:Animal_cell_structure_en.svg',
            topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
            relatedConcepts: isArabic
                ? ['الميتوكوندريا', 'الشبكة الإندوبلازمية', 'جهاز غولجي', 'النواة']
                : ['Mitochondria', 'Endoplasmic Reticulum', 'Golgi Apparatus', 'Ribosomes'],
            licenseName: 'Public Domain',
            allowsDownload: true,
            description: isArabic
                ? 'مخطط تشريحي يوضح العضيات الرئيسية داخل الخلية الحيوانية.'
                : 'Annotated diagram illustrating major organelles in a eukaryotic animal cell.',
          ),
          DiagramItem(
            id: 'curated-mitochondrion',
            title: isArabic
                ? 'البنية الدقيقة للميتوكوندريا'
                : 'Mitochondrion Ultrastructure',
            imageUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0c/Animal_mitochondrion_diagram_en_%28edit%29.svg/1200px-Animal_mitochondrion_diagram_en_%28edit%29.svg.png',
            thumbnailUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0c/Animal_mitochondrion_diagram_en_%28edit%29.svg/600px-Animal_mitochondrion_diagram_en_%28edit%29.svg.png',
            sourceName: 'OpenStax · Biology',
            sourceAvatarUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:Animal_mitochondrion_diagram_en_(edit).svg',
            topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
            relatedConcepts: isArabic
                ? ['الأعراف الميتوكوندرية', 'إنتاج ATP', 'الحشوة', 'سلسلة نقل الإلكترون']
                : ['Cristae', 'ATP Synthase', 'Matrix', 'Electron Transport Chain'],
            licenseName: 'CC BY-SA 4.0',
            allowsDownload: true,
          ),
          DiagramItem(
            id: 'curated-dna-replication',
            title: isArabic
                ? 'شوكة تضاعف الحمض النووي DNA'
                : 'DNA Replication Fork',
            imageUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8f/DNA_replication_en.svg/1200px-DNA_replication_en.svg.png',
            thumbnailUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8f/DNA_replication_en.svg/600px-DNA_replication_en.svg.png',
            sourceName: 'OpenStax · Biology',
            sourceAvatarUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:DNA_replication_en.svg',
            topicTitle: isArabic ? 'علم الأحياء الخلوي' : 'Cell Biology',
            relatedConcepts: isArabic
                ? ['إنزيم الهيليكاز', 'بوليميراز DNA', 'شظايا أوكازاكي', 'الشريط القائد']
                : ['Helicase', 'DNA Polymerase', 'Okazaki Fragments', 'Leading Strand'],
            licenseName: 'Public Domain',
            allowsDownload: true,
          ),
        ],
      ),
      DiagramSeries(
        id: 'curated-anatomy-neuro',
        topicTitle: isArabic ? 'التشريح والأعصاب' : 'Neuroanatomy',
        publisherName: 'NIH · Wikimedia Medical',
        publisherAvatarUrl:
            'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c8/NIH_Master_Logo_Vertical_2Color.svg/120px-NIH_Master_Logo_Vertical_2Color.svg.png',
        items: [
          DiagramItem(
            id: 'curated-neuron',
            title: isArabic
                ? 'الخلية العصبية والمشبك العصبي'
                : 'Neuron Structure & Synapse',
            imageUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b5/Neuron.svg/1200px-Neuron.svg.png',
            thumbnailUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b5/Neuron.svg/600px-Neuron.svg.png',
            sourceName: 'NIH · Wikimedia Medical',
            sourceAvatarUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c8/NIH_Master_Logo_Vertical_2Color.svg/120px-NIH_Master_Logo_Vertical_2Color.svg.png',
            sourceUrl: 'https://commons.wikimedia.org/wiki/File:Neuron.svg',
            topicTitle: isArabic ? 'التشريح والأعصاب' : 'Neuroanatomy',
            relatedConcepts: isArabic
                ? ['غمد الميالين', 'المحور العصبي', 'عقد رانفييه', 'الزوائد الشجيرية']
                : ['Myelin Sheath', 'Axon Terminal', 'Nodes of Ranvier', 'Dendrites'],
            licenseName: 'CC BY-SA 3.0',
            allowsDownload: true,
          ),
          DiagramItem(
            id: 'curated-heart-diagram',
            title: isArabic
                ? 'الدورة الدموية في القلب البشري'
                : 'Human Heart Chambers & Valves',
            imageUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e5/Diagram_of_the_human_heart_%28cropped%29.svg/1200px-Diagram_of_the_human_heart_%28cropped%29.svg.png',
            thumbnailUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e5/Diagram_of_the_human_heart_%28cropped%29.svg/600px-Diagram_of_the_human_heart_%28cropped%29.svg.png',
            sourceName: 'NIH · Wikimedia Medical',
            sourceAvatarUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c8/NIH_Master_Logo_Vertical_2Color.svg/120px-NIH_Master_Logo_Vertical_2Color.svg.png',
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:Diagram_of_the_human_heart_(cropped).svg',
            topicTitle: isArabic ? 'التشريح والأعصاب' : 'Neuroanatomy',
            relatedConcepts: isArabic
                ? ['الشريان الأورطي', 'الصمام التاجي', 'البطين الأيسر', 'الشريان الرئوي']
                : ['Aorta', 'Mitral Valve', 'Pulmonary Artery', 'Vena Cava'],
            licenseName: 'CC BY-SA 3.0',
            allowsDownload: true,
          ),
        ],
      ),
      DiagramSeries(
        id: 'curated-physics-optics',
        topicTitle: isArabic ? 'الفيزياء والبصريات' : 'Physics & Optics',
        publisherName: 'Open Science · Physics',
        publisherAvatarUrl:
            'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
        items: [
          DiagramItem(
            id: 'curated-em-spectrum',
            title: isArabic
                ? 'الطيف الكهرومغناطيسي والأطوال الموجية'
                : 'Electromagnetic Spectrum',
            imageUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/c/cf/EM_Spectrum_Properties_edit.svg/1200px-EM_Spectrum_Properties_edit.svg.png',
            thumbnailUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/c/cf/EM_Spectrum_Properties_edit.svg/600px-EM_Spectrum_Properties_edit.svg.png',
            sourceName: 'Open Science · Physics',
            sourceAvatarUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:EM_Spectrum_Properties_edit.svg',
            topicTitle: isArabic ? 'الفيزياء والبصريات' : 'Physics & Optics',
            relatedConcepts: isArabic
                ? ['تردد الفوتون', 'الأشعة فوق البنفسجية', 'طول الموجة', 'طيف الضوء المرئي']
                : ['Wavelength', 'Photon Frequency', 'Ionizing Radiation', 'Visible Band'],
            licenseName: 'CC BY-SA 3.0',
            allowsDownload: true,
          ),
          DiagramItem(
            id: 'curated-prism-refraction',
            title: isArabic
                ? 'انكسار الضوء عبر المنشور الزجاجي'
                : 'Optical Dispersion Through a Prism',
            imageUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/f/f5/Light_dispersion_conceptual_waves.gif/1024px-Light_dispersion_conceptual_waves.gif',
            thumbnailUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/f/f5/Light_dispersion_conceptual_waves.gif/512px-Light_dispersion_conceptual_waves.gif',
            sourceName: 'Open Science · Physics',
            sourceAvatarUrl:
                'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/Commons-logo.svg/120px-Commons-logo.svg.png',
            sourceUrl:
                'https://commons.wikimedia.org/wiki/File:Light_dispersion_conceptual_waves.gif',
            topicTitle: isArabic ? 'الفيزياء والبصريات' : 'Physics & Optics',
            relatedConcepts: isArabic
                ? ['معامل الانكسار', 'التشتت اللوني', 'قانون سنيل', 'زاوية الانحراف']
                : ['Refractive Index', 'Chromatic Dispersion', "Snell's Law", 'Phase Velocity'],
            licenseName: 'Public Domain',
            allowsDownload: true,
          ),
        ],
      ),
    ];
  }
}
