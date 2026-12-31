import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_strings.dart';
import '../models/ai_models.dart';
import '../models/content_item.dart';
import '../models/diagram_item.dart';
import '../models/keyword_item.dart';
import '../services/ai_service.dart';
import '../services/database_service.dart';
import '../services/diagram_service.dart';
import '../services/live_feed_service.dart';
import '../services/secure_storage_service.dart';
import '../theme/app_theme.dart';

class AppState extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final SecureStorageService _secure = SecureStorageService();
  final AiService _ai = AiService();
  final LiveFeedService _liveFeed = LiveFeedService();

  bool _initialized = false;
  bool get initialized => _initialized;

  bool _onboardingComplete = false;
  bool get onboardingComplete => _onboardingComplete;

  bool _isArabic = true;
  bool get isArabic => _isArabic;
  AppStrings get strings => AppStrings(_isArabic);

  AppThemeMode _themeMode = AppThemeMode.light;
  AppThemeMode get themeMode => _themeMode;

  AppFontPair _fontPair = AppFontPair.tajawalInter;
  AppFontPair get fontPair => _fontPair;

  double _textScale = 1.0;
  double get textScale => _textScale;

  int _historyAutoClearDays = 30;
  int get historyAutoClearDays => _historyAutoClearDays;

  AiProvider _activeProvider = AiProvider.gemini;
  AiProvider get activeProvider => _activeProvider;

  int _currentTabIndex = 0;
  int get currentTabIndex => _currentTabIndex;

  SharedPreferences? _prefs;
  Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  List<ContentItem> _items = [];
  List<ContentItem> get items => _items;

  List<ContentItem> _recommendedFeed = [];
  List<ContentItem> get recommendedFeed => _recommendedFeed;

  List<KeywordItem> _keywords = [];
  List<KeywordItem> get keywords => _keywords;

  bool _feedLoading = false;
  bool get feedLoading => _feedLoading;

  bool _loadingMore = false;
  bool get loadingMore => _loadingMore;

  bool _isOffline = false;
  bool get isOffline => _isOffline;

  int _currentPage = 1;

  List<DiagramSeries> _diagramSeries = [];
  bool _diagramsLoading = false;
  List<DiagramItem> _savedDiagrams = [];
  List<DiagramItem> _likedDiagrams = [];
  List<DiagramItem> _downloadedDiagrams = [];
  Set<String> _likedDiagramIds = {};
  Set<String> _savedDiagramIds = {};
  Set<String> _downloadedDiagramIds = {};

  List<DiagramSeries> get diagramSeries =>
      DiagramService.instance.filterValidSeries(_diagramSeries);
  bool get diagramsLoading => _diagramsLoading;

  int get savedCount =>
      _items.where((e) => e.isSaved).length + _savedDiagrams.length;
  int get downloadedCount =>
      _items.where((e) => e.isDownloaded).length + _downloadedDiagrams.length;
  int get likedCount =>
      _items.where((e) => e.isLiked).length + _likedDiagrams.length;
  int get viewedCount => _items.where((e) => e.isViewed).length;

  List<ContentItem> get savedItems =>
      _items.where((e) => e.isSaved).toList();
  List<ContentItem> get downloadedItems =>
      _items.where((e) => e.isDownloaded).toList();
  List<ContentItem> get likedItems =>
      _items.where((e) => e.isLiked).toList();
  List<ContentItem> get viewedItems =>
      _items.where((e) => e.isViewed).toList();

  List<DiagramItem> get savedDiagrams => List.unmodifiable(_savedDiagrams);
  List<DiagramItem> get likedDiagrams => List.unmodifiable(_likedDiagrams);
  List<DiagramItem> get downloadedDiagrams =>
      List.unmodifiable(_downloadedDiagrams);

  bool isDiagramLiked(String id) => _likedDiagramIds.contains(id);
  bool isDiagramSaved(String id) => _savedDiagramIds.contains(id);
  bool isDiagramDownloaded(String id) => _downloadedDiagramIds.contains(id);

  Future<void> init() async {
    final prefs = await _getPrefs();
    _onboardingComplete = prefs.getBool('onboarding_complete') ?? false;
    _isArabic = prefs.getBool('is_arabic') ?? true;
    final themeIdx = prefs.getInt('theme_mode') ?? 0;
    _themeMode = AppThemeMode.values[themeIdx.clamp(0, 2)];
    final fontIdx = prefs.getInt('font_pair') ?? 0;
    _fontPair = AppFontPair.values[fontIdx.clamp(0, 1)];
    _textScale = (prefs.getDouble('text_scale') ?? 1.0).clamp(0.85, 1.40);
    _historyAutoClearDays = prefs.getInt('history_auto_clear_days') ?? 30;
    final providerIdx = prefs.getInt('active_ai_provider') ?? 0;
    _activeProvider = AiProvider.values[providerIdx.clamp(0, 2)];

    await refreshData();

    _initialized = true;
    notifyListeners();

    await Future.wait([
      _db.clearOldHistory(_historyAutoClearDays),
      checkConnectivity(),
      loadDiagrams(),
      if (_onboardingComplete) _autoRefreshIfStale(prefs),
    ]);
  }

  Future<void> checkConnectivity() async {
    final online = await LiveFeedService.hasInternetConnection();
    if (_isOffline == online) {
      _isOffline = !online;
      notifyListeners();
    }
  }

  void reportOffline(bool offline) {
    if (_isOffline != offline) {
      _isOffline = offline;
      notifyListeners();
    }
  }

  Future<void> _autoRefreshIfStale(SharedPreferences prefs) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final lastDate = prefs.getString('last_feed_refresh_date');
    if (lastDate != today || _items.isEmpty) {
      await fetchLiveFeed(refresh: true);
    }
  }

  Future<void> refreshData() async {
    _items = await _db.getAllItems();
    _keywords = await _db.getAllKeywords();
    await _syncDiagramMarks();
    _recommendedFeed = _computeRecommendedFeed();
    notifyListeners();
  }

  Future<void> _syncDiagramMarks() async {
    final state = await DiagramService.instance.loadPersistedState();
    _likedDiagramIds = state.liked;
    _savedDiagramIds = state.saved;
    _downloadedDiagramIds = state.downloaded;
    _likedDiagrams = state.likedItems;
    _savedDiagrams = state.savedItems;
    _downloadedDiagrams = state.downloadedItems;
  }

  Future<bool> toggleDiagramLike(DiagramItem item) async {
    final liked = await DiagramService.instance.toggleLike(item);
    await _syncDiagramMarks();
    notifyListeners();
    return liked;
  }

  Future<bool> toggleDiagramSave(DiagramItem item) async {
    final saved = await DiagramService.instance.toggleSave(item);
    await _syncDiagramMarks();
    notifyListeners();
    return saved;
  }

  Future<void> markDiagramDownloaded(DiagramItem item) async {
    await DiagramService.instance.markDownloaded(item);
    await _syncDiagramMarks();
    notifyListeners();
  }

  Future<void> loadDiagrams({bool forceRefresh = false}) async {
    if (_diagramsLoading && !forceRefresh) return;
    _diagramsLoading = true;
    notifyListeners();
    try {
      final fetched = await DiagramService.instance.fetchDiagramSeries(
        isArabic: _isArabic,
        forceRefresh: forceRefresh,
      );
      _diagramSeries = fetched;
    } finally {
      _diagramsLoading = false;
      notifyListeners();
    }
  }

  void notifyDiagramUrlFailed(DiagramItem item) {
    DiagramService.instance.markDiagramFailed(item);
    notifyListeners();
  }

  Future<void> fetchLiveFeed({
    bool refresh = false,
    bool loadMore = false,
  }) async {
    if (_feedLoading || _loadingMore) return;

    if (loadMore) {
      _loadingMore = true;
      _currentPage += 1;
    } else {
      _feedLoading = true;
      _currentPage = 1;
    }
    notifyListeners();

    try {
      final activeKeywords = _keywords
          .where((k) => !k.muted)
          .map((k) => k.term)
          .toList();

      final fetched = await _liveFeed.fetchLiveFeed(
        queries: activeKeywords,
        isArabic: _isArabic,
        page: _currentPage,
      );

      if (fetched.isNotEmpty) {
        _isOffline = false;
        if (refresh) {
          await _db.clearNonPinnedFeedCache();
        }
        await _db.cacheLiveItems(fetched);

        final prefs = await SharedPreferences.getInstance();
        final today = DateTime.now().toIso8601String().split('T').first;
        await prefs.setString('last_feed_refresh_date', today);

        await refreshData();
      } else if (_liveFeed.lastFetchHadNetworkError) {
        _isOffline = true;
      } else {
        final online = await LiveFeedService.hasInternetConnection();
        _isOffline = !online;
      }
    } finally {
      _feedLoading = false;
      _loadingMore = false;
      notifyListeners();
    }
  }

  List<ContentItem> _computeRecommendedFeed() {
    final mutedTerms = _keywords
        .where((k) => k.muted)
        .map((k) => k.term.toLowerCase())
        .toSet();
    final weightMap = <String, double>{
      for (final k in _keywords) k.term.toLowerCase(): k.weight,
    };

    final visible = _items.where((item) {
      return !item.keywords.any((t) => mutedTerms.contains(t.toLowerCase()));
    }).toList();

    final scores = <String, double>{};
    for (final item in visible) {
      double score = 0;
      for (final k in item.keywords) {
        score += weightMap[k.toLowerCase()] ?? 1.0;
      }
      scores[item.id] = score;
    }

    visible.sort((a, b) {
      final scoreA = scores[a.id] ?? 0;
      final scoreB = scores[b.id] ?? 0;
      if (scoreB != scoreA) return scoreB.compareTo(scoreA);
      return b.createdAt.compareTo(a.createdAt);
    });

    // Interleave content types so the feed mixes articles, papers, books, and videos
    final articles = <ContentItem>[];
    final papers = <ContentItem>[];
    final books = <ContentItem>[];
    final videos = <ContentItem>[];
    for (final item in visible) {
      switch (item.type) {
        case ContentType.article:
          articles.add(item);
          break;
        case ContentType.research:
          papers.add(item);
          break;
        case ContentType.book:
          books.add(item);
          break;
        case ContentType.video:
        case ContentType.short:
          videos.add(item);
          break;
      }
    }

    final buckets = [articles, papers, books, videos]
        .where((b) => b.isNotEmpty)
        .toList();
    final mixed = <ContentItem>[];
    int idx = 0;
    while (mixed.length < visible.length) {
      bool added = false;
      for (final bucket in buckets) {
        if (idx < bucket.length) {
          mixed.add(bucket[idx]);
          added = true;
        }
      }
      if (!added) break;
      idx++;
    }
    return mixed;
  }

  void setTabIndex(int index) {
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    notifyListeners();
  }

  Future<void> setLanguage(bool arabic) async {
    _isArabic = arabic;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_arabic', arabic);
    notifyListeners();
    await loadDiagrams();
  }

  Future<void> completeOnboardingWithInterests(List<String> interests) async {
    for (final term in interests) {
      final clean = term.trim();
      if (clean.isNotEmpty) {
        await _db.upsertKeyword(KeywordItem(term: clean, termAr: clean));
      }
    }
    _onboardingComplete = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    await refreshData();
    await fetchLiveFeed(refresh: true);
  }

  Future<void> cycleTheme() async {
    final next = (_themeMode.index + 1) % AppThemeMode.values.length;
    await setThemeMode(AppThemeMode.values[next]);
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', mode.index);
    notifyListeners();
  }

  Future<void> setFontPair(AppFontPair pair) async {
    _fontPair = pair;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('font_pair', pair.index);
    notifyListeners();
  }

  Future<void> setTextScale(double scale) async {
    _textScale = scale.clamp(0.85, 1.40);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('text_scale', _textScale);
    notifyListeners();
  }

  Future<void> setHistoryAutoClearDays(int days) async {
    _historyAutoClearDays = days;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('history_auto_clear_days', days);
    await _db.clearOldHistory(days);
    await refreshData();
  }

  Future<void> setActiveAiProvider(AiProvider provider) async {
    _activeProvider = provider;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('active_ai_provider', provider.index);
    notifyListeners();
  }

  Future<void> toggleSave(ContentItem item) async {
    final updated = item.copyWith(isSaved: !item.isSaved);
    await _db.upsertItem(updated);
    await refreshData();
  }

  Future<void> toggleDownload(ContentItem item) async {
    final updated = item.copyWith(isDownloaded: !item.isDownloaded);
    await _db.upsertItem(updated);
    await refreshData();
  }

  Future<void> toggleLike(ContentItem item) async {
    final nextLiked = !item.isLiked;
    final updated = item.copyWith(isLiked: nextLiked);
    await _db.upsertItem(updated);
    await _db.adjustKeywordWeights(item.keywords, nextLiked ? 0.25 : -0.25);
    await refreshData();
  }

  Future<void> markViewed(ContentItem item) async {
    final updated = item.copyWith(isViewed: true, viewedAt: DateTime.now());
    await _db.upsertItem(updated);
    await refreshData();
  }

  Future<void> saveNotes(ContentItem item, String notes) async {
    final updated = item.copyWith(notes: notes);
    await _db.upsertItem(updated);
    await refreshData();
  }

  Future<void> updateItemMetadata(ContentItem updated) async {
    await _db.upsertItem(updated);
    await refreshData();
  }

  Future<void> toggleMuteKeyword(KeywordItem kw) async {
    await _db.upsertKeyword(kw.copyWith(muted: !kw.muted));
    await refreshData();
    await fetchLiveFeed(refresh: true);
  }

  Future<void> addKeyword(String term, String termAr) async {
    if (term.trim().isEmpty) return;
    await _db.upsertKeyword(
      KeywordItem(
        term: term.trim(),
        termAr: termAr.trim().isEmpty ? term.trim() : termAr.trim(),
      ),
    );
    await refreshData();
    await fetchLiveFeed(refresh: true);
  }

  Future<void> deleteKeyword(int id) async {
    await _db.deleteKeyword(id);
    await refreshData();
    await fetchLiveFeed(refresh: true);
  }

  Future<String?> getApiKey(AiProvider provider) => _secure.getApiKey(provider);

  Future<String?> getSelectedModel(AiProvider provider) =>
      _secure.getSelectedModel(provider);

  Future<List<String>> validateAndSaveKey(
    AiProvider provider,
    String apiKey,
  ) async {
    final models = await _ai.validateKeyAndFetchModels(provider, apiKey);
    await _secure.saveApiKey(provider, apiKey);
    if (models.isNotEmpty) {
      await _secure.saveSelectedModel(provider, models.first);
    }
    notifyListeners();
    return models;
  }

  Future<void> saveSelectedModel(AiProvider provider, String model) async {
    await _secure.saveSelectedModel(provider, model);
    notifyListeners();
  }

  Future<String> runAiOnItem(ContentItem item, AiAction action) async {
    if (action == AiAction.summarize &&
        item.aiSummary != null &&
        item.aiSummary!.isNotEmpty) {
      return item.aiSummary!;
    }
    if (action == AiAction.explainSimply &&
        item.aiExplanation != null &&
        item.aiExplanation!.isNotEmpty) {
      return item.aiExplanation!;
    }

    final key = await _secure.getApiKey(_activeProvider);
    final model = await _secure.getSelectedModel(_activeProvider);
    final text = item.contentText ?? item.title;

    final result = await _ai.runTextAction(
      provider: _activeProvider,
      apiKey: key,
      model: model,
      action: action,
      text: text,
      isArabic: _isArabic,
    );

    await _db.updateCachedAi(
      item.id,
      summary: action == AiAction.summarize ? result : null,
      explanation: action == AiAction.explainSimply ? result : null,
    );
    await refreshData();
    return result;
  }

  Future<String> askAiAboutItem(ContentItem item, String question) async {
    final key = await _secure.getApiKey(_activeProvider);
    final model = await _secure.getSelectedModel(_activeProvider);
    return _ai.askAboutArticle(
      provider: _activeProvider,
      apiKey: key,
      model: model,
      articleTitle: item.title,
      articleContent: item.contentText ?? item.title,
      question: question,
      isArabic: _isArabic,
    );
  }

  Future<void> clearAllData() async {
    await _db.clearAllData();
    await _secure.clearAllKeys();
    await DiagramService.instance.clearAllMarks();
    await refreshData();
  }
}
