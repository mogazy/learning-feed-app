class AppStrings {
  final bool isArabic;
  const AppStrings(this.isArabic);

  String get appName => 'LAVEXA';
  String get welcomeTitle =>
      isArabic ? 'مرحباً بك في LAVEXA' : 'Welcome to LAVEXA';
  String get welcomeSubtitle => isArabic
      ? 'مساحتك الهادئة للقراءة العميقة والأبحاث الموثوقة، متجددة يومياً.'
      : 'Your calm editorial space for deep reading and daily live research.';
  String get start => isArabic ? 'ابدأ' : 'Start';
  String get chooseLanguage => isArabic ? 'اختر اللغة' : 'Choose Language';
  String get pickInterestsTitle =>
      isArabic ? 'ما الذي يثير فضولك؟' : 'What are you curious about?';
  String get pickInterestsSubtitle => isArabic
      ? 'اختر أو أضف اهتماماتك لبناء موجزك الحي اليومي (يمكنك تعديلها لاحقاً).'
      : 'Select or type interests to build your daily live feed.';
  String get customInterestHint =>
      isArabic ? 'أضف موضوعاً (مثلاً: Neurobiology)' : 'Add a topic (e.g. Neurobiology)';
  String get pickAtLeastOne =>
      isArabic ? 'اختر اهتماماً واحداً على الأقل للمتابعة' : 'Pick at least one interest to continue';

  // Bottom Nav (3 tabs)
  String get home => isArabic ? 'الرئيسية' : 'Home';
  String get categories => isArabic ? 'التصنيفات' : 'Categories';
  String get mySpace => isArabic ? 'مساحتي' : 'My Space';

  // Filters & Types
  String get all => isArabic ? 'الكل' : 'All';
  String get research => isArabic ? 'أبحاث' : 'Research';
  String get articles => isArabic ? 'مقالات' : 'Articles';
  String get books => isArabic ? 'كتب و PDF' : 'Books & PDFs';
  String get videos => isArabic ? 'فيديو' : 'Videos';
  String get badgeResearch => isArabic ? 'بحث علمي' : 'Research Paper';
  String get badgeArticle => isArabic ? 'مقال' : 'Article';
  String get badgeBook => isArabic ? 'PDF / كتاب' : 'PDF / Book';
  String get badgeClips => isArabic ? 'فيديو' : 'Video';
  String get viewed => isArabic ? 'مُشاهد' : 'Viewed';
  String get minRead => isArabic ? 'د قراءة' : 'min read';

  // Offline & Categories
  String get noInternet =>
      isArabic ? 'لا يوجد اتصال بالإنترنت' : 'No internet connection';
  String get retry => isArabic ? 'إعادة المحاولة' : 'Retry';
  String get contentTypesSection =>
      isArabic ? 'حسب نوع المحتوى' : 'Content Types';
  String get topicsSection => isArabic ? 'مواضيع عامة' : 'General Topics';

  // Feed & Actions
  String get loadMore => isArabic ? 'تحميل المزيد' : 'Load more';
  String get loadingFeed => isArabic ? 'جاري جلب أحدث الأبحاث والمقالات...' : 'Fetching fresh papers & articles...';
  String get emptyFeed => isArabic
      ? 'لا توجد نتائج بعد. اسحب للتحديث أو أضف اهتماماتك في الإعدادات.'
      : 'No items yet. Pull to refresh or add interests in Settings.';
  String get like => isArabic ? 'إعجاب' : 'Like';
  String get save => isArabic ? 'حفظ' : 'Save';
  String get saved => isArabic ? 'محفوظ' : 'Saved';
  String get download => isArabic ? 'تنزيل' : 'Download';
  String get downloaded => isArabic ? 'تم التنزيل' : 'Downloaded';
  String get undo => isArabic ? 'تراجع' : 'Undo';
  String get search => isArabic ? 'بحث' : 'Search';
  String get searchHint => isArabic
      ? 'ابحث في OpenAlex و CrossRef وويكيبيديا...'
      : 'Search OpenAlex, CrossRef & Wikipedia...';
  String get localResults => isArabic ? 'النتائج المحلية' : 'Local Results';
  String get liveResults => isArabic ? 'نتائج حية من المصادر' : 'Live Sources';
  String get noResults => isArabic ? 'لم يتم العثور على نتائج مطابقة.' : 'No matching results found.';

  // Reader & AI
  String get copyDoi => isArabic ? 'نسخ DOI' : 'Copy DOI';
  String get doiCopied => isArabic ? 'تم نسخ DOI' : 'DOI copied';
  String get lookupDoi => isArabic ? 'جلب بيانات DOI' : 'Fetch DOI Metadata';
  String get doiFetched => isArabic ? 'تم تحديث بيانات البحث بنجاح' : 'DOI metadata updated';
  String get doiFailed => isArabic ? 'تعذر جلب بيانات DOI، تحقق من الاتصال' : 'Failed to fetch DOI metadata';
  String get visitOriginal => isArabic ? 'زيارة الصفحة الأصلية' : 'Visit Original Page';
  String get openPdf => isArabic ? 'فتح PDF' : 'Open PDF';
  String get askAiTitle => isArabic ? 'اسأل الذكاء الاصطناعي' : 'Ask AI';
  String get askAiHint => isArabic
      ? 'اسأل الذكاء الاصطناعي عن هذا المقال...'
      : 'Ask AI about this article...';
  String get personalNotes => isArabic ? 'ملاحظاتي الشخصية' : 'Personal Notes';
  String get notesHint => isArabic
      ? 'اكتب ملاحظاتك هنا (تُحفظ محلياً)...'
      : 'Write your notes here (saved locally)...';
  String get saveNotes => isArabic ? 'حفظ الملاحظة' : 'Save Note';
  String get notesSaved => isArabic ? 'تم حفظ الملاحظة' : 'Note saved';
  String get summarize => isArabic ? 'تلخيص' : 'Summarize';
  String get explainSimply => isArabic ? 'شرح مبسط' : 'Explain Simply';
  String get aiAssistant => isArabic ? 'المساعد الذكي' : 'AI Assistant';
  String get goToAiAssistant =>
      isArabic ? 'الذهاب للمساعد الذكي' : 'Go to AI Assistant';
  String get missingKeyError => isArabic
      ? 'لم يتم إعداد مفتاح API. أضف مفتاحك في المساعد الذكي.'
      : 'API key is missing. Add your key in AI Assistant.';
  String get invalidKeyError => isArabic
      ? 'مفتاح API غير صالح. يرجى التحقق منه.'
      : 'Invalid API key. Please check it.';
  String get networkQuotaError => isArabic
      ? 'تعذر الاتصال أو تم تجاوز الحصة. حاول لاحقاً.'
      : 'Network or quota error. Please try again later.';
  String get share => isArabic ? 'مشاركة' : 'Share';
  String get openInYouTube =>
      isArabic ? 'فتح في يوتيوب' : 'Open in YouTube';
  String get translate => isArabic ? 'ترجمة' : 'Translate';
  String get showOriginal => isArabic ? 'النص الأصلي' : 'Original';
  String get translating => isArabic ? 'جاري الترجمة...' : 'Translating...';
  String get parallelTranslation =>
      isArabic ? 'ترجمة متوازية' : 'Parallel Translation';
  String get tableOfContents =>
      isArabic ? 'جدول المحتويات' : 'Table of Contents';
  String get suggestedVideos =>
      isArabic ? 'فيديوهات مقترحة' : 'Suggested Videos';
  String get englishInterestsNote => isArabic
      ? 'يفضل أن تكتب الاهتمامات باللغة الإنجليزية'
      : 'It is preferred to write interests in English';
  String get welcomeToLavexa =>
      isArabic ? 'مرحباً بك في LAVEXA' : 'Welcome to LAVEXA';
  String referencesTitle(int count) =>
      isArabic ? 'المصادر والمراجع ($count)' : 'References ($count)';
  String get openInLavexa =>
      isArabic ? 'فتح داخل LAVEXA' : 'Open in LAVEXA';
  String get openInBrowser =>
      isArabic ? 'فتح في المتصفح' : 'Open in Browser';
  String get exploreMoreTopics =>
      isArabic ? 'استكشف مواضيع مرتبطة' : 'Explore Related Topics';
  String get jumpToPage => isArabic ? 'الانتقال لصفحة' : 'Jump to Page';
  String get pageNumberHint => isArabic ? 'رقم الصفحة' : 'Page number';
  String get go => isArabic ? 'انتقال' : 'Go';
  String get close => isArabic ? 'إغلاق' : 'Close';

  // الصور (Educational Diagrams & Images)
  String get imagesTitle => isArabic ? 'الصور' : 'Images';
  String get diagramRightsNotice => isArabic
      ? 'حقوق الملكية لمصدر الصورة؛ التحميل والاستخدام وفق شروط الترخيص فقط.'
      : 'Copyright belongs to the image source; download and use only under license terms.';
  String get resetZoom => isArabic ? 'إعادة الضبط (1x)' : 'Reset Zoom (1x)';
  String diagramSavedToDevice(String path) =>
      isArabic ? 'تم تنزيل الصورة: $path' : 'Image downloaded: $path';
  String get diagramDownloadFailed =>
      isArabic ? 'تعذر تنزيل الصورة' : 'Failed to download image';
  String get viewAllImages => isArabic ? 'عرض الكل' : 'View all';

  // My Space Hub & Sub-screens
  String get savedTitle => isArabic ? 'المحفوظات' : 'Saved';
  String get downloadsTitle => isArabic ? 'التنزيلات' : 'Downloads';
  String get likedTitle => isArabic ? 'الإعجابات' : 'Liked';
  String get viewedTitle => isArabic ? 'سجل القراءة' : 'History';
  String get settingsTitle => isArabic ? 'الإعدادات' : 'Settings';
  String get theme => isArabic ? 'المظهر' : 'Theme';
  String get light => isArabic ? 'فاتح' : 'Light';
  String get dark => isArabic ? 'داكن' : 'Dark';
  String get sepia => isArabic ? 'ورقي دافئ' : 'Warm Paper';
  String get font => isArabic ? 'الخط' : 'Font';
  String get textSize => isArabic ? 'حجم النص' : 'Text Size';
  String get textSizePreview => isArabic
      ? 'معاينة حية لحجم خط القراءة في LAVEXA.'
      : 'Live preview of reading text size in LAVEXA.';
  String get language => isArabic ? 'اللغة' : 'Language';
  String get stats => isArabic ? 'إحصائيات القراءة' : 'Reading Stats';
  String get keywords => isArabic ? 'الكلمات المفتاحية والاهتمامات' : 'Keywords & Interests';
  String get addKeyword => isArabic ? 'أضف اهتماماً جديداً' : 'Add new interest';
  String get aiSettings => isArabic ? 'مفاتيح الذكاء الاصطناعي (BYOK)' : 'AI Keys (BYOK)';
  String get confirm => isArabic ? 'تأكيد' : 'Confirm';
  String get backupRestore => isArabic ? 'التخزين والنسخ الاحتياطي' : 'Storage & Backup';
  String get exportJson => isArabic ? 'تصدير JSON' : 'Export JSON';
  String get importJson => isArabic ? 'استيراد JSON' : 'Import JSON';
  String get historyAutoClear => isArabic ? 'مسح السجل تلقائياً' : 'Auto-clear History';
  String get storageAndDelete => isArabic ? 'مسح جميع البيانات' : 'Clear All Data';
  String get deleteConfirmTitle => isArabic ? 'حذف جميع البيانات؟' : 'Delete all data?';
  String get deleteConfirmBody => isArabic
      ? 'سيتم مسح جميع العناصر المحفوظة والتنزيلات والسجل والملخصات المخزنة محلياً.'
      : 'This will erase all saved items, downloads, history, and cached summaries.';
  String get cancel => isArabic ? 'إلغاء' : 'Cancel';
  String get delete => isArabic ? 'حذف' : 'Delete';
  String get legalTitle => isArabic
      ? 'الشروط وإخلاء المسؤولية والخصوصية'
      : 'Terms, Disclaimer & Privacy';
  String get legalSubtitle => isArabic
      ? 'التخزين المحلي، إعلانات AdMob، وحقوق المصادر'
      : 'Local storage, AdMob ads, and source licenses';
  String get privacyPolicyTitle =>
      isArabic ? 'سياسة الخصوصية' : 'Privacy Policy';
  String get privacyPolicyBody => isArabic
      ? 'يتم تخزين بياناتك وتفضيلاتك ومحفوظاتك ومفاتيح API محلياً على جهازك فقط. يستخدم التطبيق خدمة Google AdMob لعرض الإعلانات، والتي قد تعالج بيانات تقنية أساسية وفق سياسات Google.'
      : 'Your data, preferences, saved items, and API keys are stored locally on your device only. The app uses Google AdMob to serve ads, which may process basic technical data in accordance with Google policies.';
  String get termsDisclaimerTitle =>
      isArabic ? 'شروط الاستخدام وإخلاء المسؤولية' : 'Terms & Disclaimer';
  String get termsDisclaimerBody => isArabic
      ? 'هذا التطبيق مخصص للأغراض التعليمية فقط. تحتفظ الرسوم التوضيحية والمصادر الخارجية بملكيتها الأصلية وقواعد ترخيصها (مثل Public Domain وCC BY-SA وغيرها). لا يتحمل التطبيق مسؤولية تعطل الروابط الخارجية أو أي استخدام خارج نطاق التراخيص.'
      : 'This app is for educational purposes only. External diagrams and sources retain their original ownership and license terms (such as Public Domain, CC BY-SA, etc.). The app is not responsible for external link outages or misuse outside license terms.';
}
