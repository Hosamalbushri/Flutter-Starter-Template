import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter Starter'**
  String get appTitle;

  /// No description provided for @loginAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginAppBarTitle;

  /// No description provided for @loginHeadline.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get loginHeadline;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to organize your digital space.'**
  String get loginSubtitle;

  /// No description provided for @loginUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get loginUsernameLabel;

  /// No description provided for @loginUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'hello@example.com'**
  String get loginUsernameHint;

  /// No description provided for @loginPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPasswordLabel;

  /// No description provided for @loginPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'••••••••'**
  String get loginPasswordHint;

  /// No description provided for @loginShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get loginShowPassword;

  /// No description provided for @loginHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get loginHidePassword;

  /// No description provided for @loginForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot?'**
  String get loginForgotPassword;

  /// No description provided for @loginSubmit.
  ///
  /// In en, this message translates to:
  /// **'Log In'**
  String get loginSubmit;

  /// No description provided for @loginDividerLabel.
  ///
  /// In en, this message translates to:
  /// **'OR CONTINUE WITH'**
  String get loginDividerLabel;

  /// No description provided for @loginGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get loginGoogle;

  /// No description provided for @loginApple.
  ///
  /// In en, this message translates to:
  /// **'Apple'**
  String get loginApple;

  /// No description provided for @loginRegisterPrompt.
  ///
  /// In en, this message translates to:
  /// **'New to Flutter Starter? '**
  String get loginRegisterPrompt;

  /// No description provided for @loginNavigateToRegister.
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get loginNavigateToRegister;

  /// No description provided for @loginPasswordRecoveryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Password recovery isn\'t configured yet.'**
  String get loginPasswordRecoveryUnavailable;

  /// No description provided for @loginSocialUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Social sign-in isn\'t configured yet.'**
  String get loginSocialUnavailable;

  /// No description provided for @registerAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get registerAppBarTitle;

  /// No description provided for @registerHeadline.
  ///
  /// In en, this message translates to:
  /// **'Join Flutter Starter'**
  String get registerHeadline;

  /// No description provided for @registerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create an account to start organizing your digital life with clarity and ease.'**
  String get registerSubtitle;

  /// No description provided for @registerEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get registerEmailLabel;

  /// No description provided for @registerEmailHint.
  ///
  /// In en, this message translates to:
  /// **'jane@example.com'**
  String get registerEmailHint;

  /// No description provided for @registerInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get registerInvalidEmail;

  /// No description provided for @registerUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get registerUsernameLabel;

  /// No description provided for @registerPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get registerPasswordLabel;

  /// No description provided for @registerPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'••••••••'**
  String get registerPasswordHint;

  /// No description provided for @registerPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'Must be at least 8 characters.'**
  String get registerPasswordHelp;

  /// No description provided for @registerPasswordMinLengthError.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters.'**
  String get registerPasswordMinLengthError;

  /// No description provided for @registerShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get registerShowPassword;

  /// No description provided for @registerHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get registerHidePassword;

  /// No description provided for @registerConfirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get registerConfirmPasswordLabel;

  /// No description provided for @registerSubmit.
  ///
  /// In en, this message translates to:
  /// **'Join Flutter Starter'**
  String get registerSubmit;

  /// No description provided for @registerLoginPrompt.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get registerLoginPrompt;

  /// No description provided for @registerNavigateToLogin.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get registerNavigateToLogin;

  /// No description provided for @errorPasswordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get errorPasswordsDoNotMatch;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get fieldRequired;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Please enter a username and password.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorInvalidInput.
  ///
  /// In en, this message translates to:
  /// **'Invalid input.'**
  String get errorInvalidInput;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get errorUnknown;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonImageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load image'**
  String get commonImageLoadFailed;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// No description provided for @commonSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get commonSignOut;

  /// No description provided for @quickActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get quickActionsTitle;

  /// No description provided for @homeAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeAppBarTitle;

  /// Supporting text below the home screen title.
  ///
  /// In en, this message translates to:
  /// **'Your saved knowledge, organized in one place'**
  String get homeWelcomeSubtitle;

  /// Error shown when the home dashboard cannot be loaded.
  ///
  /// In en, this message translates to:
  /// **'We could not load your dashboard. Please try again.'**
  String get homeLoadError;

  /// No description provided for @homeViewAllBookmarks.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get homeViewAllBookmarks;

  /// No description provided for @homeNoDescription.
  ///
  /// In en, this message translates to:
  /// **'No description'**
  String get homeNoDescription;

  /// No description provided for @homeRecentBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Recent Bookmarks'**
  String get homeRecentBookmarks;

  /// No description provided for @homeNoBookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet. Tap + to add one.'**
  String get homeNoBookmarks;

  /// Section title above the home dashboard bookmark search field.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get homeSearchTitle;

  /// Supporting text below the home dashboard search title.
  ///
  /// In en, this message translates to:
  /// **'Find your saved articles, tools, and inspirations instantly.'**
  String get homeSearchSubtitle;

  /// Placeholder text in the home dashboard bookmark search field.
  ///
  /// In en, this message translates to:
  /// **'Search bookmarks...'**
  String get homeSearchHint;

  /// Label for the quick action that opens the new bookmark form.
  ///
  /// In en, this message translates to:
  /// **'Add Link'**
  String get homeQuickAdd;

  /// Label for the quick action that opens the full bookmarks library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get homeQuickLibrary;

  /// Label for the quick action that opens bookmark tag-related content.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get homeQuickTags;

  /// Filter chip label for showing all recent bookmarks.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get homeFilterAll;

  /// Filter chip and fallback collection label for design-related bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Design'**
  String get homeFilterDesign;

  /// Filter chip and fallback collection label for article or blog bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Articles'**
  String get homeFilterArticles;

  /// Filter chip label for inspiration-related bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Inspiration'**
  String get homeFilterInspiration;

  /// Filter chip and fallback collection label for tool-related bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get homeFilterTools;

  /// Section title for suggested bookmark cards on the home dashboard.
  ///
  /// In en, this message translates to:
  /// **'Suggested for You'**
  String get homeSuggestedTitle;

  /// Section title for featured bookmark collection cards on the home dashboard.
  ///
  /// In en, this message translates to:
  /// **'Featured Collections'**
  String get homeFeaturedCollections;

  /// Section title for the weekly digest panel on the home dashboard.
  ///
  /// In en, this message translates to:
  /// **'Weekly Digest'**
  String get homeWeeklyDigestTitle;

  /// Short eyebrow label displayed above the weekly digest headline.
  ///
  /// In en, this message translates to:
  /// **'Most Read'**
  String get homeWeeklyDigestEyebrow;

  /// Headline text inside the weekly digest panel on the home dashboard.
  ///
  /// In en, this message translates to:
  /// **'Your saved knowledge catch-up'**
  String get homeWeeklyDigestHeadline;

  /// Body text inside the weekly digest panel. The count is the number of bookmarks saved in the recent window.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{You have no recent bookmarks. Review saved highlights when you add one.} =1{You saved 1 bookmark recently. Review the highlight and keep your reading flow moving.} other{You saved {count} bookmarks recently. Review the highlights and keep your reading flow moving.}}'**
  String homeWeeklyDigestBody(int count);

  /// Call-to-action button label in the weekly digest panel.
  ///
  /// In en, this message translates to:
  /// **'Read Digest'**
  String get homeReadDigest;

  /// Empty-state message shown when active search or filters hide all recent bookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks match this view.'**
  String get homeNoMatches;

  /// Short fallback label shown on bookmark artwork when a bookmark has no tags.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get homeBookmarkVisualFallback;

  /// No description provided for @profileAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileAppBarTitle;

  /// Supporting text below the profile screen title.
  ///
  /// In en, this message translates to:
  /// **'Account and application settings'**
  String get profileSettingsSubtitle;

  /// No description provided for @profileAccountBadge.
  ///
  /// In en, this message translates to:
  /// **'Personal workspace'**
  String get profileAccountBadge;

  /// No description provided for @profileCopyIdTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy account ID'**
  String get profileCopyIdTooltip;

  /// No description provided for @profileSectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get profileSectionAppearance;

  /// No description provided for @profileAppearanceSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Theme, color and language'**
  String get profileAppearanceSectionSubtitle;

  /// No description provided for @profileSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get profileSectionAccount;

  /// No description provided for @profileSectionGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get profileSectionGeneral;

  /// No description provided for @profileAccountSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Security and privacy controls'**
  String get profileAccountSectionSubtitle;

  /// No description provided for @profileChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get profileChangePassword;

  /// No description provided for @profileChangePasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Update your account security credentials'**
  String get profileChangePasswordSubtitle;

  /// No description provided for @profileDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get profileDeleteAccount;

  /// No description provided for @profileDeleteAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently remove your account and data'**
  String get profileDeleteAccountSubtitle;

  /// No description provided for @profileDeleteAccountDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get profileDeleteAccountDialogTitle;

  /// No description provided for @profileDeleteAccountDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'This permanently removes your account and all of its data. This action cannot be undone.'**
  String get profileDeleteAccountDialogMessage;

  /// No description provided for @profileDeleteAccountConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Type \"{username}\" to confirm'**
  String profileDeleteAccountConfirmLabel(String username);

  /// No description provided for @profileDeleteAccountSuccess.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get profileDeleteAccountSuccess;

  /// No description provided for @profileDeleteAccountError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete your account. Please try again.'**
  String get profileDeleteAccountError;

  /// No description provided for @changePasswordAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePasswordAppBarTitle;

  /// No description provided for @changePasswordCurrentLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get changePasswordCurrentLabel;

  /// No description provided for @changePasswordNewLabel.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get changePasswordNewLabel;

  /// No description provided for @changePasswordConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Password'**
  String get changePasswordConfirmLabel;

  /// No description provided for @changePasswordSubmit.
  ///
  /// In en, this message translates to:
  /// **'Update Password'**
  String get changePasswordSubmit;

  /// No description provided for @changePasswordSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Password updated successfully.'**
  String get changePasswordSuccessMessage;

  /// No description provided for @changePasswordMismatchError.
  ///
  /// In en, this message translates to:
  /// **'New passwords do not match.'**
  String get changePasswordMismatchError;

  /// No description provided for @profileSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get profileSectionAbout;

  /// No description provided for @profileAboutSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version and application details'**
  String get profileAboutSectionSubtitle;

  /// No description provided for @profileUserIdCopied.
  ///
  /// In en, this message translates to:
  /// **'User ID copied'**
  String get profileUserIdCopied;

  /// No description provided for @profileAppearanceThemeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get profileAppearanceThemeLabel;

  /// No description provided for @profileAppearanceColorLabel.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get profileAppearanceColorLabel;

  /// No description provided for @profileThemeSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get profileThemeSystemDefault;

  /// No description provided for @profileThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get profileThemeLight;

  /// No description provided for @profileThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get profileThemeDark;

  /// No description provided for @profileAppVersionBuild.
  ///
  /// In en, this message translates to:
  /// **'Version {version} (build {buildNumber})'**
  String profileAppVersionBuild(String version, String buildNumber);

  /// No description provided for @profileAppStatus.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get profileAppStatus;

  /// No description provided for @profileSignOutConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to sign out?'**
  String get profileSignOutConfirmMessage;

  /// No description provided for @bookmarksAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookmarksAppBarTitle;

  /// No description provided for @bookmarksSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title, URL, or tag'**
  String get bookmarksSearchHint;

  /// No description provided for @bookmarksNoMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get bookmarksNoMatchesTitle;

  /// No description provided for @bookmarksNoMatchesMessage.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks match your search.'**
  String get bookmarksNoMatchesMessage;

  /// No description provided for @bookmarksEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get bookmarksEmptyTitle;

  /// No description provided for @bookmarksEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Tap + to add your first bookmark.'**
  String get bookmarksEmptyMessage;

  /// No description provided for @bookmarksNotYetSynced.
  ///
  /// In en, this message translates to:
  /// **'Not yet synced'**
  String get bookmarksNotYetSynced;

  /// No description provided for @bookmarksSyncFailedRetryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sync failed - tap to retry'**
  String get bookmarksSyncFailedRetryTooltip;

  /// No description provided for @bookmarksAddTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get bookmarksAddTooltip;

  /// No description provided for @bookmarksSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get bookmarksSearchClear;

  /// No description provided for @bookmarksSortTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sort bookmarks'**
  String get bookmarksSortTooltip;

  /// No description provided for @bookmarksSortMenuLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort Menu'**
  String get bookmarksSortMenuLabel;

  /// No description provided for @bookmarksSortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get bookmarksSortNewest;

  /// No description provided for @bookmarksSortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get bookmarksSortOldest;

  /// No description provided for @bookmarksSortTitleAz.
  ///
  /// In en, this message translates to:
  /// **'Title (A–Z)'**
  String get bookmarksSortTitleAz;

  /// No description provided for @bookmarksTabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get bookmarksTabAll;

  /// No description provided for @bookmarksTabRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get bookmarksTabRecent;

  /// No description provided for @bookmarksTabCollections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get bookmarksTabCollections;

  /// No description provided for @bookmarksRecentEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing recent'**
  String get bookmarksRecentEmptyTitle;

  /// No description provided for @bookmarksRecentEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks you add this week show up here.'**
  String get bookmarksRecentEmptyMessage;

  /// No description provided for @bookmarksCollectionsComingSoonTitle.
  ///
  /// In en, this message translates to:
  /// **'Collections coming soon'**
  String get bookmarksCollectionsComingSoonTitle;

  /// No description provided for @bookmarksCollectionsComingSoonMessage.
  ///
  /// In en, this message translates to:
  /// **'Group related bookmarks into collections in a future update.'**
  String get bookmarksCollectionsComingSoonMessage;

  /// No description provided for @bookmarkMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get bookmarkMoreActions;

  /// No description provided for @bookmarkAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookmark Details'**
  String get bookmarkAppBarTitle;

  /// No description provided for @bookmarkSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get bookmarkSourceLabel;

  /// No description provided for @bookmarkVisitWebsite.
  ///
  /// In en, this message translates to:
  /// **'Visit Website'**
  String get bookmarkVisitWebsite;

  /// No description provided for @bookmarkDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get bookmarkDetailsLabel;

  /// No description provided for @bookmarkDateCreatedLabel.
  ///
  /// In en, this message translates to:
  /// **'Date Created'**
  String get bookmarkDateCreatedLabel;

  /// No description provided for @bookmarkLastModifiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Last Modified'**
  String get bookmarkLastModifiedLabel;

  /// No description provided for @bookmarkMediaLabel.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get bookmarkMediaLabel;

  /// No description provided for @bookmarkOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in Browser'**
  String get bookmarkOpenInBrowser;

  /// No description provided for @bookmarkNotFound.
  ///
  /// In en, this message translates to:
  /// **'Bookmark not found.'**
  String get bookmarkNotFound;

  /// No description provided for @bookmarkDeleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete bookmark?'**
  String get bookmarkDeleteDialogTitle;

  /// No description provided for @bookmarkDeleteDialogBody.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone.\nThe bookmark will be permanently removed from your collection.'**
  String get bookmarkDeleteDialogBody;

  /// No description provided for @bookmarkDeleteDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" will be removed.'**
  String bookmarkDeleteDialogMessage(String title);

  /// No description provided for @bookmarkOpenUrl.
  ///
  /// In en, this message translates to:
  /// **'Open URL'**
  String get bookmarkOpenUrl;

  /// No description provided for @bookmarkAttachedVideo.
  ///
  /// In en, this message translates to:
  /// **'Attached video'**
  String get bookmarkAttachedVideo;

  /// No description provided for @bookmarkInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Invalid URL'**
  String get bookmarkInvalidUrl;

  /// No description provided for @bookmarkCouldNotOpenUrl.
  ///
  /// In en, this message translates to:
  /// **'Could not open URL'**
  String get bookmarkCouldNotOpenUrl;

  /// No description provided for @bookmarkFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit bookmark'**
  String get bookmarkFormEditTitle;

  /// No description provided for @bookmarkFormNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New bookmark'**
  String get bookmarkFormNewTitle;

  /// No description provided for @bookmarkFormLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load bookmark.'**
  String get bookmarkFormLoadFailed;

  /// No description provided for @bookmarkTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get bookmarkTitleLabel;

  /// No description provided for @bookmarkUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get bookmarkUrlLabel;

  /// No description provided for @bookmarkDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get bookmarkDescriptionLabel;

  /// No description provided for @bookmarkTagsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get bookmarkTagsLabel;

  /// No description provided for @bookmarkTagsHint.
  ///
  /// In en, this message translates to:
  /// **'comma, separated, values'**
  String get bookmarkTagsHint;

  /// Short label shown in the bookmark form preview placeholder.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get bookmarkPreviewLabel;

  /// No description provided for @bookmarkTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title is required'**
  String get bookmarkTitleRequired;

  /// No description provided for @bookmarkUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'URL is required'**
  String get bookmarkUrlRequired;

  /// No description provided for @bookmarkUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid URL (https://…)'**
  String get bookmarkUrlInvalid;

  /// No description provided for @errorPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission denied.'**
  String get errorPermissionDenied;

  /// No description provided for @errorGalleryPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Photo gallery access is required to attach images.'**
  String get errorGalleryPermissionRequired;

  /// No description provided for @errorCameraPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Camera access is required to take photos.'**
  String get errorCameraPermissionRequired;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get navBookmarks;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get navProfile;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @settingsAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsAppBarTitle;

  /// No description provided for @bookmarksDetailPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Select a bookmark to view its details'**
  String get bookmarksDetailPlaceholder;

  /// Accessibility label for a bookmark's attached image.
  ///
  /// In en, this message translates to:
  /// **'Image for {title}'**
  String bookmarkImageLabel(String title);

  /// No description provided for @bookmarkAttachedImageLabel.
  ///
  /// In en, this message translates to:
  /// **'Attached image'**
  String get bookmarkAttachedImageLabel;

  /// No description provided for @bookmarkRemoveImageLabel.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get bookmarkRemoveImageLabel;

  /// No description provided for @navNotifications.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get navNotifications;

  /// No description provided for @notificationsAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsAppBarTitle;

  /// No description provided for @notificationsActivitySection.
  ///
  /// In en, this message translates to:
  /// **'Your activity'**
  String get notificationsActivitySection;

  /// No description provided for @notificationsSection.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsSection;

  /// No description provided for @notificationsSectionNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get notificationsSectionNew;

  /// No description provided for @notificationsSectionEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get notificationsSectionEarlier;

  /// No description provided for @notificationsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get notificationsEmptyTitle;

  /// No description provided for @notificationsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Your notifications and recent activity will appear here.'**
  String get notificationsEmptyMessage;

  /// No description provided for @notificationsNoNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet.'**
  String get notificationsNoNotifications;

  /// No description provided for @notificationsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your notifications. Pull to refresh or try again.'**
  String get notificationsLoadError;

  /// No description provided for @notificationsUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String notificationsUnreadCount(int count);

  /// No description provided for @timeJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String timeMinutesAgo(int minutes);

  /// No description provided for @timeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String timeHoursAgo(int hours);

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String timeDaysAgo(int days);

  /// No description provided for @collectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collectionsTitle;

  /// No description provided for @collectionsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No collections yet'**
  String get collectionsEmptyTitle;

  /// No description provided for @collectionsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Group related bookmarks into collections.'**
  String get collectionsEmptyMessage;

  /// No description provided for @collectionsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your collections. Pull to refresh or try again.'**
  String get collectionsLoadError;

  /// No description provided for @collectionsCreate.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get collectionsCreate;

  /// No description provided for @collectionsCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get collectionsCreateTitle;

  /// No description provided for @collectionsEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit collection'**
  String get collectionsEditTitle;

  /// No description provided for @collectionNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get collectionNameLabel;

  /// No description provided for @collectionNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Design inspiration'**
  String get collectionNameHint;

  /// No description provided for @collectionNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get collectionNameRequired;

  /// No description provided for @collectionAppearanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Icon & color'**
  String get collectionAppearanceLabel;

  /// No description provided for @collectionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get collectionSave;

  /// No description provided for @collectionDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete collection'**
  String get collectionDeleteAction;

  /// No description provided for @collectionDeleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete collection?'**
  String get collectionDeleteDialogTitle;

  /// No description provided for @collectionDeleteDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be removed. Your bookmarks stay.'**
  String collectionDeleteDialogMessage(String name);

  /// No description provided for @collectionNotFound.
  ///
  /// In en, this message translates to:
  /// **'Collection not found.'**
  String get collectionNotFound;

  /// No description provided for @collectionItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No bookmarks} =1{1 bookmark} other{{count} bookmarks}}'**
  String collectionItemsCount(int count);

  /// No description provided for @collectionAddBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Add bookmarks'**
  String get collectionAddBookmarks;

  /// No description provided for @collectionRemoveBookmark.
  ///
  /// In en, this message translates to:
  /// **'Remove from collection'**
  String get collectionRemoveBookmark;

  /// No description provided for @collectionEmptyBookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks in this collection yet.'**
  String get collectionEmptyBookmarks;

  /// No description provided for @collectionPickerEmpty.
  ///
  /// In en, this message translates to:
  /// **'All your bookmarks are already in this collection.'**
  String get collectionPickerEmpty;

  /// No description provided for @collectionPickerAddCount.
  ///
  /// In en, this message translates to:
  /// **'Add {count}'**
  String collectionPickerAddCount(int count);

  /// No description provided for @addToCollectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to collection'**
  String get addToCollectionTitle;

  /// No description provided for @addToCollectionEmpty.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t created any collections yet.'**
  String get addToCollectionEmpty;

  /// No description provided for @homeCreateCollection.
  ///
  /// In en, this message translates to:
  /// **'Create collection'**
  String get homeCreateCollection;

  /// No description provided for @bookmarkAttachGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get bookmarkAttachGallery;

  /// No description provided for @bookmarkAttachCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get bookmarkAttachCamera;

  /// No description provided for @bookmarkAttachVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get bookmarkAttachVideo;

  /// No description provided for @bookmarkAttachRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get bookmarkAttachRecord;

  /// No description provided for @bookmarkRemoveVideoLabel.
  ///
  /// In en, this message translates to:
  /// **'Remove video'**
  String get bookmarkRemoveVideoLabel;

  /// No description provided for @videoPlayerPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get videoPlayerPlay;

  /// No description provided for @videoPlayerPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get videoPlayerPause;

  /// No description provided for @videoPlayerMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get videoPlayerMute;

  /// No description provided for @videoPlayerUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get videoPlayerUnmute;

  /// No description provided for @videoPlayerFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get videoPlayerFullScreen;

  /// No description provided for @videoPlayerExitFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get videoPlayerExitFullScreen;

  /// No description provided for @videoPlayerPlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get videoPlayerPlaybackSpeed;

  /// No description provided for @videoPlayerLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load video'**
  String get videoPlayerLoadFailed;

  /// No description provided for @profileAppearanceLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get profileAppearanceLanguageLabel;

  /// No description provided for @systemSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'System settings'**
  String get systemSettingsTitle;

  /// No description provided for @systemSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Personalize your app experience'**
  String get systemSettingsSubtitle;

  /// No description provided for @systemSettingsOpen.
  ///
  /// In en, this message translates to:
  /// **'Open system settings'**
  String get systemSettingsOpen;

  /// No description provided for @systemSettingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance and color'**
  String get systemSettingsAppearance;

  /// No description provided for @systemSettingsAppearanceHint.
  ///
  /// In en, this message translates to:
  /// **'Choose the appearance and accent that suit you'**
  String get systemSettingsAppearanceHint;

  /// No description provided for @systemSettingsTypography.
  ///
  /// In en, this message translates to:
  /// **'Type and reading'**
  String get systemSettingsTypography;

  /// No description provided for @systemSettingsTypographyHint.
  ///
  /// In en, this message translates to:
  /// **'Change the font and text size across the app'**
  String get systemSettingsTypographyHint;

  /// No description provided for @systemSettingsFont.
  ///
  /// In en, this message translates to:
  /// **'Font family'**
  String get systemSettingsFont;

  /// No description provided for @systemSettingsFontSystem.
  ///
  /// In en, this message translates to:
  /// **'System font'**
  String get systemSettingsFontSystem;

  /// No description provided for @systemSettingsFontSystemHint.
  ///
  /// In en, this message translates to:
  /// **'Use the device\'s default font'**
  String get systemSettingsFontSystemHint;

  /// No description provided for @systemSettingsFontPreview.
  ///
  /// In en, this message translates to:
  /// **'English and نص عربي 123'**
  String get systemSettingsFontPreview;

  /// No description provided for @systemSettingsBrowseFonts.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose a font family'**
  String get systemSettingsBrowseFonts;

  /// No description provided for @systemSettingsSuggestedFonts.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get systemSettingsSuggestedFonts;

  /// No description provided for @systemSettingsFontLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose a font family'**
  String get systemSettingsFontLibrary;

  /// No description provided for @systemSettingsFontLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Names load gradually; the font is loaded only after selection'**
  String get systemSettingsFontLibraryHint;

  /// No description provided for @systemSettingsFontSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by font name'**
  String get systemSettingsFontSearchHint;

  /// No description provided for @systemSettingsFontNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching font found'**
  String get systemSettingsFontNoResults;

  /// No description provided for @systemSettingsFontLoadError.
  ///
  /// In en, this message translates to:
  /// **'The font list could not be loaded'**
  String get systemSettingsFontLoadError;

  /// No description provided for @systemSettingsRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get systemSettingsRetry;

  /// No description provided for @systemSettingsTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get systemSettingsTextSize;

  /// No description provided for @systemSettingsTextCompact.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get systemSettingsTextCompact;

  /// No description provided for @systemSettingsTextStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get systemSettingsTextStandard;

  /// No description provided for @systemSettingsTextLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get systemSettingsTextLarge;

  /// No description provided for @systemSettingsLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'The interface language and direction update immediately'**
  String get systemSettingsLanguageHint;

  /// No description provided for @systemSettingsLanguageSystemHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically follow the device language'**
  String get systemSettingsLanguageSystemHint;

  /// No description provided for @systemSettingsPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Live preview'**
  String get systemSettingsPreviewTitle;

  /// No description provided for @systemSettingsReset.
  ///
  /// In en, this message translates to:
  /// **'Restore default settings'**
  String get systemSettingsReset;

  /// No description provided for @documentCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Document Center'**
  String get documentCenterTitle;

  /// No description provided for @documentCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import, export, report composition and printing'**
  String get documentCenterSubtitle;

  /// No description provided for @documentCenterTabImport.
  ///
  /// In en, this message translates to:
  /// **'Import Data'**
  String get documentCenterTabImport;

  /// No description provided for @documentCenterTabExport.
  ///
  /// In en, this message translates to:
  /// **'Export Data'**
  String get documentCenterTabExport;

  /// No description provided for @documentCenterTabReports.
  ///
  /// In en, this message translates to:
  /// **'Reports & Printing'**
  String get documentCenterTabReports;

  /// No description provided for @documentImportSelectFile.
  ///
  /// In en, this message translates to:
  /// **'Select File'**
  String get documentImportSelectFile;

  /// No description provided for @documentImportSelectFileHint.
  ///
  /// In en, this message translates to:
  /// **'Select a CSV, XLSX, or JSON file to import'**
  String get documentImportSelectFileHint;

  /// No description provided for @documentImportFileSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected file: {fileName}'**
  String documentImportFileSelected(String fileName);

  /// No description provided for @documentImportDetectedFormat.
  ///
  /// In en, this message translates to:
  /// **'Detected format: {format}'**
  String documentImportDetectedFormat(String format);

  /// No description provided for @documentImportSourceColumns.
  ///
  /// In en, this message translates to:
  /// **'Source columns'**
  String get documentImportSourceColumns;

  /// No description provided for @documentImportTargetSchema.
  ///
  /// In en, this message translates to:
  /// **'Target schema'**
  String get documentImportTargetSchema;

  /// No description provided for @documentImportValidateButton.
  ///
  /// In en, this message translates to:
  /// **'Validate Dataset'**
  String get documentImportValidateButton;

  /// No description provided for @documentImportGuidedWizardButton.
  ///
  /// In en, this message translates to:
  /// **'Guided streaming import'**
  String get documentImportGuidedWizardButton;

  /// No description provided for @documentImportStreamingWorkerLabel.
  ///
  /// In en, this message translates to:
  /// **'Streaming worker'**
  String get documentImportStreamingWorkerLabel;

  /// No description provided for @documentImportLegacyWorkerLabel.
  ///
  /// In en, this message translates to:
  /// **'In-memory import'**
  String get documentImportLegacyWorkerLabel;

  /// No description provided for @documentImportCommitButton.
  ///
  /// In en, this message translates to:
  /// **'Commit Import'**
  String get documentImportCommitButton;

  /// No description provided for @documentImportPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Validation Preview'**
  String get documentImportPreviewTitle;

  /// No description provided for @documentImportValidRows.
  ///
  /// In en, this message translates to:
  /// **'Valid rows: {count}'**
  String documentImportValidRows(int count);

  /// No description provided for @documentImportInvalidRows.
  ///
  /// In en, this message translates to:
  /// **'Invalid rows: {count}'**
  String documentImportInvalidRows(int count);

  /// No description provided for @documentImportSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Successfully imported {count} records'**
  String documentImportSuccessMessage(int count);

  /// No description provided for @documentImportErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Import validation failed with {count} errors'**
  String documentImportErrorMessage(int count);

  /// No description provided for @documentExportDatasetLabel.
  ///
  /// In en, this message translates to:
  /// **'Select Dataset'**
  String get documentExportDatasetLabel;

  /// No description provided for @documentExportFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Export Format'**
  String get documentExportFormatLabel;

  /// No description provided for @documentExportColumnsLabel.
  ///
  /// In en, this message translates to:
  /// **'Select Columns'**
  String get documentExportColumnsLabel;

  /// No description provided for @documentExportNeutralizeFormulas.
  ///
  /// In en, this message translates to:
  /// **'Protect against spreadsheet formula injection'**
  String get documentExportNeutralizeFormulas;

  /// No description provided for @documentExportButton.
  ///
  /// In en, this message translates to:
  /// **'Export Document'**
  String get documentExportButton;

  /// No description provided for @documentExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Export completed ({bytes} bytes)'**
  String documentExportSuccess(int bytes);

  /// No description provided for @documentReportsSelectTemplate.
  ///
  /// In en, this message translates to:
  /// **'Report Template'**
  String get documentReportsSelectTemplate;

  /// No description provided for @documentReportsSales.
  ///
  /// In en, this message translates to:
  /// **'Sales Summary Report'**
  String get documentReportsSales;

  /// No description provided for @documentReportsInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory Movement Report'**
  String get documentReportsInventory;

  /// No description provided for @documentReportsStatement.
  ///
  /// In en, this message translates to:
  /// **'Supplier Account Statement'**
  String get documentReportsStatement;

  /// No description provided for @documentReportsInvoice.
  ///
  /// In en, this message translates to:
  /// **'Commercial Tax Invoice'**
  String get documentReportsInvoice;

  /// No description provided for @documentReportsGeneral.
  ///
  /// In en, this message translates to:
  /// **'General Activity Log'**
  String get documentReportsGeneral;

  /// No description provided for @documentReportsGeneratePdf.
  ///
  /// In en, this message translates to:
  /// **'Generate PDF'**
  String get documentReportsGeneratePdf;

  /// No description provided for @documentReportsPrintSystem.
  ///
  /// In en, this message translates to:
  /// **'System Print'**
  String get documentReportsPrintSystem;

  /// No description provided for @documentReportsPrintThermal.
  ///
  /// In en, this message translates to:
  /// **'Thermal Print (ESC/POS)'**
  String get documentReportsPrintThermal;

  /// No description provided for @documentReportsThermalSuccess.
  ///
  /// In en, this message translates to:
  /// **'Document sent to thermal printer'**
  String get documentReportsThermalSuccess;

  /// No description provided for @documentReportsPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Report Preview'**
  String get documentReportsPreviewTitle;

  /// No description provided for @collectionsImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import Collections'**
  String get collectionsImportAction;

  /// No description provided for @bookmarksImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import Bookmarks'**
  String get bookmarksImportAction;

  /// No description provided for @documentImportDatasetLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Dataset'**
  String get documentImportDatasetLabel;

  /// No description provided for @documentImportDuplicatePolicyLabel.
  ///
  /// In en, this message translates to:
  /// **'Duplicate Handling Policy'**
  String get documentImportDuplicatePolicyLabel;

  /// No description provided for @documentImportPolicySkip.
  ///
  /// In en, this message translates to:
  /// **'Skip Duplicates'**
  String get documentImportPolicySkip;

  /// No description provided for @documentImportPolicyUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update Existing'**
  String get documentImportPolicyUpdate;

  /// No description provided for @documentImportPolicyCreate.
  ///
  /// In en, this message translates to:
  /// **'Create New Copies'**
  String get documentImportPolicyCreate;

  /// No description provided for @documentImportCreatedCount.
  ///
  /// In en, this message translates to:
  /// **'Created: {count}'**
  String documentImportCreatedCount(int count);

  /// No description provided for @documentImportUpdatedCount.
  ///
  /// In en, this message translates to:
  /// **'Updated: {count}'**
  String documentImportUpdatedCount(int count);

  /// No description provided for @documentImportSkippedCount.
  ///
  /// In en, this message translates to:
  /// **'Skipped: {count}'**
  String documentImportSkippedCount(int count);

  /// No description provided for @documentImportFailedCount.
  ///
  /// In en, this message translates to:
  /// **'Failed: {count}'**
  String documentImportFailedCount(int count);

  /// No description provided for @documentImportSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Result Summary'**
  String get documentImportSummaryTitle;

  /// No description provided for @documentImportCloseButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get documentImportCloseButton;

  /// No description provided for @routeNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page Not Found'**
  String get routeNotFoundTitle;

  /// No description provided for @routeNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'No page matches {location}.'**
  String routeNotFoundMessage(String location);

  /// No description provided for @routeNotFoundHomeAction.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get routeNotFoundHomeAction;

  /// No description provided for @exitAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Exit app?'**
  String get exitAppTitle;

  /// No description provided for @exitAppMessage.
  ///
  /// In en, this message translates to:
  /// **'Press Exit to close the app.'**
  String get exitAppMessage;

  /// No description provided for @exitAppConfirm.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exitAppConfirm;

  /// No description provided for @documentImportDemoSales.
  ///
  /// In en, this message translates to:
  /// **'Sales (Demo)'**
  String get documentImportDemoSales;

  /// No description provided for @documentProgressReading.
  ///
  /// In en, this message translates to:
  /// **'Reading document…'**
  String get documentProgressReading;

  /// No description provided for @documentProgressParsing.
  ///
  /// In en, this message translates to:
  /// **'Parsing document…'**
  String get documentProgressParsing;

  /// No description provided for @documentProgressValidating.
  ///
  /// In en, this message translates to:
  /// **'Validating {current} of {total}…'**
  String documentProgressValidating(int current, int total);

  /// No description provided for @documentProgressCommitting.
  ///
  /// In en, this message translates to:
  /// **'Saving imported records…'**
  String get documentProgressCommitting;

  /// No description provided for @documentReportPdfFailure.
  ///
  /// In en, this message translates to:
  /// **'The PDF could not be generated.'**
  String get documentReportPdfFailure;

  /// No description provided for @documentThermalSuccessBytes.
  ///
  /// In en, this message translates to:
  /// **'Document sent to the thermal printer ({bytes} bytes)'**
  String documentThermalSuccessBytes(int bytes);

  /// No description provided for @documentThermalFailure.
  ///
  /// In en, this message translates to:
  /// **'The document could not be sent to the thermal printer.'**
  String get documentThermalFailure;

  /// No description provided for @documentFileReadFailure.
  ///
  /// In en, this message translates to:
  /// **'The selected file could not be read.'**
  String get documentFileReadFailure;

  /// No description provided for @documentImportValidationFailure.
  ///
  /// In en, this message translates to:
  /// **'The document is damaged, unsupported, or does not match the selected dataset.'**
  String get documentImportValidationFailure;

  /// No description provided for @documentImportCommitFailure.
  ///
  /// In en, this message translates to:
  /// **'The validated rows could not be saved. No partial import was kept.'**
  String get documentImportCommitFailure;

  /// No description provided for @documentExportFailure.
  ///
  /// In en, this message translates to:
  /// **'The document could not be exported.'**
  String get documentExportFailure;

  /// No description provided for @documentSaveFailure.
  ///
  /// In en, this message translates to:
  /// **'The exported file could not be saved.'**
  String get documentSaveFailure;

  /// No description provided for @documentImportWizardTitle.
  ///
  /// In en, this message translates to:
  /// **'Guided Import Wizard'**
  String get documentImportWizardTitle;

  /// No description provided for @documentImportGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Guide & Field Reference'**
  String get documentImportGuideTitle;

  /// No description provided for @documentImportHowItWorks.
  ///
  /// In en, this message translates to:
  /// **'How Import Works'**
  String get documentImportHowItWorks;

  /// No description provided for @documentImportStep1Title.
  ///
  /// In en, this message translates to:
  /// **'1. File Preparation'**
  String get documentImportStep1Title;

  /// No description provided for @documentImportStep1Desc.
  ///
  /// In en, this message translates to:
  /// **'Use CSV, XLSX, or JSON files encoded in UTF-8. Maximum file size is 10 MB (up to 100,000 records).'**
  String get documentImportStep1Desc;

  /// No description provided for @documentImportStep2Title.
  ///
  /// In en, this message translates to:
  /// **'2. Automatic Field Mapping'**
  String get documentImportStep2Title;

  /// No description provided for @documentImportStep2Desc.
  ///
  /// In en, this message translates to:
  /// **'Column headers in Arabic or English are automatically recognized and matched with system fields.'**
  String get documentImportStep2Desc;

  /// No description provided for @documentImportStep3Title.
  ///
  /// In en, this message translates to:
  /// **'3. Data Preview & Policy'**
  String get documentImportStep3Title;

  /// No description provided for @documentImportStep3Desc.
  ///
  /// In en, this message translates to:
  /// **'Preview sample rows, verify required fields, and select how to resolve duplicates (skip, update, or create).'**
  String get documentImportStep3Desc;

  /// No description provided for @documentImportStep4Title.
  ///
  /// In en, this message translates to:
  /// **'4. Non-Blocking Background Execution'**
  String get documentImportStep4Title;

  /// No description provided for @documentImportStep4Desc.
  ///
  /// In en, this message translates to:
  /// **'Import runs smoothly in the background. You can leave this wizard or navigate between screens without aborting.'**
  String get documentImportStep4Desc;

  /// No description provided for @documentImportSupportedFields.
  ///
  /// In en, this message translates to:
  /// **'Supported Fields & Schema'**
  String get documentImportSupportedFields;

  /// No description provided for @documentImportRequiredBadge.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get documentImportRequiredBadge;

  /// No description provided for @documentImportOptionalBadge.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get documentImportOptionalBadge;

  /// No description provided for @documentImportUniqueBadge.
  ///
  /// In en, this message translates to:
  /// **'Unique'**
  String get documentImportUniqueBadge;

  /// No description provided for @documentImportFieldType.
  ///
  /// In en, this message translates to:
  /// **'Type: {type}'**
  String documentImportFieldType(String type);

  /// No description provided for @documentImportAliases.
  ///
  /// In en, this message translates to:
  /// **'Accepted Headers: {aliases}'**
  String documentImportAliases(String aliases);

  /// No description provided for @documentImportExample.
  ///
  /// In en, this message translates to:
  /// **'Example: {example}'**
  String documentImportExample(String example);

  /// No description provided for @documentImportSampleCsvButton.
  ///
  /// In en, this message translates to:
  /// **'Download / Copy Sample CSV'**
  String get documentImportSampleCsvButton;

  /// No description provided for @documentImportSampleCsvCopied.
  ///
  /// In en, this message translates to:
  /// **'Sample CSV template copied to clipboard'**
  String get documentImportSampleCsvCopied;

  /// No description provided for @documentImportContinueBackground.
  ///
  /// In en, this message translates to:
  /// **'Continue in Background'**
  String get documentImportContinueBackground;

  /// No description provided for @documentImportOperationsCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Operations Center'**
  String get documentImportOperationsCenterTitle;

  /// No description provided for @documentImportActiveJobs.
  ///
  /// In en, this message translates to:
  /// **'Active Jobs'**
  String get documentImportActiveJobs;

  /// No description provided for @documentImportJobHistory.
  ///
  /// In en, this message translates to:
  /// **'Job History'**
  String get documentImportJobHistory;

  /// No description provided for @documentImportNoActiveJobs.
  ///
  /// In en, this message translates to:
  /// **'No active background import jobs.'**
  String get documentImportNoActiveJobs;

  /// No description provided for @documentImportNoJobHistory.
  ///
  /// In en, this message translates to:
  /// **'No import history recorded yet.'**
  String get documentImportNoJobHistory;

  /// No description provided for @documentImportClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear History'**
  String get documentImportClearHistory;

  /// No description provided for @documentImportRetryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry Import'**
  String get documentImportRetryButton;

  /// No description provided for @documentImportCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel Job'**
  String get documentImportCancelButton;

  /// No description provided for @documentImportStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get documentImportStatusPending;

  /// No description provided for @documentImportStatusValidating.
  ///
  /// In en, this message translates to:
  /// **'Validating'**
  String get documentImportStatusValidating;

  /// No description provided for @documentImportStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get documentImportStatusRunning;

  /// No description provided for @documentImportStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get documentImportStatusCompleted;

  /// No description provided for @documentImportStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get documentImportStatusFailed;

  /// No description provided for @documentImportStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get documentImportStatusCancelled;

  /// No description provided for @documentImportColumnMappingTitle.
  ///
  /// In en, this message translates to:
  /// **'Column Mapping'**
  String get documentImportColumnMappingTitle;

  /// No description provided for @documentImportSourceColumn.
  ///
  /// In en, this message translates to:
  /// **'Source Column'**
  String get documentImportSourceColumn;

  /// No description provided for @documentImportTargetColumn.
  ///
  /// In en, this message translates to:
  /// **'Target Field'**
  String get documentImportTargetColumn;

  /// No description provided for @documentImportIgnoreColumn.
  ///
  /// In en, this message translates to:
  /// **'Ignore (Do not import)'**
  String get documentImportIgnoreColumn;

  /// No description provided for @documentImportRequiredMissingWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning: Required field \"{field}\" is not mapped to any column.'**
  String documentImportRequiredMissingWarning(String field);

  /// No description provided for @documentImportDuplicateTargetWarning.
  ///
  /// In en, this message translates to:
  /// **'Target field \"{field}\" cannot be mapped to multiple columns.'**
  String documentImportDuplicateTargetWarning(String field);

  /// No description provided for @documentImportBackgroundNotification.
  ///
  /// In en, this message translates to:
  /// **'Import is running in the background ({current}/{total})...'**
  String documentImportBackgroundNotification(int current, int total);

  /// No description provided for @documentImportUnmappedColumns.
  ///
  /// In en, this message translates to:
  /// **'These source columns are not mapped and will be ignored:'**
  String get documentImportUnmappedColumns;

  /// No description provided for @accountsSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accountsSwitchTitle;

  /// No description provided for @accountsSwitchAction.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get accountsSwitchAction;

  /// No description provided for @accountsSwitchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Switch between signed-in accounts'**
  String get accountsSwitchSubtitle;

  /// No description provided for @accountsAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add another account'**
  String get accountsAddAction;

  /// No description provided for @accountsActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get accountsActiveBadge;

  /// No description provided for @accountsRemoveAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out of this account'**
  String get accountsRemoveAction;

  /// No description provided for @appLockTitle.
  ///
  /// In en, this message translates to:
  /// **'App Lock'**
  String get appLockTitle;

  /// No description provided for @appLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require a 4-digit passcode to open the app'**
  String get appLockSubtitle;

  /// No description provided for @appLockEnterPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter your passcode'**
  String get appLockEnterPasscode;

  /// No description provided for @appLockSetPasscode.
  ///
  /// In en, this message translates to:
  /// **'Set a 4-digit passcode'**
  String get appLockSetPasscode;

  /// No description provided for @appLockConfirmPasscode.
  ///
  /// In en, this message translates to:
  /// **'Confirm your passcode'**
  String get appLockConfirmPasscode;

  /// No description provided for @appLockCurrentPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter current passcode'**
  String get appLockCurrentPasscode;

  /// No description provided for @appLockMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passcodes do not match. Try again.'**
  String get appLockMismatch;

  /// No description provided for @appLockWrongPasscode.
  ///
  /// In en, this message translates to:
  /// **'Incorrect passcode. Try again.'**
  String get appLockWrongPasscode;

  /// No description provided for @appLockLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds}s.'**
  String appLockLockedOut(int seconds);

  /// No description provided for @appLockChangePasscode.
  ///
  /// In en, this message translates to:
  /// **'Change passcode'**
  String get appLockChangePasscode;

  /// No description provided for @appLockAutoLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock'**
  String get appLockAutoLockTitle;

  /// No description provided for @appLockTimeoutImmediate.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get appLockTimeoutImmediate;

  /// No description provided for @appLockTimeout1Min.
  ///
  /// In en, this message translates to:
  /// **'After 1 minute'**
  String get appLockTimeout1Min;

  /// No description provided for @appLockTimeout5Min.
  ///
  /// In en, this message translates to:
  /// **'After 5 minutes'**
  String get appLockTimeout5Min;

  /// No description provided for @appLockTimeout15Min.
  ///
  /// In en, this message translates to:
  /// **'After 15 minutes'**
  String get appLockTimeout15Min;

  /// No description provided for @appLockLockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get appLockLockNow;

  /// No description provided for @appLockBiometricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint / Face ID'**
  String get appLockBiometricsTitle;

  /// No description provided for @appLockBiometricsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use device biometrics for faster unlock'**
  String get appLockBiometricsSubtitle;

  /// No description provided for @appLockBiometricsReason.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to unlock the app'**
  String get appLockBiometricsReason;

  /// No description provided for @appLockEnabledBadge.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get appLockEnabledBadge;

  /// No description provided for @appLockDisabledBadge.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get appLockDisabledBadge;

  /// No description provided for @activationTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription & Activation'**
  String get activationTitle;

  /// No description provided for @activationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your plan, usage limits, and license keys'**
  String get activationSubtitle;

  /// No description provided for @activationCurrentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get activationCurrentPlan;

  /// No description provided for @activationPlanFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get activationPlanFree;

  /// No description provided for @activationPlanPro.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get activationPlanPro;

  /// No description provided for @activationPlanEnterprise.
  ///
  /// In en, this message translates to:
  /// **'Enterprise'**
  String get activationPlanEnterprise;

  /// No description provided for @activationExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires on {date}'**
  String activationExpiresOn(String date);

  /// No description provided for @activationLifetime.
  ///
  /// In en, this message translates to:
  /// **'Lifetime / No expiration'**
  String get activationLifetime;

  /// No description provided for @activationOfflineGrace.
  ///
  /// In en, this message translates to:
  /// **'Offline grace mode active'**
  String get activationOfflineGrace;

  /// No description provided for @activationUsageLimits.
  ///
  /// In en, this message translates to:
  /// **'Usage limits'**
  String get activationUsageLimits;

  /// No description provided for @activationBookmarksQuota.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get activationBookmarksQuota;

  /// No description provided for @activationCollectionsQuota.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get activationCollectionsQuota;

  /// No description provided for @activationDocumentsQuota.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get activationDocumentsQuota;

  /// No description provided for @activationUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get activationUnlimited;

  /// No description provided for @activationPaidFeatures.
  ///
  /// In en, this message translates to:
  /// **'Included features'**
  String get activationPaidFeatures;

  /// No description provided for @activationRedeemTitle.
  ///
  /// In en, this message translates to:
  /// **'Activate with license key'**
  String get activationRedeemTitle;

  /// No description provided for @activationRedeemHint.
  ///
  /// In en, this message translates to:
  /// **'Enter license key (e.g. PRO-2026-DEMO)'**
  String get activationRedeemHint;

  /// No description provided for @activationRedeemButton.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get activationRedeemButton;

  /// No description provided for @activationRedeemSuccess.
  ///
  /// In en, this message translates to:
  /// **'Plan activated successfully!'**
  String get activationRedeemSuccess;

  /// No description provided for @activationRedeemInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid or already used license key.'**
  String get activationRedeemInvalid;

  /// No description provided for @activationUpgradeButton.
  ///
  /// In en, this message translates to:
  /// **'Upgrade'**
  String get activationUpgradeButton;

  /// No description provided for @activationQuotaExceeded.
  ///
  /// In en, this message translates to:
  /// **'You reached the {limit} limit on your current plan. Upgrade to add more.'**
  String activationQuotaExceeded(int limit);

  /// No description provided for @activationRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get activationRefresh;

  /// No description provided for @activationMultiAccountLimit.
  ///
  /// In en, this message translates to:
  /// **'Free plan allows up to {limit} accounts. Upgrade to add more.'**
  String activationMultiAccountLimit(int limit);

  /// No description provided for @activationDeviceCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Device Code'**
  String get activationDeviceCodeTitle;

  /// No description provided for @activationDeviceCodeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send this code to receive a single-device license key.'**
  String get activationDeviceCodeSubtitle;

  /// No description provided for @activationDeviceCodeCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get activationDeviceCodeCopy;

  /// No description provided for @activationDeviceCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Device code copied'**
  String get activationDeviceCodeCopied;

  /// No description provided for @activationAccountsQuota.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get activationAccountsQuota;

  /// No description provided for @activationFeatureUnlimitedBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Unlimited bookmarks'**
  String get activationFeatureUnlimitedBookmarks;

  /// No description provided for @activationFeatureUnlimitedCollections.
  ///
  /// In en, this message translates to:
  /// **'Unlimited collections'**
  String get activationFeatureUnlimitedCollections;

  /// No description provided for @activationFeatureDocumentExport.
  ///
  /// In en, this message translates to:
  /// **'Document export'**
  String get activationFeatureDocumentExport;

  /// No description provided for @activationFeatureCloudSync.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync'**
  String get activationFeatureCloudSync;

  /// No description provided for @activationFeatureMultiAccount.
  ///
  /// In en, this message translates to:
  /// **'Unlimited accounts'**
  String get activationFeatureMultiAccount;

  /// No description provided for @activationPasteButton.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get activationPasteButton;

  /// No description provided for @bookmarksPrintAction.
  ///
  /// In en, this message translates to:
  /// **'Print bookmarks'**
  String get bookmarksPrintAction;

  /// No description provided for @bookmarksPrintEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks to print'**
  String get bookmarksPrintEmpty;

  /// No description provided for @barcodeQrScannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan Code'**
  String get barcodeQrScannerTitle;

  /// No description provided for @barcodeQrBatchScannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Scan'**
  String get barcodeQrBatchScannerTitle;

  /// No description provided for @barcodeQrScanHint.
  ///
  /// In en, this message translates to:
  /// **'Align the barcode or QR code inside the frame'**
  String get barcodeQrScanHint;

  /// No description provided for @barcodeQrInvalidData.
  ///
  /// In en, this message translates to:
  /// **'Invalid data for selected barcode format.'**
  String get barcodeQrInvalidData;

  /// No description provided for @barcodeQrGeneratorContentLabel.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get barcodeQrGeneratorContentLabel;

  /// No description provided for @barcodeQrGeneratorFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get barcodeQrGeneratorFormatLabel;

  /// No description provided for @barcodeQrGeneratorEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Enter content to generate a code.'**
  String get barcodeQrGeneratorEmptyHint;

  /// No description provided for @barcodeQrCopyAction.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get barcodeQrCopyAction;

  /// No description provided for @barcodeQrSharePngAction.
  ///
  /// In en, this message translates to:
  /// **'Share PNG'**
  String get barcodeQrSharePngAction;

  /// No description provided for @barcodeQrShareSvgAction.
  ///
  /// In en, this message translates to:
  /// **'Share SVG'**
  String get barcodeQrShareSvgAction;

  /// No description provided for @barcodeQrCameraPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera Permission Required'**
  String get barcodeQrCameraPermissionTitle;

  /// No description provided for @barcodeQrCameraPermissionMessage.
  ///
  /// In en, this message translates to:
  /// **'Grant camera access to scan barcodes and QR codes.'**
  String get barcodeQrCameraPermissionMessage;

  /// No description provided for @barcodeQrOpenSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get barcodeQrOpenSettingsAction;

  /// No description provided for @barcodeQrPickGalleryAction.
  ///
  /// In en, this message translates to:
  /// **'Scan from Gallery'**
  String get barcodeQrPickGalleryAction;

  /// No description provided for @barcodeQrBatchDoneAction.
  ///
  /// In en, this message translates to:
  /// **'Done ({count})'**
  String barcodeQrBatchDoneAction(int count);

  /// No description provided for @barcodeQrBatchEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Scan codes continuously to add them to the list.'**
  String get barcodeQrBatchEmptyHint;

  /// No description provided for @barcodeQrScanFieldTooltip.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode or QR code'**
  String get barcodeQrScanFieldTooltip;

  /// No description provided for @barcodeQrShowQrTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show QR code'**
  String get barcodeQrShowQrTooltip;

  /// No description provided for @navWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Workspace'**
  String get navWorkspace;

  /// No description provided for @hubAllTab.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get hubAllTab;

  /// No description provided for @hubSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search services...'**
  String get hubSearchHint;

  /// No description provided for @hubHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Services & Tools Hub'**
  String get hubHeroTitle;

  /// No description provided for @hubHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Quick access to all enabled modules and utilities'**
  String get hubHeroSubtitle;

  /// No description provided for @hubFeaturedLabel.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get hubFeaturedLabel;

  /// No description provided for @hubGridViewTooltip.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get hubGridViewTooltip;

  /// No description provided for @hubListViewTooltip.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get hubListViewTooltip;

  /// No description provided for @hubEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'No features enabled yet'**
  String get hubEmptyMessage;

  /// No description provided for @homeQuickDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get homeQuickDocuments;

  /// No description provided for @homeSuggestedLabel.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get homeSuggestedLabel;

  /// No description provided for @homeItemFallbackLabel.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get homeItemFallbackLabel;

  /// No description provided for @homeCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get homeCategoriesTitle;

  /// No description provided for @homeActivitySummaryEyebrow.
  ///
  /// In en, this message translates to:
  /// **'ACTIVITY SUMMARY'**
  String get homeActivitySummaryEyebrow;

  /// No description provided for @homeWorkspaceOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Workspace Overview'**
  String get homeWorkspaceOverviewTitle;

  /// No description provided for @homeWorkspaceOverviewSummary.
  ///
  /// In en, this message translates to:
  /// **'Total items: {totalCount} • Recent items: {recentCount}'**
  String homeWorkspaceOverviewSummary(int totalCount, int recentCount);

  /// No description provided for @homeFilterRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get homeFilterRecent;

  /// No description provided for @homeFilterFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get homeFilterFeatured;

  /// No description provided for @homeNoItemsYet.
  ///
  /// In en, this message translates to:
  /// **'No items yet. Start adding content from your features.'**
  String get homeNoItemsYet;

  /// No description provided for @homeNoMatchingItems.
  ///
  /// In en, this message translates to:
  /// **'No matching items.'**
  String get homeNoMatchingItems;

  /// No description provided for @homeRecentItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent Items'**
  String get homeRecentItemsTitle;

  /// No description provided for @activationItemsQuota.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get activationItemsQuota;

  /// No description provided for @reportPrintEmpty.
  ///
  /// In en, this message translates to:
  /// **'No items to print'**
  String get reportPrintEmpty;

  /// No description provided for @barcodeQrHubTitle.
  ///
  /// In en, this message translates to:
  /// **'Barcode & QR'**
  String get barcodeQrHubTitle;

  /// No description provided for @barcodeQrHubSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scan, generate, inspect & labels'**
  String get barcodeQrHubSubtitle;

  /// No description provided for @barcodeQrStudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Barcode & QR Studio'**
  String get barcodeQrStudioTitle;

  /// No description provided for @barcodeQrTabScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get barcodeQrTabScan;

  /// No description provided for @barcodeQrTabGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get barcodeQrTabGenerate;

  /// No description provided for @barcodeQrTabInspect.
  ///
  /// In en, this message translates to:
  /// **'Inspect'**
  String get barcodeQrTabInspect;

  /// No description provided for @barcodeQrTabHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get barcodeQrTabHistory;

  /// No description provided for @barcodeQrSingleScan.
  ///
  /// In en, this message translates to:
  /// **'Single Scan'**
  String get barcodeQrSingleScan;

  /// No description provided for @barcodeQrInputFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Barcode Input Field (with Scan)'**
  String get barcodeQrInputFieldLabel;

  /// No description provided for @barcodeQrInputFieldHint.
  ///
  /// In en, this message translates to:
  /// **'Or scan with camera'**
  String get barcodeQrInputFieldHint;

  /// No description provided for @barcodeQrRecentScansTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent Scan Results'**
  String get barcodeQrRecentScansTitle;

  /// No description provided for @barcodeQrRecentScansEmpty.
  ///
  /// In en, this message translates to:
  /// **'Tap Single Scan or Batch Scan to decode and inspect codes.'**
  String get barcodeQrRecentScansEmpty;

  /// No description provided for @barcodeQrAllFormatsLabel.
  ///
  /// In en, this message translates to:
  /// **'All Formats (13)'**
  String get barcodeQrAllFormatsLabel;

  /// No description provided for @barcodeQrTemplatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get barcodeQrTemplatesLabel;

  /// No description provided for @barcodeQrZatcaSampleLabel.
  ///
  /// In en, this message translates to:
  /// **'ZATCA'**
  String get barcodeQrZatcaSampleLabel;

  /// No description provided for @barcodeQrInspectorTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart Payload Inspector'**
  String get barcodeQrInspectorTitle;

  /// No description provided for @barcodeQrInspectorPasteLabel.
  ///
  /// In en, this message translates to:
  /// **'Paste raw barcode/QR text to inspect'**
  String get barcodeQrInspectorPasteLabel;

  /// No description provided for @barcodeQrPrintableSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Printable Label Sheet (SVG)'**
  String get barcodeQrPrintableSheetTitle;

  /// No description provided for @barcodeQrCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get barcodeQrCopiedSnack;

  /// No description provided for @barcodeQrCopiedClipboardSnack.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get barcodeQrCopiedClipboardSnack;

  /// No description provided for @barcodeQrSearchHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Search history...'**
  String get barcodeQrSearchHistoryHint;

  /// No description provided for @barcodeQrClearHistoryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get barcodeQrClearHistoryTooltip;

  /// No description provided for @barcodeQrHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No history entries'**
  String get barcodeQrHistoryEmpty;

  /// No description provided for @barcodeQrHistoryScanned.
  ///
  /// In en, this message translates to:
  /// **'Scanned'**
  String get barcodeQrHistoryScanned;

  /// No description provided for @barcodeQrHistoryGenerated.
  ///
  /// In en, this message translates to:
  /// **'Generated'**
  String get barcodeQrHistoryGenerated;

  /// No description provided for @barcodeQrInvalidDataForFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid data for {format}'**
  String barcodeQrInvalidDataForFormat(String format);

  /// No description provided for @barcodeQrLabelSheetSvgCopied.
  ///
  /// In en, this message translates to:
  /// **'Label sheet SVG copied'**
  String get barcodeQrLabelSheetSvgCopied;

  /// No description provided for @barcodeQrColumnsLabel.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get barcodeQrColumnsLabel;

  /// No description provided for @barcodeQrLabelTitleOptional.
  ///
  /// In en, this message translates to:
  /// **'Label Title (optional)'**
  String get barcodeQrLabelTitleOptional;

  /// No description provided for @barcodeQrLabelDataRequired.
  ///
  /// In en, this message translates to:
  /// **'Label Data *'**
  String get barcodeQrLabelDataRequired;

  /// No description provided for @barcodeQrAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get barcodeQrAddAction;

  /// No description provided for @barcodeQrLabelSheetEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add at least one label to build a printable SVG sheet.'**
  String get barcodeQrLabelSheetEmpty;

  /// No description provided for @barcodeQrCopySvgAction.
  ///
  /// In en, this message translates to:
  /// **'Copy SVG'**
  String get barcodeQrCopySvgAction;

  /// No description provided for @barcodeQrShareSvgSheetAction.
  ///
  /// In en, this message translates to:
  /// **'Share SVG Sheet'**
  String get barcodeQrShareSvgSheetAction;

  /// No description provided for @barcodeQrPayloadCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Payload copied'**
  String get barcodeQrPayloadCopiedSnack;

  /// No description provided for @barcodeQrPayloadTemplateLabel.
  ///
  /// In en, this message translates to:
  /// **'Payload Template'**
  String get barcodeQrPayloadTemplateLabel;

  /// No description provided for @barcodeQrCompleteFieldsHint.
  ///
  /// In en, this message translates to:
  /// **'Complete required fields to preview QR'**
  String get barcodeQrCompleteFieldsHint;

  /// No description provided for @barcodeQrSavedHistorySnack.
  ///
  /// In en, this message translates to:
  /// **'Saved to history'**
  String get barcodeQrSavedHistorySnack;

  /// No description provided for @barcodeQrSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get barcodeQrSaveAction;

  /// No description provided for @barcodeQrOpenInGenerator.
  ///
  /// In en, this message translates to:
  /// **'Open in Generator'**
  String get barcodeQrOpenInGenerator;

  /// No description provided for @barcodeQrYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get barcodeQrYes;

  /// No description provided for @barcodeQrNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get barcodeQrNo;

  /// No description provided for @barcodeQrTemplateUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get barcodeQrTemplateUrl;

  /// No description provided for @barcodeQrTemplateWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get barcodeQrTemplateWifi;

  /// No description provided for @barcodeQrTemplateVCard.
  ///
  /// In en, this message translates to:
  /// **'vCard'**
  String get barcodeQrTemplateVCard;

  /// No description provided for @barcodeQrTemplateZatca.
  ///
  /// In en, this message translates to:
  /// **'ZATCA'**
  String get barcodeQrTemplateZatca;

  /// No description provided for @barcodeQrTemplateEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get barcodeQrTemplateEvent;

  /// No description provided for @barcodeQrTemplateEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get barcodeQrTemplateEmail;

  /// No description provided for @barcodeQrTemplatePhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get barcodeQrTemplatePhone;

  /// No description provided for @barcodeQrTemplateSms.
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get barcodeQrTemplateSms;

  /// No description provided for @barcodeQrTemplateGeo.
  ///
  /// In en, this message translates to:
  /// **'Geo'**
  String get barcodeQrTemplateGeo;

  /// No description provided for @barcodeQrFieldUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'URL *'**
  String get barcodeQrFieldUrlRequired;

  /// No description provided for @barcodeQrFieldSsidRequired.
  ///
  /// In en, this message translates to:
  /// **'Network SSID *'**
  String get barcodeQrFieldSsidRequired;

  /// No description provided for @barcodeQrFieldPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get barcodeQrFieldPassword;

  /// No description provided for @barcodeQrFieldSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get barcodeQrFieldSecurity;

  /// No description provided for @barcodeQrSecurityNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get barcodeQrSecurityNone;

  /// No description provided for @barcodeQrFieldHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get barcodeQrFieldHidden;

  /// No description provided for @barcodeQrFieldFullNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Full Name *'**
  String get barcodeQrFieldFullNameRequired;

  /// No description provided for @barcodeQrFieldOrganization.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get barcodeQrFieldOrganization;

  /// No description provided for @barcodeQrFieldWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get barcodeQrFieldWebsite;

  /// No description provided for @barcodeQrFieldSellerNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Seller Name *'**
  String get barcodeQrFieldSellerNameRequired;

  /// No description provided for @barcodeQrFieldVatNumberRequired.
  ///
  /// In en, this message translates to:
  /// **'VAT Number *'**
  String get barcodeQrFieldVatNumberRequired;

  /// No description provided for @barcodeQrFieldTimestampIso.
  ///
  /// In en, this message translates to:
  /// **'Timestamp (ISO-8601)'**
  String get barcodeQrFieldTimestampIso;

  /// No description provided for @barcodeQrFieldInvoiceTotal.
  ///
  /// In en, this message translates to:
  /// **'Invoice Total'**
  String get barcodeQrFieldInvoiceTotal;

  /// No description provided for @barcodeQrFieldVatTotal.
  ///
  /// In en, this message translates to:
  /// **'VAT Total'**
  String get barcodeQrFieldVatTotal;

  /// No description provided for @barcodeQrFieldEventSummaryRequired.
  ///
  /// In en, this message translates to:
  /// **'Event Summary *'**
  String get barcodeQrFieldEventSummaryRequired;

  /// No description provided for @barcodeQrFieldStartRequired.
  ///
  /// In en, this message translates to:
  /// **'Start (YYYYMMDDTHHMMSSZ) *'**
  String get barcodeQrFieldStartRequired;

  /// No description provided for @barcodeQrFieldEndRequired.
  ///
  /// In en, this message translates to:
  /// **'End (YYYYMMDDTHHMMSSZ) *'**
  String get barcodeQrFieldEndRequired;

  /// No description provided for @barcodeQrFieldLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get barcodeQrFieldLocation;

  /// No description provided for @barcodeQrFieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get barcodeQrFieldDescription;

  /// No description provided for @barcodeQrFieldEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Email Address *'**
  String get barcodeQrFieldEmailRequired;

  /// No description provided for @barcodeQrFieldSubject.
  ///
  /// In en, this message translates to:
  /// **'Subject'**
  String get barcodeQrFieldSubject;

  /// No description provided for @barcodeQrFieldBody.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get barcodeQrFieldBody;

  /// No description provided for @barcodeQrFieldPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Phone Number *'**
  String get barcodeQrFieldPhoneRequired;

  /// No description provided for @barcodeQrFieldMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get barcodeQrFieldMessage;

  /// No description provided for @barcodeQrFieldLatitudeRequired.
  ///
  /// In en, this message translates to:
  /// **'Latitude *'**
  String get barcodeQrFieldLatitudeRequired;

  /// No description provided for @barcodeQrFieldLongitudeRequired.
  ///
  /// In en, this message translates to:
  /// **'Longitude *'**
  String get barcodeQrFieldLongitudeRequired;

  /// No description provided for @barcodeQrPayloadUrlTitle.
  ///
  /// In en, this message translates to:
  /// **'Web URL'**
  String get barcodeQrPayloadUrlTitle;

  /// No description provided for @barcodeQrPayloadUrlField.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get barcodeQrPayloadUrlField;

  /// No description provided for @barcodeQrPayloadSchemeField.
  ///
  /// In en, this message translates to:
  /// **'Scheme'**
  String get barcodeQrPayloadSchemeField;

  /// No description provided for @barcodeQrPayloadWifiTitle.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi Network'**
  String get barcodeQrPayloadWifiTitle;

  /// No description provided for @barcodeQrPayloadSsidField.
  ///
  /// In en, this message translates to:
  /// **'SSID'**
  String get barcodeQrPayloadSsidField;

  /// No description provided for @barcodeQrPayloadVCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Contact Card (vCard)'**
  String get barcodeQrPayloadVCardTitle;

  /// No description provided for @barcodeQrPayloadNameField.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get barcodeQrPayloadNameField;

  /// No description provided for @barcodeQrPayloadEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get barcodeQrPayloadEmailTitle;

  /// No description provided for @barcodeQrPayloadToField.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get barcodeQrPayloadToField;

  /// No description provided for @barcodeQrPayloadPhoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get barcodeQrPayloadPhoneTitle;

  /// No description provided for @barcodeQrPayloadNumberField.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get barcodeQrPayloadNumberField;

  /// No description provided for @barcodeQrPayloadSmsTitle.
  ///
  /// In en, this message translates to:
  /// **'SMS Message'**
  String get barcodeQrPayloadSmsTitle;

  /// No description provided for @barcodeQrPayloadGeoTitle.
  ///
  /// In en, this message translates to:
  /// **'Geographic Location'**
  String get barcodeQrPayloadGeoTitle;

  /// No description provided for @barcodeQrPayloadLatitudeField.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get barcodeQrPayloadLatitudeField;

  /// No description provided for @barcodeQrPayloadLongitudeField.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get barcodeQrPayloadLongitudeField;

  /// No description provided for @barcodeQrPayloadZatcaTitle.
  ///
  /// In en, this message translates to:
  /// **'ZATCA E-Invoice (TLV)'**
  String get barcodeQrPayloadZatcaTitle;

  /// No description provided for @barcodeQrPayloadSellerField.
  ///
  /// In en, this message translates to:
  /// **'Seller'**
  String get barcodeQrPayloadSellerField;

  /// No description provided for @barcodeQrPayloadVatNumberField.
  ///
  /// In en, this message translates to:
  /// **'VAT Number'**
  String get barcodeQrPayloadVatNumberField;

  /// No description provided for @barcodeQrPayloadTimestampField.
  ///
  /// In en, this message translates to:
  /// **'Timestamp'**
  String get barcodeQrPayloadTimestampField;

  /// No description provided for @barcodeQrPayloadTotalField.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get barcodeQrPayloadTotalField;

  /// No description provided for @barcodeQrPayloadVatField.
  ///
  /// In en, this message translates to:
  /// **'VAT'**
  String get barcodeQrPayloadVatField;

  /// No description provided for @barcodeQrPayloadCalendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Calendar Event'**
  String get barcodeQrPayloadCalendarTitle;

  /// No description provided for @barcodeQrPayloadSummaryField.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get barcodeQrPayloadSummaryField;

  /// No description provided for @barcodeQrPayloadStartField.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get barcodeQrPayloadStartField;

  /// No description provided for @barcodeQrPayloadEndField.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get barcodeQrPayloadEndField;

  /// No description provided for @barcodeQrPayloadGs1Title.
  ///
  /// In en, this message translates to:
  /// **'GS1 Supply Chain'**
  String get barcodeQrPayloadGs1Title;

  /// No description provided for @barcodeQrPayloadBatchField.
  ///
  /// In en, this message translates to:
  /// **'Batch/Lot (10)'**
  String get barcodeQrPayloadBatchField;

  /// No description provided for @barcodeQrPayloadExpiryField.
  ///
  /// In en, this message translates to:
  /// **'Expiry (17)'**
  String get barcodeQrPayloadExpiryField;

  /// No description provided for @barcodeQrPayloadSerialField.
  ///
  /// In en, this message translates to:
  /// **'Serial (21)'**
  String get barcodeQrPayloadSerialField;

  /// No description provided for @barcodeQrPayloadPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment ({scheme})'**
  String barcodeQrPayloadPaymentTitle(String scheme);

  /// No description provided for @barcodeQrPayloadPayeeField.
  ///
  /// In en, this message translates to:
  /// **'Payee'**
  String get barcodeQrPayloadPayeeField;

  /// No description provided for @barcodeQrPayloadAccountField.
  ///
  /// In en, this message translates to:
  /// **'Account / IBAN'**
  String get barcodeQrPayloadAccountField;

  /// No description provided for @barcodeQrPayloadAmountField.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get barcodeQrPayloadAmountField;

  /// No description provided for @barcodeQrPayloadReferenceField.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get barcodeQrPayloadReferenceField;

  /// No description provided for @barcodeQrPayloadPlainTextTitle.
  ///
  /// In en, this message translates to:
  /// **'Plain Text'**
  String get barcodeQrPayloadPlainTextTitle;

  /// No description provided for @barcodeQrPayloadCharCount.
  ///
  /// In en, this message translates to:
  /// **'{count} chars'**
  String barcodeQrPayloadCharCount(int count);

  /// No description provided for @productsUiSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, SKU, or barcode...'**
  String get productsUiSearchHint;

  /// No description provided for @productsUiEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No products found'**
  String get productsUiEmptyTitle;

  /// No description provided for @productsUiEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search or filters.'**
  String get productsUiEmptySubtitle;

  /// No description provided for @productsUiInStock.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get productsUiInStock;

  /// No description provided for @productsUiLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get productsUiLowStock;

  /// No description provided for @productsUiOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get productsUiOutOfStock;

  /// No description provided for @productsUiServiceLabel.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get productsUiServiceLabel;

  /// No description provided for @productsUiArchivedLabel.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get productsUiArchivedLabel;

  /// No description provided for @productsUiSkuLabel.
  ///
  /// In en, this message translates to:
  /// **'SKU: {sku}'**
  String productsUiSkuLabel(String sku);

  /// No description provided for @productsUiVariantsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No variants} =1{1 variant} other{{count} variants}}'**
  String productsUiVariantsCount(int count);

  /// No description provided for @productsUiSelectProductTitle.
  ///
  /// In en, this message translates to:
  /// **'Select product'**
  String get productsUiSelectProductTitle;

  /// No description provided for @inventoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Inventory Stocktake'**
  String get inventoryTitle;

  /// No description provided for @inventoryNewSession.
  ///
  /// In en, this message translates to:
  /// **'New Stocktake'**
  String get inventoryNewSession;

  /// No description provided for @inventoryWarehouseName.
  ///
  /// In en, this message translates to:
  /// **'Warehouse Name'**
  String get inventoryWarehouseName;

  /// No description provided for @inventoryStocktakeNumber.
  ///
  /// In en, this message translates to:
  /// **'Stocktake Number'**
  String get inventoryStocktakeNumber;

  /// No description provided for @inventoryCreateAction.
  ///
  /// In en, this message translates to:
  /// **'Create Session'**
  String get inventoryCreateAction;

  /// No description provided for @inventoryNoSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'No stocktake sessions yet'**
  String get inventoryNoSessionsTitle;

  /// No description provided for @inventoryNoSessionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a new warehouse stocktake to begin counting.'**
  String get inventoryNoSessionsSubtitle;

  /// No description provided for @inventoryImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import File'**
  String get inventoryImportFile;

  /// No description provided for @inventoryAddCount.
  ///
  /// In en, this message translates to:
  /// **'Add Count'**
  String get inventoryAddCount;

  /// No description provided for @inventoryApprovePost.
  ///
  /// In en, this message translates to:
  /// **'Approve & Post'**
  String get inventoryApprovePost;

  /// No description provided for @inventoryPrintReport.
  ///
  /// In en, this message translates to:
  /// **'Print Report'**
  String get inventoryPrintReport;

  /// No description provided for @inventoryMainQty.
  ///
  /// In en, this message translates to:
  /// **'Main Qty'**
  String get inventoryMainQty;

  /// No description provided for @inventorySubQty.
  ///
  /// In en, this message translates to:
  /// **'Sub Qty'**
  String get inventorySubQty;

  /// No description provided for @inventoryAnalyticalQty.
  ///
  /// In en, this message translates to:
  /// **'Analytical Qty'**
  String get inventoryAnalyticalQty;

  /// No description provided for @inventorySubPerMain.
  ///
  /// In en, this message translates to:
  /// **'Sub / Main'**
  String get inventorySubPerMain;

  /// No description provided for @inventoryAnalyticalPerSub.
  ///
  /// In en, this message translates to:
  /// **'Analytical / Sub'**
  String get inventoryAnalyticalPerSub;

  /// No description provided for @inventoryCounterName.
  ///
  /// In en, this message translates to:
  /// **'Counter Name'**
  String get inventoryCounterName;

  /// No description provided for @inventoryVarianceLabel.
  ///
  /// In en, this message translates to:
  /// **'Variance: {variance}'**
  String inventoryVarianceLabel(int variance);

  /// No description provided for @inventoryApprovedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Stocktake approved and posted to inventory.'**
  String get inventoryApprovedSuccess;

  /// No description provided for @inventoryItemNumber.
  ///
  /// In en, this message translates to:
  /// **'Item Number'**
  String get inventoryItemNumber;

  /// No description provided for @inventoryItemName.
  ///
  /// In en, this message translates to:
  /// **'Item Name'**
  String get inventoryItemName;

  /// No description provided for @inventoryTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get inventoryTotalLabel;

  /// No description provided for @inventoryExpectedLabel.
  ///
  /// In en, this message translates to:
  /// **'Expected'**
  String get inventoryExpectedLabel;

  /// No description provided for @inventoryVarianceColumn.
  ///
  /// In en, this message translates to:
  /// **'Variance'**
  String get inventoryVarianceColumn;

  /// No description provided for @inventoryResolveConflict.
  ///
  /// In en, this message translates to:
  /// **'Resolve Conflict'**
  String get inventoryResolveConflict;

  /// No description provided for @inventoryHubSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Warehouse stocktake & multi-counter sync'**
  String get inventoryHubSubtitle;

  /// No description provided for @inventoryScanBarcode.
  ///
  /// In en, this message translates to:
  /// **'Scan Barcode'**
  String get inventoryScanBarcode;

  /// No description provided for @inventoryBarcodeNotFound.
  ///
  /// In en, this message translates to:
  /// **'No product found for barcode: {barcode}'**
  String inventoryBarcodeNotFound(String barcode);

  /// No description provided for @inventorySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by SKU or name...'**
  String get inventorySearchHint;

  /// No description provided for @inventoryFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get inventoryFilterAll;

  /// No description provided for @inventoryFilterMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get inventoryFilterMatched;

  /// No description provided for @inventoryFilterVariance.
  ///
  /// In en, this message translates to:
  /// **'Variance'**
  String get inventoryFilterVariance;

  /// No description provided for @inventoryFilterConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get inventoryFilterConflict;

  /// No description provided for @inventoryFilterUnlinked.
  ///
  /// In en, this message translates to:
  /// **'Unlinked'**
  String get inventoryFilterUnlinked;

  /// No description provided for @inventoryFilterNotCounted.
  ///
  /// In en, this message translates to:
  /// **'Not Counted'**
  String get inventoryFilterNotCounted;

  /// No description provided for @inventoryStatusNotCounted.
  ///
  /// In en, this message translates to:
  /// **'Not Counted'**
  String get inventoryStatusNotCounted;

  /// No description provided for @inventoryStatusMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get inventoryStatusMatched;

  /// No description provided for @inventoryStatusOverage.
  ///
  /// In en, this message translates to:
  /// **'Overage'**
  String get inventoryStatusOverage;

  /// No description provided for @inventoryStatusShortage.
  ///
  /// In en, this message translates to:
  /// **'Shortage'**
  String get inventoryStatusShortage;

  /// No description provided for @inventoryStatusConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get inventoryStatusConflict;

  /// No description provided for @inventoryStatusUnlinked.
  ///
  /// In en, this message translates to:
  /// **'Unlinked'**
  String get inventoryStatusUnlinked;

  /// No description provided for @inventoryRecount.
  ///
  /// In en, this message translates to:
  /// **'Recount'**
  String get inventoryRecount;

  /// No description provided for @inventoryStockMovedDuringCount.
  ///
  /// In en, this message translates to:
  /// **'System stock changed during count ({expected} -> {current})'**
  String inventoryStockMovedDuringCount(int expected, int current);

  /// No description provided for @inventoryCloseCounting.
  ///
  /// In en, this message translates to:
  /// **'Close Counting'**
  String get inventoryCloseCounting;

  /// No description provided for @inventoryCancelSession.
  ///
  /// In en, this message translates to:
  /// **'Cancel Session'**
  String get inventoryCancelSession;

  /// No description provided for @stockCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Stock Count'**
  String get stockCountTitle;

  /// No description provided for @stockCountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Physical inventory & variance'**
  String get stockCountSubtitle;

  /// No description provided for @stockCountEmptySessions.
  ///
  /// In en, this message translates to:
  /// **'No stock count sessions yet'**
  String get stockCountEmptySessions;

  /// No description provided for @stockCountEmptySessionsHint.
  ///
  /// In en, this message translates to:
  /// **'Create a new session or import book quantities to start counting.'**
  String get stockCountEmptySessionsHint;

  /// No description provided for @stockCountNewSession.
  ///
  /// In en, this message translates to:
  /// **'New Session'**
  String get stockCountNewSession;

  /// No description provided for @stockCountSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Session Title'**
  String get stockCountSessionTitle;

  /// No description provided for @stockCountSessionTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Q4 Main Warehouse Audit'**
  String get stockCountSessionTitleHint;

  /// No description provided for @stockCountWarehouse.
  ///
  /// In en, this message translates to:
  /// **'Warehouse / Location'**
  String get stockCountWarehouse;

  /// No description provided for @stockCountWarehouseHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Main Warehouse A'**
  String get stockCountWarehouseHint;

  /// No description provided for @stockCountCreateAction.
  ///
  /// In en, this message translates to:
  /// **'Create Session'**
  String get stockCountCreateAction;

  /// No description provided for @stockCountStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get stockCountStatusDraft;

  /// No description provided for @stockCountStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get stockCountStatusInProgress;

  /// No description provided for @stockCountStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get stockCountStatusCompleted;

  /// No description provided for @stockCountScanSingle.
  ///
  /// In en, this message translates to:
  /// **'Scan Barcode'**
  String get stockCountScanSingle;

  /// No description provided for @stockCountScanBatch.
  ///
  /// In en, this message translates to:
  /// **'Batch Scan'**
  String get stockCountScanBatch;

  /// No description provided for @stockCountImportItems.
  ///
  /// In en, this message translates to:
  /// **'Import Items'**
  String get stockCountImportItems;

  /// No description provided for @stockCountExportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get stockCountExportPdf;

  /// No description provided for @stockCountExportExcel.
  ///
  /// In en, this message translates to:
  /// **'Export Excel'**
  String get stockCountExportExcel;

  /// No description provided for @stockCountExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get stockCountExportCsv;

  /// No description provided for @stockCountPrintReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print Receipt'**
  String get stockCountPrintReceipt;

  /// No description provided for @stockCountFinalize.
  ///
  /// In en, this message translates to:
  /// **'Finalize Count'**
  String get stockCountFinalize;

  /// No description provided for @stockCountFinalizeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Finalize this stock count session? Counts will be locked.'**
  String get stockCountFinalizeConfirm;

  /// No description provided for @stockCountAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get stockCountAddItem;

  /// No description provided for @stockCountItemName.
  ///
  /// In en, this message translates to:
  /// **'Item Name'**
  String get stockCountItemName;

  /// No description provided for @stockCountItemSku.
  ///
  /// In en, this message translates to:
  /// **'SKU'**
  String get stockCountItemSku;

  /// No description provided for @stockCountItemBarcode.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get stockCountItemBarcode;

  /// No description provided for @stockCountExpectedQty.
  ///
  /// In en, this message translates to:
  /// **'Book Qty'**
  String get stockCountExpectedQty;

  /// No description provided for @stockCountCountedQty.
  ///
  /// In en, this message translates to:
  /// **'Counted Qty'**
  String get stockCountCountedQty;

  /// No description provided for @stockCountVariance.
  ///
  /// In en, this message translates to:
  /// **'Variance'**
  String get stockCountVariance;

  /// No description provided for @stockCountMatchedLabel.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get stockCountMatchedLabel;

  /// No description provided for @stockCountDiscrepancyLabel.
  ///
  /// In en, this message translates to:
  /// **'Discrepancies'**
  String get stockCountDiscrepancyLabel;

  /// No description provided for @stockCountTotalItemsLabel.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get stockCountTotalItemsLabel;

  /// No description provided for @stockCountFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get stockCountFilterAll;

  /// No description provided for @stockCountFilterMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get stockCountFilterMatched;

  /// No description provided for @stockCountFilterVariance.
  ///
  /// In en, this message translates to:
  /// **'Variance'**
  String get stockCountFilterVariance;

  /// No description provided for @stockCountFilterUncounted.
  ///
  /// In en, this message translates to:
  /// **'Uncounted'**
  String get stockCountFilterUncounted;

  /// No description provided for @stockCountSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, SKU, or barcode...'**
  String get stockCountSearchHint;

  /// No description provided for @stockCountBarcodeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Barcode \"{barcode}\" is not in this session. Add it?'**
  String stockCountBarcodeUnknown(String barcode);

  /// No description provided for @stockCountBatchApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied {count} scanned items'**
  String stockCountBatchApplied(int count);

  /// No description provided for @stockCountEmptyItems.
  ///
  /// In en, this message translates to:
  /// **'No items in this session'**
  String get stockCountEmptyItems;

  /// No description provided for @stockCountSessionTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Session title is required'**
  String get stockCountSessionTitleRequired;

  /// No description provided for @stockCountWarehouseRequired.
  ///
  /// In en, this message translates to:
  /// **'Warehouse name is required'**
  String get stockCountWarehouseRequired;

  /// No description provided for @stockCountExportedMessage.
  ///
  /// In en, this message translates to:
  /// **'Report prepared ({format})'**
  String stockCountExportedMessage(String format);

  /// No description provided for @stockCountImportedMessage.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} items successfully'**
  String stockCountImportedMessage(int count);

  /// No description provided for @stockCountMainQty.
  ///
  /// In en, this message translates to:
  /// **'Main Qty'**
  String get stockCountMainQty;

  /// No description provided for @stockCountSubQty.
  ///
  /// In en, this message translates to:
  /// **'Sub Qty'**
  String get stockCountSubQty;

  /// No description provided for @stockCountAnalyticalQty.
  ///
  /// In en, this message translates to:
  /// **'Analytical Qty'**
  String get stockCountAnalyticalQty;

  /// No description provided for @stockCountSubFactor.
  ///
  /// In en, this message translates to:
  /// **'Sub Pack Factor'**
  String get stockCountSubFactor;

  /// No description provided for @stockCountAnalyticalFactor.
  ///
  /// In en, this message translates to:
  /// **'Analytical Pack Factor'**
  String get stockCountAnalyticalFactor;

  /// No description provided for @stockCountNormalizedPreview.
  ///
  /// In en, this message translates to:
  /// **'Normalized: {main} Main · {sub} Sub · {analytical} Analytical'**
  String stockCountNormalizedPreview(int main, int sub, int analytical);

  /// No description provided for @stockCountQuickScanHint.
  ///
  /// In en, this message translates to:
  /// **'Scan or type barcode / SKU + Enter'**
  String get stockCountQuickScanHint;

  /// No description provided for @stockCountActiveUnit.
  ///
  /// In en, this message translates to:
  /// **'Count Unit'**
  String get stockCountActiveUnit;

  /// No description provided for @stockCountMatchExpected.
  ///
  /// In en, this message translates to:
  /// **'Match Book'**
  String get stockCountMatchExpected;

  /// No description provided for @stockCountResetZero.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get stockCountResetZero;

  /// No description provided for @stockCountInlineScanner.
  ///
  /// In en, this message translates to:
  /// **'Quick Camera'**
  String get stockCountInlineScanner;

  /// No description provided for @stockCountProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get stockCountProgressLabel;

  /// No description provided for @stockCountActiveSessions.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get stockCountActiveSessions;

  /// No description provided for @stockCountCompletedSessions.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get stockCountCompletedSessions;

  /// No description provided for @stockCountDeleteSessionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this stock count session and all its items?'**
  String get stockCountDeleteSessionConfirm;

  /// No description provided for @stockCountQuickMode.
  ///
  /// In en, this message translates to:
  /// **'Quick Count'**
  String get stockCountQuickMode;

  /// No description provided for @stockCountLastScanned.
  ///
  /// In en, this message translates to:
  /// **'Last Counted'**
  String get stockCountLastScanned;

  /// No description provided for @stockCountTapToCountHint.
  ///
  /// In en, this message translates to:
  /// **'Tap +1 · Long-press to edit'**
  String get stockCountTapToCountHint;

  /// No description provided for @stockCountMergeSessions.
  ///
  /// In en, this message translates to:
  /// **'Merge Sessions'**
  String get stockCountMergeSessions;

  /// No description provided for @stockCountCompareSessions.
  ///
  /// In en, this message translates to:
  /// **'Compare (A vs B)'**
  String get stockCountCompareSessions;

  /// No description provided for @stockCountSelectTwoSessions.
  ///
  /// In en, this message translates to:
  /// **'Select 2 sessions to compare or 2+ to merge'**
  String get stockCountSelectTwoSessions;

  /// No description provided for @stockCountMergeTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Merged session title'**
  String get stockCountMergeTitleHint;

  /// No description provided for @stockCountMergedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Merged {count} sessions ({overlap} shared items)'**
  String stockCountMergedSuccess(int count, int overlap);

  /// No description provided for @stockCountComparisonTitle.
  ///
  /// In en, this message translates to:
  /// **'Count Comparison'**
  String get stockCountComparisonTitle;

  /// No description provided for @stockCountCounterA.
  ///
  /// In en, this message translates to:
  /// **'Counter A'**
  String get stockCountCounterA;

  /// No description provided for @stockCountCounterB.
  ///
  /// In en, this message translates to:
  /// **'Counter B'**
  String get stockCountCounterB;

  /// No description provided for @stockCountConflictsOnly.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get stockCountConflictsOnly;

  /// No description provided for @stockCountOnlyInOne.
  ///
  /// In en, this message translates to:
  /// **'Single Side'**
  String get stockCountOnlyInOne;

  /// No description provided for @stockCountDiffLabel.
  ///
  /// In en, this message translates to:
  /// **'Diff'**
  String get stockCountDiffLabel;

  /// No description provided for @commonUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// No description provided for @stockCountFilterCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get stockCountFilterCompleted;

  /// No description provided for @stockCountSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get stockCountSyncing;

  /// No description provided for @stockCountSyncError.
  ///
  /// In en, this message translates to:
  /// **'Sync error'**
  String get stockCountSyncError;

  /// No description provided for @stockCountSyncedLabel.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get stockCountSyncedLabel;

  /// No description provided for @stockCountSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String stockCountSelectedCount(int count);

  /// No description provided for @stockCountSwipeMatch.
  ///
  /// In en, this message translates to:
  /// **'Match'**
  String get stockCountSwipeMatch;

  /// No description provided for @stockCountSwipeReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get stockCountSwipeReset;

  /// No description provided for @stockCountUndoMatch.
  ///
  /// In en, this message translates to:
  /// **'Updated {name}'**
  String stockCountUndoMatch(String name);

  /// No description provided for @stockCountUndoDelete.
  ///
  /// In en, this message translates to:
  /// **'Deleted {title}'**
  String stockCountUndoDelete(String title);

  /// No description provided for @stockCountJumpUncounted.
  ///
  /// In en, this message translates to:
  /// **'Next uncounted'**
  String get stockCountJumpUncounted;

  /// No description provided for @stockCountNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Add count note (optional)'**
  String get stockCountNotesHint;

  /// No description provided for @stockCountUnknownBarcodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Unknown Barcode'**
  String get stockCountUnknownBarcodeTitle;

  /// No description provided for @stockCountUnknownQuickAdd.
  ///
  /// In en, this message translates to:
  /// **'Quick Add New Item'**
  String get stockCountUnknownQuickAdd;

  /// No description provided for @stockCountUnknownSearchLink.
  ///
  /// In en, this message translates to:
  /// **'Search & Link Existing SKU'**
  String get stockCountUnknownSearchLink;

  /// No description provided for @stockCountUnknownSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get stockCountUnknownSkip;

  /// No description provided for @stockCountBarcodeLinked.
  ///
  /// In en, this message translates to:
  /// **'Barcode linked to {name}'**
  String stockCountBarcodeLinked(String name);

  /// No description provided for @stockCountResolveAcceptA.
  ///
  /// In en, this message translates to:
  /// **'Accept A'**
  String get stockCountResolveAcceptA;

  /// No description provided for @stockCountResolveAcceptB.
  ///
  /// In en, this message translates to:
  /// **'Accept B'**
  String get stockCountResolveAcceptB;

  /// No description provided for @stockCountResolveCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get stockCountResolveCustom;

  /// No description provided for @stockCountConflictResolved.
  ///
  /// In en, this message translates to:
  /// **'Conflict resolved'**
  String get stockCountConflictResolved;

  /// No description provided for @stockCountSessionLockedHint.
  ///
  /// In en, this message translates to:
  /// **'Session finalized (read-only)'**
  String get stockCountSessionLockedHint;

  /// No description provided for @stockCountSortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get stockCountSortBy;

  /// No description provided for @stockCountSortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name (A–Z)'**
  String get stockCountSortNameAsc;

  /// No description provided for @stockCountSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently updated'**
  String get stockCountSortRecent;

  /// No description provided for @stockCountSortUncountedFirst.
  ///
  /// In en, this message translates to:
  /// **'Uncounted first'**
  String get stockCountSortUncountedFirst;

  /// No description provided for @stockCountSortVarianceDesc.
  ///
  /// In en, this message translates to:
  /// **'Largest variance'**
  String get stockCountSortVarianceDesc;

  /// No description provided for @stockCountSortProgressDesc.
  ///
  /// In en, this message translates to:
  /// **'Highest progress'**
  String get stockCountSortProgressDesc;

  /// No description provided for @stockCountSortConflictsFirst.
  ///
  /// In en, this message translates to:
  /// **'Conflicts first'**
  String get stockCountSortConflictsFirst;

  /// No description provided for @stockCountResetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset filters'**
  String get stockCountResetFilters;

  /// No description provided for @stockCountNoMatchingResults.
  ///
  /// In en, this message translates to:
  /// **'No matching results'**
  String get stockCountNoMatchingResults;

  /// No description provided for @stockCountNoMatchingHint.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search or filter criteria.'**
  String get stockCountNoMatchingHint;

  /// No description provided for @stockCountResultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} results'**
  String stockCountResultsCount(int count);

  /// No description provided for @stockCountSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get stockCountSyncNow;

  /// No description provided for @stockCountItemRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Item name and SKU or barcode are required'**
  String get stockCountItemRequiredFields;

  /// No description provided for @stockCountIncrementLabel.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity'**
  String get stockCountIncrementLabel;

  /// No description provided for @stockCountDecrementLabel.
  ///
  /// In en, this message translates to:
  /// **'Decrease quantity'**
  String get stockCountDecrementLabel;

  /// No description provided for @stockCountEditCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Edit quantity'**
  String get stockCountEditCountLabel;

  /// No description provided for @stockCountBackspaceLabel.
  ///
  /// In en, this message translates to:
  /// **'Backspace'**
  String get stockCountBackspaceLabel;

  /// No description provided for @coreSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Core Settings'**
  String get coreSettingsTitle;

  /// No description provided for @coreSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Companies, currencies, and package settings'**
  String get coreSettingsSubtitle;

  /// No description provided for @coreSettingsCompaniesSection.
  ///
  /// In en, this message translates to:
  /// **'Companies & Currencies'**
  String get coreSettingsCompaniesSection;

  /// No description provided for @coreSettingsCompaniesDesc.
  ///
  /// In en, this message translates to:
  /// **'Create companies, choose active company, and manage currencies'**
  String get coreSettingsCompaniesDesc;

  /// No description provided for @coreSettingsDocumentPrintSection.
  ///
  /// In en, this message translates to:
  /// **'PDF Print Settings'**
  String get coreSettingsDocumentPrintSection;

  /// No description provided for @coreSettingsDocumentPrintDesc.
  ///
  /// In en, this message translates to:
  /// **'Header columns, custom footer, and print font'**
  String get coreSettingsDocumentPrintDesc;

  /// No description provided for @coreSettingsCreateCompany.
  ///
  /// In en, this message translates to:
  /// **'Create Company'**
  String get coreSettingsCreateCompany;

  /// No description provided for @coreSettingsCompanyName.
  ///
  /// In en, this message translates to:
  /// **'Company Name'**
  String get coreSettingsCompanyName;

  /// No description provided for @coreSettingsCompanyCode.
  ///
  /// In en, this message translates to:
  /// **'Company Code (Optional)'**
  String get coreSettingsCompanyCode;

  /// No description provided for @coreSettingsActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get coreSettingsActiveBadge;

  /// No description provided for @coreSettingsSetActive.
  ///
  /// In en, this message translates to:
  /// **'Set Active'**
  String get coreSettingsSetActive;

  /// No description provided for @coreSettingsNoCompanies.
  ///
  /// In en, this message translates to:
  /// **'No companies created yet'**
  String get coreSettingsNoCompanies;

  /// No description provided for @coreSettingsAddCurrency.
  ///
  /// In en, this message translates to:
  /// **'Add Currency'**
  String get coreSettingsAddCurrency;

  /// No description provided for @coreSettingsCurrencyCode.
  ///
  /// In en, this message translates to:
  /// **'Currency Code (e.g. SAR)'**
  String get coreSettingsCurrencyCode;

  /// No description provided for @coreSettingsCurrencyName.
  ///
  /// In en, this message translates to:
  /// **'Currency Name'**
  String get coreSettingsCurrencyName;

  /// No description provided for @coreSettingsCurrencySymbol.
  ///
  /// In en, this message translates to:
  /// **'Symbol'**
  String get coreSettingsCurrencySymbol;

  /// No description provided for @coreSettingsExchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Exchange Rate'**
  String get coreSettingsExchangeRate;

  /// No description provided for @coreSettingsDefaultBadge.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get coreSettingsDefaultBadge;

  /// No description provided for @coreSettingsSetDefault.
  ///
  /// In en, this message translates to:
  /// **'Set Default'**
  String get coreSettingsSetDefault;

  /// No description provided for @coreSettingsHeaderRight.
  ///
  /// In en, this message translates to:
  /// **'Right Header Column'**
  String get coreSettingsHeaderRight;

  /// No description provided for @coreSettingsHeaderCenter.
  ///
  /// In en, this message translates to:
  /// **'Center Header Column'**
  String get coreSettingsHeaderCenter;

  /// No description provided for @coreSettingsHeaderLeft.
  ///
  /// In en, this message translates to:
  /// **'Left Header Column'**
  String get coreSettingsHeaderLeft;

  /// No description provided for @coreSettingsFooterText.
  ///
  /// In en, this message translates to:
  /// **'Footer Text'**
  String get coreSettingsFooterText;

  /// No description provided for @coreSettingsFontFamily.
  ///
  /// In en, this message translates to:
  /// **'Print Font Family'**
  String get coreSettingsFontFamily;

  /// No description provided for @coreSettingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save Settings'**
  String get coreSettingsSave;

  /// No description provided for @coreSettingsReset.
  ///
  /// In en, this message translates to:
  /// **'Reset Defaults'**
  String get coreSettingsReset;

  /// No description provided for @coreSettingsSavedMessage.
  ///
  /// In en, this message translates to:
  /// **'Settings saved'**
  String get coreSettingsSavedMessage;

  /// No description provided for @walletStatementsTitle.
  ///
  /// In en, this message translates to:
  /// **'Wallet Statements'**
  String get walletStatementsTitle;

  /// No description provided for @walletStatementsClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear All'**
  String get walletStatementsClearAll;

  /// No description provided for @walletStatementsImportExcel.
  ///
  /// In en, this message translates to:
  /// **'Import Excel'**
  String get walletStatementsImportExcel;

  /// No description provided for @walletStatementsImportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import Excel files'**
  String get walletStatementsImportTooltip;

  /// No description provided for @walletStatementsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Wallet Statements (.xlsx / .xls)'**
  String get walletStatementsEmptyTitle;

  /// No description provided for @walletStatementsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Select one or multiple overlapping Excel statements to merge, deduplicate, and generate individual account statements.'**
  String get walletStatementsEmptyMessage;

  /// No description provided for @walletStatementsChooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose Excel Files'**
  String get walletStatementsChooseFiles;

  /// No description provided for @walletStatementsErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed to Read File'**
  String get walletStatementsErrorTitle;

  /// No description provided for @walletStatementsErrorFallback.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred while reading the file.'**
  String get walletStatementsErrorFallback;

  /// No description provided for @walletStatementsRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get walletStatementsRetry;

  /// No description provided for @walletStatementsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name or number...'**
  String get walletStatementsSearchHint;

  /// No description provided for @walletStatementsNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching accounts found.'**
  String get walletStatementsNoMatches;

  /// No description provided for @walletStatementsFilesLabel.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get walletStatementsFilesLabel;

  /// No description provided for @walletStatementsTransactionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get walletStatementsTransactionsLabel;

  /// No description provided for @walletStatementsDuplicatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Duplicates Skipped'**
  String get walletStatementsDuplicatesLabel;

  /// No description provided for @walletStatementsAccountsLabel.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get walletStatementsAccountsLabel;

  /// No description provided for @walletStatementsGapsLabel.
  ///
  /// In en, this message translates to:
  /// **'Balance Gaps'**
  String get walletStatementsGapsLabel;

  /// No description provided for @walletStatementsAllKinds.
  ///
  /// In en, this message translates to:
  /// **'All Types'**
  String get walletStatementsAllKinds;

  /// No description provided for @walletStatementsCurrencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get walletStatementsCurrencyLabel;

  /// No description provided for @walletStatementsAllCurrencies.
  ///
  /// In en, this message translates to:
  /// **'All Currencies'**
  String get walletStatementsAllCurrencies;

  /// No description provided for @walletStatementsKindSubscriber.
  ///
  /// In en, this message translates to:
  /// **'Subscriber'**
  String get walletStatementsKindSubscriber;

  /// No description provided for @walletStatementsKindMerchantPoint.
  ///
  /// In en, this message translates to:
  /// **'Merchant Point'**
  String get walletStatementsKindMerchantPoint;

  /// No description provided for @walletStatementsKindExternalWallet.
  ///
  /// In en, this message translates to:
  /// **'External Wallet'**
  String get walletStatementsKindExternalWallet;

  /// No description provided for @walletStatementsKindCashAgent.
  ///
  /// In en, this message translates to:
  /// **'Cash Agent'**
  String get walletStatementsKindCashAgent;

  /// No description provided for @walletStatementsKindDepositor.
  ///
  /// In en, this message translates to:
  /// **'Depositor'**
  String get walletStatementsKindDepositor;

  /// No description provided for @walletStatementsKindRemittanceSender.
  ///
  /// In en, this message translates to:
  /// **'Remittance Sender'**
  String get walletStatementsKindRemittanceSender;

  /// No description provided for @walletStatementsKindBillSubscriber.
  ///
  /// In en, this message translates to:
  /// **'Bill / Recharge'**
  String get walletStatementsKindBillSubscriber;

  /// No description provided for @walletStatementsKindBillService.
  ///
  /// In en, this message translates to:
  /// **'Service Category'**
  String get walletStatementsKindBillService;

  /// No description provided for @walletStatementsKindInternalFx.
  ///
  /// In en, this message translates to:
  /// **'Internal FX'**
  String get walletStatementsKindInternalFx;

  /// No description provided for @walletStatementsKindUnclassified.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get walletStatementsKindUnclassified;

  /// No description provided for @walletStatementsTotalDebit.
  ///
  /// In en, this message translates to:
  /// **'Total Debit'**
  String get walletStatementsTotalDebit;

  /// No description provided for @walletStatementsTotalCredit.
  ///
  /// In en, this message translates to:
  /// **'Total Credit'**
  String get walletStatementsTotalCredit;

  /// No description provided for @walletStatementsNetBalance.
  ///
  /// In en, this message translates to:
  /// **'Net ({currency})'**
  String walletStatementsNetBalance(String currency);

  /// No description provided for @walletStatementsExportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get walletStatementsExportPdf;

  /// No description provided for @walletStatementsExportExcel.
  ///
  /// In en, this message translates to:
  /// **'Export Excel'**
  String get walletStatementsExportExcel;

  /// No description provided for @walletStatementsRunningBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance: {balance}'**
  String walletStatementsRunningBalance(String balance);

  /// No description provided for @walletStatementsReference.
  ///
  /// In en, this message translates to:
  /// **'Ref: {reference}'**
  String walletStatementsReference(String reference);

  /// No description provided for @walletStatementsMovementsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tx'**
  String walletStatementsMovementsCount(int count);

  /// No description provided for @walletStatementsImportSummary.
  ///
  /// In en, this message translates to:
  /// **'Imported {added} new transactions ({skipped} duplicates skipped)'**
  String walletStatementsImportSummary(int added, int skipped);

  /// No description provided for @walletStatementsClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear Saved Ledger?'**
  String get walletStatementsClearConfirmTitle;

  /// No description provided for @walletStatementsClearConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will delete all saved wallet accounts and transactions from local storage.'**
  String get walletStatementsClearConfirmMessage;

  /// No description provided for @walletStatementsSortHighestVolume.
  ///
  /// In en, this message translates to:
  /// **'Highest Volume'**
  String get walletStatementsSortHighestVolume;

  /// No description provided for @walletStatementsSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Most Recent'**
  String get walletStatementsSortRecent;

  /// No description provided for @walletStatementsSortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name (A-Z)'**
  String get walletStatementsSortNameAsc;

  /// No description provided for @walletStatementsSortMostTransactions.
  ///
  /// In en, this message translates to:
  /// **'Most Transactions'**
  String get walletStatementsSortMostTransactions;

  /// No description provided for @walletStatementsKindPoint.
  ///
  /// In en, this message translates to:
  /// **'Point'**
  String get walletStatementsKindPoint;

  /// No description provided for @walletStatementsKindOther.
  ///
  /// In en, this message translates to:
  /// **'Other / Remittances'**
  String get walletStatementsKindOther;

  /// No description provided for @walletStatementsAddTxTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Transaction'**
  String get walletStatementsAddTxTitle;

  /// No description provided for @walletStatementsAddTxTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add manual transaction'**
  String get walletStatementsAddTxTooltip;

  /// No description provided for @walletStatementsAccountTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Account Type'**
  String get walletStatementsAccountTypeLabel;

  /// No description provided for @walletStatementsPointNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Point Number'**
  String get walletStatementsPointNumberLabel;

  /// No description provided for @walletStatementsPhoneNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get walletStatementsPhoneNumberLabel;

  /// No description provided for @walletStatementsAccountNameOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Account Name (Optional)'**
  String get walletStatementsAccountNameOptionalLabel;

  /// No description provided for @walletStatementsTxDirectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Transaction Type'**
  String get walletStatementsTxDirectionLabel;

  /// No description provided for @walletStatementsTxDebit.
  ///
  /// In en, this message translates to:
  /// **'Debit (Out)'**
  String get walletStatementsTxDebit;

  /// No description provided for @walletStatementsTxCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit (In)'**
  String get walletStatementsTxCredit;

  /// No description provided for @walletStatementsAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get walletStatementsAmountLabel;

  /// No description provided for @walletStatementsOperationLabel.
  ///
  /// In en, this message translates to:
  /// **'Operation Description'**
  String get walletStatementsOperationLabel;

  /// No description provided for @walletStatementsNoteOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (Optional)'**
  String get walletStatementsNoteOptionalLabel;

  /// No description provided for @walletStatementsSaveTxAction.
  ///
  /// In en, this message translates to:
  /// **'Save Transaction'**
  String get walletStatementsSaveTxAction;

  /// No description provided for @walletStatementsValidationNumberRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid number'**
  String get walletStatementsValidationNumberRequired;

  /// No description provided for @walletStatementsValidationAmountRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter an amount greater than 0'**
  String get walletStatementsValidationAmountRequired;

  /// No description provided for @walletStatementsValidationOperationRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter an operation description'**
  String get walletStatementsValidationOperationRequired;

  /// No description provided for @walletStatementsReassignTitle.
  ///
  /// In en, this message translates to:
  /// **'Move Transaction'**
  String get walletStatementsReassignTitle;

  /// No description provided for @walletStatementsReassignTooltip.
  ///
  /// In en, this message translates to:
  /// **'Move to another account'**
  String get walletStatementsReassignTooltip;

  /// No description provided for @walletStatementsReassignFromLabel.
  ///
  /// In en, this message translates to:
  /// **'Current account: {account}'**
  String walletStatementsReassignFromLabel(String account);

  /// No description provided for @walletStatementsReassignExistingTab.
  ///
  /// In en, this message translates to:
  /// **'Existing Account'**
  String get walletStatementsReassignExistingTab;

  /// No description provided for @walletStatementsReassignNewTab.
  ///
  /// In en, this message translates to:
  /// **'New Account'**
  String get walletStatementsReassignNewTab;

  /// No description provided for @walletStatementsSearchAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name or number...'**
  String get walletStatementsSearchAccountHint;

  /// No description provided for @walletStatementsNoMatchingAccounts.
  ///
  /// In en, this message translates to:
  /// **'No matching accounts found'**
  String get walletStatementsNoMatchingAccounts;

  /// No description provided for @walletStatementsReassignAction.
  ///
  /// In en, this message translates to:
  /// **'Move Transaction'**
  String get walletStatementsReassignAction;

  /// No description provided for @walletStatementsManualTxSavedMessage.
  ///
  /// In en, this message translates to:
  /// **'Transaction saved successfully'**
  String get walletStatementsManualTxSavedMessage;

  /// No description provided for @walletStatementsTxReassignedMessage.
  ///
  /// In en, this message translates to:
  /// **'Transaction moved to target account'**
  String get walletStatementsTxReassignedMessage;

  /// No description provided for @walletStatementsSelectMultipleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Select transactions'**
  String get walletStatementsSelectMultipleTooltip;

  /// No description provided for @walletStatementsSelectAllTooltip.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get walletStatementsSelectAllTooltip;

  /// No description provided for @walletStatementsSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String walletStatementsSelectedCount(int count);

  /// No description provided for @walletStatementsMoveSelectedAction.
  ///
  /// In en, this message translates to:
  /// **'Move ({count}) to another account'**
  String walletStatementsMoveSelectedAction(int count);

  /// No description provided for @walletStatementsReassignBatchSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} selected transactions • {currency}'**
  String walletStatementsReassignBatchSummary(int count, String currency);

  /// No description provided for @walletStatementsCurrenciesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} currencies'**
  String walletStatementsCurrenciesCount(int count);

  /// No description provided for @walletStatementsImportPhaseReading.
  ///
  /// In en, this message translates to:
  /// **'Reading files...'**
  String get walletStatementsImportPhaseReading;

  /// No description provided for @walletStatementsImportPhaseParsing.
  ///
  /// In en, this message translates to:
  /// **'Parsing file {current} of {total}...'**
  String walletStatementsImportPhaseParsing(int current, int total);

  /// No description provided for @walletStatementsImportPhaseCommitting.
  ///
  /// In en, this message translates to:
  /// **'Saving transactions...'**
  String get walletStatementsImportPhaseCommitting;

  /// No description provided for @walletStatementsImportCancelledMessage.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled'**
  String get walletStatementsImportCancelledMessage;

  /// No description provided for @walletStatementsImportFailedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} file(s) failed to import'**
  String walletStatementsImportFailedFiles(int count);

  /// No description provided for @walletStatementsImportScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Wallet Statements'**
  String get walletStatementsImportScreenTitle;

  /// No description provided for @walletStatementsSelectFilesAction.
  ///
  /// In en, this message translates to:
  /// **'Select Excel Files (.xlsx / .xls)'**
  String get walletStatementsSelectFilesAction;

  /// No description provided for @walletStatementsSelectedFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Selected Files ({count})'**
  String walletStatementsSelectedFilesTitle(int count);

  /// No description provided for @walletStatementsStartImportAction.
  ///
  /// In en, this message translates to:
  /// **'Start Import'**
  String get walletStatementsStartImportAction;

  /// No description provided for @walletStatementsRunInBackgroundNote.
  ///
  /// In en, this message translates to:
  /// **'You can leave this screen; import will continue in the background.'**
  String get walletStatementsRunInBackgroundNote;

  /// No description provided for @walletStatementsImportResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Summary'**
  String get walletStatementsImportResultTitle;

  /// No description provided for @walletStatementsNewMovementsLabel.
  ///
  /// In en, this message translates to:
  /// **'New Movements'**
  String get walletStatementsNewMovementsLabel;

  /// No description provided for @walletStatementsDuplicatesSkippedLabel.
  ///
  /// In en, this message translates to:
  /// **'Duplicates Skipped'**
  String get walletStatementsDuplicatesSkippedLabel;

  /// No description provided for @walletStatementsAccountsAffectedLabel.
  ///
  /// In en, this message translates to:
  /// **'Accounts Updated'**
  String get walletStatementsAccountsAffectedLabel;

  /// No description provided for @walletStatementsFailedFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed Files'**
  String get walletStatementsFailedFilesTitle;

  /// No description provided for @walletStatementsDoneAction.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get walletStatementsDoneAction;

  /// No description provided for @walletStatementsCurrencyYer.
  ///
  /// In en, this message translates to:
  /// **'Yemeni Rial'**
  String get walletStatementsCurrencyYer;

  /// No description provided for @walletStatementsCurrencySar.
  ///
  /// In en, this message translates to:
  /// **'Saudi Riyal'**
  String get walletStatementsCurrencySar;

  /// No description provided for @walletStatementsCurrencyUsd.
  ///
  /// In en, this message translates to:
  /// **'US Dollar'**
  String get walletStatementsCurrencyUsd;

  /// No description provided for @walletStatementsLedgerCoverageTitle.
  ///
  /// In en, this message translates to:
  /// **'Persisted Ledger Coverage'**
  String get walletStatementsLedgerCoverageTitle;

  /// No description provided for @walletStatementsFirstTxDateLabel.
  ///
  /// In en, this message translates to:
  /// **'First Transaction Date'**
  String get walletStatementsFirstTxDateLabel;

  /// No description provided for @walletStatementsLastTxDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Last Transaction Date'**
  String get walletStatementsLastTxDateLabel;

  /// No description provided for @walletStatementsLastImportAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Last Import Date'**
  String get walletStatementsLastImportAtLabel;

  /// No description provided for @walletStatementsCoverageSequenceHint.
  ///
  /// In en, this message translates to:
  /// **'To preserve accounting continuity, start your next export on or before {lastDate}.'**
  String walletStatementsCoverageSequenceHint(Object lastDate);

  /// No description provided for @walletStatementsGapWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Accounting Continuity Warning'**
  String get walletStatementsGapWarningTitle;

  /// No description provided for @walletStatementsGapWarningDetail.
  ///
  /// In en, this message translates to:
  /// **'File {fileName} starts on {incomingDate} while the latest saved movement is {previousDate} ({days}-day gap).'**
  String walletStatementsGapWarningDetail(
    Object days,
    Object fileName,
    Object incomingDate,
    Object previousDate,
  );

  /// No description provided for @walletStatementsCoveragePeriodShort.
  ///
  /// In en, this message translates to:
  /// **'Period: {fromDate} → {toDate}'**
  String walletStatementsCoveragePeriodShort(Object fromDate, Object toDate);

  /// No description provided for @walletStatementsLastImportShort.
  ///
  /// In en, this message translates to:
  /// **'Last import: {dateTime}'**
  String walletStatementsLastImportShort(Object dateTime);

  /// No description provided for @stockCountOperationReading.
  ///
  /// In en, this message translates to:
  /// **'Reading session items...'**
  String get stockCountOperationReading;

  /// No description provided for @stockCountOperationMerging.
  ///
  /// In en, this message translates to:
  /// **'Merging and processing items...'**
  String get stockCountOperationMerging;

  /// No description provided for @stockCountOperationComparing.
  ///
  /// In en, this message translates to:
  /// **'Comparing and sorting items...'**
  String get stockCountOperationComparing;

  /// No description provided for @stockCountOperationSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving merged session...'**
  String get stockCountOperationSaving;

  /// No description provided for @stockCountOperationItemsProgress.
  ///
  /// In en, this message translates to:
  /// **'{processed} of {total} items'**
  String stockCountOperationItemsProgress(int processed, int total);

  /// No description provided for @stockCountBackgroundMergeRunning.
  ///
  /// In en, this message translates to:
  /// **'Merging in background: {title}'**
  String stockCountBackgroundMergeRunning(String title);

  /// No description provided for @stockCountBackgroundMergeDone.
  ///
  /// In en, this message translates to:
  /// **'Merge complete ({count} items)'**
  String stockCountBackgroundMergeDone(int count);

  /// No description provided for @stockCountBackgroundMergeFailed.
  ///
  /// In en, this message translates to:
  /// **'Merge failed: {title}'**
  String stockCountBackgroundMergeFailed(String title);

  /// No description provided for @stockCountBackgroundCompareRunning.
  ///
  /// In en, this message translates to:
  /// **'Comparing in background'**
  String get stockCountBackgroundCompareRunning;

  /// No description provided for @stockCountBackgroundCompareDone.
  ///
  /// In en, this message translates to:
  /// **'Comparison complete ({count} items)'**
  String stockCountBackgroundCompareDone(int count);

  /// No description provided for @stockCountBackgroundCompareFailed.
  ///
  /// In en, this message translates to:
  /// **'Comparison failed'**
  String get stockCountBackgroundCompareFailed;

  /// No description provided for @stockCountBackgroundOpenSession.
  ///
  /// In en, this message translates to:
  /// **'Open Session'**
  String get stockCountBackgroundOpenSession;

  /// No description provided for @stockCountBackgroundViewProgress.
  ///
  /// In en, this message translates to:
  /// **'View Progress'**
  String get stockCountBackgroundViewProgress;

  /// No description provided for @stockCountBackgroundViewResult.
  ///
  /// In en, this message translates to:
  /// **'View Result'**
  String get stockCountBackgroundViewResult;

  /// No description provided for @stockCountCreateSessionFromComparison.
  ///
  /// In en, this message translates to:
  /// **'Save as Session'**
  String get stockCountCreateSessionFromComparison;

  /// No description provided for @stockCountSessionCreatedFromComparison.
  ///
  /// In en, this message translates to:
  /// **'Created session \"{title}\" from comparison'**
  String stockCountSessionCreatedFromComparison(String title);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
