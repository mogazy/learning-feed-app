class AppStrings {
  final bool isArabic;
  const AppStrings(this.isArabic);

  String get appName => 'LAVEXA';
  String get welcomeTitle =>
      isArabic ? 'مرحباً بك في LAVEXA' : 'Welcome to LAVEXA';
  String get welcomeSubtitle => isArabic
      ? 'مساحتك الشخصية للتعلم الهادئ والمحتوى الموثوق بدون تشتيت.'
      : 'Your offline-first space for focused learning and curated knowledge.';
  String get start => isArabic ? 'ابدأ' : 'Start';
  String get chooseLanguage => isArabic ? 'اختر اللغة' : 'Choose Language';

  // Bottom Nav (3 tabs only)
  String get home => isArabic ? 'الرئيسية' : 'Home';
  String get categories => isArabic ? 'التصنيفات' : 'Categories';
  String get mySpace => isArabic ? 'مساحتي' : 'My Space';

  // Categories / Filters
  String get all => isArabic ? 'الكل' : 'All';
  String get clips => isArabic ? 'مقاطع' : 'Clips';
  String get research => isArabic ? 'أبحاث' : 'Research';
  String get articles => isArabic ? 'مقالات' : 'Articles';
  String get quickClips => isArabic ? 'مقاطع سريعة' : 'Quick Clips';

  // Badges
  String get badgeResearch => isArabic ? 'بحث (موثوق)' : 'Research (Trusted)';
  String get badgeArticle => isArabic ? 'مقالة (عامة)' : 'Article (General)';
  String get badgeClips => isArabic ? 'مقاطع' : 'Clips';
  String get viewed => isArabic ? 'مُشاهد' : 'Viewed';

  // Actions
  String get like => isArabic ? 'إعجاب' : 'Like';
  String get save => isArabic ? 'حفظ' : 'Save';
  String get saved => isArabic ? 'محفوظ' : 'Saved';
  String get undo => isArabic ? 'تراجع' : 'Undo';
  String get search => isArabic ? 'بحث' : 'Search';
  String get searchHint => isArabic
      ? 'ابحث في المحفوظات أو المصادر الخارجية...'
      : 'Search saved items or external sources...';
  String get localResults => isArabic ? 'النتائج المحلية' : 'Local Results';
  String get externalResults => isArabic ? 'مصادر خارجية (DOI)' : 'External Sources (DOI)';

  // Reader & AI
  String get copyDoi => isArabic ? 'نسخ DOI' : 'Copy DOI';
  String get doiCopied => isArabic ? 'تم نسخ DOI' : 'DOI copied';
  String get lookupDoi => isArabic ? 'جلب بيانات DOI' : 'Lookup DOI';
  String get personalNotes => isArabic ? 'ملاحظاتي الشخصية' : 'Personal Notes';
  String get notesHint => isArabic
      ? 'اكتب ملاحظاتك هنا (تُحفظ محلياً)...'
      : 'Write your notes here (saved locally)...';
  String get saveNotes => isArabic ? 'حفظ الملاحظة' : 'Save Note';
  String get notesSaved => isArabic ? 'تم حفظ الملاحظة' : 'Note saved';
  String get summarize => isArabic ? 'تلخيص' : 'Summarize';
  String get explainSimply => isArabic ? 'شرح مبسط' : 'Explain Simply';
  String get aiAssistant => isArabic ? 'مساعد الذكاء الاصطناعي' : 'AI Assistant';
  String get goToSettings => isArabic ? 'الذهاب للإعدادات' : 'Go to Settings';
  String get missingKeyError => isArabic
      ? 'لم يتم إعداد مفتاح API. أضف مفتاحك في مساحتي.'
      : 'API key is missing. Add your key in My Space.';
  String get invalidKeyError => isArabic
      ? 'مفتاح API غير صالح. يرجى التحقق منه في مساحتي.'
      : 'Invalid API key. Please check it in My Space.';
  String get networkQuotaError => isArabic
      ? 'تعذر الاتصال أو تم تجاوز الحصة. حاول لاحقاً.'
      : 'Network or quota error. Please try again later.';

  // My Space / Settings
  String get theme => isArabic ? 'المظهر' : 'Theme';
  String get light => isArabic ? 'فاتح' : 'Light';
  String get dark => isArabic ? 'داكن' : 'Dark';
  String get sepia => isArabic ? 'ورقي دافئ' : 'Warm Paper';
  String get font => isArabic ? 'الخط' : 'Font';
  String get language => isArabic ? 'اللغة' : 'Language';
  String get stats => isArabic ? 'الإحصائيات' : 'Statistics';
  String get keywords => isArabic ? 'الكلمات المفتاحية' : 'Keywords & Interests';
  String get addKeyword => isArabic ? 'إضافة كلمة' : 'Add Keyword';
  String get aiSettings => isArabic ? 'مفاتيح الذكاء الاصطناعي (BYOK)' : 'AI Keys (BYOK)';
  String get confirm => isArabic ? 'تأكيد' : 'Confirm';
  String get backupRestore => isArabic ? 'النسخ الاحتياطي والاستعادة' : 'Backup & Restore';
  String get exportJson => isArabic ? 'تصدير JSON' : 'Export JSON';
  String get importJson => isArabic ? 'استيراد JSON' : 'Import JSON';
  String get historyAutoClear => isArabic ? 'مسح السجل تلقائياً' : 'Auto-clear History';
  String get storageAndDelete => isArabic ? 'التخزين والحذف' : 'Storage & Delete';
  String get deleteConfirmTitle => isArabic ? 'حذف جميع البيانات؟' : 'Delete all data?';
  String get deleteConfirmBody => isArabic
      ? 'سيتم مسح جميع العناصر المحفوظة والسجل والملخصات المخزنة محلياً.'
      : 'This will erase all saved items, history, and cached summaries.';
  String get cancel => isArabic ? 'إلغاء' : 'Cancel';
  String get delete => isArabic ? 'حذف' : 'Delete';
}
