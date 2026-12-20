// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'Flutter Starter';

  @override
  String get loginAppBarTitle => 'تسجيل الدخول';

  @override
  String get loginHeadline => 'مرحبًا بعودتك';

  @override
  String get loginSubtitle => 'سجّل الدخول لتنظيم مساحتك الرقمية.';

  @override
  String get loginUsernameLabel => 'البريد الإلكتروني';

  @override
  String get loginUsernameHint => 'hello@example.com';

  @override
  String get loginPasswordLabel => 'كلمة المرور';

  @override
  String get loginPasswordHint => '••••••••';

  @override
  String get loginShowPassword => 'إظهار كلمة المرور';

  @override
  String get loginHidePassword => 'إخفاء كلمة المرور';

  @override
  String get loginForgotPassword => 'نسيت؟';

  @override
  String get loginSubmit => 'دخول';

  @override
  String get loginDividerLabel => 'أو تابع باستخدام';

  @override
  String get loginGoogle => 'Google';

  @override
  String get loginApple => 'Apple';

  @override
  String get loginRegisterPrompt => 'جديد في Flutter Starter؟ ';

  @override
  String get loginNavigateToRegister => 'إنشاء حساب';

  @override
  String get loginPasswordRecoveryUnavailable =>
      'استعادة كلمة المرور غير مهيأة بعد.';

  @override
  String get loginSocialUnavailable => 'تسجيل الدخول الاجتماعي غير مهيأ بعد.';

  @override
  String get registerAppBarTitle => 'إنشاء حساب';

  @override
  String get registerHeadline => 'انضم إلى Flutter Starter';

  @override
  String get registerSubtitle =>
      'أنشئ حسابًا وابدأ بتنظيم حياتك الرقمية بوضوح وسهولة.';

  @override
  String get registerEmailLabel => 'البريد الإلكتروني';

  @override
  String get registerEmailHint => 'jane@example.com';

  @override
  String get registerInvalidEmail => 'أدخل بريدًا إلكترونيًا صالحًا.';

  @override
  String get registerUsernameLabel => 'اسم المستخدم';

  @override
  String get registerPasswordLabel => 'كلمة المرور';

  @override
  String get registerPasswordHint => '••••••••';

  @override
  String get registerPasswordHelp => 'يجب ألا تقل عن 8 أحرف.';

  @override
  String get registerPasswordMinLengthError =>
      'يجب ألا تقل كلمة المرور عن 8 أحرف.';

  @override
  String get registerShowPassword => 'إظهار كلمة المرور';

  @override
  String get registerHidePassword => 'إخفاء كلمة المرور';

  @override
  String get registerConfirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get registerSubmit => 'إنشاء الحساب';

  @override
  String get registerLoginPrompt => 'لديك حساب بالفعل؟ ';

  @override
  String get registerNavigateToLogin => 'تسجيل الدخول';

  @override
  String get errorPasswordsDoNotMatch => 'كلمتا المرور غير متطابقتين.';

  @override
  String get fieldRequired => 'مطلوب';

  @override
  String get errorInvalidCredentials => 'يرجى إدخال اسم المستخدم وكلمة المرور.';

  @override
  String get errorInvalidInput => 'البيانات غير صالحة.';

  @override
  String get errorUnknown => 'حدث خطأ ما.';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonCreate => 'إنشاء';

  @override
  String get commonDelete => 'حذف';

  @override
  String get commonEdit => 'تعديل';

  @override
  String get commonImageLoadFailed => 'تعذر تحميل الصورة';

  @override
  String get commonLoading => 'جارٍ التحميل…';

  @override
  String get commonRetry => 'إعادة المحاولة';

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonShare => 'مشاركة';

  @override
  String get commonSignOut => 'تسجيل الخروج';

  @override
  String get quickActionsTitle => 'إجراءات سريعة';

  @override
  String get homeAppBarTitle => 'الرئيسية';

  @override
  String get homeWelcomeSubtitle => 'معرفتك المحفوظة، منظمة في مكان واحد';

  @override
  String get homeLoadError =>
      'تعذر تحميل لوحة المعلومات. يرجى المحاولة مجددًا.';

  @override
  String get homeViewAllBookmarks => 'عرض الكل';

  @override
  String get homeNoDescription => 'لا يوجد وصف';

  @override
  String get homeRecentBookmarks => 'الإشارات المرجعية الأخيرة';

  @override
  String get homeNoBookmarks => 'لا توجد إشارات مرجعية بعد. اضغط + للإضافة.';

  @override
  String get homeSearchTitle => 'بحث';

  @override
  String get homeSearchSubtitle =>
      'اعثر فورًا على مقالاتك وأدواتك ومصادر إلهامك المحفوظة.';

  @override
  String get homeSearchHint => 'ابحث في الإشارات المرجعية...';

  @override
  String get homeQuickAdd => 'إضافة رابط';

  @override
  String get homeQuickLibrary => 'المكتبة';

  @override
  String get homeQuickTags => 'الوسوم';

  @override
  String get homeFilterAll => 'الكل';

  @override
  String get homeFilterDesign => 'تصميم';

  @override
  String get homeFilterArticles => 'مقالات';

  @override
  String get homeFilterInspiration => 'إلهام';

  @override
  String get homeFilterTools => 'أدوات';

  @override
  String get homeSuggestedTitle => 'مقترح لك';

  @override
  String get homeFeaturedCollections => 'مجموعات مميزة';

  @override
  String get homeWeeklyDigestTitle => 'الملخص الأسبوعي';

  @override
  String get homeWeeklyDigestEyebrow => 'الأكثر قراءة';

  @override
  String get homeWeeklyDigestHeadline => 'راجع معارفك المحفوظة';

  @override
  String homeWeeklyDigestBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'حفظت $count إشارة مرجعية مؤخرًا. راجع أبرز محتوياتها وواصل القراءة.',
      many:
          'حفظت $count إشارة مرجعية مؤخرًا. راجع أبرز محتوياتها وواصل القراءة.',
      few:
          'حفظت $count إشارات مرجعية مؤخرًا. راجع أبرز محتوياتها وواصل القراءة.',
      two: 'حفظت إشارتين مرجعيتين مؤخرًا. راجع أبرز محتوياتهما وواصل القراءة.',
      one: 'حفظت إشارة مرجعية واحدة مؤخرًا. راجع أبرز محتوياتها وواصل القراءة.',
      zero:
          'لا توجد لديك إشارات مرجعية حديثة. أضف إشارة لتراجع أبرز محتوياتها.',
    );
    return '$_temp0';
  }

  @override
  String get homeReadDigest => 'قراءة الملخص';

  @override
  String get homeNoMatches => 'لا توجد إشارات مرجعية تطابق هذا العرض.';

  @override
  String get homeBookmarkVisualFallback => 'حديث';

  @override
  String get profileAppBarTitle => 'الملف الشخصي';

  @override
  String get profileSettingsSubtitle => 'إعدادات الحساب والتطبيق';

  @override
  String get profileAccountBadge => 'مساحتك الشخصية';

  @override
  String get profileCopyIdTooltip => 'نسخ معرّف الحساب';

  @override
  String get profileSectionAppearance => 'المظهر';

  @override
  String get profileAppearanceSectionSubtitle => 'السمة واللون واللغة';

  @override
  String get profileSectionAccount => 'الحساب';

  @override
  String get profileSectionGeneral => 'عام';

  @override
  String get profileAccountSectionSubtitle => 'خيارات الأمان والخصوصية';

  @override
  String get profileChangePassword => 'تغيير كلمة المرور';

  @override
  String get profileChangePasswordSubtitle =>
      'تحديث بيانات الأمان الخاصة بحسابك';

  @override
  String get profileDeleteAccount => 'حذف الحساب';

  @override
  String get profileDeleteAccountSubtitle => 'إزالة حسابك وبياناتك نهائيًا';

  @override
  String get profileDeleteAccountDialogTitle => 'حذف الحساب؟';

  @override
  String get profileDeleteAccountDialogMessage =>
      'سيؤدي هذا إلى حذف حسابك وجميع بياناته نهائيًا. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String profileDeleteAccountConfirmLabel(String username) {
    return 'اكتب \"$username\" للتأكيد';
  }

  @override
  String get profileDeleteAccountSuccess => 'تم حذف حسابك.';

  @override
  String get profileDeleteAccountError =>
      'تعذر حذف حسابك. يرجى المحاولة مجددًا.';

  @override
  String get changePasswordAppBarTitle => 'تغيير كلمة المرور';

  @override
  String get changePasswordCurrentLabel => 'كلمة المرور الحالية';

  @override
  String get changePasswordNewLabel => 'كلمة المرور الجديدة';

  @override
  String get changePasswordConfirmLabel => 'تأكيد كلمة المرور الجديدة';

  @override
  String get changePasswordSubmit => 'تحديث كلمة المرور';

  @override
  String get changePasswordSuccessMessage => 'تم تحديث كلمة المرور بنجاح.';

  @override
  String get changePasswordMismatchError =>
      'كلمتا المرور الجديدتان غير متطابقتين.';

  @override
  String get profileSectionAbout => 'حول التطبيق';

  @override
  String get profileAboutSectionSubtitle => 'الإصدار وتفاصيل التطبيق';

  @override
  String get profileUserIdCopied => 'تم نسخ معرّف المستخدم';

  @override
  String get profileAppearanceThemeLabel => 'السمة';

  @override
  String get profileAppearanceColorLabel => 'اللون المميز';

  @override
  String get profileThemeSystemDefault => 'إعداد النظام';

  @override
  String get profileThemeLight => 'فاتح';

  @override
  String get profileThemeDark => 'داكن';

  @override
  String profileAppVersionBuild(String version, String buildNumber) {
    return 'الإصدار $version (البنية $buildNumber)';
  }

  @override
  String get profileAppStatus => 'محدّث';

  @override
  String get profileSignOutConfirmMessage => 'هل تريد بالتأكيد تسجيل الخروج؟';

  @override
  String get bookmarksAppBarTitle => 'الإشارات المرجعية';

  @override
  String get bookmarksSearchHint => 'ابحث بالعنوان أو الرابط أو الوسم';

  @override
  String get bookmarksNoMatchesTitle => 'لا توجد نتائج';

  @override
  String get bookmarksNoMatchesMessage => 'لا توجد إشارات مرجعية تطابق بحثك.';

  @override
  String get bookmarksEmptyTitle => 'لا توجد إشارات مرجعية بعد';

  @override
  String get bookmarksEmptyMessage => 'اضغط + لإضافة أول إشارة مرجعية.';

  @override
  String get bookmarksNotYetSynced => 'لم تتم المزامنة بعد';

  @override
  String get bookmarksSyncFailedRetryTooltip =>
      'فشلت المزامنة - اضغط لإعادة المحاولة';

  @override
  String get bookmarksAddTooltip => 'إضافة إشارة مرجعية';

  @override
  String get bookmarksSearchClear => 'مسح البحث';

  @override
  String get bookmarksSortTooltip => 'ترتيب الإشارات المرجعية';

  @override
  String get bookmarksSortMenuLabel => 'قائمة الترتيب';

  @override
  String get bookmarksSortNewest => 'الأحدث أولًا';

  @override
  String get bookmarksSortOldest => 'الأقدم أولًا';

  @override
  String get bookmarksSortTitleAz => 'العنوان (أ–ي)';

  @override
  String get bookmarksTabAll => 'الكل';

  @override
  String get bookmarksTabRecent => 'الأخيرة';

  @override
  String get bookmarksTabCollections => 'المجموعات';

  @override
  String get bookmarksRecentEmptyTitle => 'لا يوجد شيء حديث';

  @override
  String get bookmarksRecentEmptyMessage =>
      'ستظهر هنا الإشارات المرجعية التي تضيفها هذا الأسبوع.';

  @override
  String get bookmarksCollectionsComingSoonTitle => 'المجموعات قريبًا';

  @override
  String get bookmarksCollectionsComingSoonMessage =>
      'ستتمكن في تحديث قادم من تجميع الإشارات المرجعية المرتبطة.';

  @override
  String get bookmarkMoreActions => 'المزيد من الإجراءات';

  @override
  String get bookmarkAppBarTitle => 'تفاصيل الإشارة المرجعية';

  @override
  String get bookmarkSourceLabel => 'المصدر';

  @override
  String get bookmarkVisitWebsite => 'زيارة الموقع';

  @override
  String get bookmarkDetailsLabel => 'التفاصيل';

  @override
  String get bookmarkDateCreatedLabel => 'تاريخ الإنشاء';

  @override
  String get bookmarkLastModifiedLabel => 'آخر تعديل';

  @override
  String get bookmarkMediaLabel => 'الوسائط';

  @override
  String get bookmarkOpenInBrowser => 'فتح في المتصفح';

  @override
  String get bookmarkNotFound => 'لم يتم العثور على الإشارة المرجعية.';

  @override
  String get bookmarkDeleteDialogTitle => 'حذف الإشارة المرجعية؟';

  @override
  String get bookmarkDeleteDialogBody =>
      'لا يمكن التراجع عن هذا الإجراء.\nستُحذف الإشارة المرجعية نهائيًا من مجموعتك.';

  @override
  String bookmarkDeleteDialogMessage(String title) {
    return 'ستُحذف \"$title\".';
  }

  @override
  String get bookmarkOpenUrl => 'فتح الرابط';

  @override
  String get bookmarkAttachedVideo => 'فيديو مرفق';

  @override
  String get bookmarkInvalidUrl => 'الرابط غير صالح';

  @override
  String get bookmarkCouldNotOpenUrl => 'تعذر فتح الرابط';

  @override
  String get bookmarkFormEditTitle => 'تعديل الإشارة المرجعية';

  @override
  String get bookmarkFormNewTitle => 'إشارة مرجعية جديدة';

  @override
  String get bookmarkFormLoadFailed => 'تعذر تحميل الإشارة المرجعية.';

  @override
  String get bookmarkTitleLabel => 'العنوان';

  @override
  String get bookmarkUrlLabel => 'الرابط';

  @override
  String get bookmarkDescriptionLabel => 'الوصف (اختياري)';

  @override
  String get bookmarkTagsLabel => 'الوسوم';

  @override
  String get bookmarkTagsHint => 'قيم، مفصولة، بفواصل';

  @override
  String get bookmarkPreviewLabel => 'إشارة مرجعية';

  @override
  String get bookmarkTitleRequired => 'العنوان مطلوب';

  @override
  String get bookmarkUrlRequired => 'الرابط مطلوب';

  @override
  String get bookmarkUrlInvalid => 'أدخل رابطًا صالحًا (https://…)';

  @override
  String get errorPermissionDenied => 'تم رفض الإذن.';

  @override
  String get errorGalleryPermissionRequired =>
      'يلزم السماح بالوصول إلى معرض الصور لإرفاق الصور.';

  @override
  String get errorCameraPermissionRequired =>
      'يلزم السماح بالوصول إلى الكاميرا لالتقاط الصور.';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navBookmarks => 'المحفوظات';

  @override
  String get navProfile => 'حسابي';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get settingsAppBarTitle => 'الإعدادات';

  @override
  String get bookmarksDetailPlaceholder => 'اختر إشارة مرجعية لعرض تفاصيلها';

  @override
  String bookmarkImageLabel(String title) {
    return 'صورة $title';
  }

  @override
  String get bookmarkAttachedImageLabel => 'صورة مرفقة';

  @override
  String get bookmarkRemoveImageLabel => 'إزالة الصورة';

  @override
  String get navNotifications => 'التنبيهات';

  @override
  String get notificationsAppBarTitle => 'الإشعارات';

  @override
  String get notificationsActivitySection => 'نشاطك';

  @override
  String get notificationsSection => 'الإشعارات';

  @override
  String get notificationsSectionNew => 'جديدة';

  @override
  String get notificationsSectionEarlier => 'سابقة';

  @override
  String get notificationsEmptyTitle => 'لا يوجد شيء هنا بعد';

  @override
  String get notificationsEmptyMessage =>
      'ستظهر إشعاراتك ونشاطاتك الأخيرة هنا.';

  @override
  String get notificationsNoNotifications => 'لا توجد إشعارات بعد.';

  @override
  String get notificationsLoadError =>
      'تعذر تحميل إشعاراتك. اسحب للتحديث أو حاول مجددًا.';

  @override
  String notificationsUnreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count إشعار غير مقروء',
      many: '$count إشعارًا غير مقروء',
      few: '$count إشعارات غير مقروءة',
      two: 'إشعاران غير مقروءين',
      one: 'إشعار واحد غير مقروء',
      zero: 'لا توجد إشعارات غير مقروءة',
    );
    return '$_temp0';
  }

  @override
  String get timeJustNow => 'الآن';

  @override
  String timeMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes دقيقة',
      many: '$minutes دقيقة',
      few: '$minutes دقائق',
      two: 'دقيقتين',
      one: 'دقيقة واحدة',
    );
    return 'قبل $_temp0';
  }

  @override
  String timeHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours ساعة',
      many: '$hours ساعة',
      few: '$hours ساعات',
      two: 'ساعتين',
      one: 'ساعة واحدة',
    );
    return 'قبل $_temp0';
  }

  @override
  String timeDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days يوم',
      many: '$days يومًا',
      few: '$days أيام',
      two: 'يومين',
      one: 'يوم واحد',
    );
    return 'قبل $_temp0';
  }

  @override
  String get collectionsTitle => 'المجموعات';

  @override
  String get collectionsEmptyTitle => 'لا توجد مجموعات بعد';

  @override
  String get collectionsEmptyMessage =>
      'اجمع الإشارات المرجعية المرتبطة في مجموعات.';

  @override
  String get collectionsLoadError =>
      'تعذر تحميل مجموعاتك. اسحب للتحديث أو حاول مجددًا.';

  @override
  String get collectionsCreate => 'مجموعة جديدة';

  @override
  String get collectionsCreateTitle => 'مجموعة جديدة';

  @override
  String get collectionsEditTitle => 'تعديل المجموعة';

  @override
  String get collectionNameLabel => 'الاسم';

  @override
  String get collectionNameHint => 'مثال: إلهام للتصميم';

  @override
  String get collectionNameRequired => 'الاسم مطلوب';

  @override
  String get collectionAppearanceLabel => 'الأيقونة واللون';

  @override
  String get collectionSave => 'حفظ';

  @override
  String get collectionDeleteAction => 'حذف المجموعة';

  @override
  String get collectionDeleteDialogTitle => 'حذف المجموعة؟';

  @override
  String collectionDeleteDialogMessage(String name) {
    return 'ستُحذف \"$name\"، وستبقى إشاراتك المرجعية.';
  }

  @override
  String get collectionNotFound => 'لم يتم العثور على المجموعة.';

  @override
  String collectionItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count إشارة مرجعية',
      many: '$count إشارة مرجعية',
      few: '$count إشارات مرجعية',
      two: 'إشارتان مرجعيتان',
      one: 'إشارة مرجعية واحدة',
      zero: 'لا توجد إشارات مرجعية',
    );
    return '$_temp0';
  }

  @override
  String get collectionAddBookmarks => 'إضافة إشارات مرجعية';

  @override
  String get collectionRemoveBookmark => 'إزالة من المجموعة';

  @override
  String get collectionEmptyBookmarks =>
      'لا توجد إشارات مرجعية في هذه المجموعة بعد.';

  @override
  String get collectionPickerEmpty =>
      'جميع إشاراتك المرجعية موجودة بالفعل في هذه المجموعة.';

  @override
  String collectionPickerAddCount(int count) {
    return 'إضافة $count';
  }

  @override
  String get addToCollectionTitle => 'إضافة إلى مجموعة';

  @override
  String get addToCollectionEmpty => 'لم تنشئ أي مجموعات بعد.';

  @override
  String get homeCreateCollection => 'إنشاء مجموعة';

  @override
  String get bookmarkAttachGallery => 'المعرض';

  @override
  String get bookmarkAttachCamera => 'الكاميرا';

  @override
  String get bookmarkAttachVideo => 'فيديو';

  @override
  String get bookmarkAttachRecord => 'تسجيل';

  @override
  String get bookmarkRemoveVideoLabel => 'إزالة الفيديو';

  @override
  String get videoPlayerPlay => 'تشغيل';

  @override
  String get videoPlayerPause => 'إيقاف مؤقت';

  @override
  String get videoPlayerMute => 'كتم الصوت';

  @override
  String get videoPlayerUnmute => 'إلغاء كتم الصوت';

  @override
  String get videoPlayerFullScreen => 'ملء الشاشة';

  @override
  String get videoPlayerExitFullScreen => 'إنهاء ملء الشاشة';

  @override
  String get videoPlayerPlaybackSpeed => 'سرعة التشغيل';

  @override
  String get videoPlayerLoadFailed => 'تعذر تحميل الفيديو';

  @override
  String get profileAppearanceLanguageLabel => 'اللغة';

  @override
  String get systemSettingsTitle => 'إعدادات النظام';

  @override
  String get systemSettingsSubtitle => 'خصّص تجربة التطبيق';

  @override
  String get systemSettingsOpen => 'فتح إعدادات النظام';

  @override
  String get systemSettingsAppearance => 'المظهر والألوان';

  @override
  String get systemSettingsAppearanceHint => 'اختر المظهر واللون المناسبين لك';

  @override
  String get systemSettingsTypography => 'الخط والقراءة';

  @override
  String get systemSettingsTypographyHint =>
      'غيّر الخط وحجم النص في كامل التطبيق';

  @override
  String get systemSettingsFont => 'نوع الخط';

  @override
  String get systemSettingsFontSystem => 'خط النظام';

  @override
  String get systemSettingsFontSystemHint => 'استخدام الخط الافتراضي للجهاز';

  @override
  String get systemSettingsFontPreview => 'نص عربي و English 123';

  @override
  String get systemSettingsBrowseFonts => 'اضغط لاختيار نوع الخط';

  @override
  String get systemSettingsSuggestedFonts => 'مقترحة';

  @override
  String get systemSettingsFontLibrary => 'اختيار نوع الخط';

  @override
  String get systemSettingsFontLibraryHint =>
      'تُحمّل الأسماء تدريجياً، ولن يُحمّل الخط إلا بعد اختياره';

  @override
  String get systemSettingsFontSearchHint => 'ابحث باسم الخط';

  @override
  String get systemSettingsFontNoResults => 'لم يتم العثور على خط مطابق';

  @override
  String get systemSettingsFontLoadError => 'تعذر تحميل قائمة الخطوط';

  @override
  String get systemSettingsRetry => 'إعادة المحاولة';

  @override
  String get systemSettingsTextSize => 'حجم النص';

  @override
  String get systemSettingsTextCompact => 'صغير';

  @override
  String get systemSettingsTextStandard => 'عادي';

  @override
  String get systemSettingsTextLarge => 'كبير';

  @override
  String get systemSettingsLanguageHint => 'تتغير لغة الواجهة واتجاهها مباشرة';

  @override
  String get systemSettingsLanguageSystemHint => 'اتباع لغة الجهاز تلقائياً';

  @override
  String get systemSettingsPreviewTitle => 'معاينة مباشرة';

  @override
  String get systemSettingsReset => 'إعادة الإعدادات الافتراضية';

  @override
  String get documentCenterTitle => 'مركز المستندات';

  @override
  String get documentCenterSubtitle =>
      'استيراد وتصدير وإنشاء التقارير والطباعة';

  @override
  String get documentCenterTabImport => 'استيراد البيانات';

  @override
  String get documentCenterTabExport => 'تصدير البيانات';

  @override
  String get documentCenterTabReports => 'التقارير والطباعة';

  @override
  String get documentImportSelectFile => 'اختيار ملف';

  @override
  String get documentImportSelectFileHint =>
      'اختر ملف CSV أو XLSX أو JSON للاستيراد';

  @override
  String documentImportFileSelected(String fileName) {
    return 'الملف المختار: $fileName';
  }

  @override
  String documentImportDetectedFormat(String format) {
    return 'الصيغة المكتشفة: $format';
  }

  @override
  String get documentImportSourceColumns => 'أعمدة المصدر';

  @override
  String get documentImportTargetSchema => 'المخطط المستهدف';

  @override
  String get documentImportValidateButton => 'التحقق من البيانات';

  @override
  String get documentImportGuidedWizardButton => 'استيراد متدفق موجّه';

  @override
  String get documentImportStreamingWorkerLabel => 'معالج الاستيراد المتدفق';

  @override
  String get documentImportLegacyWorkerLabel => 'استيراد في الذاكرة';

  @override
  String get documentImportCommitButton => 'تأكيد الاستيراد';

  @override
  String get documentImportPreviewTitle => 'معاينة التحقق';

  @override
  String documentImportValidRows(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'الصفوف الصالحة: $countString';
  }

  @override
  String documentImportInvalidRows(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'الصفوف غير الصالحة: $countString';
  }

  @override
  String documentImportSuccessMessage(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'تم استيراد $countString سجل بنجاح';
  }

  @override
  String documentImportErrorMessage(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'فشل التحقق من الاستيراد بـ $countString أخطاء';
  }

  @override
  String get documentExportDatasetLabel => 'اختيار مجموعة البيانات';

  @override
  String get documentExportFormatLabel => 'صيغة التصدير';

  @override
  String get documentExportColumnsLabel => 'تحديد الأعمدة';

  @override
  String get documentExportNeutralizeFormulas =>
      'الحماية من حقن معادلات جداول البيانات';

  @override
  String get documentExportButton => 'تصدير المستند';

  @override
  String documentExportSuccess(int bytes) {
    final intl.NumberFormat bytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String bytesString = bytesNumberFormat.format(bytes);

    return 'اكتمل التصدير ($bytesString بايت)';
  }

  @override
  String get documentReportsSelectTemplate => 'قالب التقرير';

  @override
  String get documentReportsSales => 'تقرير ملخص المبيعات';

  @override
  String get documentReportsInventory => 'تقرير حركة المخزون';

  @override
  String get documentReportsStatement => 'كشف حساب المورد';

  @override
  String get documentReportsInvoice => 'فاتورة ضريبية تجارية';

  @override
  String get documentReportsGeneral => 'سجل الأنشطة العام';

  @override
  String get documentReportsGeneratePdf => 'إنشاء PDF';

  @override
  String get documentReportsPrintSystem => 'طباعة النظام';

  @override
  String get documentReportsPrintThermal => 'طباعة حرارية (ESC/POS)';

  @override
  String get documentReportsThermalSuccess =>
      'تم إرسال المستند إلى الطابعة الحرارية';

  @override
  String get documentReportsPreviewTitle => 'معاينة التقرير';

  @override
  String get collectionsImportAction => 'استيراد المجموعات';

  @override
  String get bookmarksImportAction => 'استيراد الإشارات المرجعية';

  @override
  String get documentImportDatasetLabel => 'مجموعة البيانات المستهدفة';

  @override
  String get documentImportDuplicatePolicyLabel => 'سياسة التعامل مع التكرار';

  @override
  String get documentImportPolicySkip => 'تخطي المكرر';

  @override
  String get documentImportPolicyUpdate => 'تحديث الموجود';

  @override
  String get documentImportPolicyCreate => 'إنشاء نسخ جديدة';

  @override
  String documentImportCreatedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'تم الإنشاء: $countString';
  }

  @override
  String documentImportUpdatedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'تم التحديث: $countString';
  }

  @override
  String documentImportSkippedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'تم التخطي: $countString';
  }

  @override
  String documentImportFailedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'فشل: $countString';
  }

  @override
  String get documentImportSummaryTitle => 'ملخص نتيجة الاستيراد';

  @override
  String get documentImportCloseButton => 'إغلاق';

  @override
  String get routeNotFoundTitle => 'الصفحة غير موجودة';

  @override
  String routeNotFoundMessage(String location) {
    return 'لا توجد صفحة تطابق $location.';
  }

  @override
  String get routeNotFoundHomeAction => 'الانتقال إلى الرئيسية';

  @override
  String get exitAppTitle => 'هل تريد الخروج؟';

  @override
  String get exitAppMessage => 'اضغط خروج لإغلاق التطبيق.';

  @override
  String get exitAppConfirm => 'خروج';

  @override
  String get documentImportDemoSales => 'المبيعات (تجريبي)';

  @override
  String get documentProgressReading => 'جارٍ قراءة المستند…';

  @override
  String get documentProgressParsing => 'جارٍ تحليل المستند…';

  @override
  String documentProgressValidating(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'جارٍ التحقق من $currentString من $totalString…';
  }

  @override
  String get documentProgressCommitting => 'جارٍ حفظ السجلات المستوردة…';

  @override
  String get documentReportPdfFailure => 'تعذر إنشاء ملف PDF.';

  @override
  String documentThermalSuccessBytes(int bytes) {
    final intl.NumberFormat bytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String bytesString = bytesNumberFormat.format(bytes);

    return 'أُرسل المستند إلى الطابعة الحرارية ($bytesString بايت)';
  }

  @override
  String get documentThermalFailure =>
      'تعذر إرسال المستند إلى الطابعة الحرارية.';

  @override
  String get documentFileReadFailure => 'تعذرت قراءة الملف المحدد.';

  @override
  String get documentImportValidationFailure =>
      'الملف تالف أو غير مدعوم أو لا يطابق مجموعة البيانات المحددة.';

  @override
  String get documentImportCommitFailure =>
      'تعذر حفظ الصفوف المتحقق منها، ولم يُحتفظ باستيراد جزئي.';

  @override
  String get documentExportFailure => 'تعذر تصدير المستند.';

  @override
  String get documentSaveFailure => 'تعذر حفظ الملف المُصدّر.';

  @override
  String get documentImportWizardTitle => 'معالج الاستيراد الإرشادي';

  @override
  String get documentImportGuideTitle => 'دليل الاستيراد وشرح الحقول';

  @override
  String get documentImportHowItWorks => 'كيفية عمل الاستيراد';

  @override
  String get documentImportStep1Title => '١. تجهيز الملف';

  @override
  String get documentImportStep1Desc =>
      'استخدم ملفات CSV أو XLSX أو JSON بترميز UTF-8. الحد الأقصى لحجم الملف هو 10 ميجابايت (حتى 100,000 سجل).';

  @override
  String get documentImportStep2Title => '٢. مطابقة الأعمدة تلقائياً';

  @override
  String get documentImportStep2Desc =>
      'يتعرف النظام تلقائياً على رؤوس الأعمدة المكتوبة بالعربية أو الإنجليزية ويطابقها مع حقول النظام.';

  @override
  String get documentImportStep3Title => '٣. المعاينة وسياسة التكرار';

  @override
  String get documentImportStep3Desc =>
      'عاين عينة من السجلات وتحقق من الحقول الإلزامية وحدد سياسة التعامل مع التكرار (تخطي، تحديث، أو إنشاء جديد).';

  @override
  String get documentImportStep4Title => '٤. استيراد في الخلفية دون تعطيل';

  @override
  String get documentImportStep4Desc =>
      'يتم الاستيراد بسلاسة في الخلفية، ويمكنك مغادرة هذا المعالج أو التنقل بين الصفحات بحرية دون توقف.';

  @override
  String get documentImportSupportedFields => 'الحقول المدعومة ومخطط البيانات';

  @override
  String get documentImportRequiredBadge => 'إلزامي';

  @override
  String get documentImportOptionalBadge => 'اختياري';

  @override
  String get documentImportUniqueBadge => 'فريد';

  @override
  String documentImportFieldType(String type) {
    return 'النوع: $type';
  }

  @override
  String documentImportAliases(String aliases) {
    return 'الرؤوس المقبولة: $aliases';
  }

  @override
  String documentImportExample(String example) {
    return 'مثال: $example';
  }

  @override
  String get documentImportSampleCsvButton => 'نسخ / استعراض نموذج CSV';

  @override
  String get documentImportSampleCsvCopied =>
      'تم نسخ نموذج ملف CSV إلى الحافظة';

  @override
  String get documentImportContinueBackground => 'متابعة في الخلفية';

  @override
  String get documentImportOperationsCenterTitle => 'مركز عمليات الاستيراد';

  @override
  String get documentImportActiveJobs => 'العمليات الجارية';

  @override
  String get documentImportJobHistory => 'سجل العمليات السابقة';

  @override
  String get documentImportNoActiveJobs =>
      'لا توجد عمليات استيراد جارية حالياً.';

  @override
  String get documentImportNoJobHistory => 'لم يتم تسجيل أي عمليات سابقة بعد.';

  @override
  String get documentImportClearHistory => 'مسح السجل';

  @override
  String get documentImportRetryButton => 'إعادة المحاولة';

  @override
  String get documentImportCancelButton => 'إلغاء العملية';

  @override
  String get documentImportStatusPending => 'قيد الانتظار';

  @override
  String get documentImportStatusValidating => 'جاري الفحص';

  @override
  String get documentImportStatusRunning => 'جاري المعالجة';

  @override
  String get documentImportStatusCompleted => 'مكتملة';

  @override
  String get documentImportStatusFailed => 'فشلت';

  @override
  String get documentImportStatusCancelled => 'ملغاة';

  @override
  String get documentImportColumnMappingTitle => 'مطابقة الأعمدة';

  @override
  String get documentImportSourceColumn => 'عمود الملف';

  @override
  String get documentImportTargetColumn => 'حقل النظام';

  @override
  String get documentImportIgnoreColumn => 'تجاهل (عدم الاستيراد)';

  @override
  String documentImportRequiredMissingWarning(String field) {
    return 'تنبيه: الحقل الإلزامي \"$field\" لم تتم مطابقته مع أي عمود.';
  }

  @override
  String documentImportDuplicateTargetWarning(String field) {
    return 'لا يمكن مطابقة الحقل \"$field\" مع أكثر من عمود في الملف.';
  }

  @override
  String documentImportBackgroundNotification(int current, int total) {
    return 'جاري الاستيراد في الخلفية ($current/$total)...';
  }

  @override
  String get documentImportUnmappedColumns =>
      'أعمدة الملف التالية غير مطابقة وسيتم تجاهلها:';

  @override
  String get accountsSwitchTitle => 'الحسابات';

  @override
  String get accountsSwitchAction => 'تبديل الحساب';

  @override
  String get accountsSwitchSubtitle => 'التنقل بين الحسابات المسجلة';

  @override
  String get accountsAddAction => 'إضافة حساب آخر';

  @override
  String get accountsActiveBadge => 'نشط';

  @override
  String get accountsRemoveAction => 'تسجيل الخروج من هذا الحساب';

  @override
  String get appLockTitle => 'قفل التطبيق';

  @override
  String get appLockSubtitle => 'طلب رمز مرور من 4 أرقام لفتح التطبيق';

  @override
  String get appLockEnterPasscode => 'أدخل رمز المرور';

  @override
  String get appLockSetPasscode => 'تعيين رمز مرور من 4 أرقام';

  @override
  String get appLockConfirmPasscode => 'تأكيد رمز المرور';

  @override
  String get appLockCurrentPasscode => 'أدخل رمز المرور الحالي';

  @override
  String get appLockMismatch => 'رمزا المرور غير متطابقين، حاول مجدداً.';

  @override
  String get appLockWrongPasscode => 'رمز المرور غير صحيح، حاول مجدداً.';

  @override
  String appLockLockedOut(int seconds) {
    return 'محاولات كثيرة خاطئة. حاول بعد $seconds ثانية.';
  }

  @override
  String get appLockChangePasscode => 'تغيير رمز المرور';

  @override
  String get appLockAutoLockTitle => 'القفل التلقائي';

  @override
  String get appLockTimeoutImmediate => 'فوراً';

  @override
  String get appLockTimeout1Min => 'بعد دقيقة واحدة';

  @override
  String get appLockTimeout5Min => 'بعد 5 دقائق';

  @override
  String get appLockTimeout15Min => 'بعد 15 دقيقة';

  @override
  String get appLockLockNow => 'قفل الآن';

  @override
  String get appLockBiometricsTitle => 'الفتح بالبصمة / الوجه';

  @override
  String get appLockBiometricsSubtitle =>
      'استخدم البصمة الحيوية لفتح التطبيق بسرعة';

  @override
  String get appLockBiometricsReason => 'تحقق من هويتك لفتح التطبيق';

  @override
  String get appLockEnabledBadge => 'مفعّل';

  @override
  String get appLockDisabledBadge => 'معطّل';

  @override
  String get activationTitle => 'الاشتراك والتفعيل';

  @override
  String get activationSubtitle =>
      'إدارة الباقة، حدود الاستخدام، ومفاتيح التفعيل';

  @override
  String get activationCurrentPlan => 'الباقة الحالية';

  @override
  String get activationPlanFree => 'مجانية';

  @override
  String get activationPlanPro => 'احترافية (Pro)';

  @override
  String get activationPlanEnterprise => 'مؤسسات (Enterprise)';

  @override
  String activationExpiresOn(String date) {
    return 'تنتهي في $date';
  }

  @override
  String get activationLifetime => 'مدى الحياة / بدون انتهاء';

  @override
  String get activationOfflineGrace => 'وضع السماح بدون إنترنت مفعّل';

  @override
  String get activationUsageLimits => 'حدود الاستخدام';

  @override
  String get activationBookmarksQuota => 'الإشارات المرجعية';

  @override
  String get activationCollectionsQuota => 'المجموعات';

  @override
  String get activationDocumentsQuota => 'المستندات';

  @override
  String get activationUnlimited => 'غير محدود';

  @override
  String get activationPaidFeatures => 'الميزات المشمولة';

  @override
  String get activationRedeemTitle => 'التفعيل باستخدام مفتاح رخصة';

  @override
  String get activationRedeemHint => 'أدخل مفتاح التفعيل (مثال: PRO-2026-DEMO)';

  @override
  String get activationRedeemButton => 'تفعيل';

  @override
  String get activationRedeemSuccess => 'تم تفعيل الباقة بنجاح!';

  @override
  String get activationRedeemInvalid =>
      'مفتاح التفعيل غير صالح أو مستخدم مسبقاً.';

  @override
  String get activationUpgradeButton => 'ترقية';

  @override
  String activationQuotaExceeded(int limit) {
    return 'لقد وصلت إلى الحد الأقصى ($limit) في باقتك الحالية. قم بالترقية لإضافة المزيد.';
  }

  @override
  String get activationRefresh => 'تحديث الحالة';

  @override
  String activationMultiAccountLimit(int limit) {
    return 'تسمح الباقة المجانية بحد أقصى $limit حسابات. قم بالترقية لإضافة المزيد.';
  }

  @override
  String get activationDeviceCodeTitle => 'كود الجهاز';

  @override
  String get activationDeviceCodeSubtitle =>
      'أرسل هذا الكود للحصول على رمز تفعيل خاص بهذا الجهاز فقط.';

  @override
  String get activationDeviceCodeCopy => 'نسخ';

  @override
  String get activationDeviceCodeCopied => 'تم نسخ كود الجهاز';

  @override
  String get activationAccountsQuota => 'الحسابات';

  @override
  String get activationFeatureUnlimitedBookmarks => 'إشارات مرجعية غير محدودة';

  @override
  String get activationFeatureUnlimitedCollections => 'مجموعات غير محدودة';

  @override
  String get activationFeatureDocumentExport => 'تصدير المستندات';

  @override
  String get activationFeatureCloudSync => 'المزامنة السحابية';

  @override
  String get activationFeatureMultiAccount => 'تعدد حسابات غير محدود';

  @override
  String get activationPasteButton => 'لصق';

  @override
  String get bookmarksPrintAction => 'طباعة الإشارات المرجعية';

  @override
  String get bookmarksPrintEmpty => 'لا توجد إشارات مرجعية للطباعة';

  @override
  String get barcodeQrScannerTitle => 'مسح الرمز';

  @override
  String get barcodeQrBatchScannerTitle => 'المسح المتعدد';

  @override
  String get barcodeQrScanHint =>
      'وجّه الكاميرا نحو الباركود أو رمز QR داخل الإطار';

  @override
  String get barcodeQrInvalidData =>
      'البيانات غير صالحة لصيغة الباركود المحددة.';

  @override
  String get barcodeQrGeneratorContentLabel => 'المحتوى';

  @override
  String get barcodeQrGeneratorFormatLabel => 'الصيغة';

  @override
  String get barcodeQrGeneratorEmptyHint => 'أدخل المحتوى لتوليد الرمز.';

  @override
  String get barcodeQrCopyAction => 'نسخ';

  @override
  String get barcodeQrSharePngAction => 'مشاركة PNG';

  @override
  String get barcodeQrShareSvgAction => 'مشاركة SVG';

  @override
  String get barcodeQrCameraPermissionTitle => 'مطلوب إذن الكاميرا';

  @override
  String get barcodeQrCameraPermissionMessage =>
      'يرجى السماح بالوصول إلى الكاميرا لمسح الباركود ورموز QR.';

  @override
  String get barcodeQrOpenSettingsAction => 'فتح الإعدادات';

  @override
  String get barcodeQrPickGalleryAction => 'المسح من المعرض';

  @override
  String barcodeQrBatchDoneAction(int count) {
    return 'تم ($count)';
  }

  @override
  String get barcodeQrBatchEmptyHint =>
      'امسح الرموز تباعًا لإضافتها إلى القائمة.';

  @override
  String get barcodeQrScanFieldTooltip => 'مسح باركود أو QR';

  @override
  String get barcodeQrShowQrTooltip => 'عرض رمز QR';

  @override
  String get navWorkspace => 'الخدمات';

  @override
  String get hubAllTab => 'الكل';

  @override
  String get hubSearchHint => 'ابحث في الخدمات...';

  @override
  String get hubHeroTitle => 'مركز الخدمات والأدوات';

  @override
  String get hubHeroSubtitle =>
      'وصول سريع لجميع الميزات والأدوات المفعّلة في التطبيق';

  @override
  String get hubFeaturedLabel => 'أداة متكاملة';

  @override
  String get hubGridViewTooltip => 'عرض كشبكة';

  @override
  String get hubListViewTooltip => 'عرض كقائمة';

  @override
  String get hubEmptyMessage => 'لا توجد ميزات مفعّلة بعد';

  @override
  String get homeQuickDocuments => 'المستندات';

  @override
  String get homeSuggestedLabel => 'عناصر مقترحة';

  @override
  String get homeItemFallbackLabel => 'عنصر';

  @override
  String get homeCategoriesTitle => 'التصنيفات';

  @override
  String get homeActivitySummaryEyebrow => 'ملخص النشاط';

  @override
  String get homeWorkspaceOverviewTitle => 'نظرة عامة على مساحة العمل';

  @override
  String homeWorkspaceOverviewSummary(int totalCount, int recentCount) {
    return 'إجمالي العناصر: $totalCount • العناصر الحديثة: $recentCount';
  }

  @override
  String get homeFilterRecent => 'الحديثة';

  @override
  String get homeFilterFeatured => 'المميزة';

  @override
  String get homeNoItemsYet =>
      'لا توجد عناصر بعد. ابدأ بإضافة محتوى من ميزاتك.';

  @override
  String get homeNoMatchingItems => 'لا توجد نتائج مطابقة.';

  @override
  String get homeRecentItemsTitle => 'أحدث العناصر';

  @override
  String get activationItemsQuota => 'العناصر';

  @override
  String get reportPrintEmpty => 'لا توجد عناصر للطباعة';

  @override
  String get barcodeQrHubTitle => 'الباركود و QR';

  @override
  String get barcodeQrHubSubtitle => 'مسح، إنشاء، تحليل، وملصقات';

  @override
  String get barcodeQrStudioTitle => 'استوديو الباركود و QR';

  @override
  String get barcodeQrTabScan => 'المسح';

  @override
  String get barcodeQrTabGenerate => 'الإنشاء';

  @override
  String get barcodeQrTabInspect => 'المحلل والملصقات';

  @override
  String get barcodeQrTabHistory => 'السجل';

  @override
  String get barcodeQrSingleScan => 'مسح رمز واحد';

  @override
  String get barcodeQrInputFieldLabel => 'حقل إدخال مع مسح فوري';

  @override
  String get barcodeQrInputFieldHint => 'أو امسح رمزاً بالكاميرا';

  @override
  String get barcodeQrRecentScansTitle => 'نتائج المسح الأخيرة';

  @override
  String get barcodeQrRecentScansEmpty =>
      'اضغط على \"مسح رمز واحد\" أو \"مسح متعدد\" لعرض النتائج وتحليلها تلقائياً.';

  @override
  String get barcodeQrAllFormatsLabel => 'جميع الصيغ (13)';

  @override
  String get barcodeQrTemplatesLabel => 'قوالب مهيكلة';

  @override
  String get barcodeQrZatcaSampleLabel => 'فاتورة ZATCA';

  @override
  String get barcodeQrInspectorTitle => 'محلل الحمولات الذكي';

  @override
  String get barcodeQrInspectorPasteLabel => 'الصق أي نص باركود أو QR لتحليله';

  @override
  String get barcodeQrPrintableSheetTitle => 'ورقة ملصقات للطباعة (SVG)';

  @override
  String get barcodeQrCopiedSnack => 'تم النسخ';

  @override
  String get barcodeQrCopiedClipboardSnack => 'تم نسخ المحتوى';

  @override
  String get barcodeQrSearchHistoryHint => 'بحث في السجل...';

  @override
  String get barcodeQrClearHistoryTooltip => 'مسح السجل';

  @override
  String get barcodeQrHistoryEmpty => 'لا توجد عناصر في السجل';

  @override
  String get barcodeQrHistoryScanned => 'مسح';

  @override
  String get barcodeQrHistoryGenerated => 'إنشاء';

  @override
  String barcodeQrInvalidDataForFormat(String format) {
    return 'البيانات غير صالحة لصيغة $format';
  }

  @override
  String get barcodeQrLabelSheetSvgCopied => 'تم نسخ كود SVG لورقة الملصقات';

  @override
  String get barcodeQrColumnsLabel => 'الأعمدة';

  @override
  String get barcodeQrLabelTitleOptional => 'عنوان الملصق (اختياري)';

  @override
  String get barcodeQrLabelDataRequired => 'محتوى الملصق *';

  @override
  String get barcodeQrAddAction => 'إضافة';

  @override
  String get barcodeQrLabelSheetEmpty =>
      'أضف ملصقاً واحداً على الأقل لتجهيز ورقة الطباعة';

  @override
  String get barcodeQrCopySvgAction => 'نسخ SVG';

  @override
  String get barcodeQrShareSvgSheetAction => 'مشاركة / تصدير SVG';

  @override
  String get barcodeQrPayloadCopiedSnack => 'تم نسخ الحمولة';

  @override
  String get barcodeQrPayloadTemplateLabel => 'نوع القالب';

  @override
  String get barcodeQrCompleteFieldsHint =>
      'أكمل الحقول المطلوبة لمعاينة رمز QR';

  @override
  String get barcodeQrSavedHistorySnack => 'تم الحفظ في السجل';

  @override
  String get barcodeQrSaveAction => 'حفظ بالسجل';

  @override
  String get barcodeQrOpenInGenerator => 'فتح في المنشئ';

  @override
  String get barcodeQrYes => 'نعم';

  @override
  String get barcodeQrNo => 'لا';

  @override
  String get barcodeQrTemplateUrl => 'رابط ويب';

  @override
  String get barcodeQrTemplateWifi => 'واي فاي';

  @override
  String get barcodeQrTemplateVCard => 'جهة اتصال';

  @override
  String get barcodeQrTemplateZatca => 'فاتورة زكاة';

  @override
  String get barcodeQrTemplateEvent => 'حدث تقويم';

  @override
  String get barcodeQrTemplateEmail => 'بريد';

  @override
  String get barcodeQrTemplatePhone => 'هاتف';

  @override
  String get barcodeQrTemplateSms => 'رسالة SMS';

  @override
  String get barcodeQrTemplateGeo => 'موقع جغرافي';

  @override
  String get barcodeQrFieldUrlRequired => 'الرابط *';

  @override
  String get barcodeQrFieldSsidRequired => 'اسم الشبكة (SSID) *';

  @override
  String get barcodeQrFieldPassword => 'كلمة المرور';

  @override
  String get barcodeQrFieldSecurity => 'التشفير';

  @override
  String get barcodeQrSecurityNone => 'بدون تشفير';

  @override
  String get barcodeQrFieldHidden => 'شبكة مخفية';

  @override
  String get barcodeQrFieldFullNameRequired => 'الاسم الكامل *';

  @override
  String get barcodeQrFieldOrganization => 'الشركة / الجهة';

  @override
  String get barcodeQrFieldWebsite => 'الموقع الإلكتروني';

  @override
  String get barcodeQrFieldSellerNameRequired => 'اسم البائع *';

  @override
  String get barcodeQrFieldVatNumberRequired => 'الرقم الضريبي (15 رقم) *';

  @override
  String get barcodeQrFieldTimestampIso => 'التاريخ والوقت (ISO-8601)';

  @override
  String get barcodeQrFieldInvoiceTotal => 'إجمالي الفاتورة';

  @override
  String get barcodeQrFieldVatTotal => 'ضريبة القيمة المضافة';

  @override
  String get barcodeQrFieldEventSummaryRequired => 'عنوان الحدث *';

  @override
  String get barcodeQrFieldStartRequired => 'تاريخ البداية *';

  @override
  String get barcodeQrFieldEndRequired => 'تاريخ النهاية *';

  @override
  String get barcodeQrFieldLocation => 'المكان';

  @override
  String get barcodeQrFieldDescription => 'الوصف';

  @override
  String get barcodeQrFieldEmailRequired => 'البريد الإلكتروني *';

  @override
  String get barcodeQrFieldSubject => 'الموضوع';

  @override
  String get barcodeQrFieldBody => 'نص الرسالة';

  @override
  String get barcodeQrFieldPhoneRequired => 'رقم الهاتف *';

  @override
  String get barcodeQrFieldMessage => 'نص الرسالة';

  @override
  String get barcodeQrFieldLatitudeRequired => 'خط العرض (Latitude) *';

  @override
  String get barcodeQrFieldLongitudeRequired => 'خط الطول (Longitude) *';

  @override
  String get barcodeQrPayloadUrlTitle => 'رابط ويب (URL)';

  @override
  String get barcodeQrPayloadUrlField => 'الرابط';

  @override
  String get barcodeQrPayloadSchemeField => 'البروتوكول';

  @override
  String get barcodeQrPayloadWifiTitle => 'شبكة واي فاي (Wi-Fi)';

  @override
  String get barcodeQrPayloadSsidField => 'اسم الشبكة';

  @override
  String get barcodeQrPayloadVCardTitle => 'بطاقة جهة اتصال (vCard)';

  @override
  String get barcodeQrPayloadNameField => 'الاسم';

  @override
  String get barcodeQrPayloadEmailTitle => 'بريد إلكتروني (Email)';

  @override
  String get barcodeQrPayloadToField => 'إلى';

  @override
  String get barcodeQrPayloadPhoneTitle => 'رقم هاتف (Phone)';

  @override
  String get barcodeQrPayloadNumberField => 'الرقم';

  @override
  String get barcodeQrPayloadSmsTitle => 'رسالة نصية (SMS)';

  @override
  String get barcodeQrPayloadGeoTitle => 'موقع جغرافي (Geo)';

  @override
  String get barcodeQrPayloadLatitudeField => 'خط العرض';

  @override
  String get barcodeQrPayloadLongitudeField => 'خط الطول';

  @override
  String get barcodeQrPayloadZatcaTitle => 'فاتورة إلكترونية (ZATCA)';

  @override
  String get barcodeQrPayloadSellerField => 'اسم البائع';

  @override
  String get barcodeQrPayloadVatNumberField => 'الرقم الضريبي';

  @override
  String get barcodeQrPayloadTimestampField => 'التاريخ والوقت';

  @override
  String get barcodeQrPayloadTotalField => 'إجمالي الفاتورة';

  @override
  String get barcodeQrPayloadVatField => 'ضريبة القيمة المضافة';

  @override
  String get barcodeQrPayloadCalendarTitle => 'حدث تقويم (VEVENT)';

  @override
  String get barcodeQrPayloadSummaryField => 'العنوان';

  @override
  String get barcodeQrPayloadStartField => 'البداية';

  @override
  String get barcodeQrPayloadEndField => 'النهاية';

  @override
  String get barcodeQrPayloadGs1Title => 'باركود سلاسل الإمداد (GS1)';

  @override
  String get barcodeQrPayloadBatchField => 'الدفعة (10)';

  @override
  String get barcodeQrPayloadExpiryField => 'الانتهاء (17)';

  @override
  String get barcodeQrPayloadSerialField => 'التسلسلي (21)';

  @override
  String barcodeQrPayloadPaymentTitle(String scheme) {
    return 'دفع إلكتروني ($scheme)';
  }

  @override
  String get barcodeQrPayloadPayeeField => 'المستفيد';

  @override
  String get barcodeQrPayloadAccountField => 'الحساب / IBAN';

  @override
  String get barcodeQrPayloadAmountField => 'المبلغ';

  @override
  String get barcodeQrPayloadReferenceField => 'المرجع';

  @override
  String get barcodeQrPayloadPlainTextTitle => 'نص عادي';

  @override
  String barcodeQrPayloadCharCount(int count) {
    return '$count حرف';
  }

  @override
  String get productsUiSearchHint => 'ابحث بالاسم أو SKU أو الباركود...';

  @override
  String get productsUiEmptyTitle => 'لا توجد منتجات';

  @override
  String get productsUiEmptySubtitle => 'جرّب تعديل نص البحث أو الفلاتر.';

  @override
  String get productsUiInStock => 'متوفر';

  @override
  String get productsUiLowStock => 'مخزون منخفض';

  @override
  String get productsUiOutOfStock => 'نفد المخزون';

  @override
  String get productsUiServiceLabel => 'خدمة';

  @override
  String get productsUiArchivedLabel => 'مؤرشف';

  @override
  String productsUiSkuLabel(String sku) {
    return 'SKU: $sku';
  }

  @override
  String productsUiVariantsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count متغير',
      many: '$count متغيراً',
      few: '$count متغيرات',
      two: 'متغيران',
      one: 'متغير واحد',
      zero: 'بدون متغيرات',
    );
    return '$_temp0';
  }

  @override
  String get productsUiSelectProductTitle => 'اختر منتجاً';

  @override
  String get inventoryTitle => 'جرد المخزون';

  @override
  String get inventoryNewSession => 'عملية جرد جديدة';

  @override
  String get inventoryWarehouseName => 'اسم المخزن';

  @override
  String get inventoryStocktakeNumber => 'رقم الجرد';

  @override
  String get inventoryCreateAction => 'إنشاء الجرد';

  @override
  String get inventoryNoSessionsTitle => 'لا توجد عمليات جرد بعد';

  @override
  String get inventoryNoSessionsSubtitle => 'أنشئ جلسة جرد مخزني جديدة للبدء.';

  @override
  String get inventoryImportFile => 'استيراد ملف';

  @override
  String get inventoryAddCount => 'إضافة عدّ';

  @override
  String get inventoryApprovePost => 'اعتماد وترحيل';

  @override
  String get inventoryPrintReport => 'طباعة التقرير';

  @override
  String get inventoryMainQty => 'الكمية الرئيسية';

  @override
  String get inventorySubQty => 'الكمية الفرعية';

  @override
  String get inventoryAnalyticalQty => 'الكمية التحليلية';

  @override
  String get inventorySubPerMain => 'الفرعية لكل رئيسية';

  @override
  String get inventoryAnalyticalPerSub => 'التحليلية لكل فرعية';

  @override
  String get inventoryCounterName => 'اسم الجارد';

  @override
  String inventoryVarianceLabel(int variance) {
    return 'الفرق: $variance';
  }

  @override
  String get inventoryApprovedSuccess =>
      'تم اعتماد الجرد وترحيل الفروقات للمخزون.';

  @override
  String get inventoryItemNumber => 'رقم الصنف';

  @override
  String get inventoryItemName => 'اسم الصنف';

  @override
  String get inventoryTotalLabel => 'الإجمالي';

  @override
  String get inventoryExpectedLabel => 'المتوقع';

  @override
  String get inventoryVarianceColumn => 'الفرق';

  @override
  String get inventoryResolveConflict => 'حل التضارب';

  @override
  String get inventoryHubSubtitle => 'جرد المخازن وتجميع قراءات الجاردين';

  @override
  String get inventoryScanBarcode => 'مسح باركود';

  @override
  String inventoryBarcodeNotFound(String barcode) {
    return 'لا يوجد منتج مطابق للباركود: $barcode';
  }

  @override
  String get inventorySearchHint => 'بحث برقم الصنف أو الاسم...';

  @override
  String get inventoryFilterAll => 'الكل';

  @override
  String get inventoryFilterMatched => 'متطابق';

  @override
  String get inventoryFilterVariance => 'به فارق';

  @override
  String get inventoryFilterConflict => 'متعارض';

  @override
  String get inventoryFilterUnlinked => 'غير مربوط';

  @override
  String get inventoryFilterNotCounted => 'لم يتم جرده';

  @override
  String get inventoryStatusNotCounted => 'لم يتم جرده';

  @override
  String get inventoryStatusMatched => 'مطابق';

  @override
  String get inventoryStatusOverage => 'زيادة';

  @override
  String get inventoryStatusShortage => 'عجز';

  @override
  String get inventoryStatusConflict => 'تضارب';

  @override
  String get inventoryStatusUnlinked => 'غير مربوط';

  @override
  String get inventoryRecount => 'إعادة جرد';

  @override
  String inventoryStockMovedDuringCount(int expected, int current) {
    return 'تغير رصيد النظام أثناء الجرد ($expected -> $current)';
  }

  @override
  String get inventoryCloseCounting => 'إغلاق العدّ للمراجعة';

  @override
  String get inventoryCancelSession => 'إلغاء الجلسة';

  @override
  String get stockCountTitle => 'الجرد المخزني';

  @override
  String get stockCountSubtitle => 'العدّ الفعلي ومطابقة الفروقات';

  @override
  String get stockCountEmptySessions => 'لا توجد جلسات جرد بعد';

  @override
  String get stockCountEmptySessionsHint =>
      'أنشئ جلسة جديدة أو استورد الأرصدة الدفترية لبدء الجرد.';

  @override
  String get stockCountNewSession => 'جلسة جديدة';

  @override
  String get stockCountSessionTitle => 'عنوان الجلسة';

  @override
  String get stockCountSessionTitleHint =>
      'مثال: جرد المستودع الرئيسي - الربع الرابع';

  @override
  String get stockCountWarehouse => 'المستودع / الموقع';

  @override
  String get stockCountWarehouseHint => 'مثال: المستودع الرئيسي أ';

  @override
  String get stockCountCreateAction => 'إنشاء الجلسة';

  @override
  String get stockCountStatusDraft => 'مسودة';

  @override
  String get stockCountStatusInProgress => 'قيد الجرد';

  @override
  String get stockCountStatusCompleted => 'مكتملة';

  @override
  String get stockCountScanSingle => 'مسح باركود';

  @override
  String get stockCountScanBatch => 'مسح جماعي';

  @override
  String get stockCountImportItems => 'استيراد أصناف';

  @override
  String get stockCountExportPdf => 'تصدير PDF';

  @override
  String get stockCountExportExcel => 'تصدير Excel';

  @override
  String get stockCountExportCsv => 'تصدير CSV';

  @override
  String get stockCountPrintReceipt => 'طباعة إيصال حراري';

  @override
  String get stockCountFinalize => 'اعتماد الجرد';

  @override
  String get stockCountFinalizeConfirm =>
      'هل تريد اعتماد جلسة الجرد؟ سيتم إقفال التعديلات.';

  @override
  String get stockCountAddItem => 'إضافة صنف';

  @override
  String get stockCountItemName => 'اسم الصنف';

  @override
  String get stockCountItemSku => 'رمز الصنف (SKU)';

  @override
  String get stockCountItemBarcode => 'الباركود';

  @override
  String get stockCountExpectedQty => 'الرصيد الدفتري';

  @override
  String get stockCountCountedQty => 'العد الفعلي';

  @override
  String get stockCountVariance => 'الفرق';

  @override
  String get stockCountMatchedLabel => 'متطابق';

  @override
  String get stockCountDiscrepancyLabel => 'فروقات';

  @override
  String get stockCountTotalItemsLabel => 'الأصناف';

  @override
  String get stockCountFilterAll => 'الكل';

  @override
  String get stockCountFilterMatched => 'متطابق';

  @override
  String get stockCountFilterVariance => 'به فارق';

  @override
  String get stockCountFilterUncounted => 'غير مجرود';

  @override
  String get stockCountSearchHint => 'بحث بالاسم أو رمز الصنف أو الباركود...';

  @override
  String stockCountBarcodeUnknown(String barcode) {
    return 'الباركود \"$barcode\" غير موجود في الجلسة. هل تريد إضافته؟';
  }

  @override
  String stockCountBatchApplied(int count) {
    return 'تم تطبيق $count قراءات من المسح الجماعي';
  }

  @override
  String get stockCountEmptyItems => 'لا توجد أصناف في هذه الجلسة';

  @override
  String get stockCountSessionTitleRequired => 'عنوان الجلسة مطلوب';

  @override
  String get stockCountWarehouseRequired => 'اسم المستودع مطلوب';

  @override
  String stockCountExportedMessage(String format) {
    return 'تم تجهيز التقرير ($format)';
  }

  @override
  String stockCountImportedMessage(int count) {
    return 'تم استيراد $count صنف بنجاح';
  }

  @override
  String get stockCountMainQty => 'الكمية الرئيسية';

  @override
  String get stockCountSubQty => 'الكمية الفرعية';

  @override
  String get stockCountAnalyticalQty => 'الكمية التحليلية';

  @override
  String get stockCountSubFactor => 'العبوة الفرعية';

  @override
  String get stockCountAnalyticalFactor => 'العبوة التحليلية';

  @override
  String stockCountNormalizedPreview(int main, int sub, int analytical) {
    return 'بعد التحويل: $main رئيسية · $sub فرعية · $analytical تحليلية';
  }

  @override
  String get stockCountQuickScanHint =>
      'امسح أو اكتب الباركود / رقم الصنف + Enter';

  @override
  String get stockCountActiveUnit => 'وحدة العدّ';

  @override
  String get stockCountMatchExpected => 'مطابقة الدفتري';

  @override
  String get stockCountResetZero => 'تصفير';

  @override
  String get stockCountInlineScanner => 'كاميرا سريعة';

  @override
  String get stockCountProgressLabel => 'الإنجاز';

  @override
  String get stockCountActiveSessions => 'نشطة';

  @override
  String get stockCountCompletedSessions => 'مكتملة';

  @override
  String get stockCountDeleteSessionConfirm =>
      'هل تريد حذف جلسة الجرد وجميع أصنافها؟';

  @override
  String get stockCountQuickMode => 'الجرد السريع';

  @override
  String get stockCountLastScanned => 'آخر صنف';

  @override
  String get stockCountTapToCountHint => 'اضغط للعدّ +1 · مطوّلاً للتعديل';

  @override
  String get stockCountMergeSessions => 'دمج الجلسات';

  @override
  String get stockCountCompareSessions => 'مقارنة (A vs B)';

  @override
  String get stockCountSelectTwoSessions =>
      'اختر جلستين للمقارنة أو جلستين فأكثر للدمج';

  @override
  String get stockCountMergeTitleHint => 'عنوان الجلسة المدمجة';

  @override
  String stockCountMergedSuccess(int count, int overlap) {
    return 'تم دمج $count جلسات ($overlap صنف مشترك)';
  }

  @override
  String get stockCountComparisonTitle => 'مقارنة الجرد';

  @override
  String get stockCountCounterA => 'الجارد 1';

  @override
  String get stockCountCounterB => 'الجارد 2';

  @override
  String get stockCountConflictsOnly => 'الاختلافات';

  @override
  String get stockCountOnlyInOne => 'أحادي';

  @override
  String get stockCountDiffLabel => 'الفارق';

  @override
  String get commonUndo => 'تراجع';

  @override
  String get stockCountFilterCompleted => 'مكتملة';

  @override
  String get stockCountSyncing => 'جاري المزامنة...';

  @override
  String get stockCountSyncError => 'خطأ في المزامنة';

  @override
  String get stockCountSyncedLabel => 'متزامن';

  @override
  String stockCountSelectedCount(int count) {
    return '$count محدد';
  }

  @override
  String get stockCountSwipeMatch => 'مطابقة';

  @override
  String get stockCountSwipeReset => 'تصفير';

  @override
  String stockCountUndoMatch(String name) {
    return 'تم تحديث $name';
  }

  @override
  String stockCountUndoDelete(String title) {
    return 'تم حذف $title';
  }

  @override
  String get stockCountJumpUncounted => 'التالي غير المجرود';

  @override
  String get stockCountNotesHint => 'أضف ملاحظة للعدّ (اختياري)';

  @override
  String get stockCountUnknownBarcodeTitle => 'باركود غير معروف';

  @override
  String get stockCountUnknownQuickAdd => 'إضافة صنف جديد سريعاً';

  @override
  String get stockCountUnknownSearchLink => 'بحث وربط بصنف حالي';

  @override
  String get stockCountUnknownSkip => 'تخطي';

  @override
  String stockCountBarcodeLinked(String name) {
    return 'تم ربط الباركود بالصنف $name';
  }

  @override
  String get stockCountResolveAcceptA => 'اعتماد الجارد 1';

  @override
  String get stockCountResolveAcceptB => 'اعتماد الجارد 2';

  @override
  String get stockCountResolveCustom => 'تحديد كمية';

  @override
  String get stockCountConflictResolved => 'تمت تسوية الاختلاف';

  @override
  String get stockCountSessionLockedHint => 'الجلسة معتمدة (للقراءة فقط)';

  @override
  String get stockCountSortBy => 'ترتيب حسب';

  @override
  String get stockCountSortNameAsc => 'الاسم (أ–ي)';

  @override
  String get stockCountSortRecent => 'الأحدث تعديلاً';

  @override
  String get stockCountSortUncountedFirst => 'غير المجرود أولاً';

  @override
  String get stockCountSortVarianceDesc => 'أكبر فارق';

  @override
  String get stockCountSortProgressDesc => 'الأعلى إنجازاً';

  @override
  String get stockCountSortConflictsFirst => 'الاختلافات أولاً';

  @override
  String get stockCountResetFilters => 'إعادة ضبط الفلاتر';

  @override
  String get stockCountNoMatchingResults => 'لا توجد نتائج مطابقة';

  @override
  String get stockCountNoMatchingHint =>
      'جرّب تعديل كلمات البحث أو معايير التصفية.';

  @override
  String stockCountResultsCount(int count) {
    return '$count نتيجة';
  }

  @override
  String get stockCountSyncNow => 'مزامنة الآن';

  @override
  String get stockCountItemRequiredFields =>
      'اسم الصنف ورمز الصنف أو الباركود مطلوبان';

  @override
  String get stockCountIncrementLabel => 'زيادة الكمية';

  @override
  String get stockCountDecrementLabel => 'إنقاص الكمية';

  @override
  String get stockCountEditCountLabel => 'تعديل الكمية';

  @override
  String get stockCountBackspaceLabel => 'حذف رقم';

  @override
  String get coreSettingsTitle => 'الإعدادات الأساسية';

  @override
  String get coreSettingsSubtitle => 'الشركات والعملات وإعدادات الحزم';

  @override
  String get coreSettingsCompaniesSection => 'الشركات والعملات';

  @override
  String get coreSettingsCompaniesDesc =>
      'إنشاء الشركات وتحديد الشركة النشطة وإدارة العملات';

  @override
  String get coreSettingsDocumentPrintSection => 'إعدادات طباعة PDF';

  @override
  String get coreSettingsDocumentPrintDesc =>
      'أعمدة الترويسة والتذييل المخصص ونوع خط الطباعة';

  @override
  String get coreSettingsCreateCompany => 'إنشاء شركة';

  @override
  String get coreSettingsCompanyName => 'اسم الشركة';

  @override
  String get coreSettingsCompanyCode => 'رمز الشركة (اختياري)';

  @override
  String get coreSettingsActiveBadge => 'نشطة';

  @override
  String get coreSettingsSetActive => 'تعيين كنشطة';

  @override
  String get coreSettingsNoCompanies => 'لا توجد شركات مسجلة بعد';

  @override
  String get coreSettingsAddCurrency => 'إضافة عملة';

  @override
  String get coreSettingsCurrencyCode => 'رمز العملة (مثل SAR)';

  @override
  String get coreSettingsCurrencyName => 'اسم العملة';

  @override
  String get coreSettingsCurrencySymbol => 'الرمز';

  @override
  String get coreSettingsExchangeRate => 'سعر الصرف';

  @override
  String get coreSettingsDefaultBadge => 'افتراضية';

  @override
  String get coreSettingsSetDefault => 'تعيين كافتراضية';

  @override
  String get coreSettingsHeaderRight => 'العمود الأيمن للترويسة';

  @override
  String get coreSettingsHeaderCenter => 'العمود الأوسط للترويسة';

  @override
  String get coreSettingsHeaderLeft => 'العمود الأيسر للترويسة';

  @override
  String get coreSettingsFooterText => 'نص التذييل';

  @override
  String get coreSettingsFontFamily => 'نوع خط الطباعة';

  @override
  String get coreSettingsSave => 'حفظ الإعدادات';

  @override
  String get coreSettingsReset => 'استعادة الافتراضي';

  @override
  String get coreSettingsSavedMessage => 'تم حفظ الإعدادات';

  @override
  String get walletStatementsTitle => 'كشوفات المحفظة';

  @override
  String get walletStatementsClearAll => 'مسح الكل';

  @override
  String get walletStatementsImportExcel => 'استيراد Excel';

  @override
  String get walletStatementsImportTooltip => 'استيراد ملفات Excel';

  @override
  String get walletStatementsEmptyTitle =>
      'استيراد كشوفات المحفظة (.xlsx / .xls)';

  @override
  String get walletStatementsEmptyMessage =>
      'يمكنك اختيار ملف واحد أو عدة ملفات متداخلة، وسيتم دمجها ومنع التكرار واستخراج كشف حساب مستقل لكل جهة.';

  @override
  String get walletStatementsChooseFiles => 'اختيار ملفات الإكسل';

  @override
  String get walletStatementsErrorTitle => 'تعذر قراءة الملف';

  @override
  String get walletStatementsErrorFallback =>
      'حدث خطأ غير متوقع أثناء قراءة الملف.';

  @override
  String get walletStatementsRetry => 'إعادة المحاولة';

  @override
  String get walletStatementsSearchHint => 'بحث بالاسم أو الرقم...';

  @override
  String get walletStatementsNoMatches => 'لا توجد حسابات مطابقة للبحث.';

  @override
  String get walletStatementsFilesLabel => 'الملفات';

  @override
  String get walletStatementsTransactionsLabel => 'الحركات';

  @override
  String get walletStatementsDuplicatesLabel => 'مكرر محذوف';

  @override
  String get walletStatementsAccountsLabel => 'الحسابات';

  @override
  String get walletStatementsGapsLabel => 'فجوات رصيد';

  @override
  String get walletStatementsAllKinds => 'كل الأنواع';

  @override
  String get walletStatementsCurrencyLabel => 'العملة';

  @override
  String get walletStatementsAllCurrencies => 'كل العملات';

  @override
  String get walletStatementsKindSubscriber => 'مشترك';

  @override
  String get walletStatementsKindMerchantPoint => 'نقطة بيع';

  @override
  String get walletStatementsKindExternalWallet => 'محفظة خارجية';

  @override
  String get walletStatementsKindCashAgent => 'صرافة/وكيل';

  @override
  String get walletStatementsKindDepositor => 'مودع';

  @override
  String get walletStatementsKindRemittanceSender => 'مرسل حوالة';

  @override
  String get walletStatementsKindBillSubscriber => 'خدمة/سداد';

  @override
  String get walletStatementsKindBillService => 'فئة خدمة';

  @override
  String get walletStatementsKindInternalFx => 'مصارفة داخلية';

  @override
  String get walletStatementsKindUnclassified => 'أخرى';

  @override
  String get walletStatementsTotalDebit => 'إجمالي المدين';

  @override
  String get walletStatementsTotalCredit => 'إجمالي الدائن';

  @override
  String walletStatementsNetBalance(String currency) {
    return 'الصافي ($currency)';
  }

  @override
  String get walletStatementsExportPdf => 'تصدير PDF';

  @override
  String get walletStatementsExportExcel => 'تصدير Excel';

  @override
  String walletStatementsRunningBalance(String balance) {
    return 'الرصيد: $balance';
  }

  @override
  String walletStatementsReference(String reference) {
    return 'مرجع: $reference';
  }

  @override
  String walletStatementsMovementsCount(int count) {
    return '$count حركة';
  }

  @override
  String walletStatementsImportSummary(int added, int skipped) {
    return 'تم استيراد $added حركة جديدة (استبعاد $skipped مكررة)';
  }

  @override
  String get walletStatementsClearConfirmTitle => 'مسح السجل المحفوظ؟';

  @override
  String get walletStatementsClearConfirmMessage =>
      'سيتم حذف جميع الحسابات والحركات المحفوظة من قاعدة البيانات المحلية.';

  @override
  String get walletStatementsSortHighestVolume => 'الأعلى تعاملاً';

  @override
  String get walletStatementsSortRecent => 'الأحدث نشاطاً';

  @override
  String get walletStatementsSortNameAsc => 'الاسم (أ-ي)';

  @override
  String get walletStatementsSortMostTransactions => 'الأكثر حركات';

  @override
  String get walletStatementsKindPoint => 'نقطة';

  @override
  String get walletStatementsKindOther => 'أخرى / حوالات';

  @override
  String get walletStatementsAddTxTitle => 'إضافة عملية';

  @override
  String get walletStatementsAddTxTooltip => 'إضافة عملية يدوية';

  @override
  String get walletStatementsAccountTypeLabel => 'نوع الحساب';

  @override
  String get walletStatementsPointNumberLabel => 'رقم النقطة';

  @override
  String get walletStatementsPhoneNumberLabel => 'رقم الهاتف';

  @override
  String get walletStatementsAccountNameOptionalLabel => 'اسم الحساب (اختياري)';

  @override
  String get walletStatementsTxDirectionLabel => 'نوع الحركة';

  @override
  String get walletStatementsTxDebit => 'مدين (خصم / عليه)';

  @override
  String get walletStatementsTxCredit => 'دائن (إضافة / له)';

  @override
  String get walletStatementsAmountLabel => 'المبلغ';

  @override
  String get walletStatementsOperationLabel => 'بيان العملية';

  @override
  String get walletStatementsNoteOptionalLabel => 'ملاحظة (اختيارية)';

  @override
  String get walletStatementsSaveTxAction => 'حفظ العملية';

  @override
  String get walletStatementsValidationNumberRequired => 'يرجى إدخال رقم صحيح';

  @override
  String get walletStatementsValidationAmountRequired =>
      'يرجى إدخال مبلغ أكبر من صفر';

  @override
  String get walletStatementsValidationOperationRequired =>
      'يرجى إدخال بيان العملية';

  @override
  String get walletStatementsReassignTitle => 'نقل العملية إلى حساب آخر';

  @override
  String get walletStatementsReassignTooltip => 'نقل إلى حساب آخر';

  @override
  String walletStatementsReassignFromLabel(String account) {
    return 'الحساب الحالي: $account';
  }

  @override
  String get walletStatementsReassignExistingTab => 'حساب موجود';

  @override
  String get walletStatementsReassignNewTab => 'حساب جديد';

  @override
  String get walletStatementsSearchAccountHint => 'ابحث بالاسم أو الرقم...';

  @override
  String get walletStatementsNoMatchingAccounts => 'لا توجد حسابات مطابقة';

  @override
  String get walletStatementsReassignAction => 'نقل العملية';

  @override
  String get walletStatementsManualTxSavedMessage => 'تم حفظ العملية بنجاح';

  @override
  String get walletStatementsTxReassignedMessage =>
      'تم نقل العملية إلى الحساب المستهدف';

  @override
  String get walletStatementsSelectMultipleTooltip => 'تحديد حركات';

  @override
  String get walletStatementsSelectAllTooltip => 'تحديد الكل';

  @override
  String walletStatementsSelectedCount(int count) {
    return 'تم تحديد $count';
  }

  @override
  String walletStatementsMoveSelectedAction(int count) {
    return 'نقل ($count) إلى حساب آخر';
  }

  @override
  String walletStatementsReassignBatchSummary(int count, String currency) {
    return '$count حركات محددة • $currency';
  }

  @override
  String walletStatementsCurrenciesCount(int count) {
    return '$count عملات';
  }

  @override
  String get walletStatementsImportPhaseReading => 'جاري قراءة الملفات...';

  @override
  String walletStatementsImportPhaseParsing(int current, int total) {
    return 'جاري تحليل الملف $current من $total...';
  }

  @override
  String get walletStatementsImportPhaseCommitting => 'جاري حفظ الحركات...';

  @override
  String get walletStatementsImportCancelledMessage => 'تم إلغاء الاستيراد';

  @override
  String walletStatementsImportFailedFiles(int count) {
    return 'تعذر استيراد $count ملفات';
  }

  @override
  String get walletStatementsImportScreenTitle => 'استيراد كشوفات المحافظ';

  @override
  String get walletStatementsSelectFilesAction =>
      'اختيار ملفات إكسل (.xlsx / .xls)';

  @override
  String walletStatementsSelectedFilesTitle(int count) {
    return 'الملفات المحددة ($count)';
  }

  @override
  String get walletStatementsStartImportAction => 'بدء الاستيراد';

  @override
  String get walletStatementsRunInBackgroundNote =>
      'يمكنك مغادرة هذه الشاشة وسيستمر الاستيراد في الخلفية.';

  @override
  String get walletStatementsImportResultTitle => 'ملخص الاستيراد';

  @override
  String get walletStatementsNewMovementsLabel => 'حركات جديدة';

  @override
  String get walletStatementsDuplicatesSkippedLabel => 'مكرر تم تخطيه';

  @override
  String get walletStatementsAccountsAffectedLabel => 'حسابات محدّثة';

  @override
  String get walletStatementsFailedFilesTitle => 'ملفات تعذر استيرادها';

  @override
  String get walletStatementsDoneAction => 'تم';

  @override
  String get walletStatementsCurrencyYer => 'ريال يمني';

  @override
  String get walletStatementsCurrencySar => 'ريال سعودي';

  @override
  String get walletStatementsCurrencyUsd => 'دولار أمريكي';

  @override
  String get walletStatementsLedgerCoverageTitle =>
      'نطاق السجل المحاسبي المحفوظ';

  @override
  String get walletStatementsFirstTxDateLabel => 'أول تاريخ حركة';

  @override
  String get walletStatementsLastTxDateLabel => 'آخر تاريخ حركة';

  @override
  String get walletStatementsLastImportAtLabel => 'تاريخ آخر استيراد';

  @override
  String walletStatementsCoverageSequenceHint(Object lastDate) {
    return 'للحفاظ على التسلسل المحاسبي، يُنصح بأن يبدأ الكشف الجديد من تاريخ $lastDate أو قبله.';
  }

  @override
  String get walletStatementsGapWarningTitle => 'تنبيه التسلسل المحاسبي';

  @override
  String walletStatementsGapWarningDetail(
    Object days,
    Object fileName,
    Object incomingDate,
    Object previousDate,
  ) {
    return 'الملف $fileName يبدأ من $incomingDate بينما آخر حركة محفوظة بتاريخ $previousDate (فجوة $days يوم).';
  }

  @override
  String walletStatementsCoveragePeriodShort(Object fromDate, Object toDate) {
    return 'الفترة: $fromDate ← $toDate';
  }

  @override
  String walletStatementsLastImportShort(Object dateTime) {
    return 'آخر استيراد: $dateTime';
  }

  @override
  String get stockCountOperationReading => 'جاري قراءة أصناف الجلسات...';

  @override
  String get stockCountOperationMerging => 'جاري دمج ومعالجة الأصناف...';

  @override
  String get stockCountOperationComparing => 'جاري مطابقة وفرز الأصناف...';

  @override
  String get stockCountOperationSaving => 'جاري حفظ الجلسة المدمجة...';

  @override
  String stockCountOperationItemsProgress(int processed, int total) {
    return '$processed من $total صنف';
  }

  @override
  String stockCountBackgroundMergeRunning(String title) {
    return 'دمج بالخلفية: $title';
  }

  @override
  String stockCountBackgroundMergeDone(int count) {
    return 'اكتمل الدمج ($count صنف)';
  }

  @override
  String stockCountBackgroundMergeFailed(String title) {
    return 'تعذر الدمج: $title';
  }

  @override
  String get stockCountBackgroundCompareRunning => 'مقارنة بالخلفية';

  @override
  String stockCountBackgroundCompareDone(int count) {
    return 'اكتملت المقارنة ($count صنف)';
  }

  @override
  String get stockCountBackgroundCompareFailed => 'تعذرت المقارنة';

  @override
  String get stockCountBackgroundOpenSession => 'فتح الجلسة';

  @override
  String get stockCountBackgroundViewProgress => 'متابعة';

  @override
  String get stockCountBackgroundViewResult => 'عرض النتيجة';

  @override
  String get stockCountCreateSessionFromComparison => 'اعتماد وحفظ كجلسة';

  @override
  String stockCountSessionCreatedFromComparison(String title) {
    return 'تم إنشاء الجلسة \"$title\" من المقارنة';
  }
}
