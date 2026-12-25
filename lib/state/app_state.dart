import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_strings.dart';
import '../models/ai_models.dart';
import '../models/content_item.dart';
import '../models/keyword_item.dart';
import '../services/ai_service.dart';
import '../services/database_service.dart';
import '../services/secure_storage_service.dart';
import '../theme/app_theme.dart';

class AppState extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final SecureStorageService _secure = SecureStorageService();
  final AiService _ai = AiService();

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

  int _historyAutoClearDays = 30;
  int get historyAutoClearDays => _historyAutoClearDays;

  AiProvider _activeProvider = AiProvider.gemini;
  AiProvider get activeProvider => _activeProvider;

  int _currentTabIndex = 0;
  int get currentTabIndex => _currentTabIndex;

  List<ContentItem> _items = [];
  List<ContentItem> get items => _items;

  List<KeywordItem> _keywords = [];
  List<KeywordItem> get keywords => _keywords;

  int get savedCount => _items.where((e) => e.isSaved).length;
  int get likedCount => _items.where((e) => e.isLiked).length;
  int get viewedCount => _items.where((e) => e.isViewed).length;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _onboardingComplete = prefs.getBool('onboarding_complete') ?? false;
    _isArabic = prefs.getBool('is_arabic') ?? true;
    final themeIdx = prefs.getInt('theme_mode') ?? 0;
    _themeMode = AppThemeMode.values[themeIdx.clamp(0, 2)];
    final fontIdx = prefs.getInt('font_pair') ?? 0;
    _fontPair = AppFontPair.values[fontIdx.clamp(0, 1)];
    _historyAutoClearDays = prefs.getInt('history_auto_clear_days') ?? 30;
    final providerIdx = prefs.getInt('active_ai_provider') ?? 0;
    _activeProvider = AiProvider.values[providerIdx.clamp(0, 2)];

    await _db.seedInitialDataIfEmpty();
    await _db.clearOldHistory(_historyAutoClearDays);
    await refreshData();

    _initialized = true;
    notifyListeners();
  }

  Future<void> refreshData() async {
    _items = await _db.getAllItems();
    _keywords = await _db.getAllKeywords();
    notifyListeners();
  }

  List<ContentItem> get recommendedFeed {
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

    visible.sort((a, b) {
      double scoreA = 0;
      for (final k in a.keywords) {
        scoreA += weightMap[k.toLowerCase()] ?? 1.0;
      }
      double scoreB = 0;
      for (final k in b.keywords) {
        scoreB += weightMap[k.toLowerCase()] ?? 1.0;
      }
      return scoreB.compareTo(scoreA);
    });
    return visible;
  }

  void setTabIndex(int index) {
    _currentTabIndex = index;
    notifyListeners();
  }

  Future<void> setLanguage(bool arabic) async {
    _isArabic = arabic;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_arabic', arabic);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _onboardingComplete = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    notifyListeners();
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

  Future<void> addCustomItem(ContentItem item) async {
    await _db.upsertItem(item);
    await refreshData();
  }

  Future<void> toggleMuteKeyword(KeywordItem kw) async {
    await _db.upsertKeyword(kw.copyWith(muted: !kw.muted));
    await refreshData();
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
  }

  Future<void> deleteKeyword(int id) async {
    await _db.deleteKeyword(id);
    await refreshData();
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

  Future<void> clearAllData() async {
    await _db.clearAllData();
    await _secure.clearAllKeys();
    await refreshData();
  }
}
