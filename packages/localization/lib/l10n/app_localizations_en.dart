// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Flutter Starter';

  @override
  String get loginAppBarTitle => 'Sign in';

  @override
  String get loginHeadline => 'Welcome Back';

  @override
  String get loginSubtitle => 'Sign in to organize your digital space.';

  @override
  String get loginUsernameLabel => 'Email Address';

  @override
  String get loginUsernameHint => 'hello@example.com';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginPasswordHint => '••••••••';

  @override
  String get loginShowPassword => 'Show password';

  @override
  String get loginHidePassword => 'Hide password';

  @override
  String get loginForgotPassword => 'Forgot?';

  @override
  String get loginSubmit => 'Log In';

  @override
  String get loginDividerLabel => 'OR CONTINUE WITH';

  @override
  String get loginGoogle => 'Google';

  @override
  String get loginApple => 'Apple';

  @override
  String get loginRegisterPrompt => 'New to Flutter Starter? ';

  @override
  String get loginNavigateToRegister => 'Create an account';

  @override
  String get loginPasswordRecoveryUnavailable =>
      'Password recovery isn\'t configured yet.';

  @override
  String get loginSocialUnavailable => 'Social sign-in isn\'t configured yet.';

  @override
  String get registerAppBarTitle => 'Register';

  @override
  String get registerHeadline => 'Join Flutter Starter';

  @override
  String get registerSubtitle =>
      'Create an account to start organizing your digital life with clarity and ease.';

  @override
  String get registerEmailLabel => 'Email Address';

  @override
  String get registerEmailHint => 'jane@example.com';

  @override
  String get registerInvalidEmail => 'Enter a valid email address.';

  @override
  String get registerUsernameLabel => 'Username';

  @override
  String get registerPasswordLabel => 'Password';

  @override
  String get registerPasswordHint => '••••••••';

  @override
  String get registerPasswordHelp => 'Must be at least 8 characters.';

  @override
  String get registerPasswordMinLengthError =>
      'Password must be at least 8 characters.';

  @override
  String get registerShowPassword => 'Show password';

  @override
  String get registerHidePassword => 'Hide password';

  @override
  String get registerConfirmPasswordLabel => 'Confirm Password';

  @override
  String get registerSubmit => 'Join Flutter Starter';

  @override
  String get registerLoginPrompt => 'Already have an account? ';

  @override
  String get registerNavigateToLogin => 'Log in';

  @override
  String get errorPasswordsDoNotMatch => 'Passwords do not match.';

  @override
  String get fieldRequired => 'Required';

  @override
  String get errorInvalidCredentials => 'Please enter a username and password.';

  @override
  String get errorInvalidInput => 'Invalid input.';

  @override
  String get errorUnknown => 'Something went wrong.';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonImageLoadFailed => 'Failed to load image';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonSave => 'Save';

  @override
  String get commonShare => 'Share';

  @override
  String get commonSignOut => 'Sign out';

  @override
  String get quickActionsTitle => 'Quick actions';

  @override
  String get homeAppBarTitle => 'Home';

  @override
  String get homeWelcomeSubtitle =>
      'Your saved knowledge, organized in one place';

  @override
  String get homeLoadError =>
      'We could not load your dashboard. Please try again.';

  @override
  String get homeViewAllBookmarks => 'View all';

  @override
  String get homeNoDescription => 'No description';

  @override
  String get homeRecentBookmarks => 'Recent Bookmarks';

  @override
  String get homeNoBookmarks => 'No bookmarks yet. Tap + to add one.';

  @override
  String get homeSearchTitle => 'Search';

  @override
  String get homeSearchSubtitle =>
      'Find your saved articles, tools, and inspirations instantly.';

  @override
  String get homeSearchHint => 'Search bookmarks...';

  @override
  String get homeQuickAdd => 'Add Link';

  @override
  String get homeQuickLibrary => 'Library';

  @override
  String get homeQuickTags => 'Tags';

  @override
  String get homeFilterAll => 'All';

  @override
  String get homeFilterDesign => 'Design';

  @override
  String get homeFilterArticles => 'Articles';

  @override
  String get homeFilterInspiration => 'Inspiration';

  @override
  String get homeFilterTools => 'Tools';

  @override
  String get homeSuggestedTitle => 'Suggested for You';

  @override
  String get homeFeaturedCollections => 'Featured Collections';

  @override
  String get homeWeeklyDigestTitle => 'Weekly Digest';

  @override
  String get homeWeeklyDigestEyebrow => 'Most Read';

  @override
  String get homeWeeklyDigestHeadline => 'Your saved knowledge catch-up';

  @override
  String homeWeeklyDigestBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You saved $count bookmarks recently. Review the highlights and keep your reading flow moving.',
      one:
          'You saved 1 bookmark recently. Review the highlight and keep your reading flow moving.',
      zero:
          'You have no recent bookmarks. Review saved highlights when you add one.',
    );
    return '$_temp0';
  }

  @override
  String get homeReadDigest => 'Read Digest';

  @override
  String get homeNoMatches => 'No bookmarks match this view.';

  @override
  String get homeBookmarkVisualFallback => 'Recent';

  @override
  String get profileAppBarTitle => 'Profile';

  @override
  String get profileSettingsSubtitle => 'Account and application settings';

  @override
  String get profileAccountBadge => 'Personal workspace';

  @override
  String get profileCopyIdTooltip => 'Copy account ID';

  @override
  String get profileSectionAppearance => 'Appearance';

  @override
  String get profileAppearanceSectionSubtitle => 'Theme, color and language';

  @override
  String get profileSectionAccount => 'Account';

  @override
  String get profileSectionGeneral => 'General';

  @override
  String get profileAccountSectionSubtitle => 'Security and privacy controls';

  @override
  String get profileChangePassword => 'Change Password';

  @override
  String get profileChangePasswordSubtitle =>
      'Update your account security credentials';

  @override
  String get profileDeleteAccount => 'Delete Account';

  @override
  String get profileDeleteAccountSubtitle =>
      'Permanently remove your account and data';

  @override
  String get profileDeleteAccountDialogTitle => 'Delete account?';

  @override
  String get profileDeleteAccountDialogMessage =>
      'This permanently removes your account and all of its data. This action cannot be undone.';

  @override
  String profileDeleteAccountConfirmLabel(String username) {
    return 'Type \"$username\" to confirm';
  }

  @override
  String get profileDeleteAccountSuccess => 'Your account has been deleted.';

  @override
  String get profileDeleteAccountError =>
      'Couldn\'t delete your account. Please try again.';

  @override
  String get changePasswordAppBarTitle => 'Change Password';

  @override
  String get changePasswordCurrentLabel => 'Current Password';

  @override
  String get changePasswordNewLabel => 'New Password';

  @override
  String get changePasswordConfirmLabel => 'Confirm New Password';

  @override
  String get changePasswordSubmit => 'Update Password';

  @override
  String get changePasswordSuccessMessage => 'Password updated successfully.';

  @override
  String get changePasswordMismatchError => 'New passwords do not match.';

  @override
  String get profileSectionAbout => 'About';

  @override
  String get profileAboutSectionSubtitle => 'Version and application details';

  @override
  String get profileUserIdCopied => 'User ID copied';

  @override
  String get profileAppearanceThemeLabel => 'Theme';

  @override
  String get profileAppearanceColorLabel => 'Accent color';

  @override
  String get profileThemeSystemDefault => 'System default';

  @override
  String get profileThemeLight => 'Light';

  @override
  String get profileThemeDark => 'Dark';

  @override
  String profileAppVersionBuild(String version, String buildNumber) {
    return 'Version $version (build $buildNumber)';
  }

  @override
  String get profileAppStatus => 'Up to date';

  @override
  String get profileSignOutConfirmMessage =>
      'Are you sure you want to sign out?';

  @override
  String get bookmarksAppBarTitle => 'Bookmarks';

  @override
  String get bookmarksSearchHint => 'Search title, URL, or tag';

  @override
  String get bookmarksNoMatchesTitle => 'No matches';

  @override
  String get bookmarksNoMatchesMessage => 'No bookmarks match your search.';

  @override
  String get bookmarksEmptyTitle => 'No bookmarks yet';

  @override
  String get bookmarksEmptyMessage => 'Tap + to add your first bookmark.';

  @override
  String get bookmarksNotYetSynced => 'Not yet synced';

  @override
  String get bookmarksSyncFailedRetryTooltip => 'Sync failed - tap to retry';

  @override
  String get bookmarksAddTooltip => 'Add bookmark';

  @override
  String get bookmarksSearchClear => 'Clear search';

  @override
  String get bookmarksSortTooltip => 'Sort bookmarks';

  @override
  String get bookmarksSortMenuLabel => 'Sort Menu';

  @override
  String get bookmarksSortNewest => 'Newest first';

  @override
  String get bookmarksSortOldest => 'Oldest first';

  @override
  String get bookmarksSortTitleAz => 'Title (A–Z)';

  @override
  String get bookmarksTabAll => 'All';

  @override
  String get bookmarksTabRecent => 'Recent';

  @override
  String get bookmarksTabCollections => 'Collections';

  @override
  String get bookmarksRecentEmptyTitle => 'Nothing recent';

  @override
  String get bookmarksRecentEmptyMessage =>
      'Bookmarks you add this week show up here.';

  @override
  String get bookmarksCollectionsComingSoonTitle => 'Collections coming soon';

  @override
  String get bookmarksCollectionsComingSoonMessage =>
      'Group related bookmarks into collections in a future update.';

  @override
  String get bookmarkMoreActions => 'More actions';

  @override
  String get bookmarkAppBarTitle => 'Bookmark Details';

  @override
  String get bookmarkSourceLabel => 'Source';

  @override
  String get bookmarkVisitWebsite => 'Visit Website';

  @override
  String get bookmarkDetailsLabel => 'Details';

  @override
  String get bookmarkDateCreatedLabel => 'Date Created';

  @override
  String get bookmarkLastModifiedLabel => 'Last Modified';

  @override
  String get bookmarkMediaLabel => 'Media';

  @override
  String get bookmarkOpenInBrowser => 'Open in Browser';

  @override
  String get bookmarkNotFound => 'Bookmark not found.';

  @override
  String get bookmarkDeleteDialogTitle => 'Delete bookmark?';

  @override
  String get bookmarkDeleteDialogBody =>
      'This action cannot be undone.\nThe bookmark will be permanently removed from your collection.';

  @override
  String bookmarkDeleteDialogMessage(String title) {
    return '\"$title\" will be removed.';
  }

  @override
  String get bookmarkOpenUrl => 'Open URL';

  @override
  String get bookmarkAttachedVideo => 'Attached video';

  @override
  String get bookmarkInvalidUrl => 'Invalid URL';

  @override
  String get bookmarkCouldNotOpenUrl => 'Could not open URL';

  @override
  String get bookmarkFormEditTitle => 'Edit bookmark';

  @override
  String get bookmarkFormNewTitle => 'New bookmark';

  @override
  String get bookmarkFormLoadFailed => 'Failed to load bookmark.';

  @override
  String get bookmarkTitleLabel => 'Title';

  @override
  String get bookmarkUrlLabel => 'URL';

  @override
  String get bookmarkDescriptionLabel => 'Description (optional)';

  @override
  String get bookmarkTagsLabel => 'Tags';

  @override
  String get bookmarkTagsHint => 'comma, separated, values';

  @override
  String get bookmarkPreviewLabel => 'Bookmark';

  @override
  String get bookmarkTitleRequired => 'Title is required';

  @override
  String get bookmarkUrlRequired => 'URL is required';

  @override
  String get bookmarkUrlInvalid => 'Enter a valid URL (https://…)';

  @override
  String get errorPermissionDenied => 'Permission denied.';

  @override
  String get errorGalleryPermissionRequired =>
      'Photo gallery access is required to attach images.';

  @override
  String get errorCameraPermissionRequired =>
      'Camera access is required to take photos.';

  @override
  String get navHome => 'Home';

  @override
  String get navBookmarks => 'Saved';

  @override
  String get navProfile => 'Account';

  @override
  String get navSettings => 'Settings';

  @override
  String get settingsAppBarTitle => 'Settings';

  @override
  String get bookmarksDetailPlaceholder =>
      'Select a bookmark to view its details';

  @override
  String bookmarkImageLabel(String title) {
    return 'Image for $title';
  }

  @override
  String get bookmarkAttachedImageLabel => 'Attached image';

  @override
  String get bookmarkRemoveImageLabel => 'Remove image';

  @override
  String get navNotifications => 'Alerts';

  @override
  String get notificationsAppBarTitle => 'Notifications';

  @override
  String get notificationsActivitySection => 'Your activity';

  @override
  String get notificationsSection => 'Notifications';

  @override
  String get notificationsSectionNew => 'New';

  @override
  String get notificationsSectionEarlier => 'Earlier';

  @override
  String get notificationsEmptyTitle => 'Nothing here yet';

  @override
  String get notificationsEmptyMessage =>
      'Your notifications and recent activity will appear here.';

  @override
  String get notificationsNoNotifications => 'No notifications yet.';

  @override
  String get notificationsLoadError =>
      'Couldn\'t load your notifications. Pull to refresh or try again.';

  @override
  String notificationsUnreadCount(int count) {
    return '$count unread';
  }

  @override
  String get timeJustNow => 'Just now';

  @override
  String timeMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String timeHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String timeDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get collectionsTitle => 'Collections';

  @override
  String get collectionsEmptyTitle => 'No collections yet';

  @override
  String get collectionsEmptyMessage =>
      'Group related bookmarks into collections.';

  @override
  String get collectionsLoadError =>
      'Couldn\'t load your collections. Pull to refresh or try again.';

  @override
  String get collectionsCreate => 'New collection';

  @override
  String get collectionsCreateTitle => 'New collection';

  @override
  String get collectionsEditTitle => 'Edit collection';

  @override
  String get collectionNameLabel => 'Name';

  @override
  String get collectionNameHint => 'e.g. Design inspiration';

  @override
  String get collectionNameRequired => 'Name is required';

  @override
  String get collectionAppearanceLabel => 'Icon & color';

  @override
  String get collectionSave => 'Save';

  @override
  String get collectionDeleteAction => 'Delete collection';

  @override
  String get collectionDeleteDialogTitle => 'Delete collection?';

  @override
  String collectionDeleteDialogMessage(String name) {
    return '\"$name\" will be removed. Your bookmarks stay.';
  }

  @override
  String get collectionNotFound => 'Collection not found.';

  @override
  String collectionItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '1 bookmark',
      zero: 'No bookmarks',
    );
    return '$_temp0';
  }

  @override
  String get collectionAddBookmarks => 'Add bookmarks';

  @override
  String get collectionRemoveBookmark => 'Remove from collection';

  @override
  String get collectionEmptyBookmarks => 'No bookmarks in this collection yet.';

  @override
  String get collectionPickerEmpty =>
      'All your bookmarks are already in this collection.';

  @override
  String collectionPickerAddCount(int count) {
    return 'Add $count';
  }

  @override
  String get addToCollectionTitle => 'Add to collection';

  @override
  String get addToCollectionEmpty =>
      'You haven\'t created any collections yet.';

  @override
  String get homeCreateCollection => 'Create collection';

  @override
  String get bookmarkAttachGallery => 'Gallery';

  @override
  String get bookmarkAttachCamera => 'Camera';

  @override
  String get bookmarkAttachVideo => 'Video';

  @override
  String get bookmarkAttachRecord => 'Record';

  @override
  String get bookmarkRemoveVideoLabel => 'Remove video';

  @override
  String get videoPlayerPlay => 'Play';

  @override
  String get videoPlayerPause => 'Pause';

  @override
  String get videoPlayerMute => 'Mute';

  @override
  String get videoPlayerUnmute => 'Unmute';

  @override
  String get videoPlayerFullScreen => 'Full screen';

  @override
  String get videoPlayerExitFullScreen => 'Exit full screen';

  @override
  String get videoPlayerPlaybackSpeed => 'Playback speed';

  @override
  String get videoPlayerLoadFailed => 'Failed to load video';

  @override
  String get profileAppearanceLanguageLabel => 'Language';

  @override
  String get systemSettingsTitle => 'System settings';

  @override
  String get systemSettingsSubtitle => 'Personalize your app experience';

  @override
  String get systemSettingsOpen => 'Open system settings';

  @override
  String get systemSettingsAppearance => 'Appearance and color';

  @override
  String get systemSettingsAppearanceHint =>
      'Choose the appearance and accent that suit you';

  @override
  String get systemSettingsTypography => 'Type and reading';

  @override
  String get systemSettingsTypographyHint =>
      'Change the font and text size across the app';

  @override
  String get systemSettingsFont => 'Font family';

  @override
  String get systemSettingsFontSystem => 'System font';

  @override
  String get systemSettingsFontSystemHint => 'Use the device\'s default font';

  @override
  String get systemSettingsFontPreview => 'English and نص عربي 123';

  @override
  String get systemSettingsBrowseFonts => 'Tap to choose a font family';

  @override
  String get systemSettingsSuggestedFonts => 'Suggested';

  @override
  String get systemSettingsFontLibrary => 'Choose a font family';

  @override
  String get systemSettingsFontLibraryHint =>
      'Names load gradually; the font is loaded only after selection';

  @override
  String get systemSettingsFontSearchHint => 'Search by font name';

  @override
  String get systemSettingsFontNoResults => 'No matching font found';

  @override
  String get systemSettingsFontLoadError => 'The font list could not be loaded';

  @override
  String get systemSettingsRetry => 'Try again';

  @override
  String get systemSettingsTextSize => 'Text size';

  @override
  String get systemSettingsTextCompact => 'Small';

  @override
  String get systemSettingsTextStandard => 'Standard';

  @override
  String get systemSettingsTextLarge => 'Large';

  @override
  String get systemSettingsLanguageHint =>
      'The interface language and direction update immediately';

  @override
  String get systemSettingsLanguageSystemHint =>
      'Automatically follow the device language';

  @override
  String get systemSettingsPreviewTitle => 'Live preview';

  @override
  String get systemSettingsReset => 'Restore default settings';

  @override
  String get documentCenterTitle => 'Document Center';

  @override
  String get documentCenterSubtitle =>
      'Import, export, report composition and printing';

  @override
  String get documentCenterTabImport => 'Import Data';

  @override
  String get documentCenterTabExport => 'Export Data';

  @override
  String get documentCenterTabReports => 'Reports & Printing';

  @override
  String get documentImportSelectFile => 'Select File';

  @override
  String get documentImportSelectFileHint =>
      'Select a CSV, XLSX, or JSON file to import';

  @override
  String documentImportFileSelected(String fileName) {
    return 'Selected file: $fileName';
  }

  @override
  String documentImportDetectedFormat(String format) {
    return 'Detected format: $format';
  }

  @override
  String get documentImportSourceColumns => 'Source columns';

  @override
  String get documentImportTargetSchema => 'Target schema';

  @override
  String get documentImportValidateButton => 'Validate Dataset';

  @override
  String get documentImportGuidedWizardButton => 'Guided streaming import';

  @override
  String get documentImportStreamingWorkerLabel => 'Streaming worker';

  @override
  String get documentImportLegacyWorkerLabel => 'In-memory import';

  @override
  String get documentImportCommitButton => 'Commit Import';

  @override
  String get documentImportPreviewTitle => 'Validation Preview';

  @override
  String documentImportValidRows(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Valid rows: $countString';
  }

  @override
  String documentImportInvalidRows(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Invalid rows: $countString';
  }

  @override
  String documentImportSuccessMessage(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Successfully imported $countString records';
  }

  @override
  String documentImportErrorMessage(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Import validation failed with $countString errors';
  }

  @override
  String get documentExportDatasetLabel => 'Select Dataset';

  @override
  String get documentExportFormatLabel => 'Export Format';

  @override
  String get documentExportColumnsLabel => 'Select Columns';

  @override
  String get documentExportNeutralizeFormulas =>
      'Protect against spreadsheet formula injection';

  @override
  String get documentExportButton => 'Export Document';

  @override
  String documentExportSuccess(int bytes) {
    final intl.NumberFormat bytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String bytesString = bytesNumberFormat.format(bytes);

    return 'Export completed ($bytesString bytes)';
  }

  @override
  String get documentReportsSelectTemplate => 'Report Template';

  @override
  String get documentReportsSales => 'Sales Summary Report';

  @override
  String get documentReportsInventory => 'Inventory Movement Report';

  @override
  String get documentReportsStatement => 'Supplier Account Statement';

  @override
  String get documentReportsInvoice => 'Commercial Tax Invoice';

  @override
  String get documentReportsGeneral => 'General Activity Log';

  @override
  String get documentReportsGeneratePdf => 'Generate PDF';

  @override
  String get documentReportsPrintSystem => 'System Print';

  @override
  String get documentReportsPrintThermal => 'Thermal Print (ESC/POS)';

  @override
  String get documentReportsThermalSuccess =>
      'Document sent to thermal printer';

  @override
  String get documentReportsPreviewTitle => 'Report Preview';

  @override
  String get collectionsImportAction => 'Import Collections';

  @override
  String get bookmarksImportAction => 'Import Bookmarks';

  @override
  String get documentImportDatasetLabel => 'Target Dataset';

  @override
  String get documentImportDuplicatePolicyLabel => 'Duplicate Handling Policy';

  @override
  String get documentImportPolicySkip => 'Skip Duplicates';

  @override
  String get documentImportPolicyUpdate => 'Update Existing';

  @override
  String get documentImportPolicyCreate => 'Create New Copies';

  @override
  String documentImportCreatedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Created: $countString';
  }

  @override
  String documentImportUpdatedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Updated: $countString';
  }

  @override
  String documentImportSkippedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Skipped: $countString';
  }

  @override
  String documentImportFailedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Failed: $countString';
  }

  @override
  String get documentImportSummaryTitle => 'Import Result Summary';

  @override
  String get documentImportCloseButton => 'Close';

  @override
  String get routeNotFoundTitle => 'Page Not Found';

  @override
  String routeNotFoundMessage(String location) {
    return 'No page matches $location.';
  }

  @override
  String get routeNotFoundHomeAction => 'Go to Home';

  @override
  String get exitAppTitle => 'Exit app?';

  @override
  String get exitAppMessage => 'Press Exit to close the app.';

  @override
  String get exitAppConfirm => 'Exit';

  @override
  String get documentImportDemoSales => 'Sales (Demo)';

  @override
  String get documentProgressReading => 'Reading document…';

  @override
  String get documentProgressParsing => 'Parsing document…';

  @override
  String documentProgressValidating(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Validating $currentString of $totalString…';
  }

  @override
  String get documentProgressCommitting => 'Saving imported records…';

  @override
  String get documentReportPdfFailure => 'The PDF could not be generated.';

  @override
  String documentThermalSuccessBytes(int bytes) {
    final intl.NumberFormat bytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String bytesString = bytesNumberFormat.format(bytes);

    return 'Document sent to the thermal printer ($bytesString bytes)';
  }

  @override
  String get documentThermalFailure =>
      'The document could not be sent to the thermal printer.';

  @override
  String get documentFileReadFailure => 'The selected file could not be read.';

  @override
  String get documentImportValidationFailure =>
      'The document is damaged, unsupported, or does not match the selected dataset.';

  @override
  String get documentImportCommitFailure =>
      'The validated rows could not be saved. No partial import was kept.';

  @override
  String get documentExportFailure => 'The document could not be exported.';

  @override
  String get documentSaveFailure => 'The exported file could not be saved.';

  @override
  String get documentImportWizardTitle => 'Guided Import Wizard';

  @override
  String get documentImportGuideTitle => 'Import Guide & Field Reference';

  @override
  String get documentImportHowItWorks => 'How Import Works';

  @override
  String get documentImportStep1Title => '1. File Preparation';

  @override
  String get documentImportStep1Desc =>
      'Use CSV, XLSX, or JSON files encoded in UTF-8. Maximum file size is 10 MB (up to 100,000 records).';

  @override
  String get documentImportStep2Title => '2. Automatic Field Mapping';

  @override
  String get documentImportStep2Desc =>
      'Column headers in Arabic or English are automatically recognized and matched with system fields.';

  @override
  String get documentImportStep3Title => '3. Data Preview & Policy';

  @override
  String get documentImportStep3Desc =>
      'Preview sample rows, verify required fields, and select how to resolve duplicates (skip, update, or create).';

  @override
  String get documentImportStep4Title => '4. Non-Blocking Background Execution';

  @override
  String get documentImportStep4Desc =>
      'Import runs smoothly in the background. You can leave this wizard or navigate between screens without aborting.';

  @override
  String get documentImportSupportedFields => 'Supported Fields & Schema';

  @override
  String get documentImportRequiredBadge => 'Required';

  @override
  String get documentImportOptionalBadge => 'Optional';

  @override
  String get documentImportUniqueBadge => 'Unique';

  @override
  String documentImportFieldType(String type) {
    return 'Type: $type';
  }

  @override
  String documentImportAliases(String aliases) {
    return 'Accepted Headers: $aliases';
  }

  @override
  String documentImportExample(String example) {
    return 'Example: $example';
  }

  @override
  String get documentImportSampleCsvButton => 'Download / Copy Sample CSV';

  @override
  String get documentImportSampleCsvCopied =>
      'Sample CSV template copied to clipboard';

  @override
  String get documentImportContinueBackground => 'Continue in Background';

  @override
  String get documentImportOperationsCenterTitle => 'Import Operations Center';

  @override
  String get documentImportActiveJobs => 'Active Jobs';

  @override
  String get documentImportJobHistory => 'Job History';

  @override
  String get documentImportNoActiveJobs => 'No active background import jobs.';

  @override
  String get documentImportNoJobHistory => 'No import history recorded yet.';

  @override
  String get documentImportClearHistory => 'Clear History';

  @override
  String get documentImportRetryButton => 'Retry Import';

  @override
  String get documentImportCancelButton => 'Cancel Job';

  @override
  String get documentImportStatusPending => 'Pending';

  @override
  String get documentImportStatusValidating => 'Validating';

  @override
  String get documentImportStatusRunning => 'Running';

  @override
  String get documentImportStatusCompleted => 'Completed';

  @override
  String get documentImportStatusFailed => 'Failed';

  @override
  String get documentImportStatusCancelled => 'Cancelled';

  @override
  String get documentImportColumnMappingTitle => 'Column Mapping';

  @override
  String get documentImportSourceColumn => 'Source Column';

  @override
  String get documentImportTargetColumn => 'Target Field';

  @override
  String get documentImportIgnoreColumn => 'Ignore (Do not import)';

  @override
  String documentImportRequiredMissingWarning(String field) {
    return 'Warning: Required field \"$field\" is not mapped to any column.';
  }

  @override
  String documentImportDuplicateTargetWarning(String field) {
    return 'Target field \"$field\" cannot be mapped to multiple columns.';
  }

  @override
  String documentImportBackgroundNotification(int current, int total) {
    return 'Import is running in the background ($current/$total)...';
  }

  @override
  String get documentImportUnmappedColumns =>
      'These source columns are not mapped and will be ignored:';

  @override
  String get accountsSwitchTitle => 'Accounts';

  @override
  String get accountsSwitchAction => 'Switch account';

  @override
  String get accountsSwitchSubtitle => 'Switch between signed-in accounts';

  @override
  String get accountsAddAction => 'Add another account';

  @override
  String get accountsActiveBadge => 'Active';

  @override
  String get accountsRemoveAction => 'Sign out of this account';

  @override
  String get appLockTitle => 'App Lock';

  @override
  String get appLockSubtitle => 'Require a 4-digit passcode to open the app';

  @override
  String get appLockEnterPasscode => 'Enter your passcode';

  @override
  String get appLockSetPasscode => 'Set a 4-digit passcode';

  @override
  String get appLockConfirmPasscode => 'Confirm your passcode';

  @override
  String get appLockCurrentPasscode => 'Enter current passcode';

  @override
  String get appLockMismatch => 'Passcodes do not match. Try again.';

  @override
  String get appLockWrongPasscode => 'Incorrect passcode. Try again.';

  @override
  String appLockLockedOut(int seconds) {
    return 'Too many attempts. Try again in ${seconds}s.';
  }

  @override
  String get appLockChangePasscode => 'Change passcode';

  @override
  String get appLockAutoLockTitle => 'Auto-lock';

  @override
  String get appLockTimeoutImmediate => 'Immediately';

  @override
  String get appLockTimeout1Min => 'After 1 minute';

  @override
  String get appLockTimeout5Min => 'After 5 minutes';

  @override
  String get appLockTimeout15Min => 'After 15 minutes';

  @override
  String get appLockLockNow => 'Lock now';

  @override
  String get appLockBiometricsTitle => 'Unlock with fingerprint / Face ID';

  @override
  String get appLockBiometricsSubtitle =>
      'Use device biometrics for faster unlock';

  @override
  String get appLockBiometricsReason => 'Authenticate to unlock the app';

  @override
  String get appLockEnabledBadge => 'On';

  @override
  String get appLockDisabledBadge => 'Off';

  @override
  String get activationTitle => 'Subscription & Activation';

  @override
  String get activationSubtitle =>
      'Manage your plan, usage limits, and license keys';

  @override
  String get activationCurrentPlan => 'Current plan';

  @override
  String get activationPlanFree => 'Free';

  @override
  String get activationPlanPro => 'Pro';

  @override
  String get activationPlanEnterprise => 'Enterprise';

  @override
  String activationExpiresOn(String date) {
    return 'Expires on $date';
  }

  @override
  String get activationLifetime => 'Lifetime / No expiration';

  @override
  String get activationOfflineGrace => 'Offline grace mode active';

  @override
  String get activationUsageLimits => 'Usage limits';

  @override
  String get activationBookmarksQuota => 'Bookmarks';

  @override
  String get activationCollectionsQuota => 'Collections';

  @override
  String get activationDocumentsQuota => 'Documents';

  @override
  String get activationUnlimited => 'Unlimited';

  @override
  String get activationPaidFeatures => 'Included features';

  @override
  String get activationRedeemTitle => 'Activate with license key';

  @override
  String get activationRedeemHint => 'Enter license key (e.g. PRO-2026-DEMO)';

  @override
  String get activationRedeemButton => 'Activate';

  @override
  String get activationRedeemSuccess => 'Plan activated successfully!';

  @override
  String get activationRedeemInvalid => 'Invalid or already used license key.';

  @override
  String get activationUpgradeButton => 'Upgrade';

  @override
  String activationQuotaExceeded(int limit) {
    return 'You reached the $limit limit on your current plan. Upgrade to add more.';
  }

  @override
  String get activationRefresh => 'Refresh status';

  @override
  String activationMultiAccountLimit(int limit) {
    return 'Free plan allows up to $limit accounts. Upgrade to add more.';
  }

  @override
  String get activationDeviceCodeTitle => 'Device Code';

  @override
  String get activationDeviceCodeSubtitle =>
      'Send this code to receive a single-device license key.';

  @override
  String get activationDeviceCodeCopy => 'Copy';

  @override
  String get activationDeviceCodeCopied => 'Device code copied';

  @override
  String get activationAccountsQuota => 'Accounts';

  @override
  String get activationFeatureUnlimitedBookmarks => 'Unlimited bookmarks';

  @override
  String get activationFeatureUnlimitedCollections => 'Unlimited collections';

  @override
  String get activationFeatureDocumentExport => 'Document export';

  @override
  String get activationFeatureCloudSync => 'Cloud sync';

  @override
  String get activationFeatureMultiAccount => 'Unlimited accounts';

  @override
  String get activationPasteButton => 'Paste';

  @override
  String get bookmarksPrintAction => 'Print bookmarks';

  @override
  String get bookmarksPrintEmpty => 'No bookmarks to print';

  @override
  String get barcodeQrScannerTitle => 'Scan Code';

  @override
  String get barcodeQrBatchScannerTitle => 'Batch Scan';

  @override
  String get barcodeQrScanHint =>
      'Align the barcode or QR code inside the frame';

  @override
  String get barcodeQrInvalidData =>
      'Invalid data for selected barcode format.';

  @override
  String get barcodeQrGeneratorContentLabel => 'Content';

  @override
  String get barcodeQrGeneratorFormatLabel => 'Format';

  @override
  String get barcodeQrGeneratorEmptyHint => 'Enter content to generate a code.';

  @override
  String get barcodeQrCopyAction => 'Copy';

  @override
  String get barcodeQrSharePngAction => 'Share PNG';

  @override
  String get barcodeQrShareSvgAction => 'Share SVG';

  @override
  String get barcodeQrCameraPermissionTitle => 'Camera Permission Required';

  @override
  String get barcodeQrCameraPermissionMessage =>
      'Grant camera access to scan barcodes and QR codes.';

  @override
  String get barcodeQrOpenSettingsAction => 'Open Settings';

  @override
  String get barcodeQrPickGalleryAction => 'Scan from Gallery';

  @override
  String barcodeQrBatchDoneAction(int count) {
    return 'Done ($count)';
  }

  @override
  String get barcodeQrBatchEmptyHint =>
      'Scan codes continuously to add them to the list.';

  @override
  String get barcodeQrScanFieldTooltip => 'Scan barcode or QR code';

  @override
  String get barcodeQrShowQrTooltip => 'Show QR code';

  @override
  String get navWorkspace => 'Workspace';

  @override
  String get hubAllTab => 'All';

  @override
  String get hubSearchHint => 'Search services...';

  @override
  String get hubHeroTitle => 'Services & Tools Hub';

  @override
  String get hubHeroSubtitle =>
      'Quick access to all enabled modules and utilities';

  @override
  String get hubFeaturedLabel => 'Featured';

  @override
  String get hubGridViewTooltip => 'Grid view';

  @override
  String get hubListViewTooltip => 'List view';

  @override
  String get hubEmptyMessage => 'No features enabled yet';

  @override
  String get homeQuickDocuments => 'Documents';

  @override
  String get homeSuggestedLabel => 'Suggested';

  @override
  String get homeItemFallbackLabel => 'Item';

  @override
  String get homeCategoriesTitle => 'Categories';

  @override
  String get homeActivitySummaryEyebrow => 'ACTIVITY SUMMARY';

  @override
  String get homeWorkspaceOverviewTitle => 'Workspace Overview';

  @override
  String homeWorkspaceOverviewSummary(int totalCount, int recentCount) {
    return 'Total items: $totalCount • Recent items: $recentCount';
  }

  @override
  String get homeFilterRecent => 'Recent';

  @override
  String get homeFilterFeatured => 'Featured';

  @override
  String get homeNoItemsYet =>
      'No items yet. Start adding content from your features.';

  @override
  String get homeNoMatchingItems => 'No matching items.';

  @override
  String get homeRecentItemsTitle => 'Recent Items';

  @override
  String get activationItemsQuota => 'Items';

  @override
  String get reportPrintEmpty => 'No items to print';

  @override
  String get barcodeQrHubTitle => 'Barcode & QR';

  @override
  String get barcodeQrHubSubtitle => 'Scan, generate, inspect & labels';

  @override
  String get barcodeQrStudioTitle => 'Barcode & QR Studio';

  @override
  String get barcodeQrTabScan => 'Scan';

  @override
  String get barcodeQrTabGenerate => 'Generate';

  @override
  String get barcodeQrTabInspect => 'Inspect';

  @override
  String get barcodeQrTabHistory => 'History';

  @override
  String get barcodeQrSingleScan => 'Single Scan';

  @override
  String get barcodeQrInputFieldLabel => 'Barcode Input Field (with Scan)';

  @override
  String get barcodeQrInputFieldHint => 'Or scan with camera';

  @override
  String get barcodeQrRecentScansTitle => 'Recent Scan Results';

  @override
  String get barcodeQrRecentScansEmpty =>
      'Tap Single Scan or Batch Scan to decode and inspect codes.';

  @override
  String get barcodeQrAllFormatsLabel => 'All Formats (13)';

  @override
  String get barcodeQrTemplatesLabel => 'Templates';

  @override
  String get barcodeQrZatcaSampleLabel => 'ZATCA';

  @override
  String get barcodeQrInspectorTitle => 'Smart Payload Inspector';

  @override
  String get barcodeQrInspectorPasteLabel =>
      'Paste raw barcode/QR text to inspect';

  @override
  String get barcodeQrPrintableSheetTitle => 'Printable Label Sheet (SVG)';

  @override
  String get barcodeQrCopiedSnack => 'Copied';

  @override
  String get barcodeQrCopiedClipboardSnack => 'Copied to clipboard';

  @override
  String get barcodeQrSearchHistoryHint => 'Search history...';

  @override
  String get barcodeQrClearHistoryTooltip => 'Clear all';

  @override
  String get barcodeQrHistoryEmpty => 'No history entries';

  @override
  String get barcodeQrHistoryScanned => 'Scanned';

  @override
  String get barcodeQrHistoryGenerated => 'Generated';

  @override
  String barcodeQrInvalidDataForFormat(String format) {
    return 'Invalid data for $format';
  }

  @override
  String get barcodeQrLabelSheetSvgCopied => 'Label sheet SVG copied';

  @override
  String get barcodeQrColumnsLabel => 'Columns';

  @override
  String get barcodeQrLabelTitleOptional => 'Label Title (optional)';

  @override
  String get barcodeQrLabelDataRequired => 'Label Data *';

  @override
  String get barcodeQrAddAction => 'Add';

  @override
  String get barcodeQrLabelSheetEmpty =>
      'Add at least one label to build a printable SVG sheet.';

  @override
  String get barcodeQrCopySvgAction => 'Copy SVG';

  @override
  String get barcodeQrShareSvgSheetAction => 'Share SVG Sheet';

  @override
  String get barcodeQrPayloadCopiedSnack => 'Payload copied';

  @override
  String get barcodeQrPayloadTemplateLabel => 'Payload Template';

  @override
  String get barcodeQrCompleteFieldsHint =>
      'Complete required fields to preview QR';

  @override
  String get barcodeQrSavedHistorySnack => 'Saved to history';

  @override
  String get barcodeQrSaveAction => 'Save';

  @override
  String get barcodeQrOpenInGenerator => 'Open in Generator';

  @override
  String get barcodeQrYes => 'Yes';

  @override
  String get barcodeQrNo => 'No';

  @override
  String get barcodeQrTemplateUrl => 'URL';

  @override
  String get barcodeQrTemplateWifi => 'Wi-Fi';

  @override
  String get barcodeQrTemplateVCard => 'vCard';

  @override
  String get barcodeQrTemplateZatca => 'ZATCA';

  @override
  String get barcodeQrTemplateEvent => 'Event';

  @override
  String get barcodeQrTemplateEmail => 'Email';

  @override
  String get barcodeQrTemplatePhone => 'Phone';

  @override
  String get barcodeQrTemplateSms => 'SMS';

  @override
  String get barcodeQrTemplateGeo => 'Geo';

  @override
  String get barcodeQrFieldUrlRequired => 'URL *';

  @override
  String get barcodeQrFieldSsidRequired => 'Network SSID *';

  @override
  String get barcodeQrFieldPassword => 'Password';

  @override
  String get barcodeQrFieldSecurity => 'Security';

  @override
  String get barcodeQrSecurityNone => 'None';

  @override
  String get barcodeQrFieldHidden => 'Hidden';

  @override
  String get barcodeQrFieldFullNameRequired => 'Full Name *';

  @override
  String get barcodeQrFieldOrganization => 'Organization';

  @override
  String get barcodeQrFieldWebsite => 'Website';

  @override
  String get barcodeQrFieldSellerNameRequired => 'Seller Name *';

  @override
  String get barcodeQrFieldVatNumberRequired => 'VAT Number *';

  @override
  String get barcodeQrFieldTimestampIso => 'Timestamp (ISO-8601)';

  @override
  String get barcodeQrFieldInvoiceTotal => 'Invoice Total';

  @override
  String get barcodeQrFieldVatTotal => 'VAT Total';

  @override
  String get barcodeQrFieldEventSummaryRequired => 'Event Summary *';

  @override
  String get barcodeQrFieldStartRequired => 'Start (YYYYMMDDTHHMMSSZ) *';

  @override
  String get barcodeQrFieldEndRequired => 'End (YYYYMMDDTHHMMSSZ) *';

  @override
  String get barcodeQrFieldLocation => 'Location';

  @override
  String get barcodeQrFieldDescription => 'Description';

  @override
  String get barcodeQrFieldEmailRequired => 'Email Address *';

  @override
  String get barcodeQrFieldSubject => 'Subject';

  @override
  String get barcodeQrFieldBody => 'Body';

  @override
  String get barcodeQrFieldPhoneRequired => 'Phone Number *';

  @override
  String get barcodeQrFieldMessage => 'Message';

  @override
  String get barcodeQrFieldLatitudeRequired => 'Latitude *';

  @override
  String get barcodeQrFieldLongitudeRequired => 'Longitude *';

  @override
  String get barcodeQrPayloadUrlTitle => 'Web URL';

  @override
  String get barcodeQrPayloadUrlField => 'URL';

  @override
  String get barcodeQrPayloadSchemeField => 'Scheme';

  @override
  String get barcodeQrPayloadWifiTitle => 'Wi-Fi Network';

  @override
  String get barcodeQrPayloadSsidField => 'SSID';

  @override
  String get barcodeQrPayloadVCardTitle => 'Contact Card (vCard)';

  @override
  String get barcodeQrPayloadNameField => 'Name';

  @override
  String get barcodeQrPayloadEmailTitle => 'Email';

  @override
  String get barcodeQrPayloadToField => 'To';

  @override
  String get barcodeQrPayloadPhoneTitle => 'Phone Number';

  @override
  String get barcodeQrPayloadNumberField => 'Number';

  @override
  String get barcodeQrPayloadSmsTitle => 'SMS Message';

  @override
  String get barcodeQrPayloadGeoTitle => 'Geographic Location';

  @override
  String get barcodeQrPayloadLatitudeField => 'Latitude';

  @override
  String get barcodeQrPayloadLongitudeField => 'Longitude';

  @override
  String get barcodeQrPayloadZatcaTitle => 'ZATCA E-Invoice (TLV)';

  @override
  String get barcodeQrPayloadSellerField => 'Seller';

  @override
  String get barcodeQrPayloadVatNumberField => 'VAT Number';

  @override
  String get barcodeQrPayloadTimestampField => 'Timestamp';

  @override
  String get barcodeQrPayloadTotalField => 'Total';

  @override
  String get barcodeQrPayloadVatField => 'VAT';

  @override
  String get barcodeQrPayloadCalendarTitle => 'Calendar Event';

  @override
  String get barcodeQrPayloadSummaryField => 'Summary';

  @override
  String get barcodeQrPayloadStartField => 'Start';

  @override
  String get barcodeQrPayloadEndField => 'End';

  @override
  String get barcodeQrPayloadGs1Title => 'GS1 Supply Chain';

  @override
  String get barcodeQrPayloadBatchField => 'Batch/Lot (10)';

  @override
  String get barcodeQrPayloadExpiryField => 'Expiry (17)';

  @override
  String get barcodeQrPayloadSerialField => 'Serial (21)';

  @override
  String barcodeQrPayloadPaymentTitle(String scheme) {
    return 'Payment ($scheme)';
  }

  @override
  String get barcodeQrPayloadPayeeField => 'Payee';

  @override
  String get barcodeQrPayloadAccountField => 'Account / IBAN';

  @override
  String get barcodeQrPayloadAmountField => 'Amount';

  @override
  String get barcodeQrPayloadReferenceField => 'Reference';

  @override
  String get barcodeQrPayloadPlainTextTitle => 'Plain Text';

  @override
  String barcodeQrPayloadCharCount(int count) {
    return '$count chars';
  }

  @override
  String get productsUiSearchHint => 'Search by name, SKU, or barcode...';

  @override
  String get productsUiEmptyTitle => 'No products found';

  @override
  String get productsUiEmptySubtitle => 'Try adjusting your search or filters.';

  @override
  String get productsUiInStock => 'In stock';

  @override
  String get productsUiLowStock => 'Low stock';

  @override
  String get productsUiOutOfStock => 'Out of stock';

  @override
  String get productsUiServiceLabel => 'Service';

  @override
  String get productsUiArchivedLabel => 'Archived';

  @override
  String productsUiSkuLabel(String sku) {
    return 'SKU: $sku';
  }

  @override
  String productsUiVariantsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count variants',
      one: '1 variant',
      zero: 'No variants',
    );
    return '$_temp0';
  }

  @override
  String get productsUiSelectProductTitle => 'Select product';

  @override
  String get inventoryTitle => 'Inventory Stocktake';

  @override
  String get inventoryNewSession => 'New Stocktake';

  @override
  String get inventoryWarehouseName => 'Warehouse Name';

  @override
  String get inventoryStocktakeNumber => 'Stocktake Number';

  @override
  String get inventoryCreateAction => 'Create Session';

  @override
  String get inventoryNoSessionsTitle => 'No stocktake sessions yet';

  @override
  String get inventoryNoSessionsSubtitle =>
      'Create a new warehouse stocktake to begin counting.';

  @override
  String get inventoryImportFile => 'Import File';

  @override
  String get inventoryAddCount => 'Add Count';

  @override
  String get inventoryApprovePost => 'Approve & Post';

  @override
  String get inventoryPrintReport => 'Print Report';

  @override
  String get inventoryMainQty => 'Main Qty';

  @override
  String get inventorySubQty => 'Sub Qty';

  @override
  String get inventoryAnalyticalQty => 'Analytical Qty';

  @override
  String get inventorySubPerMain => 'Sub / Main';

  @override
  String get inventoryAnalyticalPerSub => 'Analytical / Sub';

  @override
  String get inventoryCounterName => 'Counter Name';

  @override
  String inventoryVarianceLabel(int variance) {
    return 'Variance: $variance';
  }

  @override
  String get inventoryApprovedSuccess =>
      'Stocktake approved and posted to inventory.';

  @override
  String get inventoryItemNumber => 'Item Number';

  @override
  String get inventoryItemName => 'Item Name';

  @override
  String get inventoryTotalLabel => 'Total';

  @override
  String get inventoryExpectedLabel => 'Expected';

  @override
  String get inventoryVarianceColumn => 'Variance';

  @override
  String get inventoryResolveConflict => 'Resolve Conflict';

  @override
  String get inventoryHubSubtitle => 'Warehouse stocktake & multi-counter sync';

  @override
  String get inventoryScanBarcode => 'Scan Barcode';

  @override
  String inventoryBarcodeNotFound(String barcode) {
    return 'No product found for barcode: $barcode';
  }

  @override
  String get inventorySearchHint => 'Search by SKU or name...';

  @override
  String get inventoryFilterAll => 'All';

  @override
  String get inventoryFilterMatched => 'Matched';

  @override
  String get inventoryFilterVariance => 'Variance';

  @override
  String get inventoryFilterConflict => 'Conflict';

  @override
  String get inventoryFilterUnlinked => 'Unlinked';

  @override
  String get inventoryFilterNotCounted => 'Not Counted';

  @override
  String get inventoryStatusNotCounted => 'Not Counted';

  @override
  String get inventoryStatusMatched => 'Matched';

  @override
  String get inventoryStatusOverage => 'Overage';

  @override
  String get inventoryStatusShortage => 'Shortage';

  @override
  String get inventoryStatusConflict => 'Conflict';

  @override
  String get inventoryStatusUnlinked => 'Unlinked';

  @override
  String get inventoryRecount => 'Recount';

  @override
  String inventoryStockMovedDuringCount(int expected, int current) {
    return 'System stock changed during count ($expected -> $current)';
  }

  @override
  String get inventoryCloseCounting => 'Close Counting';

  @override
  String get inventoryCancelSession => 'Cancel Session';

  @override
  String get stockCountTitle => 'Stock Count';

  @override
  String get stockCountSubtitle => 'Physical inventory & variance';

  @override
  String get stockCountEmptySessions => 'No stock count sessions yet';

  @override
  String get stockCountEmptySessionsHint =>
      'Create a new session or import book quantities to start counting.';

  @override
  String get stockCountNewSession => 'New Session';

  @override
  String get stockCountSessionTitle => 'Session Title';

  @override
  String get stockCountSessionTitleHint => 'e.g. Q4 Main Warehouse Audit';

  @override
  String get stockCountWarehouse => 'Warehouse / Location';

  @override
  String get stockCountWarehouseHint => 'e.g. Main Warehouse A';

  @override
  String get stockCountCreateAction => 'Create Session';

  @override
  String get stockCountStatusDraft => 'Draft';

  @override
  String get stockCountStatusInProgress => 'In Progress';

  @override
  String get stockCountStatusCompleted => 'Completed';

  @override
  String get stockCountScanSingle => 'Scan Barcode';

  @override
  String get stockCountScanBatch => 'Batch Scan';

  @override
  String get stockCountImportItems => 'Import Items';

  @override
  String get stockCountExportPdf => 'Export PDF';

  @override
  String get stockCountExportExcel => 'Export Excel';

  @override
  String get stockCountExportCsv => 'Export CSV';

  @override
  String get stockCountPrintReceipt => 'Print Receipt';

  @override
  String get stockCountFinalize => 'Finalize Count';

  @override
  String get stockCountFinalizeConfirm =>
      'Finalize this stock count session? Counts will be locked.';

  @override
  String get stockCountAddItem => 'Add Item';

  @override
  String get stockCountItemName => 'Item Name';

  @override
  String get stockCountItemSku => 'SKU';

  @override
  String get stockCountItemBarcode => 'Barcode';

  @override
  String get stockCountExpectedQty => 'Book Qty';

  @override
  String get stockCountCountedQty => 'Counted Qty';

  @override
  String get stockCountVariance => 'Variance';

  @override
  String get stockCountMatchedLabel => 'Matched';

  @override
  String get stockCountDiscrepancyLabel => 'Discrepancies';

  @override
  String get stockCountTotalItemsLabel => 'Items';

  @override
  String get stockCountFilterAll => 'All';

  @override
  String get stockCountFilterMatched => 'Matched';

  @override
  String get stockCountFilterVariance => 'Variance';

  @override
  String get stockCountFilterUncounted => 'Uncounted';

  @override
  String get stockCountSearchHint => 'Search by name, SKU, or barcode...';

  @override
  String stockCountBarcodeUnknown(String barcode) {
    return 'Barcode \"$barcode\" is not in this session. Add it?';
  }

  @override
  String stockCountBatchApplied(int count) {
    return 'Applied $count scanned items';
  }

  @override
  String get stockCountEmptyItems => 'No items in this session';

  @override
  String get stockCountSessionTitleRequired => 'Session title is required';

  @override
  String get stockCountWarehouseRequired => 'Warehouse name is required';

  @override
  String stockCountExportedMessage(String format) {
    return 'Report prepared ($format)';
  }

  @override
  String stockCountImportedMessage(int count) {
    return 'Imported $count items successfully';
  }

  @override
  String get stockCountMainQty => 'Main Qty';

  @override
  String get stockCountSubQty => 'Sub Qty';

  @override
  String get stockCountAnalyticalQty => 'Analytical Qty';

  @override
  String get stockCountSubFactor => 'Sub Pack Factor';

  @override
  String get stockCountAnalyticalFactor => 'Analytical Pack Factor';

  @override
  String stockCountNormalizedPreview(int main, int sub, int analytical) {
    return 'Normalized: $main Main · $sub Sub · $analytical Analytical';
  }

  @override
  String get stockCountQuickScanHint => 'Scan or type barcode / SKU + Enter';

  @override
  String get stockCountActiveUnit => 'Count Unit';

  @override
  String get stockCountMatchExpected => 'Match Book';

  @override
  String get stockCountResetZero => 'Reset';

  @override
  String get stockCountInlineScanner => 'Quick Camera';

  @override
  String get stockCountProgressLabel => 'Progress';

  @override
  String get stockCountActiveSessions => 'Active';

  @override
  String get stockCountCompletedSessions => 'Completed';

  @override
  String get stockCountDeleteSessionConfirm =>
      'Delete this stock count session and all its items?';

  @override
  String get stockCountQuickMode => 'Quick Count';

  @override
  String get stockCountLastScanned => 'Last Counted';

  @override
  String get stockCountTapToCountHint => 'Tap +1 · Long-press to edit';

  @override
  String get stockCountMergeSessions => 'Merge Sessions';

  @override
  String get stockCountCompareSessions => 'Compare (A vs B)';

  @override
  String get stockCountSelectTwoSessions =>
      'Select 2 sessions to compare or 2+ to merge';

  @override
  String get stockCountMergeTitleHint => 'Merged session title';

  @override
  String stockCountMergedSuccess(int count, int overlap) {
    return 'Merged $count sessions ($overlap shared items)';
  }

  @override
  String get stockCountComparisonTitle => 'Count Comparison';

  @override
  String get stockCountCounterA => 'Counter A';

  @override
  String get stockCountCounterB => 'Counter B';

  @override
  String get stockCountConflictsOnly => 'Conflicts';

  @override
  String get stockCountOnlyInOne => 'Single Side';

  @override
  String get stockCountDiffLabel => 'Diff';

  @override
  String get commonUndo => 'Undo';

  @override
  String get stockCountFilterCompleted => 'Completed';

  @override
  String get stockCountSyncing => 'Syncing...';

  @override
  String get stockCountSyncError => 'Sync error';

  @override
  String get stockCountSyncedLabel => 'Synced';

  @override
  String stockCountSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get stockCountSwipeMatch => 'Match';

  @override
  String get stockCountSwipeReset => 'Reset';

  @override
  String stockCountUndoMatch(String name) {
    return 'Updated $name';
  }

  @override
  String stockCountUndoDelete(String title) {
    return 'Deleted $title';
  }

  @override
  String get stockCountJumpUncounted => 'Next uncounted';

  @override
  String get stockCountNotesHint => 'Add count note (optional)';

  @override
  String get stockCountUnknownBarcodeTitle => 'Unknown Barcode';

  @override
  String get stockCountUnknownQuickAdd => 'Quick Add New Item';

  @override
  String get stockCountUnknownSearchLink => 'Search & Link Existing SKU';

  @override
  String get stockCountUnknownSkip => 'Skip';

  @override
  String stockCountBarcodeLinked(String name) {
    return 'Barcode linked to $name';
  }

  @override
  String get stockCountResolveAcceptA => 'Accept A';

  @override
  String get stockCountResolveAcceptB => 'Accept B';

  @override
  String get stockCountResolveCustom => 'Custom';

  @override
  String get stockCountConflictResolved => 'Conflict resolved';

  @override
  String get stockCountSessionLockedHint => 'Session finalized (read-only)';

  @override
  String get stockCountSortBy => 'Sort by';

  @override
  String get stockCountSortNameAsc => 'Name (A–Z)';

  @override
  String get stockCountSortRecent => 'Recently updated';

  @override
  String get stockCountSortUncountedFirst => 'Uncounted first';

  @override
  String get stockCountSortVarianceDesc => 'Largest variance';

  @override
  String get stockCountSortProgressDesc => 'Highest progress';

  @override
  String get stockCountSortConflictsFirst => 'Conflicts first';

  @override
  String get stockCountResetFilters => 'Reset filters';

  @override
  String get stockCountNoMatchingResults => 'No matching results';

  @override
  String get stockCountNoMatchingHint =>
      'Try adjusting your search or filter criteria.';

  @override
  String stockCountResultsCount(int count) {
    return '$count results';
  }

  @override
  String get stockCountSyncNow => 'Sync now';

  @override
  String get stockCountItemRequiredFields =>
      'Item name and SKU or barcode are required';

  @override
  String get stockCountIncrementLabel => 'Increase quantity';

  @override
  String get stockCountDecrementLabel => 'Decrease quantity';

  @override
  String get stockCountEditCountLabel => 'Edit quantity';

  @override
  String get stockCountBackspaceLabel => 'Backspace';

  @override
  String get coreSettingsTitle => 'Core Settings';

  @override
  String get coreSettingsSubtitle =>
      'Companies, currencies, and package settings';

  @override
  String get coreSettingsCompaniesSection => 'Companies & Currencies';

  @override
  String get coreSettingsCompaniesDesc =>
      'Create companies, choose active company, and manage currencies';

  @override
  String get coreSettingsDocumentPrintSection => 'PDF Print Settings';

  @override
  String get coreSettingsDocumentPrintDesc =>
      'Header columns, custom footer, and print font';

  @override
  String get coreSettingsCreateCompany => 'Create Company';

  @override
  String get coreSettingsCompanyName => 'Company Name';

  @override
  String get coreSettingsCompanyCode => 'Company Code (Optional)';

  @override
  String get coreSettingsActiveBadge => 'Active';

  @override
  String get coreSettingsSetActive => 'Set Active';

  @override
  String get coreSettingsNoCompanies => 'No companies created yet';

  @override
  String get coreSettingsAddCurrency => 'Add Currency';

  @override
  String get coreSettingsCurrencyCode => 'Currency Code (e.g. SAR)';

  @override
  String get coreSettingsCurrencyName => 'Currency Name';

  @override
  String get coreSettingsCurrencySymbol => 'Symbol';

  @override
  String get coreSettingsExchangeRate => 'Exchange Rate';

  @override
  String get coreSettingsDefaultBadge => 'Default';

  @override
  String get coreSettingsSetDefault => 'Set Default';

  @override
  String get coreSettingsHeaderRight => 'Right Header Column';

  @override
  String get coreSettingsHeaderCenter => 'Center Header Column';

  @override
  String get coreSettingsHeaderLeft => 'Left Header Column';

  @override
  String get coreSettingsFooterText => 'Footer Text';

  @override
  String get coreSettingsFontFamily => 'Print Font Family';

  @override
  String get coreSettingsSave => 'Save Settings';

  @override
  String get coreSettingsReset => 'Reset Defaults';

  @override
  String get coreSettingsSavedMessage => 'Settings saved';

  @override
  String get walletStatementsTitle => 'Wallet Statements';

  @override
  String get walletStatementsClearAll => 'Clear All';

  @override
  String get walletStatementsImportExcel => 'Import Excel';

  @override
  String get walletStatementsImportTooltip => 'Import Excel files';

  @override
  String get walletStatementsEmptyTitle =>
      'Import Wallet Statements (.xlsx / .xls)';

  @override
  String get walletStatementsEmptyMessage =>
      'Select one or multiple overlapping Excel statements to merge, deduplicate, and generate individual account statements.';

  @override
  String get walletStatementsChooseFiles => 'Choose Excel Files';

  @override
  String get walletStatementsErrorTitle => 'Failed to Read File';

  @override
  String get walletStatementsErrorFallback =>
      'An unexpected error occurred while reading the file.';

  @override
  String get walletStatementsRetry => 'Retry';

  @override
  String get walletStatementsSearchHint => 'Search by name or number...';

  @override
  String get walletStatementsNoMatches => 'No matching accounts found.';

  @override
  String get walletStatementsFilesLabel => 'Files';

  @override
  String get walletStatementsTransactionsLabel => 'Transactions';

  @override
  String get walletStatementsDuplicatesLabel => 'Duplicates Skipped';

  @override
  String get walletStatementsAccountsLabel => 'Accounts';

  @override
  String get walletStatementsGapsLabel => 'Balance Gaps';

  @override
  String get walletStatementsAllKinds => 'All Types';

  @override
  String get walletStatementsCurrencyLabel => 'Currency';

  @override
  String get walletStatementsAllCurrencies => 'All Currencies';

  @override
  String get walletStatementsKindSubscriber => 'Subscriber';

  @override
  String get walletStatementsKindMerchantPoint => 'Merchant Point';

  @override
  String get walletStatementsKindExternalWallet => 'External Wallet';

  @override
  String get walletStatementsKindCashAgent => 'Cash Agent';

  @override
  String get walletStatementsKindDepositor => 'Depositor';

  @override
  String get walletStatementsKindRemittanceSender => 'Remittance Sender';

  @override
  String get walletStatementsKindBillSubscriber => 'Bill / Recharge';

  @override
  String get walletStatementsKindBillService => 'Service Category';

  @override
  String get walletStatementsKindInternalFx => 'Internal FX';

  @override
  String get walletStatementsKindUnclassified => 'Other';

  @override
  String get walletStatementsTotalDebit => 'Total Debit';

  @override
  String get walletStatementsTotalCredit => 'Total Credit';

  @override
  String walletStatementsNetBalance(String currency) {
    return 'Net ($currency)';
  }

  @override
  String get walletStatementsExportPdf => 'Export PDF';

  @override
  String get walletStatementsExportExcel => 'Export Excel';

  @override
  String walletStatementsRunningBalance(String balance) {
    return 'Balance: $balance';
  }

  @override
  String walletStatementsReference(String reference) {
    return 'Ref: $reference';
  }

  @override
  String walletStatementsMovementsCount(int count) {
    return '$count tx';
  }

  @override
  String walletStatementsImportSummary(int added, int skipped) {
    return 'Imported $added new transactions ($skipped duplicates skipped)';
  }

  @override
  String get walletStatementsClearConfirmTitle => 'Clear Saved Ledger?';

  @override
  String get walletStatementsClearConfirmMessage =>
      'This will delete all saved wallet accounts and transactions from local storage.';

  @override
  String get walletStatementsSortHighestVolume => 'Highest Volume';

  @override
  String get walletStatementsSortRecent => 'Most Recent';

  @override
  String get walletStatementsSortNameAsc => 'Name (A-Z)';

  @override
  String get walletStatementsSortMostTransactions => 'Most Transactions';

  @override
  String get walletStatementsKindPoint => 'Point';

  @override
  String get walletStatementsKindOther => 'Other / Remittances';

  @override
  String get walletStatementsAddTxTitle => 'Add Transaction';

  @override
  String get walletStatementsAddTxTooltip => 'Add manual transaction';

  @override
  String get walletStatementsAccountTypeLabel => 'Account Type';

  @override
  String get walletStatementsPointNumberLabel => 'Point Number';

  @override
  String get walletStatementsPhoneNumberLabel => 'Phone Number';

  @override
  String get walletStatementsAccountNameOptionalLabel =>
      'Account Name (Optional)';

  @override
  String get walletStatementsTxDirectionLabel => 'Transaction Type';

  @override
  String get walletStatementsTxDebit => 'Debit (Out)';

  @override
  String get walletStatementsTxCredit => 'Credit (In)';

  @override
  String get walletStatementsAmountLabel => 'Amount';

  @override
  String get walletStatementsOperationLabel => 'Operation Description';

  @override
  String get walletStatementsNoteOptionalLabel => 'Note (Optional)';

  @override
  String get walletStatementsSaveTxAction => 'Save Transaction';

  @override
  String get walletStatementsValidationNumberRequired =>
      'Please enter a valid number';

  @override
  String get walletStatementsValidationAmountRequired =>
      'Please enter an amount greater than 0';

  @override
  String get walletStatementsValidationOperationRequired =>
      'Please enter an operation description';

  @override
  String get walletStatementsReassignTitle => 'Move Transaction';

  @override
  String get walletStatementsReassignTooltip => 'Move to another account';

  @override
  String walletStatementsReassignFromLabel(String account) {
    return 'Current account: $account';
  }

  @override
  String get walletStatementsReassignExistingTab => 'Existing Account';

  @override
  String get walletStatementsReassignNewTab => 'New Account';

  @override
  String get walletStatementsSearchAccountHint => 'Search by name or number...';

  @override
  String get walletStatementsNoMatchingAccounts => 'No matching accounts found';

  @override
  String get walletStatementsReassignAction => 'Move Transaction';

  @override
  String get walletStatementsManualTxSavedMessage =>
      'Transaction saved successfully';

  @override
  String get walletStatementsTxReassignedMessage =>
      'Transaction moved to target account';

  @override
  String get walletStatementsSelectMultipleTooltip => 'Select transactions';

  @override
  String get walletStatementsSelectAllTooltip => 'Select all';

  @override
  String walletStatementsSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String walletStatementsMoveSelectedAction(int count) {
    return 'Move ($count) to another account';
  }

  @override
  String walletStatementsReassignBatchSummary(int count, String currency) {
    return '$count selected transactions • $currency';
  }

  @override
  String walletStatementsCurrenciesCount(int count) {
    return '$count currencies';
  }

  @override
  String get walletStatementsImportPhaseReading => 'Reading files...';

  @override
  String walletStatementsImportPhaseParsing(int current, int total) {
    return 'Parsing file $current of $total...';
  }

  @override
  String get walletStatementsImportPhaseCommitting => 'Saving transactions...';

  @override
  String get walletStatementsImportCancelledMessage => 'Import cancelled';

  @override
  String walletStatementsImportFailedFiles(int count) {
    return '$count file(s) failed to import';
  }

  @override
  String get walletStatementsImportScreenTitle => 'Import Wallet Statements';

  @override
  String get walletStatementsSelectFilesAction =>
      'Select Excel Files (.xlsx / .xls)';

  @override
  String walletStatementsSelectedFilesTitle(int count) {
    return 'Selected Files ($count)';
  }

  @override
  String get walletStatementsStartImportAction => 'Start Import';

  @override
  String get walletStatementsRunInBackgroundNote =>
      'You can leave this screen; import will continue in the background.';

  @override
  String get walletStatementsImportResultTitle => 'Import Summary';

  @override
  String get walletStatementsNewMovementsLabel => 'New Movements';

  @override
  String get walletStatementsDuplicatesSkippedLabel => 'Duplicates Skipped';

  @override
  String get walletStatementsAccountsAffectedLabel => 'Accounts Updated';

  @override
  String get walletStatementsFailedFilesTitle => 'Failed Files';

  @override
  String get walletStatementsDoneAction => 'Done';

  @override
  String get walletStatementsCurrencyYer => 'Yemeni Rial';

  @override
  String get walletStatementsCurrencySar => 'Saudi Riyal';

  @override
  String get walletStatementsCurrencyUsd => 'US Dollar';

  @override
  String get walletStatementsLedgerCoverageTitle => 'Persisted Ledger Coverage';

  @override
  String get walletStatementsFirstTxDateLabel => 'First Transaction Date';

  @override
  String get walletStatementsLastTxDateLabel => 'Last Transaction Date';

  @override
  String get walletStatementsLastImportAtLabel => 'Last Import Date';

  @override
  String walletStatementsCoverageSequenceHint(Object lastDate) {
    return 'To preserve accounting continuity, start your next export on or before $lastDate.';
  }

  @override
  String get walletStatementsGapWarningTitle => 'Accounting Continuity Warning';

  @override
  String walletStatementsGapWarningDetail(
    Object days,
    Object fileName,
    Object incomingDate,
    Object previousDate,
  ) {
    return 'File $fileName starts on $incomingDate while the latest saved movement is $previousDate ($days-day gap).';
  }

  @override
  String walletStatementsCoveragePeriodShort(Object fromDate, Object toDate) {
    return 'Period: $fromDate → $toDate';
  }

  @override
  String walletStatementsLastImportShort(Object dateTime) {
    return 'Last import: $dateTime';
  }

  @override
  String get stockCountOperationReading => 'Reading session items...';

  @override
  String get stockCountOperationMerging => 'Merging and processing items...';

  @override
  String get stockCountOperationComparing => 'Comparing and sorting items...';

  @override
  String get stockCountOperationSaving => 'Saving merged session...';

  @override
  String stockCountOperationItemsProgress(int processed, int total) {
    return '$processed of $total items';
  }

  @override
  String stockCountBackgroundMergeRunning(String title) {
    return 'Merging in background: $title';
  }

  @override
  String stockCountBackgroundMergeDone(int count) {
    return 'Merge complete ($count items)';
  }

  @override
  String stockCountBackgroundMergeFailed(String title) {
    return 'Merge failed: $title';
  }

  @override
  String get stockCountBackgroundCompareRunning => 'Comparing in background';

  @override
  String stockCountBackgroundCompareDone(int count) {
    return 'Comparison complete ($count items)';
  }

  @override
  String get stockCountBackgroundCompareFailed => 'Comparison failed';

  @override
  String get stockCountBackgroundOpenSession => 'Open Session';

  @override
  String get stockCountBackgroundViewProgress => 'View Progress';

  @override
  String get stockCountBackgroundViewResult => 'View Result';

  @override
  String get stockCountCreateSessionFromComparison => 'Save as Session';

  @override
  String stockCountSessionCreatedFromComparison(String title) {
    return 'Created session \"$title\" from comparison';
  }
}
