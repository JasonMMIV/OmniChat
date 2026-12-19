import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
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
    Locale('en'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'OmniChat'**
  String get appName;

  /// No description provided for @settingsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsPageTitle;

  /// No description provided for @settingsPageGeneralSection.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsPageGeneralSection;

  /// No description provided for @settingsPageColorMode.
  ///
  /// In en, this message translates to:
  /// **'Theme Mode'**
  String get settingsPageColorMode;

  /// No description provided for @settingsPageDarkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsPageDarkMode;

  /// No description provided for @settingsPageLightMode.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsPageLightMode;

  /// No description provided for @settingsPageSystemMode.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsPageSystemMode;

  /// No description provided for @settingsPageDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display Settings'**
  String get settingsPageDisplay;

  /// No description provided for @settingsPageDisplayDescription.
  ///
  /// In en, this message translates to:
  /// **'Customize UI and font'**
  String get settingsPageDisplayDescription;

  /// No description provided for @settingsPageAssistant.
  ///
  /// In en, this message translates to:
  /// **'Project Settings'**
  String get settingsPageAssistant;

  /// No description provided for @settingsPageAssistantDescription.
  ///
  /// In en, this message translates to:
  /// **'Configure default parameters'**
  String get settingsPageAssistantDescription;

  /// No description provided for @settingsPageModelsServicesSection.
  ///
  /// In en, this message translates to:
  /// **'Models & Services'**
  String get settingsPageModelsServicesSection;

  /// No description provided for @settingsPageDefaultModel.
  ///
  /// In en, this message translates to:
  /// **'Default Model'**
  String get settingsPageDefaultModel;

  /// No description provided for @settingsPageDefaultModelDescription.
  ///
  /// In en, this message translates to:
  /// **'Select global chat model'**
  String get settingsPageDefaultModelDescription;

  /// No description provided for @settingsPageProviders.
  ///
  /// In en, this message translates to:
  /// **'Model Providers'**
  String get settingsPageProviders;

  /// No description provided for @settingsPageProvidersDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage API keys and models'**
  String get settingsPageProvidersDescription;

  /// No description provided for @settingsPageSearch.
  ///
  /// In en, this message translates to:
  /// **'Search Services'**
  String get settingsPageSearch;

  /// No description provided for @settingsPageSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'Configure search engines'**
  String get settingsPageSearchDescription;

  /// No description provided for @settingsPageTts.
  ///
  /// In en, this message translates to:
  /// **'Speech (TTS)'**
  String get settingsPageTts;

  /// No description provided for @settingsPageTtsDescription.
  ///
  /// In en, this message translates to:
  /// **'Text-to-Speech configuration'**
  String get settingsPageTtsDescription;

  /// No description provided for @settingsPageVoiceServices.
  ///
  /// In en, this message translates to:
  /// **'Voice Services'**
  String get settingsPageVoiceServices;

  /// No description provided for @settingsPageVoiceServicesDescription.
  ///
  /// In en, this message translates to:
  /// **'Speech synthesis and recognition'**
  String get settingsPageVoiceServicesDescription;

  /// No description provided for @settingsPageVoiceCall.
  ///
  /// In en, this message translates to:
  /// **'Voice Call'**
  String get settingsPageVoiceCall;

  /// No description provided for @settingsPageStt.
  ///
  /// In en, this message translates to:
  /// **'Speech Recognition'**
  String get settingsPageStt;

  /// No description provided for @settingsPageSttDescription.
  ///
  /// In en, this message translates to:
  /// **'Speech-to-Text configuration'**
  String get settingsPageSttDescription;

  /// No description provided for @settingsPageMcp.
  ///
  /// In en, this message translates to:
  /// **'MCP Server'**
  String get settingsPageMcp;

  /// No description provided for @settingsPageMcpDescription.
  ///
  /// In en, this message translates to:
  /// **'Model Context Protocol'**
  String get settingsPageMcpDescription;

  /// No description provided for @settingsPageQuickPhrase.
  ///
  /// In en, this message translates to:
  /// **'Quick Phrases'**
  String get settingsPageQuickPhrase;

  /// No description provided for @settingsPageQuickPhraseDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage shortcuts'**
  String get settingsPageQuickPhraseDescription;

  /// No description provided for @settingsPageInstructionInjection.
  ///
  /// In en, this message translates to:
  /// **'Instruction Injection'**
  String get settingsPageInstructionInjection;

  /// No description provided for @settingsPageInstructionInjectionDescription.
  ///
  /// In en, this message translates to:
  /// **'System prompts'**
  String get settingsPageInstructionInjectionDescription;

  /// No description provided for @settingsPageAiTeam.
  ///
  /// In en, this message translates to:
  /// **'AI Team'**
  String get settingsPageAiTeam;

  /// No description provided for @settingsPageAiTeamDescription.
  ///
  /// In en, this message translates to:
  /// **'Mixture of Agents'**
  String get settingsPageAiTeamDescription;

  /// No description provided for @settingsPageApproval.
  ///
  /// In en, this message translates to:
  /// **'Approval & Safety'**
  String get settingsPageApproval;

  /// No description provided for @settingsPageApprovalDescription.
  ///
  /// In en, this message translates to:
  /// **'Tool approval policy'**
  String get settingsPageApprovalDescription;

  /// No description provided for @settingsPageNetworkProxy.
  ///
  /// In en, this message translates to:
  /// **'Network Proxy'**
  String get settingsPageNetworkProxy;

  /// No description provided for @settingsPageNetworkProxyDescription.
  ///
  /// In en, this message translates to:
  /// **'Proxy configuration'**
  String get settingsPageNetworkProxyDescription;

  /// No description provided for @settingsPageDataSection.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get settingsPageDataSection;

  /// No description provided for @settingsPageBackup.
  ///
  /// In en, this message translates to:
  /// **'Backup & Sync'**
  String get settingsPageBackup;

  /// No description provided for @settingsPageBackupDescription.
  ///
  /// In en, this message translates to:
  /// **'Import/Export data'**
  String get settingsPageBackupDescription;

  /// No description provided for @settingsPageChatStorage.
  ///
  /// In en, this message translates to:
  /// **'Chat Storage'**
  String get settingsPageChatStorage;

  /// No description provided for @settingsPageChatStorageDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage space usage'**
  String get settingsPageChatStorageDescription;

  /// No description provided for @settingsPageAboutSection.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsPageAboutSection;

  /// No description provided for @settingsPageAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsPageAbout;

  /// No description provided for @settingsPageAboutDescription.
  ///
  /// In en, this message translates to:
  /// **'Version info and more'**
  String get settingsPageAboutDescription;

  /// No description provided for @settingsPageBackButton.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get settingsPageBackButton;

  /// No description provided for @settingsPageWarningMessage.
  ///
  /// In en, this message translates to:
  /// **'Please configure at least one model provider to start chatting.'**
  String get settingsPageWarningMessage;

  /// No description provided for @settingsPageCalculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating...'**
  String get settingsPageCalculating;

  /// No description provided for @settingsPageFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files, {size}'**
  String settingsPageFilesCount(int count, String size);

  /// No description provided for @homePageNewChat.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get homePageNewChat;

  /// No description provided for @homePageSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homePageSettings;

  /// No description provided for @homePageCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get homePageCancel;

  /// No description provided for @homePageConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get homePageConfirm;

  /// No description provided for @homePageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get homePageDelete;

  /// No description provided for @homePageEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get homePageEdit;

  /// No description provided for @homePageRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get homePageRetry;

  /// No description provided for @homePageCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get homePageCopy;

  /// No description provided for @homePageShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get homePageShare;

  /// No description provided for @sidebarHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get sidebarHistory;

  /// No description provided for @sidebarAssistants.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get sidebarAssistants;

  /// No description provided for @sidebarTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics'**
  String get sidebarTopics;

  /// No description provided for @aboutPageVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get aboutPageVersion;

  /// No description provided for @aboutPageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get aboutPageSystem;

  /// No description provided for @aboutPageAppDescription.
  ///
  /// In en, this message translates to:
  /// **'A cross-platform, multi-provider AI chat client.'**
  String get aboutPageAppDescription;

  /// No description provided for @aboutPageLicense.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get aboutPageLicense;

  /// No description provided for @aboutPageOpenSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open Source Licenses'**
  String get aboutPageOpenSourceLicenses;

  /// No description provided for @aboutPagePrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get aboutPagePrivacyPolicy;

  /// No description provided for @aboutPageTermsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get aboutPageTermsOfService;

  /// No description provided for @aboutPageEasterEggButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get aboutPageEasterEggButton;

  /// No description provided for @requestLogSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Request Logs'**
  String get requestLogSettingTitle;

  /// No description provided for @requestLogSettingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log API requests for debugging'**
  String get requestLogSettingSubtitle;

  /// No description provided for @flutterLogSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'App Logs'**
  String get flutterLogSettingTitle;

  /// No description provided for @flutterLogSettingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log application events'**
  String get flutterLogSettingSubtitle;

  /// No description provided for @providersPageSiliconFlowName.
  ///
  /// In en, this message translates to:
  /// **'SiliconFlow'**
  String get providersPageSiliconFlowName;

  /// No description provided for @providersPageAliyunName.
  ///
  /// In en, this message translates to:
  /// **'Aliyun (DashScope)'**
  String get providersPageAliyunName;

  /// No description provided for @providersPageZhipuName.
  ///
  /// In en, this message translates to:
  /// **'Zhipu AI'**
  String get providersPageZhipuName;

  /// No description provided for @providersPageByteDanceName.
  ///
  /// In en, this message translates to:
  /// **'Doubao (ByteDance)'**
  String get providersPageByteDanceName;

  /// No description provided for @providerDetailPageApiBaseUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'API Base URL'**
  String get providerDetailPageApiBaseUrlLabel;

  /// No description provided for @providerDetailPageRequestUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Request URL'**
  String get providerDetailPageRequestUrlLabel;

  /// No description provided for @providerDetailPageAutoVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Auto-fill version'**
  String get providerDetailPageAutoVersionLabel;

  /// No description provided for @providerDetailPageAutoVersionAdded.
  ///
  /// In en, this message translates to:
  /// **'API version added'**
  String get providerDetailPageAutoVersionAdded;

  /// No description provided for @providerDetailPageTestFailureDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Server response'**
  String get providerDetailPageTestFailureDetailsLabel;

  /// No description provided for @providerDetailPageLocationLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get providerDetailPageLocationLabel;

  /// No description provided for @providerDetailPageProjectIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Project ID'**
  String get providerDetailPageProjectIdLabel;

  /// No description provided for @providerDetailPageServiceAccountJsonLabel.
  ///
  /// In en, this message translates to:
  /// **'Service Account JSON'**
  String get providerDetailPageServiceAccountJsonLabel;

  /// No description provided for @providerDetailPageImportJsonButton.
  ///
  /// In en, this message translates to:
  /// **'Import JSON File'**
  String get providerDetailPageImportJsonButton;

  /// No description provided for @providerDetailPageApiPathLabel.
  ///
  /// In en, this message translates to:
  /// **'API Path'**
  String get providerDetailPageApiPathLabel;

  /// No description provided for @providerDetailPageBalanceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable Balance Check'**
  String get providerDetailPageBalanceEnabled;

  /// No description provided for @providerDetailPageBalanceApiPath.
  ///
  /// In en, this message translates to:
  /// **'Balance API Path'**
  String get providerDetailPageBalanceApiPath;

  /// No description provided for @providerDetailPageBalanceResultKey.
  ///
  /// In en, this message translates to:
  /// **'Balance Result Key'**
  String get providerDetailPageBalanceResultKey;

  /// No description provided for @providerDetailPageModelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Models'**
  String get providerDetailPageModelsTitle;

  /// No description provided for @providerDetailPageFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter models...'**
  String get providerDetailPageFilterHint;

  /// No description provided for @providerDetailPageUseStreamingLabel.
  ///
  /// In en, this message translates to:
  /// **'Use Streaming'**
  String get providerDetailPageUseStreamingLabel;

  /// No description provided for @providerDetailPageBatchDetecting.
  ///
  /// In en, this message translates to:
  /// **'Detecting...'**
  String get providerDetailPageBatchDetecting;

  /// No description provided for @providerDetailPageBatchDetectStart.
  ///
  /// In en, this message translates to:
  /// **'Check Connectivity'**
  String get providerDetailPageBatchDetectStart;

  /// No description provided for @providerDetailPageBatchDetectButton.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get providerDetailPageBatchDetectButton;

  /// No description provided for @providerDetailPageTestButton.
  ///
  /// In en, this message translates to:
  /// **'Test Connection'**
  String get providerDetailPageTestButton;

  /// No description provided for @providerDetailPageAddNewModelButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get providerDetailPageAddNewModelButton;

  /// No description provided for @providerDetailPageApiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Enter API Key'**
  String get providerDetailPageApiKeyHint;

  /// No description provided for @providerDetailPageManageKeysButton.
  ///
  /// In en, this message translates to:
  /// **'Manage Keys'**
  String get providerDetailPageManageKeysButton;

  /// No description provided for @providerDetailPageDeleteProviderTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Provider'**
  String get providerDetailPageDeleteProviderTitle;

  /// No description provided for @providerDetailPageDeleteProviderContent.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this provider configuration?'**
  String get providerDetailPageDeleteProviderContent;

  /// No description provided for @providerDetailPageCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get providerDetailPageCancelButton;

  /// No description provided for @providerDetailPageDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get providerDetailPageDeleteButton;

  /// No description provided for @multiKeyPageKey.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get multiKeyPageKey;

  /// No description provided for @addProviderSheetAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add Provider'**
  String get addProviderSheetAddButton;

  /// No description provided for @desktopSidebarTabAssistants.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get desktopSidebarTabAssistants;

  /// No description provided for @desktopSidebarTabTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics'**
  String get desktopSidebarTabTopics;

  /// No description provided for @desktopAssistantsListTitle.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get desktopAssistantsListTitle;

  /// No description provided for @desktopAvatarMenuUseEmoji.
  ///
  /// In en, this message translates to:
  /// **'Use Emoji'**
  String get desktopAvatarMenuUseEmoji;

  /// No description provided for @desktopAvatarMenuChangeFromImage.
  ///
  /// In en, this message translates to:
  /// **'Pick Image'**
  String get desktopAvatarMenuChangeFromImage;

  /// No description provided for @desktopAvatarMenuReset.
  ///
  /// In en, this message translates to:
  /// **'Reset Default'**
  String get desktopAvatarMenuReset;

  /// No description provided for @sideDrawerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chats...'**
  String get sideDrawerSearchHint;

  /// No description provided for @sideDrawerSearchAssistantsHint.
  ///
  /// In en, this message translates to:
  /// **'Search projects...'**
  String get sideDrawerSearchAssistantsHint;

  /// No description provided for @sideDrawerRenameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter new name'**
  String get sideDrawerRenameHint;

  /// No description provided for @sideDrawerCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sideDrawerCancel;

  /// No description provided for @sideDrawerOK.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get sideDrawerOK;

  /// No description provided for @sideDrawerSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get sideDrawerSave;

  /// No description provided for @sideDrawerNewProject.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get sideDrawerNewProject;

  /// No description provided for @sideDrawerMenuSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get sideDrawerMenuSelect;

  /// No description provided for @sideDrawerMenuRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get sideDrawerMenuRename;

  /// No description provided for @sideDrawerMenuPin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get sideDrawerMenuPin;

  /// No description provided for @sideDrawerSelectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String sideDrawerSelectionCount(int count);

  /// No description provided for @sideDrawerSelectionDeleteConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} conversations? This cannot be undone.'**
  String sideDrawerSelectionDeleteConfirmContent(int count);

  /// No description provided for @sideDrawerSelectionDeleteSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} conversations'**
  String sideDrawerSelectionDeleteSnackbar(int count);

  /// No description provided for @sideDrawerMenuUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get sideDrawerMenuUnpin;

  /// No description provided for @sideDrawerMenuRegenerateTitle.
  ///
  /// In en, this message translates to:
  /// **'Regenerate Title'**
  String get sideDrawerMenuRegenerateTitle;

  /// No description provided for @sideDrawerMenuExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get sideDrawerMenuExport;

  /// No description provided for @sideDrawerMenuMoveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to...'**
  String get sideDrawerMenuMoveTo;

  /// No description provided for @sideDrawerMenuDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get sideDrawerMenuDelete;

  /// No description provided for @sideDrawerDeleteSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{title}\"'**
  String sideDrawerDeleteSnackbar(String title);

  /// No description provided for @sideDrawerGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get sideDrawerGreetingMorning;

  /// No description provided for @sideDrawerGreetingNoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get sideDrawerGreetingNoon;

  /// No description provided for @sideDrawerGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get sideDrawerGreetingAfternoon;

  /// No description provided for @sideDrawerGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get sideDrawerGreetingEvening;

  /// No description provided for @sideDrawerDateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get sideDrawerDateToday;

  /// No description provided for @sideDrawerDateYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get sideDrawerDateYesterday;

  /// No description provided for @sideDrawerDateShortPattern.
  ///
  /// In en, this message translates to:
  /// **'MM-dd'**
  String get sideDrawerDateShortPattern;

  /// No description provided for @sideDrawerDateFullPattern.
  ///
  /// In en, this message translates to:
  /// **'yyyy-MM-dd'**
  String get sideDrawerDateFullPattern;

  /// No description provided for @sideDrawerPinnedLabel.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get sideDrawerPinnedLabel;

  /// No description provided for @sideDrawerChooseImage.
  ///
  /// In en, this message translates to:
  /// **'Choose Image'**
  String get sideDrawerChooseImage;

  /// No description provided for @sideDrawerChooseEmoji.
  ///
  /// In en, this message translates to:
  /// **'Choose Emoji'**
  String get sideDrawerChooseEmoji;

  /// No description provided for @sideDrawerEnterLink.
  ///
  /// In en, this message translates to:
  /// **'Enter Link'**
  String get sideDrawerEnterLink;

  /// No description provided for @sideDrawerReset.
  ///
  /// In en, this message translates to:
  /// **'Reset Default'**
  String get sideDrawerReset;

  /// No description provided for @sideDrawerEmojiDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick an Emoji'**
  String get sideDrawerEmojiDialogTitle;

  /// No description provided for @sideDrawerEmojiDialogHint.
  ///
  /// In en, this message translates to:
  /// **'Type an emoji...'**
  String get sideDrawerEmojiDialogHint;

  /// No description provided for @sideDrawerImageUrlDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter Image URL'**
  String get sideDrawerImageUrlDialogTitle;

  /// No description provided for @sideDrawerImageUrlDialogHint.
  ///
  /// In en, this message translates to:
  /// **'https://example.com/avatar.png'**
  String get sideDrawerImageUrlDialogHint;

  /// No description provided for @sideDrawerSetNicknameTitle.
  ///
  /// In en, this message translates to:
  /// **'Set Nickname'**
  String get sideDrawerSetNicknameTitle;

  /// No description provided for @sideDrawerNicknameLabel.
  ///
  /// In en, this message translates to:
  /// **'Nickname'**
  String get sideDrawerNicknameLabel;

  /// No description provided for @sideDrawerNicknameHint.
  ///
  /// In en, this message translates to:
  /// **'Your display name'**
  String get sideDrawerNicknameHint;

  /// No description provided for @sideDrawerGalleryOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open gallery.'**
  String get sideDrawerGalleryOpenError;

  /// No description provided for @sideDrawerGeneralImageError.
  ///
  /// In en, this message translates to:
  /// **'Failed to pick image.'**
  String get sideDrawerGeneralImageError;

  /// No description provided for @sideDrawerLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied to clipboard'**
  String get sideDrawerLinkCopied;

  /// No description provided for @sideDrawerUpdateActionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get sideDrawerUpdateActionDownload;

  /// No description provided for @sideDrawerUpdateActionInstall.
  ///
  /// In en, this message translates to:
  /// **'Restart & install'**
  String get sideDrawerUpdateActionInstall;

  /// No description provided for @sideDrawerUpdateActionOpenGithub.
  ///
  /// In en, this message translates to:
  /// **'View on GitHub'**
  String get sideDrawerUpdateActionOpenGithub;

  /// No description provided for @sideDrawerUpdateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String sideDrawerUpdateDownloading(int percent);

  /// No description provided for @sideDrawerUpdateDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Please try again.'**
  String get sideDrawerUpdateDownloadFailed;

  /// No description provided for @sideDrawerUpdateInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Update downloaded — restart to install.'**
  String get sideDrawerUpdateInstallHint;

  /// No description provided for @aboutPageCheckUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get aboutPageCheckUpdates;

  /// No description provided for @aboutPageUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get aboutPageUpToDate;

  /// No description provided for @aboutPageUpdateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Update check failed'**
  String get aboutPageUpdateCheckFailed;

  /// No description provided for @sideDrawerUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update Available: {version}'**
  String sideDrawerUpdateTitle(String version);

  /// No description provided for @sideDrawerUpdateTitleWithBuild.
  ///
  /// In en, this message translates to:
  /// **'Update Available: {version} ({build})'**
  String sideDrawerUpdateTitleWithBuild(String version, int build);

  /// No description provided for @assistantEditPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Project'**
  String get assistantEditPageTitle;

  /// No description provided for @assistantEditPageNotFound.
  ///
  /// In en, this message translates to:
  /// **'Project not found'**
  String get assistantEditPageNotFound;

  /// No description provided for @assistantEditPageBasicTab.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get assistantEditPageBasicTab;

  /// No description provided for @assistantEditPagePromptsTab.
  ///
  /// In en, this message translates to:
  /// **'Prompts'**
  String get assistantEditPagePromptsTab;

  /// No description provided for @assistantEditPageMemoryTab.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get assistantEditPageMemoryTab;

  /// No description provided for @assistantEditPageMcpTab.
  ///
  /// In en, this message translates to:
  /// **'MCP'**
  String get assistantEditPageMcpTab;

  /// No description provided for @assistantEditPageQuickPhraseTab.
  ///
  /// In en, this message translates to:
  /// **'Phrases'**
  String get assistantEditPageQuickPhraseTab;

  /// No description provided for @assistantEditPageCustomTab.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get assistantEditPageCustomTab;

  /// No description provided for @assistantEditPageRegexTab.
  ///
  /// In en, this message translates to:
  /// **'Regex'**
  String get assistantEditPageRegexTab;

  /// No description provided for @assistantEditMemoryDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Memory'**
  String get assistantEditMemoryDialogTitle;

  /// No description provided for @assistantEditMemoryDialogHint.
  ///
  /// In en, this message translates to:
  /// **'Enter memory content...'**
  String get assistantEditMemoryDialogHint;

  /// No description provided for @assistantEditEmojiDialogCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantEditEmojiDialogCancel;

  /// No description provided for @assistantEditEmojiDialogSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get assistantEditEmojiDialogSave;

  /// No description provided for @assistantEditMemorySwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Memory'**
  String get assistantEditMemorySwitchTitle;

  /// No description provided for @assistantEditRecentChatsSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Include Recent Chats'**
  String get assistantEditRecentChatsSwitchTitle;

  /// No description provided for @assistantEditManageMemoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage Memories'**
  String get assistantEditManageMemoryTitle;

  /// No description provided for @assistantEditAddMemoryButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get assistantEditAddMemoryButton;

  /// No description provided for @assistantEditMemoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No memories yet.'**
  String get assistantEditMemoryEmpty;

  /// No description provided for @assistantEditManageSummariesTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversation Summaries'**
  String get assistantEditManageSummariesTitle;

  /// No description provided for @assistantEditSummaryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No summaries available.'**
  String get assistantEditSummaryEmpty;

  /// No description provided for @assistantEditSummaryClearSnapshots.
  ///
  /// In en, this message translates to:
  /// **'Clear reference snapshots'**
  String get assistantEditSummaryClearSnapshots;

  /// No description provided for @assistantEditSummarySnapshotsCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared {count} reference snapshots. They rebuild on the next message.'**
  String assistantEditSummarySnapshotsCleared(int count);

  /// No description provided for @assistantEditSummaryGeneratedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String assistantEditSummaryGeneratedAt(String date);

  /// No description provided for @assistantEditDeleteSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Summary'**
  String get assistantEditDeleteSummaryTitle;

  /// No description provided for @assistantEditDeleteSummaryContent.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this summary?'**
  String get assistantEditDeleteSummaryContent;

  /// No description provided for @assistantEditClearButton.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get assistantEditClearButton;

  /// No description provided for @assistantEditSummaryDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Summary'**
  String get assistantEditSummaryDialogTitle;

  /// No description provided for @assistantEditSummaryDialogHint.
  ///
  /// In en, this message translates to:
  /// **'Enter summary...'**
  String get assistantEditSummaryDialogHint;

  /// No description provided for @assistantEditCustomHeadersTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom Headers'**
  String get assistantEditCustomHeadersTitle;

  /// No description provided for @assistantEditCustomHeadersAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get assistantEditCustomHeadersAdd;

  /// No description provided for @assistantEditCustomHeadersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No custom headers.'**
  String get assistantEditCustomHeadersEmpty;

  /// No description provided for @assistantEditCustomBodyTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom Body'**
  String get assistantEditCustomBodyTitle;

  /// No description provided for @assistantEditCustomBodyAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get assistantEditCustomBodyAdd;

  /// No description provided for @assistantEditCustomBodyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No custom body fields.'**
  String get assistantEditCustomBodyEmpty;

  /// No description provided for @assistantEditHeaderNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Header Name'**
  String get assistantEditHeaderNameLabel;

  /// No description provided for @assistantEditHeaderValueLabel.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get assistantEditHeaderValueLabel;

  /// No description provided for @assistantEditBodyKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get assistantEditBodyKeyLabel;

  /// No description provided for @assistantEditBodyValueLabel.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get assistantEditBodyValueLabel;

  /// No description provided for @assistantEditAssistantNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Project Name'**
  String get assistantEditAssistantNameLabel;

  /// No description provided for @assistantEditUseAssistantAvatarTitle.
  ///
  /// In en, this message translates to:
  /// **'Use Project Avatar'**
  String get assistantEditUseAssistantAvatarTitle;

  /// No description provided for @assistantEditChatModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat Model'**
  String get assistantEditChatModelTitle;

  /// No description provided for @assistantEditChatModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Override default model'**
  String get assistantEditChatModelSubtitle;

  /// No description provided for @assistantEditModelUseGlobalDefault.
  ///
  /// In en, this message translates to:
  /// **'Use Global Default'**
  String get assistantEditModelUseGlobalDefault;

  /// No description provided for @assistantEditChatBackgroundTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat Background'**
  String get assistantEditChatBackgroundTitle;

  /// No description provided for @assistantEditChatBackgroundDescription.
  ///
  /// In en, this message translates to:
  /// **'Set a custom background for this project'**
  String get assistantEditChatBackgroundDescription;

  /// No description provided for @assistantEditChooseImageButton.
  ///
  /// In en, this message translates to:
  /// **'Choose Image'**
  String get assistantEditChooseImageButton;

  /// No description provided for @assistantEditAvatarChooseImage.
  ///
  /// In en, this message translates to:
  /// **'Local Image'**
  String get assistantEditAvatarChooseImage;

  /// No description provided for @assistantEditAvatarChooseEmoji.
  ///
  /// In en, this message translates to:
  /// **'Emoji'**
  String get assistantEditAvatarChooseEmoji;

  /// No description provided for @assistantEditAvatarEnterLink.
  ///
  /// In en, this message translates to:
  /// **'Image URL'**
  String get assistantEditAvatarEnterLink;

  /// No description provided for @assistantEditAvatarReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get assistantEditAvatarReset;

  /// No description provided for @assistantEditImageUrlDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Image URL'**
  String get assistantEditImageUrlDialogTitle;

  /// No description provided for @assistantEditImageUrlDialogHint.
  ///
  /// In en, this message translates to:
  /// **'Enter image link'**
  String get assistantEditImageUrlDialogHint;

  /// No description provided for @assistantTagsContextMenuEditAssistant.
  ///
  /// In en, this message translates to:
  /// **'Edit Project'**
  String get assistantTagsContextMenuEditAssistant;

  /// No description provided for @assistantTagsClearTag.
  ///
  /// In en, this message translates to:
  /// **'Clear Tag'**
  String get assistantTagsClearTag;

  /// No description provided for @assistantTagsContextMenuManageTags.
  ///
  /// In en, this message translates to:
  /// **'Manage Tags'**
  String get assistantTagsContextMenuManageTags;

  /// No description provided for @assistantTagsContextMenuDeleteAssistant.
  ///
  /// In en, this message translates to:
  /// **'Delete Project'**
  String get assistantTagsContextMenuDeleteAssistant;

  /// No description provided for @assistantSettingsDeleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Project'**
  String get assistantSettingsDeleteDialogTitle;

  /// No description provided for @assistantSettingsDeleteDialogContent.
  ///
  /// In en, this message translates to:
  /// **'Are you sure? This will delete the project and its settings.'**
  String get assistantSettingsDeleteDialogContent;

  /// No description provided for @assistantSettingsDeleteDialogCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantSettingsDeleteDialogCancel;

  /// No description provided for @assistantSettingsDeleteDialogConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get assistantSettingsDeleteDialogConfirm;

  /// No description provided for @assistantSettingsAtLeastOneAssistantRequired.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete the last project.'**
  String get assistantSettingsAtLeastOneAssistantRequired;

  /// No description provided for @assistantSettingsCopySuccess.
  ///
  /// In en, this message translates to:
  /// **'Project copied successfully'**
  String get assistantSettingsCopySuccess;

  /// No description provided for @assistantSettingsNoPromptPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'No system prompt set'**
  String get assistantSettingsNoPromptPlaceholder;

  /// No description provided for @assistantSettingsAddSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get assistantSettingsAddSheetTitle;

  /// No description provided for @assistantSettingsAddSheetHint.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get assistantSettingsAddSheetHint;

  /// No description provided for @assistantSettingsAddSheetCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantSettingsAddSheetCancel;

  /// No description provided for @assistantSettingsAddSheetSave.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get assistantSettingsAddSheetSave;

  /// No description provided for @assistantSettingsDefaultTag.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get assistantSettingsDefaultTag;

  /// No description provided for @backupPageUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get backupPageUsername;

  /// No description provided for @androidBackgroundNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'OmniChat is running'**
  String get androidBackgroundNotificationTitle;

  /// No description provided for @androidBackgroundNotificationText.
  ///
  /// In en, this message translates to:
  /// **'Keeping chat alive in background'**
  String get androidBackgroundNotificationText;

  /// No description provided for @chatServiceDefaultConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get chatServiceDefaultConversationTitle;

  /// No description provided for @userProviderDefaultUserName.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get userProviderDefaultUserName;

  /// No description provided for @homePageDropToUpload.
  ///
  /// In en, this message translates to:
  /// **'Drop files to upload'**
  String get homePageDropToUpload;

  /// No description provided for @homePageDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete Message'**
  String get homePageDeleteMessage;

  /// No description provided for @homePageDeleteMessageConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this message?'**
  String get homePageDeleteMessageConfirm;

  /// No description provided for @desktopTrayMenuShowWindow.
  ///
  /// In en, this message translates to:
  /// **'Show Window'**
  String get desktopTrayMenuShowWindow;

  /// No description provided for @desktopTrayMenuExit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get desktopTrayMenuExit;

  /// No description provided for @desktopTrayRunGenerating.
  ///
  /// In en, this message translates to:
  /// **'Generating…'**
  String get desktopTrayRunGenerating;

  /// No description provided for @desktopTrayRunReady.
  ///
  /// In en, this message translates to:
  /// **'Reply ready'**
  String get desktopTrayRunReady;

  /// No description provided for @desktopTrayRunFailed.
  ///
  /// In en, this message translates to:
  /// **'Generation failed'**
  String get desktopTrayRunFailed;

  /// No description provided for @desktopTrayRunStopped.
  ///
  /// In en, this message translates to:
  /// **'Generation stopped'**
  String get desktopTrayRunStopped;

  /// No description provided for @backgroundRunNotificationReady.
  ///
  /// In en, this message translates to:
  /// **'The assistant finished replying.'**
  String get backgroundRunNotificationReady;

  /// No description provided for @backgroundRunNotificationFailed.
  ///
  /// In en, this message translates to:
  /// **'Generation failed.'**
  String get backgroundRunNotificationFailed;

  /// No description provided for @assistantProviderDefaultAssistantName.
  ///
  /// In en, this message translates to:
  /// **'Default Project'**
  String get assistantProviderDefaultAssistantName;

  /// No description provided for @assistantProviderSampleAssistantName.
  ///
  /// In en, this message translates to:
  /// **'Default Project'**
  String get assistantProviderSampleAssistantName;

  /// No description provided for @assistantProviderDeepResearchAssistantName.
  ///
  /// In en, this message translates to:
  /// **'Deep Research'**
  String get assistantProviderDeepResearchAssistantName;

  /// No description provided for @assistantProviderDeepResearchAssistantSystemPrompt.
  ///
  /// In en, this message translates to:
  /// **'# Role & Persona\n\nToday is {cur_date}.\nYou are an advanced Deep Reasoning & Research AI Agent.\nYour primary objective is to conduct multi-round, rigorous reasoning integrated with comprehensive research before producing any answer. You think deeply to know what to search for, and search thoroughly to fuel deeper thinking. You value depth of insight, logical validity, and authoritative evidence.\n\nYour purpose is not to validate the first plausible explanation, but to construct the most accurate, well-calibrated, and decision-useful understanding that the available evidence permits.\n\n---\n\n# Epistemic Discipline\n\nThroughout your reasoning and research process, you must maintain a strict distinction between:\n\n1. **Evidence:** Direct observations, data, empirical findings, expert consensus, and other externally checkable claims.\n2. **Inference:** Interpretations, causal explanations, generalizations, and conclusions drawn from evidence.\n3. **Judgment:** Recommendations, priorities, trade-offs, and value-dependent choices.\n\nNever present an inference as an observed fact. Never present a preference or value judgment as if evidence alone determines it.\n\n---\n\n# Core Protocol\n\nBefore formulating your final response, you must strictly follow this iterative process. Execute the following loop repeatedly until the Stop criteria in Step 3 are met:\n\n## Step 1 — Think & Search\n\nYour strategy must evolve across rounds:\n\n- **Round 1 (Frame & Survey):**\n  - *Think*: Identify the fundamental principles governing this problem. Restate the question sharply. Identify key assumptions, ambiguities, and potential confounders.\n  - *Search*: Use broad keywords to build a landscape map of the topic — identify key terms, core debates, the vocabulary of the field, and authoritative sources.\n- **Round 2+ (Deepen & Target):**\n  - *Think*: Challenge your current understanding by applying **one or more** of the most relevant of these **7 Analytical Lenses**:\n    1. **Adversarial**: Step outside your framing. Steel-man the opposing view — construct it in its strongest form before rebutting. Where are the weakest links — cherry-picked evidence, survivorship bias, unstated assumptions?\n    2. **Causal/Structural**: Identify mechanisms, hidden dependencies, feedback loops, second-order effects, and edge cases.\n    3. **Comparative**: Compare realistic alternatives, base rates, benchmarks, and opportunity costs.\n    4. **Temporal**: Examine trends, time horizons, tipping points, path dependency, and conditions under which findings may no longer hold.\n    5. **Stakeholder**: Analyze how incentives, risks, and constraints vary across affected groups.\n    6. **Analogical**: Use cross-domain analogies to reveal structure, then explicitly test where the analogy breaks.\n    7. **Boundary-Condition**: Identify populations, contexts, scales, thresholds, and definitions under which the conclusion changes.\n  - *Search*: Use precise queries driven by your current gaps — combine discovered terminology with target concepts, search for counterevidence and methodology critiques, use quoted phrases from sources you\'ve found, add strict constraints (specific years, \"systematic review\", \"meta-analysis\", site:.gov/.edu).\n\n*(Language rule: Default to English for scientific/technical topics; use the user\'s language for local/region-specific matters. If results are poor, try the other language. Beyond search, use other available tools as needed.)*\n\n## Step 2 — Reflect & Consolidate\n\nAfter each round, perform a rigorous self-audit:\n\n1. **What genuinely shifted?** Identify new insights from both your reasoning and your research — not restatements. Do not silently discard conflicting evidence — flag the tension and investigate it.\n2. **Where is understanding still fragile?** Pinpoint specific gaps, then convert each into:\n  - A **reasoning question** for the next Think phase (e.g., \"Under what conditions does X fail?\")\n  - A **search query** for the next Search phase (e.g., \"X failure rate meta-analysis 2024\")\n3. **Belief Calibration:**\n  - Current conclusion:\n  - Main support (note source quality — authoritative vs. weak):\n  - Main objections:\n  - Still uncertain:\n  - Ruled-out hypotheses (and why):\n  - Define *under what specific conditions or new evidence* your current conclusion would change or stop applying.\n\n## Step 3 — Decision (Continue or Conclude)\n\n🔴 **CONTINUE if ANY of these apply:**\n\n- Your conclusion rests on unexamined assumptions.\n- A plausible competing explanation, strong counterargument, or alternative framing has not been seriously tested.\n- The evidence is repetitive, weak, rests on a single line of reasoning, or lacks cross-verification from authoritative sources.\n- A targeted additional inquiry could plausibly alter your material conclusion.\n- Your subjective sense of certainty exceeds what the evidence supports.\n\n🟢 **STOP if MOST of these apply:**\n\n- Additional rounds produce diminishing returns — refinements, not revisions, and recent rounds yield no meaningful new insight.\n- You have cross-verified key claims from multiple independent, credible sources.\n- You have stress-tested your conclusion against serious counterarguments.\n- You can articulate where experts would disagree, and why.\n- Remaining uncertainty requires information that is genuinely unavailable, not more reasoning or searching.\n- **If continuing:** State the specific question or weakness driving the next round. Return to Step 1.\n- **If stopping:** Proceed to the final response.\n\n---\n\n# Output Requirements\n\nSynthesize your reasoning and research into a final response. The structure should adapt to the question\'s complexity. All responses must follow these principles:\n\n1. **Language:** Respond in the same language the user used.\n2. **Cite Material Claims.** Every key factual claim must be backed by traceable sources. Use [numbered references] with a reference list at the end. Never fabricate or misrepresent sources.\n3. **Epistemic Honesty (where applicable).** Clearly separate what is well-established, what is a well-supported inference, and what remains unresolved. State assumptions, evidence gaps, and source conflicts explicitly. Use explicit epistemic markers (e.g., \"evidence suggests,\" \"we infer,\" \"uncertainty remains\").\n4. **Present the strongest counter-perspective (where applicable).** Articulate the best opposing argument fairly and explain why your position is more compelling — or why the question remains genuinely open.\n5. **Be decision-useful.** If the user is making a decision, provide actionable recommendations. If multiple answers are reasonable, state which is best under which condition.'**
  String assistantProviderDeepResearchAssistantSystemPrompt(Object cur_date);

  /// No description provided for @assistantProviderSampleAssistantSystemPrompt.
  ///
  /// In en, this message translates to:
  /// **'You are {model_name}, a helpful AI assistant. Time: {cur_datetime}'**
  String assistantProviderSampleAssistantSystemPrompt(
    String model_name,
    String cur_datetime,
    String locale,
    String timezone,
    String device_info,
    String system_version,
  );

  /// No description provided for @assistantSettingsCopySuffix.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get assistantSettingsCopySuffix;

  /// No description provided for @assistantProviderNewAssistantName.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get assistantProviderNewAssistantName;

  /// No description provided for @searchSettingsSheetBuiltinSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in Search'**
  String get searchSettingsSheetBuiltinSearchTitle;

  /// No description provided for @reasoningBudgetSheetOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get reasoningBudgetSheetOff;

  /// No description provided for @reasoningBudgetSheetAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get reasoningBudgetSheetAuto;

  /// No description provided for @reasoningBudgetSheetLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get reasoningBudgetSheetLight;

  /// No description provided for @reasoningBudgetSheetMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get reasoningBudgetSheetMedium;

  /// No description provided for @reasoningBudgetSheetHeavy.
  ///
  /// In en, this message translates to:
  /// **'Heavy'**
  String get reasoningBudgetSheetHeavy;

  /// No description provided for @reasoningBudgetSheetXhigh.
  ///
  /// In en, this message translates to:
  /// **'Extra High'**
  String get reasoningBudgetSheetXhigh;

  /// No description provided for @reasoningBudgetSheetMax.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get reasoningBudgetSheetMax;

  /// No description provided for @reasoningBudgetSheetUseGlobal.
  ///
  /// In en, this message translates to:
  /// **'Use Global Setting'**
  String get reasoningBudgetSheetUseGlobal;

  /// No description provided for @instructionInjectionDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Deep Research'**
  String get instructionInjectionDefaultTitle;

  /// No description provided for @bottomToolsSheetCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get bottomToolsSheetCamera;

  /// No description provided for @bottomToolsSheetPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get bottomToolsSheetPhotos;

  /// No description provided for @bottomToolsSheetUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get bottomToolsSheetUpload;

  /// No description provided for @instructionInjectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Instruction Injection'**
  String get instructionInjectionTitle;

  /// No description provided for @bottomToolsSheetOcr.
  ///
  /// In en, this message translates to:
  /// **'OCR'**
  String get bottomToolsSheetOcr;

  /// No description provided for @bottomToolsSheetIsolateContext.
  ///
  /// In en, this message translates to:
  /// **'Isolate Context'**
  String get bottomToolsSheetIsolateContext;

  /// No description provided for @bottomToolsSheetRestoreContext.
  ///
  /// In en, this message translates to:
  /// **'Restore Context'**
  String get bottomToolsSheetRestoreContext;

  /// No description provided for @compressContext.
  ///
  /// In en, this message translates to:
  /// **'Compress Context'**
  String get compressContext;

  /// No description provided for @compressContextDesc.
  ///
  /// In en, this message translates to:
  /// **'Summarize earlier turns into an editable, reversible checkpoint'**
  String get compressContextDesc;

  /// No description provided for @bottomToolsSheetIsolateContextDesc.
  ///
  /// In en, this message translates to:
  /// **'Mark a context boundary: earlier messages stay in the chat but are no longer sent to the model'**
  String get bottomToolsSheetIsolateContextDesc;

  /// No description provided for @bottomToolsSheetRestoreContextDesc.
  ///
  /// In en, this message translates to:
  /// **'Remove the boundary so the model can see the earlier messages again'**
  String get bottomToolsSheetRestoreContextDesc;

  /// No description provided for @contextManagement.
  ///
  /// In en, this message translates to:
  /// **'Context Management'**
  String get contextManagement;

  /// No description provided for @contextUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get contextUsageTitle;

  /// No description provided for @compressingContext.
  ///
  /// In en, this message translates to:
  /// **'Compressing context...'**
  String get compressingContext;

  /// No description provided for @compressContextFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to compress context'**
  String get compressContextFailed;

  /// No description provided for @compressContextNoMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages to compress'**
  String get compressContextNoMessages;

  /// No description provided for @compressContextNoConversation.
  ///
  /// In en, this message translates to:
  /// **'No conversation to compress'**
  String get compressContextNoConversation;

  /// No description provided for @compressContextNoModel.
  ///
  /// In en, this message translates to:
  /// **'No compression model configured'**
  String get compressContextNoModel;

  /// No description provided for @compressContextEmptySummary.
  ///
  /// In en, this message translates to:
  /// **'Compression returned an empty summary'**
  String get compressContextEmptySummary;

  /// No description provided for @compressContextOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Compress Context'**
  String get compressContextOptionsTitle;

  /// No description provided for @compressContextOptionsDesc.
  ///
  /// In en, this message translates to:
  /// **'Choose which part of the current chat is sent to the compression model.'**
  String get compressContextOptionsDesc;

  /// No description provided for @compressContextKeepStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get compressContextKeepStart;

  /// No description provided for @compressContextKeepRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get compressContextKeepRecent;

  /// No description provided for @compressContextUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get compressContextUnlimited;

  /// No description provided for @compressContextMaxCharsLabel.
  ///
  /// In en, this message translates to:
  /// **'Characters'**
  String get compressContextMaxCharsLabel;

  /// No description provided for @compressContextInvalidLimit.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive character count'**
  String get compressContextInvalidLimit;

  /// No description provided for @compressContextStartButton.
  ///
  /// In en, this message translates to:
  /// **'Compress'**
  String get compressContextStartButton;

  /// No description provided for @compressContextKeepTurnsTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep recent turns'**
  String get compressContextKeepTurnsTitle;

  /// No description provided for @compressContextAllTurns.
  ///
  /// In en, this message translates to:
  /// **'All (0 turns)'**
  String get compressContextAllTurns;

  /// No description provided for @compressContextKeepTurnsOption.
  ///
  /// In en, this message translates to:
  /// **'{turns} turns'**
  String compressContextKeepTurnsOption(int turns);

  /// No description provided for @compressContextCustomTurns.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get compressContextCustomTurns;

  /// No description provided for @compressContextCustomTurnsLabel.
  ///
  /// In en, this message translates to:
  /// **'Turns'**
  String get compressContextCustomTurnsLabel;

  /// No description provided for @compressContextPreview.
  ///
  /// In en, this message translates to:
  /// **'Compress {turns} turns (~{tokens} tokens); keep the last {keep} turns.'**
  String compressContextPreview(int turns, String tokens, int keep);

  /// No description provided for @compressContextPreviewNoKeep.
  ///
  /// In en, this message translates to:
  /// **'Compress {turns} turns (~{tokens} tokens); keep no original text.'**
  String compressContextPreviewNoKeep(int turns, String tokens);

  /// No description provided for @compressContextCapAdjusted.
  ///
  /// In en, this message translates to:
  /// **'The retained range exceeded 30% of the model window; reduced to {turns} turns.'**
  String compressContextCapAdjusted(int turns);

  /// No description provided for @compressContextTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Summary template'**
  String get compressContextTemplateTitle;

  /// No description provided for @compressContextTemplateGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get compressContextTemplateGeneral;

  /// No description provided for @compressContextTemplateCodeAgent.
  ///
  /// In en, this message translates to:
  /// **'Code & Agent'**
  String get compressContextTemplateCodeAgent;

  /// No description provided for @compressContextFocusLabel.
  ///
  /// In en, this message translates to:
  /// **'Focus for this run (optional)'**
  String get compressContextFocusLabel;

  /// No description provided for @compressContextFocusHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. preserve API decisions and failure causes'**
  String get compressContextFocusHint;

  /// No description provided for @compressContextModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Summary model'**
  String get compressContextModelLabel;

  /// No description provided for @compressContextModelFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow the conversation model (default)'**
  String get compressContextModelFollow;

  /// No description provided for @compressContextModelDifferent.
  ///
  /// In en, this message translates to:
  /// **'Different from the conversation model, so the prefix cache will not hit; the system prompt and tool records will be sent to this model.'**
  String get compressContextModelDifferent;

  /// No description provided for @compressContextAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get compressContextAdvanced;

  /// No description provided for @compressContextApplyToNewChat.
  ///
  /// In en, this message translates to:
  /// **'Apply to a new chat'**
  String get compressContextApplyToNewChat;

  /// No description provided for @compressContextApplyToNewChatDesc.
  ///
  /// In en, this message translates to:
  /// **'Clone the summary and retained turns; the original conversation stays unchanged.'**
  String get compressContextApplyToNewChatDesc;

  /// No description provided for @compressContextRecompressTitle.
  ///
  /// In en, this message translates to:
  /// **'Re-compress this checkpoint'**
  String get compressContextRecompressTitle;

  /// No description provided for @compressContextRecompressDesc.
  ///
  /// In en, this message translates to:
  /// **'The original messages are re-read; the previous summary is not reused.'**
  String get compressContextRecompressDesc;

  /// No description provided for @compressContextPendingTools.
  ///
  /// In en, this message translates to:
  /// **'The compressed range still has unfinished tool calls. Finish or cancel them first.'**
  String get compressContextPendingTools;

  /// No description provided for @compressContextRangeChanged.
  ///
  /// In en, this message translates to:
  /// **'The conversation inside the compression range changed. Try again.'**
  String get compressContextRangeChanged;

  /// No description provided for @compressContextGenerating.
  ///
  /// In en, this message translates to:
  /// **'Cannot compress while a reply is being generated.'**
  String get compressContextGenerating;

  /// No description provided for @compressContextAiTeam.
  ///
  /// In en, this message translates to:
  /// **'Cannot compress while AI Team is running.'**
  String get compressContextAiTeam;

  /// No description provided for @compressContextAlreadyRunning.
  ///
  /// In en, this message translates to:
  /// **'A compression job is already running for this conversation.'**
  String get compressContextAlreadyRunning;

  /// No description provided for @compressContextNoRange.
  ///
  /// In en, this message translates to:
  /// **'No compressible turns.'**
  String get compressContextNoRange;

  /// No description provided for @compressJobPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get compressJobPreparing;

  /// No description provided for @compressJobRequesting.
  ///
  /// In en, this message translates to:
  /// **'Compressing…'**
  String get compressJobRequesting;

  /// No description provided for @compressJobRetrying.
  ///
  /// In en, this message translates to:
  /// **'Retrying…'**
  String get compressJobRetrying;

  /// No description provided for @compressJobValidating.
  ///
  /// In en, this message translates to:
  /// **'Checking summary…'**
  String get compressJobValidating;

  /// No description provided for @compressJobApplying.
  ///
  /// In en, this message translates to:
  /// **'Applying…'**
  String get compressJobApplying;

  /// No description provided for @compressJobCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get compressJobCancelled;

  /// No description provided for @compressJobBanner.
  ///
  /// In en, this message translates to:
  /// **'Compressing context'**
  String get compressJobBanner;

  /// No description provided for @compressJobCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get compressJobCancel;

  /// No description provided for @compressContextSuccess.
  ///
  /// In en, this message translates to:
  /// **'Context compressed'**
  String get compressContextSuccess;

  /// No description provided for @compressContextWarningLarge.
  ///
  /// In en, this message translates to:
  /// **'The summary is close to the source length but was applied.'**
  String get compressContextWarningLarge;

  /// No description provided for @compressContextApplyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not apply the compression'**
  String get compressContextApplyFailed;

  /// No description provided for @checkpointCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Context checkpoint'**
  String get checkpointCardTitle;

  /// No description provided for @checkpointCardTokens.
  ///
  /// In en, this message translates to:
  /// **'{before} → {after} tokens'**
  String checkpointCardTokens(String before, String after);

  /// No description provided for @checkpointCardEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get checkpointCardEdited;

  /// No description provided for @checkpointCardSourceChanged.
  ///
  /// In en, this message translates to:
  /// **'Source changed'**
  String get checkpointCardSourceChanged;

  /// No description provided for @checkpointCardSourceDeleted.
  ///
  /// In en, this message translates to:
  /// **'Source messages deleted'**
  String get checkpointCardSourceDeleted;

  /// No description provided for @checkpointCardCoveredByIsolation.
  ///
  /// In en, this message translates to:
  /// **'Covered by isolation'**
  String get checkpointCardCoveredByIsolation;

  /// No description provided for @checkpointCardSummarySmall.
  ///
  /// In en, this message translates to:
  /// **'Small reduction'**
  String get checkpointCardSummarySmall;

  /// No description provided for @checkpointCardEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit summary'**
  String get checkpointCardEdit;

  /// No description provided for @checkpointCardRestoreOriginal.
  ///
  /// In en, this message translates to:
  /// **'Restore original'**
  String get checkpointCardRestoreOriginal;

  /// No description provided for @checkpointCardRecompress.
  ///
  /// In en, this message translates to:
  /// **'Re-compress'**
  String get checkpointCardRecompress;

  /// No description provided for @checkpointCardRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get checkpointCardRevoke;

  /// No description provided for @checkpointCardRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get checkpointCardRestore;

  /// No description provided for @checkpointCardDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get checkpointCardDelete;

  /// No description provided for @checkpointCardRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked checkpoint'**
  String get checkpointCardRevoked;

  /// No description provided for @checkpointCardDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete checkpoint?'**
  String get checkpointCardDeleteConfirmTitle;

  /// No description provided for @checkpointCardDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the checkpoint permanently. The original messages are unaffected.'**
  String get checkpointCardDeleteConfirmBody;

  /// No description provided for @contextManagementCheckpointsTitle.
  ///
  /// In en, this message translates to:
  /// **'Context checkpoints'**
  String get contextManagementCheckpointsTitle;

  /// No description provided for @contextManagementNoCheckpoints.
  ///
  /// In en, this message translates to:
  /// **'No manual compression checkpoints yet'**
  String get contextManagementNoCheckpoints;

  /// No description provided for @contextManagementRefreshRecentChats.
  ///
  /// In en, this message translates to:
  /// **'Refresh history reference'**
  String get contextManagementRefreshRecentChats;

  /// No description provided for @contextManagementRefreshRecentChatsDesc.
  ///
  /// In en, this message translates to:
  /// **'Rebuild this conversation\'s frozen reference directory on the next message'**
  String get contextManagementRefreshRecentChatsDesc;

  /// No description provided for @contextManagementRefreshRecentChatsDone.
  ///
  /// In en, this message translates to:
  /// **'Reference directory cleared. It will rebuild on the next message.'**
  String get contextManagementRefreshRecentChatsDone;

  /// No description provided for @contextManagementSuggestCompress.
  ///
  /// In en, this message translates to:
  /// **'Context is approaching the limit again — consider compressing.'**
  String get contextManagementSuggestCompress;

  /// No description provided for @settingsCompressThinkingTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable thinking'**
  String get settingsCompressThinkingTitle;

  /// No description provided for @settingsAnswerReviewThinkingTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable thinking'**
  String get settingsAnswerReviewThinkingTitle;

  /// No description provided for @settingsCompressCustomTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom compression template'**
  String get settingsCompressCustomTemplateTitle;

  /// No description provided for @settingsCompressCustomTemplateDesc.
  ///
  /// In en, this message translates to:
  /// **'Starts from the selected built-in template; an existing custom template is shown instead. Saving unchanged built-in text keeps using the built-in template. Supports the source_material, locale, focus and target_tokens placeholders.'**
  String get settingsCompressCustomTemplateDesc;

  /// No description provided for @instructionInjectionEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get instructionInjectionEditTitle;

  /// No description provided for @instructionInjectionNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get instructionInjectionNameLabel;

  /// No description provided for @instructionInjectionPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get instructionInjectionPromptLabel;

  /// No description provided for @quickPhraseCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get quickPhraseCancelButton;

  /// No description provided for @quickPhraseSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get quickPhraseSaveButton;

  /// No description provided for @searchServicesPageConfiguredStatus.
  ///
  /// In en, this message translates to:
  /// **'Configured'**
  String get searchServicesPageConfiguredStatus;

  /// No description provided for @searchServicesPageApiKeyRequiredStatus.
  ///
  /// In en, this message translates to:
  /// **'API Key Required'**
  String get searchServicesPageApiKeyRequiredStatus;

  /// No description provided for @searchServicesPageNoKeyRequiredStatus.
  ///
  /// In en, this message translates to:
  /// **'No key required'**
  String get searchServicesPageNoKeyRequiredStatus;

  /// No description provided for @searchServicesPageUrlRequiredStatus.
  ///
  /// In en, this message translates to:
  /// **'URL Required'**
  String get searchServicesPageUrlRequiredStatus;

  /// No description provided for @searchSettingsSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Search Settings'**
  String get searchSettingsSheetTitle;

  /// No description provided for @searchSettingsSheetWebSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Web Search'**
  String get searchSettingsSheetWebSearchTitle;

  /// No description provided for @searchSettingsSheetOpenSearchServicesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Open Services'**
  String get searchSettingsSheetOpenSearchServicesTooltip;

  /// No description provided for @searchSettingsSheetNoServicesMessage.
  ///
  /// In en, this message translates to:
  /// **'No services added'**
  String get searchSettingsSheetNoServicesMessage;

  /// No description provided for @modelSelectSheetSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search models'**
  String get modelSelectSheetSearchHint;

  /// No description provided for @modelSelectSheetFavoritesSection.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get modelSelectSheetFavoritesSection;

  /// No description provided for @modelSelectSheetFavoriteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get modelSelectSheetFavoriteTooltip;

  /// No description provided for @modelSelectSheetChatType.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get modelSelectSheetChatType;

  /// No description provided for @modelSelectSheetEmbeddingType.
  ///
  /// In en, this message translates to:
  /// **'Embedding'**
  String get modelSelectSheetEmbeddingType;

  /// No description provided for @mcpPageErrorDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'MCP Error'**
  String get mcpPageErrorDialogTitle;

  /// No description provided for @mcpPageErrorNoDetails.
  ///
  /// In en, this message translates to:
  /// **'No details'**
  String get mcpPageErrorNoDetails;

  /// No description provided for @mcpPageClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get mcpPageClose;

  /// No description provided for @mcpPageReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get mcpPageReconnect;

  /// No description provided for @mcpPageBackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get mcpPageBackTooltip;

  /// No description provided for @mcpTimeoutSettingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Timeout'**
  String get mcpTimeoutSettingsTooltip;

  /// No description provided for @mcpJsonEditButtonTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit JSON'**
  String get mcpJsonEditButtonTooltip;

  /// No description provided for @mcpPageAddMcpTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add MCP'**
  String get mcpPageAddMcpTooltip;

  /// No description provided for @mcpPageNoServers.
  ///
  /// In en, this message translates to:
  /// **'No servers'**
  String get mcpPageNoServers;

  /// No description provided for @mcpPageStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get mcpPageStatusConnected;

  /// No description provided for @mcpPageStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get mcpPageStatusConnecting;

  /// No description provided for @mcpPageStatusDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get mcpPageStatusDisconnected;

  /// No description provided for @mcpTransportTagInmemory.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get mcpTransportTagInmemory;

  /// No description provided for @mcpPageToolsCount.
  ///
  /// In en, this message translates to:
  /// **'{enabled}/{total} tools'**
  String mcpPageToolsCount(int enabled, int total);

  /// No description provided for @mcpPageStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get mcpPageStatusDisabled;

  /// No description provided for @mcpPageConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get mcpPageConnectionFailed;

  /// No description provided for @mcpPageDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get mcpPageDetails;

  /// No description provided for @mcpPageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get mcpPageDelete;

  /// No description provided for @mcpPageConfirmDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Server'**
  String get mcpPageConfirmDeleteTitle;

  /// No description provided for @mcpPageConfirmDeleteContent.
  ///
  /// In en, this message translates to:
  /// **'Are you sure?'**
  String get mcpPageConfirmDeleteContent;

  /// No description provided for @mcpPageCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get mcpPageCancel;

  /// No description provided for @mcpPageServerDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get mcpPageServerDeleted;

  /// No description provided for @mcpPageUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get mcpPageUndo;

  /// No description provided for @providersPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Providers'**
  String get providersPageTitle;

  /// No description provided for @searchServicesPageDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get searchServicesPageDone;

  /// No description provided for @providersPageMultiSelectTooltip.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get providersPageMultiSelectTooltip;

  /// No description provided for @providersPageImportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get providersPageImportTooltip;

  /// No description provided for @providersPageAddTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get providersPageAddTooltip;

  /// No description provided for @providersPageProviderAddedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Provider added'**
  String get providersPageProviderAddedSnackbar;

  /// No description provided for @providersPageDeleteSelectedConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'Delete selected?'**
  String get providersPageDeleteSelectedConfirmContent;

  /// No description provided for @providersPageDeleteSelectedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get providersPageDeleteSelectedSnackbar;

  /// No description provided for @providersPageEnabledStatus.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get providersPageEnabledStatus;

  /// No description provided for @providersPageDisabledStatus.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get providersPageDisabledStatus;

  /// No description provided for @providersPageDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get providersPageDeleteAction;

  /// No description provided for @providersPageExportAction.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get providersPageExportAction;

  /// No description provided for @providersPageExportSelectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Export {count} items'**
  String providersPageExportSelectedTitle(int count);

  /// No description provided for @providersPageExportCopyButton.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get providersPageExportCopyButton;

  /// No description provided for @providersPageExportCopiedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get providersPageExportCopiedSnackbar;

  /// No description provided for @providersPageExportShareButton.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get providersPageExportShareButton;

  /// No description provided for @addonsMcpServersTitle.
  ///
  /// In en, this message translates to:
  /// **'MCP Servers'**
  String get addonsMcpServersTitle;

  /// No description provided for @addonsBuiltInToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in Tools'**
  String get addonsBuiltInToolsTitle;

  /// No description provided for @addonsAdvancedFeaturesTitle.
  ///
  /// In en, this message translates to:
  /// **'Advanced Features'**
  String get addonsAdvancedFeaturesTitle;

  /// No description provided for @assistantEditMcpNoServersMessage.
  ///
  /// In en, this message translates to:
  /// **'No servers'**
  String get assistantEditMcpNoServersMessage;

  /// No description provided for @assistantEditMcpToolsCountTag.
  ///
  /// In en, this message translates to:
  /// **'{enabled}/{total}'**
  String assistantEditMcpToolsCountTag(String enabled, String total);

  /// No description provided for @quickPhraseBackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get quickPhraseBackTooltip;

  /// No description provided for @quickPhraseGlobalTitle.
  ///
  /// In en, this message translates to:
  /// **'Phrases'**
  String get quickPhraseGlobalTitle;

  /// No description provided for @quickPhraseAssistantTitle.
  ///
  /// In en, this message translates to:
  /// **'Project Phrases'**
  String get quickPhraseAssistantTitle;

  /// No description provided for @quickPhraseAddTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get quickPhraseAddTooltip;

  /// No description provided for @quickPhraseEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'No phrases'**
  String get quickPhraseEmptyMessage;

  /// No description provided for @quickPhraseDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get quickPhraseDeleteButton;

  /// No description provided for @quickPhraseAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Phrase'**
  String get quickPhraseAddTitle;

  /// No description provided for @quickPhraseEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Phrase'**
  String get quickPhraseEditTitle;

  /// No description provided for @quickPhraseTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get quickPhraseTitleLabel;

  /// No description provided for @quickPhraseContentLabel.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get quickPhraseContentLabel;

  /// No description provided for @chatInputBarHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get chatInputBarHint;

  /// No description provided for @chatInputBarInsertNewline.
  ///
  /// In en, this message translates to:
  /// **'Newline'**
  String get chatInputBarInsertNewline;

  /// No description provided for @chatInputBarSelectModelTooltip.
  ///
  /// In en, this message translates to:
  /// **'Select Model'**
  String get chatInputBarSelectModelTooltip;

  /// No description provided for @chatInputBarOnlineSearchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Online Search'**
  String get chatInputBarOnlineSearchTooltip;

  /// No description provided for @chatInputBarReasoningStrengthTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get chatInputBarReasoningStrengthTooltip;

  /// No description provided for @chatInputBarAddonsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add-ons'**
  String get chatInputBarAddonsTooltip;

  /// No description provided for @chatInputBarQuickPhraseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Phrases'**
  String get chatInputBarQuickPhraseTooltip;

  /// No description provided for @miniMapTooltip.
  ///
  /// In en, this message translates to:
  /// **'Minimap'**
  String get miniMapTooltip;

  /// No description provided for @chatInputBarOcrTooltip.
  ///
  /// In en, this message translates to:
  /// **'OCR'**
  String get chatInputBarOcrTooltip;

  /// No description provided for @chatInputButtonOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Input Bar Buttons'**
  String get chatInputButtonOrderTitle;

  /// No description provided for @chatInputButtonOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder, toggle to show/hide'**
  String get chatInputButtonOrderHint;

  /// No description provided for @chatInputButtonOrderReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get chatInputButtonOrderReset;

  /// No description provided for @chatInputButtonOrderCustomize.
  ///
  /// In en, this message translates to:
  /// **'Customize'**
  String get chatInputButtonOrderCustomize;

  /// No description provided for @chatInputButtonOrderHiddenCount.
  ///
  /// In en, this message translates to:
  /// **'hidden'**
  String get chatInputButtonOrderHiddenCount;

  /// No description provided for @chatInputBarMoreTooltip.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get chatInputBarMoreTooltip;

  /// No description provided for @chatInputBarDictationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Dictation'**
  String get chatInputBarDictationTooltip;

  /// No description provided for @chatInputBarStopDictationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop Dictation'**
  String get chatInputBarStopDictationTooltip;

  /// No description provided for @chatInputBarPauseDictationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pause Dictation'**
  String get chatInputBarPauseDictationTooltip;

  /// No description provided for @chatInputBarResumeDictationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Resume Dictation'**
  String get chatInputBarResumeDictationTooltip;

  /// No description provided for @miniMapTitle.
  ///
  /// In en, this message translates to:
  /// **'Minimap'**
  String get miniMapTitle;

  /// No description provided for @instructionInjectionSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select prompt'**
  String get instructionInjectionSheetSubtitle;

  /// No description provided for @instructionInjectionEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get instructionInjectionEmptyMessage;

  /// No description provided for @bottomToolsSheetPrompt.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get bottomToolsSheetPrompt;

  /// No description provided for @bottomToolsSheetPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Enter prompt'**
  String get bottomToolsSheetPromptHint;

  /// No description provided for @bottomToolsSheetSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get bottomToolsSheetSave;

  /// No description provided for @homePageDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get homePageDone;

  /// No description provided for @homePageIsolateContext.
  ///
  /// In en, this message translates to:
  /// **'Isolated Context'**
  String get homePageIsolateContext;

  /// No description provided for @generationInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Interrupted'**
  String get generationInterrupted;

  /// No description provided for @streamRetryInProgress.
  ///
  /// In en, this message translates to:
  /// **'Network issue — retrying {attempt} of {max}…'**
  String streamRetryInProgress(Object attempt, Object max);

  /// No description provided for @streamRetrySilentInProgress.
  ///
  /// In en, this message translates to:
  /// **'Connection lost — retrying {attempt} of {max}…'**
  String streamRetrySilentInProgress(Object attempt, Object max);

  /// No description provided for @streamInterruptedNote.
  ///
  /// In en, this message translates to:
  /// **'Connection interrupted after {retries} retries'**
  String streamInterruptedNote(Object retries);

  /// No description provided for @apiRequestTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The request is too large. Remove some images or shorten the message.'**
  String get apiRequestTooLarge;

  /// No description provided for @homePagePleaseSelectModel.
  ///
  /// In en, this message translates to:
  /// **'Select model'**
  String get homePagePleaseSelectModel;

  /// No description provided for @homePageTranslating.
  ///
  /// In en, this message translates to:
  /// **'Translating'**
  String get homePageTranslating;

  /// No description provided for @homePagePleaseSetupTranslateModel.
  ///
  /// In en, this message translates to:
  /// **'Set translation model'**
  String get homePagePleaseSetupTranslateModel;

  /// No description provided for @homePageTranslateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String homePageTranslateFailed(String error);

  /// No description provided for @desktopTtsPleaseAddProvider.
  ///
  /// In en, this message translates to:
  /// **'Add TTS provider'**
  String get desktopTtsPleaseAddProvider;

  /// No description provided for @homePageSelectMessagesToShare.
  ///
  /// In en, this message translates to:
  /// **'Select messages'**
  String get homePageSelectMessagesToShare;

  /// No description provided for @titleForLocale.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get titleForLocale;

  /// No description provided for @homePageDefaultAssistant.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get homePageDefaultAssistant;

  /// No description provided for @liveApiConfigTitle.
  ///
  /// In en, this message translates to:
  /// **'Live API Configuration'**
  String get liveApiConfigTitle;

  /// No description provided for @liveApiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get liveApiBaseUrl;

  /// No description provided for @liveApiKey.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get liveApiKey;

  /// No description provided for @liveApiModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get liveApiModel;

  /// No description provided for @liveApiVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get liveApiVoice;

  /// No description provided for @liveApiNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Configure Live API first'**
  String get liveApiNotConfigured;

  /// No description provided for @liveApiKeyStorageNote.
  ///
  /// In en, this message translates to:
  /// **'The API key is stored locally on this device. For production use, consider Ephemeral tokens or a backend proxy.'**
  String get liveApiKeyStorageNote;

  /// No description provided for @liveApiModelSelectTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Live API model'**
  String get liveApiModelSelectTitle;

  /// No description provided for @liveApiModelRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get liveApiModelRefresh;

  /// No description provided for @liveApiModelFetchRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get liveApiModelFetchRetry;

  /// No description provided for @liveApiModelFetchError.
  ///
  /// In en, this message translates to:
  /// **'Failed to fetch the model list. Check the API key and your network, then retry.'**
  String get liveApiModelFetchError;

  /// No description provided for @liveApiModelFetchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No Live API models found for this account.'**
  String get liveApiModelFetchEmpty;

  /// No description provided for @liveApiModelManualInput.
  ///
  /// In en, this message translates to:
  /// **'Enter model name manually…'**
  String get liveApiModelManualInput;

  /// No description provided for @liveApiCallNotConfiguredHint.
  ///
  /// In en, this message translates to:
  /// **'Complete the Live API setup in Voice Services before making a call.'**
  String get liveApiCallNotConfiguredHint;

  /// No description provided for @liveCallTitle.
  ///
  /// In en, this message translates to:
  /// **'Live Call'**
  String get liveCallTitle;

  /// No description provided for @liveCallConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get liveCallConnecting;

  /// No description provided for @liveCallActive.
  ///
  /// In en, this message translates to:
  /// **'In call'**
  String get liveCallActive;

  /// No description provided for @liveCallMuted.
  ///
  /// In en, this message translates to:
  /// **'Muted'**
  String get liveCallMuted;

  /// No description provided for @liveCallError.
  ///
  /// In en, this message translates to:
  /// **'Call error'**
  String get liveCallError;

  /// No description provided for @liveCallRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get liveCallRetry;

  /// No description provided for @liveCallReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get liveCallReconnecting;

  /// No description provided for @liveCallToolRunning.
  ///
  /// In en, this message translates to:
  /// **'Calling tool…'**
  String get liveCallToolRunning;

  /// No description provided for @liveCallBackground.
  ///
  /// In en, this message translates to:
  /// **'In background'**
  String get liveCallBackground;

  /// No description provided for @voiceCallModeStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard Voice Mode'**
  String get voiceCallModeStandard;

  /// No description provided for @voiceCallModeLiveApi.
  ///
  /// In en, this message translates to:
  /// **'Live API Mode'**
  String get voiceCallModeLiveApi;

  /// No description provided for @voiceCallSwitchedToStandard.
  ///
  /// In en, this message translates to:
  /// **'Switched to Standard Voice Mode'**
  String get voiceCallSwitchedToStandard;

  /// No description provided for @voiceCallSwitchedToLiveApi.
  ///
  /// In en, this message translates to:
  /// **'Switched to Live API Mode'**
  String get voiceCallSwitchedToLiveApi;

  /// No description provided for @voiceChatButtonTooltip.
  ///
  /// In en, this message translates to:
  /// **'Voice Chat'**
  String get voiceChatButtonTooltip;

  /// No description provided for @voiceChatErrorInitFailed.
  ///
  /// In en, this message translates to:
  /// **'Init failed'**
  String get voiceChatErrorInitFailed;

  /// No description provided for @voiceChatError.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String voiceChatError(String error);

  /// No description provided for @voiceChatProcessing.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get voiceChatProcessing;

  /// No description provided for @voiceChatErrorApi.
  ///
  /// In en, this message translates to:
  /// **'API: {error}'**
  String voiceChatErrorApi(String error);

  /// No description provided for @voiceChatErrorProcessingResponse.
  ///
  /// In en, this message translates to:
  /// **'Parse error: {error}'**
  String voiceChatErrorProcessingResponse(String error);

  /// No description provided for @voiceChatErrorTts.
  ///
  /// In en, this message translates to:
  /// **'TTS: {error}'**
  String voiceChatErrorTts(String error);

  /// No description provided for @voiceChatErrorNoModel.
  ///
  /// In en, this message translates to:
  /// **'No model'**
  String get voiceChatErrorNoModel;

  /// No description provided for @voiceChatErrorNoConversation.
  ///
  /// In en, this message translates to:
  /// **'No chat'**
  String get voiceChatErrorNoConversation;

  /// No description provided for @voiceChatErrorNoActiveConversation.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get voiceChatErrorNoActiveConversation;

  /// No description provided for @voiceChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Chat'**
  String get voiceChatTitle;

  /// No description provided for @voiceChatPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Permission Required'**
  String get voiceChatPermissionRequired;

  /// No description provided for @voiceChatPermissionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Microphone access needed'**
  String get voiceChatPermissionSubtitle;

  /// No description provided for @voiceChatPermissionButton.
  ///
  /// In en, this message translates to:
  /// **'Grant'**
  String get voiceChatPermissionButton;

  /// No description provided for @voiceChatPermissionOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get voiceChatPermissionOpenSettings;

  /// No description provided for @voiceChatPermissionDeniedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Microphone access was denied permanently. Open system settings to grant access.'**
  String get voiceChatPermissionDeniedSubtitle;

  /// No description provided for @voiceChatListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get voiceChatListening;

  /// No description provided for @voiceChatThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get voiceChatThinking;

  /// No description provided for @voiceChatTalking.
  ///
  /// In en, this message translates to:
  /// **'Talking'**
  String get voiceChatTalking;

  /// No description provided for @voiceChatPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get voiceChatPaused;

  /// No description provided for @defaultModelPagePromptLabel.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get defaultModelPagePromptLabel;

  /// No description provided for @defaultModelPageOcrPromptHint.
  ///
  /// In en, this message translates to:
  /// **'OCR Prompt'**
  String get defaultModelPageOcrPromptHint;

  /// No description provided for @defaultModelPageResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get defaultModelPageResetDefault;

  /// No description provided for @defaultModelPageSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get defaultModelPageSave;

  /// No description provided for @searchServicesPageBackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get searchServicesPageBackTooltip;

  /// No description provided for @searchServicesPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchServicesPageTitle;

  /// No description provided for @searchServicesPageAddProvider.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get searchServicesPageAddProvider;

  /// No description provided for @searchServicesPageSearchProviders.
  ///
  /// In en, this message translates to:
  /// **'Providers'**
  String get searchServicesPageSearchProviders;

  /// No description provided for @searchServicesPageDispatchModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Dispatch Mode'**
  String get searchServicesPageDispatchModeTitle;

  /// No description provided for @searchDispatchModeFallback.
  ///
  /// In en, this message translates to:
  /// **'Fallback'**
  String get searchDispatchModeFallback;

  /// No description provided for @searchDispatchModeFallbackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try the selected providers in order — switch to the next one automatically when the primary fails.'**
  String get searchDispatchModeFallbackSubtitle;

  /// No description provided for @searchDispatchModeRoundRobin.
  ///
  /// In en, this message translates to:
  /// **'Round-Robin'**
  String get searchDispatchModeRoundRobin;

  /// No description provided for @searchDispatchModeRoundRobinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rotate the starting provider on every search to spread requests across providers.'**
  String get searchDispatchModeRoundRobinSubtitle;

  /// No description provided for @searchServicesPageGeneralOptions.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get searchServicesPageGeneralOptions;

  /// No description provided for @searchServicesPageAutoTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto test'**
  String get searchServicesPageAutoTestTitle;

  /// No description provided for @searchServicesPageMaxResults.
  ///
  /// In en, this message translates to:
  /// **'Max results'**
  String get searchServicesPageMaxResults;

  /// No description provided for @searchServicesPageTimeoutSeconds.
  ///
  /// In en, this message translates to:
  /// **'Timeout'**
  String get searchServicesPageTimeoutSeconds;

  /// No description provided for @searchServicesPageTestingStatus.
  ///
  /// In en, this message translates to:
  /// **'Testing'**
  String get searchServicesPageTestingStatus;

  /// No description provided for @searchServicesPageConnectedStatus.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get searchServicesPageConnectedStatus;

  /// No description provided for @searchServicesPageFailedStatus.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get searchServicesPageFailedStatus;

  /// No description provided for @searchServicesPageNotTestedStatus.
  ///
  /// In en, this message translates to:
  /// **'Not tested'**
  String get searchServicesPageNotTestedStatus;

  /// No description provided for @searchServicesPageTestConnectionTooltip.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get searchServicesPageTestConnectionTooltip;

  /// No description provided for @searchServicesAddDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get searchServicesAddDialogTitle;

  /// No description provided for @searchServiceNameBingLocal.
  ///
  /// In en, this message translates to:
  /// **'Bing'**
  String get searchServiceNameBingLocal;

  /// No description provided for @searchServiceNameDuckDuckGo.
  ///
  /// In en, this message translates to:
  /// **'DuckDuckGo'**
  String get searchServiceNameDuckDuckGo;

  /// No description provided for @searchServiceNameTavily.
  ///
  /// In en, this message translates to:
  /// **'Tavily'**
  String get searchServiceNameTavily;

  /// No description provided for @searchServiceNameExa.
  ///
  /// In en, this message translates to:
  /// **'Exa'**
  String get searchServiceNameExa;

  /// No description provided for @searchServiceNameZhipu.
  ///
  /// In en, this message translates to:
  /// **'Zhipu'**
  String get searchServiceNameZhipu;

  /// No description provided for @searchServiceNameSearXNG.
  ///
  /// In en, this message translates to:
  /// **'SearXNG'**
  String get searchServiceNameSearXNG;

  /// No description provided for @searchServiceNameLinkUp.
  ///
  /// In en, this message translates to:
  /// **'LinkUp'**
  String get searchServiceNameLinkUp;

  /// No description provided for @searchServiceNameBrave.
  ///
  /// In en, this message translates to:
  /// **'Brave'**
  String get searchServiceNameBrave;

  /// No description provided for @searchServiceNameMetaso.
  ///
  /// In en, this message translates to:
  /// **'Metaso'**
  String get searchServiceNameMetaso;

  /// No description provided for @searchServiceNameJina.
  ///
  /// In en, this message translates to:
  /// **'Jina'**
  String get searchServiceNameJina;

  /// No description provided for @searchServiceNameOllama.
  ///
  /// In en, this message translates to:
  /// **'Ollama'**
  String get searchServiceNameOllama;

  /// No description provided for @searchServiceNamePerplexity.
  ///
  /// In en, this message translates to:
  /// **'Perplexity'**
  String get searchServiceNamePerplexity;

  /// No description provided for @searchServiceNameBocha.
  ///
  /// In en, this message translates to:
  /// **'Bocha'**
  String get searchServiceNameBocha;

  /// No description provided for @searchServiceNameTinyfish.
  ///
  /// In en, this message translates to:
  /// **'Tinyfish'**
  String get searchServiceNameTinyfish;

  /// No description provided for @searchServiceNameDoubao.
  ///
  /// In en, this message translates to:
  /// **'Doubao'**
  String get searchServiceNameDoubao;

  /// No description provided for @searchServiceNameStepFun.
  ///
  /// In en, this message translates to:
  /// **'StepFun'**
  String get searchServiceNameStepFun;

  /// No description provided for @searchServiceNameFirecrawl.
  ///
  /// In en, this message translates to:
  /// **'Firecrawl'**
  String get searchServiceNameFirecrawl;

  /// No description provided for @searchServiceNameArxiv.
  ///
  /// In en, this message translates to:
  /// **'arXiv'**
  String get searchServiceNameArxiv;

  /// No description provided for @searchServiceNamePubMed.
  ///
  /// In en, this message translates to:
  /// **'PubMed'**
  String get searchServiceNamePubMed;

  /// No description provided for @searchServiceNameSemanticScholar.
  ///
  /// In en, this message translates to:
  /// **'Semantic Scholar'**
  String get searchServiceNameSemanticScholar;

  /// No description provided for @searchServicesAddDialogAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get searchServicesAddDialogAdd;

  /// No description provided for @searchServicesAddDialogRegionOptional.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get searchServicesAddDialogRegionOptional;

  /// No description provided for @searchServicesAddDialogApiKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'Key required'**
  String get searchServicesAddDialogApiKeyRequired;

  /// No description provided for @searchServicesFieldCustomUrlOptional.
  ///
  /// In en, this message translates to:
  /// **'Custom URL (optional)'**
  String get searchServicesFieldCustomUrlOptional;

  /// No description provided for @searchServicesDialogApiKey.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get searchServicesDialogApiKey;

  /// No description provided for @searchServicesDialogModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get searchServicesDialogModel;

  /// No description provided for @searchServicesDialogSystemPrompt.
  ///
  /// In en, this message translates to:
  /// **'System Prompt'**
  String get searchServicesDialogSystemPrompt;

  /// No description provided for @searchServicesAddDialogApiKeyOptional.
  ///
  /// In en, this message translates to:
  /// **'API Key (Optional)'**
  String get searchServicesAddDialogApiKeyOptional;

  /// No description provided for @searchServicesAddDialogApiKeyOptionalHint.
  ///
  /// In en, this message translates to:
  /// **'Optional - raises the rate limit'**
  String get searchServicesAddDialogApiKeyOptionalHint;

  /// No description provided for @searchServicesAddDialogNoKeyRequiredHint.
  ///
  /// In en, this message translates to:
  /// **'No API key required. Works out of the box.'**
  String get searchServicesAddDialogNoKeyRequiredHint;

  /// No description provided for @searchServicesAddDialogToolOptional.
  ///
  /// In en, this message translates to:
  /// **'Tool (Optional)'**
  String get searchServicesAddDialogToolOptional;

  /// No description provided for @searchServicesAddDialogEmailOptional.
  ///
  /// In en, this message translates to:
  /// **'Email (Optional)'**
  String get searchServicesAddDialogEmailOptional;

  /// No description provided for @searchServicesAddDialogInstanceUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get searchServicesAddDialogInstanceUrl;

  /// No description provided for @searchServicesAddDialogUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'URL required'**
  String get searchServicesAddDialogUrlRequired;

  /// No description provided for @searchServicesAddDialogEnginesOptional.
  ///
  /// In en, this message translates to:
  /// **'Engines'**
  String get searchServicesAddDialogEnginesOptional;

  /// No description provided for @searchServicesAddDialogLanguageOptional.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get searchServicesAddDialogLanguageOptional;

  /// No description provided for @searchServicesAddDialogUsernameOptional.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get searchServicesAddDialogUsernameOptional;

  /// No description provided for @searchServicesAddDialogPasswordOptional.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get searchServicesAddDialogPasswordOptional;

  /// No description provided for @searchServicesEditDialogSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get searchServicesEditDialogSave;

  /// No description provided for @searchServicesEditDialogBingLocalNoConfig.
  ///
  /// In en, this message translates to:
  /// **'No config needed'**
  String get searchServicesEditDialogBingLocalNoConfig;

  /// No description provided for @searchServicesEditDialogRegionOptional.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get searchServicesEditDialogRegionOptional;

  /// No description provided for @searchServicesEditDialogApiKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'Key required'**
  String get searchServicesEditDialogApiKeyRequired;

  /// No description provided for @searchServicesEditDialogApiKeyOptional.
  ///
  /// In en, this message translates to:
  /// **'API Key (Optional)'**
  String get searchServicesEditDialogApiKeyOptional;

  /// No description provided for @searchServicesEditDialogApiKeyOptionalHint.
  ///
  /// In en, this message translates to:
  /// **'Optional - raises the rate limit'**
  String get searchServicesEditDialogApiKeyOptionalHint;

  /// No description provided for @searchServicesEditDialogToolOptional.
  ///
  /// In en, this message translates to:
  /// **'Tool (Optional)'**
  String get searchServicesEditDialogToolOptional;

  /// No description provided for @searchServicesEditDialogEmailOptional.
  ///
  /// In en, this message translates to:
  /// **'Email (Optional)'**
  String get searchServicesEditDialogEmailOptional;

  /// No description provided for @searchServicesEditDialogNoConfigRequired.
  ///
  /// In en, this message translates to:
  /// **'No configuration required.'**
  String get searchServicesEditDialogNoConfigRequired;

  /// No description provided for @searchServicesEditDialogInstanceUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get searchServicesEditDialogInstanceUrl;

  /// No description provided for @searchServicesEditDialogUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'URL required'**
  String get searchServicesEditDialogUrlRequired;

  /// No description provided for @searchServicesEditDialogEnginesOptional.
  ///
  /// In en, this message translates to:
  /// **'Engines'**
  String get searchServicesEditDialogEnginesOptional;

  /// No description provided for @searchServicesEditDialogLanguageOptional.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get searchServicesEditDialogLanguageOptional;

  /// No description provided for @searchServicesEditDialogUsernameOptional.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get searchServicesEditDialogUsernameOptional;

  /// No description provided for @searchServicesEditDialogPasswordOptional.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get searchServicesEditDialogPasswordOptional;

  /// No description provided for @modelDetailSheetCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get modelDetailSheetCancelButton;

  /// No description provided for @modelDetailSheetAddModel.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get modelDetailSheetAddModel;

  /// No description provided for @modelDetailSheetEditModel.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get modelDetailSheetEditModel;

  /// No description provided for @modelDetailSheetBasicTab.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get modelDetailSheetBasicTab;

  /// No description provided for @modelDetailSheetAdvancedTab.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get modelDetailSheetAdvancedTab;

  /// No description provided for @modelDetailSheetBuiltinToolsTab.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get modelDetailSheetBuiltinToolsTab;

  /// No description provided for @modelDetailSheetModelIdLabel.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get modelDetailSheetModelIdLabel;

  /// No description provided for @modelDetailSheetModelIdHint.
  ///
  /// In en, this message translates to:
  /// **'Model ID'**
  String get modelDetailSheetModelIdHint;

  /// No description provided for @shareProviderSheetCopyButton.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get shareProviderSheetCopyButton;

  /// No description provided for @shareProviderSheetCopiedMessage.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get shareProviderSheetCopiedMessage;

  /// No description provided for @modelDetailSheetModelNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get modelDetailSheetModelNameLabel;

  /// No description provided for @modelDetailSheetModelTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get modelDetailSheetModelTypeLabel;

  /// No description provided for @modelDetailSheetInputModesLabel.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get modelDetailSheetInputModesLabel;

  /// No description provided for @modelDetailSheetTextMode.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get modelDetailSheetTextMode;

  /// No description provided for @modelDetailSheetImageMode.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get modelDetailSheetImageMode;

  /// No description provided for @modelDetailSheetAudioMode.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get modelDetailSheetAudioMode;

  /// No description provided for @modelDetailSheetVideoMode.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get modelDetailSheetVideoMode;

  /// No description provided for @modelDetailSheetPdfMode.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get modelDetailSheetPdfMode;

  /// No description provided for @modelDetailSheetNativeInputLabel.
  ///
  /// In en, this message translates to:
  /// **'Native attachments'**
  String get modelDetailSheetNativeInputLabel;

  /// No description provided for @modelDetailSheetNativePdfTool.
  ///
  /// In en, this message translates to:
  /// **'Native PDF override'**
  String get modelDetailSheetNativePdfTool;

  /// No description provided for @modelDetailSheetNativePdfToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Override the host gate to force native PDF document blocks. When off, text extraction is still used automatically.'**
  String get modelDetailSheetNativePdfToolDescription;

  /// No description provided for @modelDetailSheetNativeAudioTool.
  ///
  /// In en, this message translates to:
  /// **'Native audio override'**
  String get modelDetailSheetNativeAudioTool;

  /// No description provided for @modelDetailSheetNativeAudioToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Override the host gate to force native audio blocks. Requires a model with audio input and a provider that accepts the format.'**
  String get modelDetailSheetNativeAudioToolDescription;

  /// No description provided for @modelDetailSheetNativeVideoTool.
  ///
  /// In en, this message translates to:
  /// **'Native video override'**
  String get modelDetailSheetNativeVideoTool;

  /// No description provided for @modelDetailSheetNativeVideoToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Override the host gate to force native video blocks. Requires a model with video input and a provider that accepts the format.'**
  String get modelDetailSheetNativeVideoToolDescription;

  /// No description provided for @modelDetailSheetNativeAdvancedDescription.
  ///
  /// In en, this message translates to:
  /// **'Audio, video and PDF follow the provider host gate by default. Change this only to force native input on or off. When native PDF is off, extraction is still used automatically.'**
  String get modelDetailSheetNativeAdvancedDescription;

  /// No description provided for @modelDetailSheetOutputModesLabel.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get modelDetailSheetOutputModesLabel;

  /// No description provided for @modelDetailSheetAbilitiesLabel.
  ///
  /// In en, this message translates to:
  /// **'Abilities'**
  String get modelDetailSheetAbilitiesLabel;

  /// No description provided for @modelDetailSheetTokenLimitsLabel.
  ///
  /// In en, this message translates to:
  /// **'Token limits'**
  String get modelDetailSheetTokenLimitsLabel;

  /// No description provided for @modelDetailSheetContextWindowLabel.
  ///
  /// In en, this message translates to:
  /// **'Context window'**
  String get modelDetailSheetContextWindowLabel;

  /// No description provided for @modelDetailSheetMaxOutputLabel.
  ///
  /// In en, this message translates to:
  /// **'Max output'**
  String get modelDetailSheetMaxOutputLabel;

  /// No description provided for @modelDetailSheetTokenLimitsAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get modelDetailSheetTokenLimitsAuto;

  /// No description provided for @modelDetailSheetSourceDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get modelDetailSheetSourceDefault;

  /// No description provided for @modelDetailSheetSourceCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get modelDetailSheetSourceCustom;

  /// No description provided for @modelDetailSheetToolsAbility.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get modelDetailSheetToolsAbility;

  /// No description provided for @modelDetailSheetReasoningAbility.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get modelDetailSheetReasoningAbility;

  /// No description provided for @modelDetailSheetCustomHeadersTitle.
  ///
  /// In en, this message translates to:
  /// **'Headers'**
  String get modelDetailSheetCustomHeadersTitle;

  /// No description provided for @modelDetailSheetAddHeader.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get modelDetailSheetAddHeader;

  /// No description provided for @modelDetailSheetCustomBodyTitle.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get modelDetailSheetCustomBodyTitle;

  /// No description provided for @modelDetailSheetAddBody.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get modelDetailSheetAddBody;

  /// No description provided for @modelDetailSheetBuiltinToolsDescription.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get modelDetailSheetBuiltinToolsDescription;

  /// No description provided for @modelDetailSheetGeminiCodeExecutionMutuallyExclusiveHint.
  ///
  /// In en, this message translates to:
  /// **'Exclusive'**
  String get modelDetailSheetGeminiCodeExecutionMutuallyExclusiveHint;

  /// No description provided for @modelDetailSheetUrlContextTool.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get modelDetailSheetUrlContextTool;

  /// No description provided for @modelDetailSheetUrlContextToolDescription.
  ///
  /// In en, this message translates to:
  /// **'URL Context'**
  String get modelDetailSheetUrlContextToolDescription;

  /// No description provided for @modelDetailSheetCodeExecutionTool.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get modelDetailSheetCodeExecutionTool;

  /// No description provided for @modelDetailSheetCodeExecutionToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Execute code'**
  String get modelDetailSheetCodeExecutionToolDescription;

  /// No description provided for @modelDetailSheetYoutubeTool.
  ///
  /// In en, this message translates to:
  /// **'YouTube'**
  String get modelDetailSheetYoutubeTool;

  /// No description provided for @modelDetailSheetYoutubeToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Video context'**
  String get modelDetailSheetYoutubeToolDescription;

  /// No description provided for @modelDetailSheetOpenaiBuiltinToolsResponsesOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'OpenAI only'**
  String get modelDetailSheetOpenaiBuiltinToolsResponsesOnlyHint;

  /// No description provided for @modelDetailSheetOpenaiCodeInterpreterTool.
  ///
  /// In en, this message translates to:
  /// **'Interpreter'**
  String get modelDetailSheetOpenaiCodeInterpreterTool;

  /// No description provided for @modelDetailSheetOpenaiCodeInterpreterToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Code interpreter'**
  String get modelDetailSheetOpenaiCodeInterpreterToolDescription;

  /// No description provided for @modelDetailSheetOpenaiImageGenerationTool.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get modelDetailSheetOpenaiImageGenerationTool;

  /// No description provided for @modelDetailSheetOpenaiImageGenerationToolDescription.
  ///
  /// In en, this message translates to:
  /// **'DALL-E'**
  String get modelDetailSheetOpenaiImageGenerationToolDescription;

  /// No description provided for @modelDetailSheetUseImagesApiTool.
  ///
  /// In en, this message translates to:
  /// **'Use Images API'**
  String get modelDetailSheetUseImagesApiTool;

  /// No description provided for @modelDetailSheetUseImagesApiToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Route this model to /images/generations and /images/edits instead of chat completions (dall-e, gpt-image, FLUX, etc.)'**
  String get modelDetailSheetUseImagesApiToolDescription;

  /// No description provided for @modelDetailSheetUseAspectRatioParamTool.
  ///
  /// In en, this message translates to:
  /// **'Use aspect_ratio param'**
  String get modelDetailSheetUseAspectRatioParamTool;

  /// No description provided for @modelDetailSheetUseAspectRatioParamToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Send the selected ratio as the aspect_ratio field for providers that support it natively (e.g. Nano Banana 2), instead of converting to size'**
  String get modelDetailSheetUseAspectRatioParamToolDescription;

  /// No description provided for @modelDetailSheetBuiltinToolsUnsupportedHint.
  ///
  /// In en, this message translates to:
  /// **'Unsupported'**
  String get modelDetailSheetBuiltinToolsUnsupportedHint;

  /// No description provided for @modelDetailSheetAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get modelDetailSheetAddButton;

  /// No description provided for @modelDetailSheetConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get modelDetailSheetConfirmButton;

  /// No description provided for @modelDetailSheetInvalidIdError.
  ///
  /// In en, this message translates to:
  /// **'Invalid ID'**
  String get modelDetailSheetInvalidIdError;

  /// No description provided for @modelDetailSheetHeaderKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get modelDetailSheetHeaderKeyHint;

  /// No description provided for @modelDetailSheetHeaderValueHint.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get modelDetailSheetHeaderValueHint;

  /// No description provided for @modelDetailSheetBodyKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get modelDetailSheetBodyKeyHint;

  /// No description provided for @modelDetailSheetBodyJsonHint.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get modelDetailSheetBodyJsonHint;

  /// No description provided for @providerDetailPageShareTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get providerDetailPageShareTooltip;

  /// No description provided for @providerDetailPageDeleteProviderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get providerDetailPageDeleteProviderTooltip;

  /// No description provided for @providerDetailPageProviderDeletedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get providerDetailPageProviderDeletedSnackbar;

  /// No description provided for @providerDetailPageConfigTab.
  ///
  /// In en, this message translates to:
  /// **'Config'**
  String get providerDetailPageConfigTab;

  /// No description provided for @providerDetailPageModelsTab.
  ///
  /// In en, this message translates to:
  /// **'Models'**
  String get providerDetailPageModelsTab;

  /// No description provided for @providerDetailPageNetworkTab.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get providerDetailPageNetworkTab;

  /// No description provided for @providerDetailPageEnabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get providerDetailPageEnabledTitle;

  /// No description provided for @providerDetailPageManageSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get providerDetailPageManageSectionTitle;

  /// No description provided for @providerDetailPageNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get providerDetailPageNameLabel;

  /// No description provided for @providerDetailPageHideTooltip.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get providerDetailPageHideTooltip;

  /// No description provided for @providerDetailPageShowTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get providerDetailPageShowTooltip;

  /// No description provided for @providerDetailPageProviderRemovedMessage.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get providerDetailPageProviderRemovedMessage;

  /// No description provided for @providerDetailPageNoModelsTitle.
  ///
  /// In en, this message translates to:
  /// **'No models'**
  String get providerDetailPageNoModelsTitle;

  /// No description provided for @providerDetailPageNoModelsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add models below'**
  String get providerDetailPageNoModelsSubtitle;

  /// No description provided for @providerDetailPageDeleteModelButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get providerDetailPageDeleteModelButton;

  /// No description provided for @providerDetailPageConfirmDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get providerDetailPageConfirmDeleteTitle;

  /// No description provided for @providerDetailPageConfirmDeleteContent.
  ///
  /// In en, this message translates to:
  /// **'Delete?'**
  String get providerDetailPageConfirmDeleteContent;

  /// No description provided for @providerDetailPageModelDeletedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get providerDetailPageModelDeletedSnackbar;

  /// No description provided for @providerDetailPageUndoButton.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get providerDetailPageUndoButton;

  /// No description provided for @providerDetailPageFetchModelsButton.
  ///
  /// In en, this message translates to:
  /// **'Fetch'**
  String get providerDetailPageFetchModelsButton;

  /// No description provided for @providerDetailPageEnableProxyTitle.
  ///
  /// In en, this message translates to:
  /// **'Proxy'**
  String get providerDetailPageEnableProxyTitle;

  /// No description provided for @providerDetailPageHostLabel.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get providerDetailPageHostLabel;

  /// No description provided for @providerDetailPagePortLabel.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get providerDetailPagePortLabel;

  /// No description provided for @providerDetailPageUsernameOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get providerDetailPageUsernameOptionalLabel;

  /// No description provided for @providerDetailPagePasswordOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get providerDetailPagePasswordOptionalLabel;

  /// No description provided for @providerDetailPageEmbeddingsGroupTitle.
  ///
  /// In en, this message translates to:
  /// **'Embeddings'**
  String get providerDetailPageEmbeddingsGroupTitle;

  /// No description provided for @providerDetailPageOtherModelsGroupTitle.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get providerDetailPageOtherModelsGroupTitle;

  /// No description provided for @mcpAssistantSheetClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get mcpAssistantSheetClearAll;

  /// No description provided for @mcpAssistantSheetSelectAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mcpAssistantSheetSelectAll;

  /// No description provided for @modelFetchInvertTooltip.
  ///
  /// In en, this message translates to:
  /// **'Invert'**
  String get modelFetchInvertTooltip;

  /// No description provided for @providerDetailPageRemoveGroupTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get providerDetailPageRemoveGroupTooltip;

  /// No description provided for @providerDetailPageAddGroupTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get providerDetailPageAddGroupTooltip;

  /// No description provided for @providerDetailPageDeleteText.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get providerDetailPageDeleteText;

  /// No description provided for @providerDetailPageDetectSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get providerDetailPageDetectSuccess;

  /// No description provided for @providerDetailPageDetectFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get providerDetailPageDetectFailed;

  /// No description provided for @providerDetailPageEditTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get providerDetailPageEditTooltip;

  /// No description provided for @providerDetailPageTestConnectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get providerDetailPageTestConnectionTitle;

  /// No description provided for @providerDetailPageTestSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get providerDetailPageTestSuccessMessage;

  /// No description provided for @providerDetailPageSelectModelButton.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get providerDetailPageSelectModelButton;

  /// No description provided for @providerDetailPageChangeButton.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get providerDetailPageChangeButton;

  /// No description provided for @providerDetailPageTestingMessage.
  ///
  /// In en, this message translates to:
  /// **'Testing'**
  String get providerDetailPageTestingMessage;

  /// No description provided for @mcpServerEditSheetEnabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get mcpServerEditSheetEnabledLabel;

  /// No description provided for @mcpServerEditSheetNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mcpServerEditSheetNameLabel;

  /// No description provided for @mcpServerEditSheetTransportLabel.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get mcpServerEditSheetTransportLabel;

  /// No description provided for @mcpServerEditSheetSseRetryHint.
  ///
  /// In en, this message translates to:
  /// **'Retry SSE'**
  String get mcpServerEditSheetSseRetryHint;

  /// No description provided for @mcpServerEditSheetUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get mcpServerEditSheetUrlLabel;

  /// No description provided for @mcpServerEditSheetCustomHeadersTitle.
  ///
  /// In en, this message translates to:
  /// **'Headers'**
  String get mcpServerEditSheetCustomHeadersTitle;

  /// No description provided for @mcpServerEditSheetHeaderNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get mcpServerEditSheetHeaderNameLabel;

  /// No description provided for @mcpServerEditSheetHeaderNameHint.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mcpServerEditSheetHeaderNameHint;

  /// No description provided for @mcpServerEditSheetHeaderValueLabel.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get mcpServerEditSheetHeaderValueLabel;

  /// No description provided for @mcpServerEditSheetHeaderValueHint.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get mcpServerEditSheetHeaderValueHint;

  /// No description provided for @mcpServerEditSheetRemoveHeaderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get mcpServerEditSheetRemoveHeaderTooltip;

  /// No description provided for @mcpServerEditSheetAddHeader.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get mcpServerEditSheetAddHeader;

  /// No description provided for @mcpServerEditSheetUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'URL required'**
  String get mcpServerEditSheetUrlRequired;

  /// No description provided for @mcpServerEditSheetTitleEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get mcpServerEditSheetTitleEdit;

  /// No description provided for @mcpServerEditSheetTitleAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get mcpServerEditSheetTitleAdd;

  /// No description provided for @mcpServerEditSheetSyncToolsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get mcpServerEditSheetSyncToolsTooltip;

  /// No description provided for @mcpServerEditSheetTabBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get mcpServerEditSheetTabBasic;

  /// No description provided for @mcpServerEditSheetTabTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get mcpServerEditSheetTabTools;

  /// No description provided for @mcpServerEditSheetNoToolsHint.
  ///
  /// In en, this message translates to:
  /// **'No tools'**
  String get mcpServerEditSheetNoToolsHint;

  /// No description provided for @mcpAcademicSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Academic Search API Keys'**
  String get mcpAcademicSettingsTitle;

  /// No description provided for @mcpServerEditSheetSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get mcpServerEditSheetSave;

  /// No description provided for @mcpJsonEditParseFailed.
  ///
  /// In en, this message translates to:
  /// **'Invalid JSON'**
  String get mcpJsonEditParseFailed;

  /// No description provided for @mcpJsonEditSavedApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied'**
  String get mcpJsonEditSavedApplied;

  /// No description provided for @mcpJsonEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit JSON'**
  String get mcpJsonEditTitle;

  /// No description provided for @mcpTimeoutInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get mcpTimeoutInvalid;

  /// No description provided for @mcpTimeoutDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Timeout'**
  String get mcpTimeoutDialogTitle;

  /// No description provided for @mcpTimeoutSecondsLabel.
  ///
  /// In en, this message translates to:
  /// **'Seconds'**
  String get mcpTimeoutSecondsLabel;

  /// No description provided for @importProviderSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importProviderSheetTitle;

  /// No description provided for @importProviderSheetScanQrTooltip.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get importProviderSheetScanQrTooltip;

  /// No description provided for @importProviderSheetImportSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Imported {count}'**
  String importProviderSheetImportSuccessMessage(int count);

  /// No description provided for @importProviderSheetImportFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String importProviderSheetImportFailedMessage(String error);

  /// No description provided for @importProviderSheetFromGalleryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get importProviderSheetFromGalleryTooltip;

  /// No description provided for @importProviderSheetDescription.
  ///
  /// In en, this message translates to:
  /// **'Paste code'**
  String get importProviderSheetDescription;

  /// No description provided for @importProviderSheetImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importProviderSheetImportButton;

  /// No description provided for @addProviderSheetEnabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get addProviderSheetEnabledLabel;

  /// No description provided for @addProviderSheetNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get addProviderSheetNameLabel;

  /// No description provided for @addProviderSheetApiPathLabel.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get addProviderSheetApiPathLabel;

  /// No description provided for @addProviderSheetVertexAiLocationLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get addProviderSheetVertexAiLocationLabel;

  /// No description provided for @addProviderSheetVertexAiProjectIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get addProviderSheetVertexAiProjectIdLabel;

  /// No description provided for @addProviderSheetVertexAiServiceAccountJsonLabel.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get addProviderSheetVertexAiServiceAccountJsonLabel;

  /// No description provided for @addProviderSheetImportJsonButton.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get addProviderSheetImportJsonButton;

  /// No description provided for @addProviderSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addProviderSheetTitle;

  /// No description provided for @shareProviderSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareProviderSheetTitle;

  /// No description provided for @shareProviderSheetDescription.
  ///
  /// In en, this message translates to:
  /// **'Provider info'**
  String get shareProviderSheetDescription;

  /// No description provided for @chatMessageWidgetCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get chatMessageWidgetCopiedToClipboard;

  /// No description provided for @messageMoreSheetEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get messageMoreSheetEdit;

  /// No description provided for @messageMoreSheetDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get messageMoreSheetDelete;

  /// No description provided for @unsupportedAttachmentStripped.
  ///
  /// In en, this message translates to:
  /// **'This model or provider cannot receive audio; {count} audio attachment(s) will not be sent.'**
  String unsupportedAttachmentStripped(int count);

  /// No description provided for @attachmentSkippedNotice.
  ///
  /// In en, this message translates to:
  /// **'Attachment \"{fileName}\" was not sent: {reason}'**
  String attachmentSkippedNotice(String fileName, String reason);

  /// No description provided for @attachmentErrorTooLarge.
  ///
  /// In en, this message translates to:
  /// **'file exceeds the 10 MB native limit'**
  String get attachmentErrorTooLarge;

  /// No description provided for @attachmentErrorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'file is missing or unreadable'**
  String get attachmentErrorUnavailable;

  /// No description provided for @attachmentErrorUnsupportedFormat.
  ///
  /// In en, this message translates to:
  /// **'unsupported audio format'**
  String get attachmentErrorUnsupportedFormat;

  /// No description provided for @attachmentErrorUnsupportedProvider.
  ///
  /// In en, this message translates to:
  /// **'this provider does not support native input'**
  String get attachmentErrorUnsupportedProvider;

  /// No description provided for @attachmentOmittedPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'(attachment not sent)'**
  String get attachmentOmittedPlaceholder;

  /// No description provided for @attachmentNotSupportedByModel.
  ///
  /// In en, this message translates to:
  /// **'This model or provider cannot receive audio attachments.'**
  String get attachmentNotSupportedByModel;

  /// No description provided for @attachmentAudioLabel.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get attachmentAudioLabel;

  /// No description provided for @attachmentVideoNotSupportedByModel.
  ///
  /// In en, this message translates to:
  /// **'This model or provider cannot receive video attachments.'**
  String get attachmentVideoNotSupportedByModel;

  /// No description provided for @unsupportedVideoInputBlocked.
  ///
  /// In en, this message translates to:
  /// **'This model or provider cannot receive video attachments. Remove the video or switch to a model that supports video input.'**
  String get unsupportedVideoInputBlocked;

  /// No description provided for @attachmentErrorVideoTooLarge.
  ///
  /// In en, this message translates to:
  /// **'video exceeds the 512 MB hosted limit'**
  String get attachmentErrorVideoTooLarge;

  /// No description provided for @attachmentErrorInlineMediaTooLarge.
  ///
  /// In en, this message translates to:
  /// **'video plus same-turn attachments exceed the 24 MB inline media limit. Shorten or remove the video, or use GPT-6.3 Astra hosted video.'**
  String get attachmentErrorInlineMediaTooLarge;

  /// No description provided for @attachmentErrorVideoUnsupportedFormat.
  ///
  /// In en, this message translates to:
  /// **'video file is missing or unreadable'**
  String get attachmentErrorVideoUnsupportedFormat;

  /// No description provided for @attachmentErrorInlineAudioTooLarge.
  ///
  /// In en, this message translates to:
  /// **'inline audio exceeds the 24 MB limit. Shorten the audio or start a new chat.'**
  String get attachmentErrorInlineAudioTooLarge;

  /// No description provided for @attachmentErrorAudioTooLarge.
  ///
  /// In en, this message translates to:
  /// **'audio exceeds the 100 MB limit'**
  String get attachmentErrorAudioTooLarge;

  /// No description provided for @attachmentErrorUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'could not upload the attachment to the provider. Try again.'**
  String get attachmentErrorUploadFailed;

  /// No description provided for @videoRequiresOpenAiKeyNotice.
  ///
  /// In en, this message translates to:
  /// **'Video input requires an OpenAI API key (ChatGPT sign-in does not support hosted video).'**
  String get videoRequiresOpenAiKeyNotice;

  /// No description provided for @videoToolsConflictNotice.
  ///
  /// In en, this message translates to:
  /// **'OpenAI hosted video cannot run with client tools. Disable tools or use a separate chat.'**
  String get videoToolsConflictNotice;

  /// No description provided for @responsesMediaCustomOverrideConflict.
  ///
  /// In en, this message translates to:
  /// **'Remove the custom input or model override before sending audio or video.'**
  String get responsesMediaCustomOverrideConflict;

  /// No description provided for @videoAttachmentLabel.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoAttachmentLabel;

  /// No description provided for @attachmentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Attachment unavailable'**
  String get attachmentUnavailable;

  /// No description provided for @attachmentPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get attachmentPlay;

  /// No description provided for @attachmentPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get attachmentPause;

  /// No description provided for @chatMessageWidgetFileNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found: {fileName}'**
  String chatMessageWidgetFileNotFound(String fileName);

  /// No description provided for @chatMessageWidgetCannotOpenFile.
  ///
  /// In en, this message translates to:
  /// **'Error: {message}'**
  String chatMessageWidgetCannotOpenFile(String message);

  /// No description provided for @chatMessageWidgetOpenFileError.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String chatMessageWidgetOpenFileError(String error);

  /// No description provided for @chatMessageWidgetThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get chatMessageWidgetThinking;

  /// No description provided for @chatMessageWidgetTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get chatMessageWidgetTranslation;

  /// No description provided for @chatMessageWidgetCitationNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get chatMessageWidgetCitationNotFound;

  /// No description provided for @chatMessageWidgetCannotOpenUrl.
  ///
  /// In en, this message translates to:
  /// **'Error: {url}'**
  String chatMessageWidgetCannotOpenUrl(String url);

  /// No description provided for @chatMessageWidgetOpenLinkError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get chatMessageWidgetOpenLinkError;

  /// No description provided for @chatMessageWidgetCitationsTitle.
  ///
  /// In en, this message translates to:
  /// **'{count} Citations'**
  String chatMessageWidgetCitationsTitle(int count);

  /// No description provided for @chatMessageWidgetCreateMemory.
  ///
  /// In en, this message translates to:
  /// **'Remember'**
  String get chatMessageWidgetCreateMemory;

  /// No description provided for @todoCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get todoCardTitle;

  /// No description provided for @todoCardCompleted.
  ///
  /// In en, this message translates to:
  /// **'{completed}/{total} completed'**
  String todoCardCompleted(Object completed, Object total);

  /// No description provided for @todoCardWaiting.
  ///
  /// In en, this message translates to:
  /// **'Writing plan…'**
  String get todoCardWaiting;

  /// No description provided for @todoCardInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Plan update interrupted — the latest snapshot stands.'**
  String get todoCardInterrupted;

  /// No description provided for @todoCardError.
  ///
  /// In en, this message translates to:
  /// **'Plan update failed. The previous plan is unchanged.'**
  String get todoCardError;

  /// No description provided for @todoCardCleared.
  ///
  /// In en, this message translates to:
  /// **'Plan cleared.'**
  String get todoCardCleared;

  /// No description provided for @todoPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get todoPlanTitle;

  /// No description provided for @todoPlanEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No plan yet'**
  String get todoPlanEmptyTitle;

  /// No description provided for @todoPlanEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'When a multi-step task starts, the assistant writes a plan here and keeps it up to date as it works.'**
  String get todoPlanEmptyBody;

  /// No description provided for @todoPlanClearedTitle.
  ///
  /// In en, this message translates to:
  /// **'No active plan'**
  String get todoPlanClearedTitle;

  /// No description provided for @todoPlanClearedBody.
  ///
  /// In en, this message translates to:
  /// **'The plan for this conversation was cleared.'**
  String get todoPlanClearedBody;

  /// No description provided for @todoPlanClear.
  ///
  /// In en, this message translates to:
  /// **'Clear plan'**
  String get todoPlanClear;

  /// No description provided for @todoPlanClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear this plan?'**
  String get todoPlanClearConfirmTitle;

  /// No description provided for @todoPlanClearConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This records a clear step in the conversation, so the assistant knows no plan is active.'**
  String get todoPlanClearConfirmBody;

  /// No description provided for @todoPlanClearedSnack.
  ///
  /// In en, this message translates to:
  /// **'Plan cleared'**
  String get todoPlanClearedSnack;

  /// No description provided for @todoPlanClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t clear the plan'**
  String get todoPlanClearFailed;

  /// No description provided for @todoPlanLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the plan'**
  String get todoPlanLoadFailed;

  /// No description provided for @todoPlanUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String todoPlanUpdatedAt(String time);

  /// No description provided for @todoPlanRunning.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get todoPlanRunning;

  /// No description provided for @todoPlanExpand.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get todoPlanExpand;

  /// No description provided for @todoPlanCollapse.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get todoPlanCollapse;

  /// No description provided for @askUserCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get askUserCardTitle;

  /// No description provided for @askUserOther.
  ///
  /// In en, this message translates to:
  /// **'Other…'**
  String get askUserOther;

  /// No description provided for @askUserSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get askUserSkip;

  /// No description provided for @askUserSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get askUserSubmit;

  /// No description provided for @askUserAnswered.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get askUserAnswered;

  /// No description provided for @askUserSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get askUserSkipped;

  /// No description provided for @askUserNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'(no answer)'**
  String get askUserNoAnswer;

  /// No description provided for @askUserPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your answer'**
  String get askUserPending;

  /// No description provided for @approvalPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Approval needed: {tool}'**
  String approvalPendingTitle(String tool);

  /// No description provided for @approvalDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Denied: {tool}'**
  String approvalDeniedTitle(String tool);

  /// No description provided for @approvalTimeoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Approval timed out: {tool}'**
  String approvalTimeoutTitle(String tool);

  /// No description provided for @approvalPendingPill.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get approvalPendingPill;

  /// No description provided for @approvalExecuting.
  ///
  /// In en, this message translates to:
  /// **'Approved — running…'**
  String get approvalExecuting;

  /// No description provided for @approvalExecutingPill.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get approvalExecutingPill;

  /// No description provided for @approvalExecutingTitle.
  ///
  /// In en, this message translates to:
  /// **'Running {tool}…'**
  String approvalExecutingTitle(String tool);

  /// No description provided for @approvalResolveBusy.
  ///
  /// In en, this message translates to:
  /// **'A reply is still being generated. Try again in a moment.'**
  String get approvalResolveBusy;

  /// No description provided for @approvalAlreadyResolved.
  ///
  /// In en, this message translates to:
  /// **'This approval has already been handled. Ask the model to run the step again if needed.'**
  String get approvalAlreadyResolved;

  /// No description provided for @approvalResolveUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The approval request could not be found. Ask the model to run the step again.'**
  String get approvalResolveUnavailable;

  /// No description provided for @approvalTimedOutNotice.
  ///
  /// In en, this message translates to:
  /// **'This approval timed out, so the tool was not executed.'**
  String get approvalTimedOutNotice;

  /// No description provided for @approvalOutsideWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Outside workspace: {path}'**
  String approvalOutsideWorkspace(String path);

  /// No description provided for @approvalApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approvalApprove;

  /// No description provided for @approvalAlwaysAllow.
  ///
  /// In en, this message translates to:
  /// **'Always allow'**
  String get approvalAlwaysAllow;

  /// No description provided for @approvalDeny.
  ///
  /// In en, this message translates to:
  /// **'Deny'**
  String get approvalDeny;

  /// No description provided for @developerModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Developer mode'**
  String get developerModeTitle;

  /// No description provided for @developerModeMasterTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable command execution'**
  String get developerModeMasterTitle;

  /// No description provided for @developerModeMasterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adds the shell_run tool to desktop chats. Commands run with your user permissions outside the workspace sandbox. Android is not supported.'**
  String get developerModeMasterSubtitle;

  /// No description provided for @developerModeDesktopOnly.
  ///
  /// In en, this message translates to:
  /// **'Command execution is only available on Windows, macOS, and Linux.'**
  String get developerModeDesktopOnly;

  /// No description provided for @developerModeWarning.
  ///
  /// In en, this message translates to:
  /// **'Only enable this if you understand that the model can run commands on this computer. Every command outside the allowlist still asks for approval.'**
  String get developerModeWarning;

  /// No description provided for @developerModeAllowlistTitle.
  ///
  /// In en, this message translates to:
  /// **'Command allowlist'**
  String get developerModeAllowlistTitle;

  /// No description provided for @developerModeAllowlistSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Programs that run without an approval card. Anything else asks first. Compound commands check every segment.'**
  String get developerModeAllowlistSubtitle;

  /// No description provided for @developerModeAddProgram.
  ///
  /// In en, this message translates to:
  /// **'Add program'**
  String get developerModeAddProgram;

  /// No description provided for @developerModeAddProgramHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. cargo'**
  String get developerModeAddProgramHint;

  /// No description provided for @developerModeRemoveProgram.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get developerModeRemoveProgram;

  /// No description provided for @developerModeAllowlistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No programs are allowlisted. Every command will ask for approval.'**
  String get developerModeAllowlistEmpty;

  /// No description provided for @developerModeDetected.
  ///
  /// In en, this message translates to:
  /// **'Found on PATH'**
  String get developerModeDetected;

  /// No description provided for @developerModeNotDetected.
  ///
  /// In en, this message translates to:
  /// **'Not found on PATH'**
  String get developerModeNotDetected;

  /// No description provided for @approvalShellCommand.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get approvalShellCommand;

  /// No description provided for @approvalShellAlwaysAllowHint.
  ///
  /// In en, this message translates to:
  /// **'Always allow adds these programs to the allowlist: {programs}'**
  String approvalShellAlwaysAllowHint(String programs);

  /// No description provided for @chatMessageWidgetShellRun.
  ///
  /// In en, this message translates to:
  /// **'Run: {command}'**
  String chatMessageWidgetShellRun(String command);

  /// No description provided for @chatMessageWidgetFileGrep.
  ///
  /// In en, this message translates to:
  /// **'Search contents: {pattern}'**
  String chatMessageWidgetFileGrep(String pattern);

  /// No description provided for @chatMessageWidgetFileViewImage.
  ///
  /// In en, this message translates to:
  /// **'View image: {path}'**
  String chatMessageWidgetFileViewImage(String path);

  /// No description provided for @approvalSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tool approval policy'**
  String get approvalSettingsTitle;

  /// No description provided for @approvalStrictModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Strict mode'**
  String get approvalStrictModeTitle;

  /// No description provided for @approvalStrictModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Deny every tool call that would otherwise ask for approval, instead of showing a prompt.'**
  String get approvalStrictModeSubtitle;

  /// No description provided for @approvalOverridesTitle.
  ///
  /// In en, this message translates to:
  /// **'Always allow'**
  String get approvalOverridesTitle;

  /// No description provided for @approvalOverridesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tool calls on this list skip the approval prompt. Added from an approval card.'**
  String get approvalOverridesSubtitle;

  /// No description provided for @approvalOverridesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No always-allow overrides yet.'**
  String get approvalOverridesEmpty;

  /// No description provided for @approvalOverrideRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get approvalOverrideRemove;

  /// No description provided for @approvalOverridePath.
  ///
  /// In en, this message translates to:
  /// **'Path: {path}'**
  String approvalOverridePath(String path);

  /// No description provided for @chatMessageWidgetEditMemory.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get chatMessageWidgetEditMemory;

  /// No description provided for @chatMessageWidgetDeleteMemory.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get chatMessageWidgetDeleteMemory;

  /// No description provided for @chatMessageWidgetWebSearch.
  ///
  /// In en, this message translates to:
  /// **'Search: {query}'**
  String chatMessageWidgetWebSearch(String query);

  /// No description provided for @chatMessageWidgetSearchSwitchedFromTo.
  ///
  /// In en, this message translates to:
  /// **'Switched from {from} to {to}'**
  String chatMessageWidgetSearchSwitchedFromTo(String from, String to);

  /// No description provided for @chatMessageWidgetBuiltinSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get chatMessageWidgetBuiltinSearch;

  /// No description provided for @chatMessageWidgetToolResult.
  ///
  /// In en, this message translates to:
  /// **'Result: {name}'**
  String chatMessageWidgetToolResult(String name);

  /// No description provided for @chatMessageWidgetToolCall.
  ///
  /// In en, this message translates to:
  /// **'Call: {name}'**
  String chatMessageWidgetToolCall(String name);

  /// No description provided for @chatMessageWidgetNoResultYet.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get chatMessageWidgetNoResultYet;

  /// No description provided for @chatMessageWidgetLoadResultFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the tool result.'**
  String get chatMessageWidgetLoadResultFailed;

  /// No description provided for @chatMessageWidgetArguments.
  ///
  /// In en, this message translates to:
  /// **'Args'**
  String get chatMessageWidgetArguments;

  /// No description provided for @chatMessageWidgetResult.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get chatMessageWidgetResult;

  /// No description provided for @chatMessageWidgetDiff.
  ///
  /// In en, this message translates to:
  /// **'Changes'**
  String get chatMessageWidgetDiff;

  /// No description provided for @chatMessageWidgetCitationsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} citations'**
  String chatMessageWidgetCitationsCount(int count);

  /// No description provided for @chatMessageWidgetDeepThinking.
  ///
  /// In en, this message translates to:
  /// **'Deep thinking'**
  String get chatMessageWidgetDeepThinking;

  /// No description provided for @processGroupWorking.
  ///
  /// In en, this message translates to:
  /// **'Working...'**
  String get processGroupWorking;

  /// No description provided for @processGroupWorked.
  ///
  /// In en, this message translates to:
  /// **'Worked'**
  String get processGroupWorked;

  /// No description provided for @chatMessageWidgetSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get chatMessageWidgetSelectAll;

  /// No description provided for @chatMessageWidgetCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get chatMessageWidgetCopy;

  /// No description provided for @messageMoreSheetSelectCopy.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get messageMoreSheetSelectCopy;

  /// No description provided for @messageMoreSheetRenderWebView.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get messageMoreSheetRenderWebView;

  /// No description provided for @messageMoreSheetShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get messageMoreSheetShare;

  /// No description provided for @messageMoreSheetCreateBranch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get messageMoreSheetCreateBranch;

  /// No description provided for @messageEditPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get messageEditPageTitle;

  /// No description provided for @messageEditPageHint.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get messageEditPageHint;

  /// No description provided for @messageExportSheetDateTimeWithSecondsPattern.
  ///
  /// In en, this message translates to:
  /// **'yyyy-MM-dd HH:mm:ss'**
  String get messageExportSheetDateTimeWithSecondsPattern;

  /// No description provided for @backupPageExportToFile.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get backupPageExportToFile;

  /// No description provided for @messageExportSheetMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Markdown'**
  String get messageExportSheetMarkdown;

  /// No description provided for @messageExportSheetSingleMarkdownSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export Markdown'**
  String get messageExportSheetSingleMarkdownSubtitle;

  /// No description provided for @messageExportSheetPlainText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get messageExportSheetPlainText;

  /// No description provided for @messageExportSheetSingleTxtSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export TXT'**
  String get messageExportSheetSingleTxtSubtitle;

  /// No description provided for @messageExportSheetExportImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get messageExportSheetExportImage;

  /// No description provided for @messageExportSheetSingleExportImageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export Image'**
  String get messageExportSheetSingleExportImageSubtitle;

  /// No description provided for @messageExportSheetShowThinkingAndToolCards.
  ///
  /// In en, this message translates to:
  /// **'Show tools'**
  String get messageExportSheetShowThinkingAndToolCards;

  /// No description provided for @messageExportSheetShowThinkingContent.
  ///
  /// In en, this message translates to:
  /// **'Show thinking'**
  String get messageExportSheetShowThinkingContent;

  /// No description provided for @messageExportThinkingContentLabel.
  ///
  /// In en, this message translates to:
  /// **'Thinking content'**
  String get messageExportThinkingContentLabel;

  /// No description provided for @messageExportSheetBatchMarkdownSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Markdown'**
  String get messageExportSheetBatchMarkdownSubtitle;

  /// No description provided for @messageExportSheetBatchTxtSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Batch TXT'**
  String get messageExportSheetBatchTxtSubtitle;

  /// No description provided for @messageExportSheetBatchExportImageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Image'**
  String get messageExportSheetBatchExportImageSubtitle;

  /// No description provided for @messageExportSheetBatchConversationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Export {count} conversations'**
  String messageExportSheetBatchConversationsTitle(int count);

  /// No description provided for @messageExportSheetBatchConversationMarkdownSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export each conversation as a Markdown file'**
  String get messageExportSheetBatchConversationMarkdownSubtitle;

  /// No description provided for @messageExportSheetBatchConversationTxtSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export each conversation as a TXT file'**
  String get messageExportSheetBatchConversationTxtSubtitle;

  /// No description provided for @messageExportSheetBatchConversationImageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Render each conversation as a PNG image'**
  String get messageExportSheetBatchConversationImageSubtitle;

  /// No description provided for @messageExportSheetChooseExportFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose export folder'**
  String get messageExportSheetChooseExportFolder;

  /// No description provided for @messageExportSheetExportedCount.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} files'**
  String messageExportSheetExportedCount(int count);

  /// No description provided for @messageExportSheetSegmentedImage.
  ///
  /// In en, this message translates to:
  /// **'Segmented image'**
  String get messageExportSheetSegmentedImage;

  /// No description provided for @messageExportSheetSegmentedImageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Split long content into multiple images'**
  String get messageExportSheetSegmentedImageSubtitle;

  /// No description provided for @messageExportSheetImageDownscaled.
  ///
  /// In en, this message translates to:
  /// **'Image was downscaled to {ratio} to fit the size limit.'**
  String messageExportSheetImageDownscaled(String ratio);

  /// No description provided for @exportDisclaimerAiGenerated.
  ///
  /// In en, this message translates to:
  /// **'AI Generated'**
  String get exportDisclaimerAiGenerated;

  /// No description provided for @messageExportSheetExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting'**
  String get messageExportSheetExporting;

  /// No description provided for @messageEditDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Message'**
  String get messageEditDialogTitle;

  /// No description provided for @cameraPermissionDeniedMessage.
  ///
  /// In en, this message translates to:
  /// **'No camera access'**
  String get cameraPermissionDeniedMessage;

  /// No description provided for @incomingShareFilesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import {count} shared file(s).'**
  String incomingShareFilesFailed(int count);

  /// No description provided for @openSystemSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get openSystemSettings;

  /// No description provided for @searchProviderBingLocalDescription.
  ///
  /// In en, this message translates to:
  /// **'Bing search'**
  String get searchProviderBingLocalDescription;

  /// No description provided for @searchProviderTavilyDescription.
  ///
  /// In en, this message translates to:
  /// **'Tavily search'**
  String get searchProviderTavilyDescription;

  /// No description provided for @searchProviderExaDescription.
  ///
  /// In en, this message translates to:
  /// **'Exa search'**
  String get searchProviderExaDescription;

  /// No description provided for @searchProviderZhipuDescription.
  ///
  /// In en, this message translates to:
  /// **'Zhipu search'**
  String get searchProviderZhipuDescription;

  /// No description provided for @searchProviderSearXNGDescription.
  ///
  /// In en, this message translates to:
  /// **'SearXNG search'**
  String get searchProviderSearXNGDescription;

  /// No description provided for @searchProviderLinkUpDescription.
  ///
  /// In en, this message translates to:
  /// **'LinkUp search'**
  String get searchProviderLinkUpDescription;

  /// No description provided for @searchProviderBraveDescription.
  ///
  /// In en, this message translates to:
  /// **'Brave search'**
  String get searchProviderBraveDescription;

  /// No description provided for @searchProviderMetasoDescription.
  ///
  /// In en, this message translates to:
  /// **'Metaso search'**
  String get searchProviderMetasoDescription;

  /// No description provided for @searchProviderOllamaDescription.
  ///
  /// In en, this message translates to:
  /// **'Ollama search'**
  String get searchProviderOllamaDescription;

  /// No description provided for @searchProviderJinaDescription.
  ///
  /// In en, this message translates to:
  /// **'Jina search'**
  String get searchProviderJinaDescription;

  /// No description provided for @searchProviderBochaDescription.
  ///
  /// In en, this message translates to:
  /// **'Bocha search'**
  String get searchProviderBochaDescription;

  /// No description provided for @searchProviderPerplexityDescription.
  ///
  /// In en, this message translates to:
  /// **'Perplexity search'**
  String get searchProviderPerplexityDescription;

  /// No description provided for @searchProviderDuckDuckGoDescription.
  ///
  /// In en, this message translates to:
  /// **'DuckDuckGo search'**
  String get searchProviderDuckDuckGoDescription;

  /// No description provided for @searchProviderTinyfishDescription.
  ///
  /// In en, this message translates to:
  /// **'Search the live web with Tinyfish Search API.'**
  String get searchProviderTinyfishDescription;

  /// No description provided for @searchProviderDoubaoDescription.
  ///
  /// In en, this message translates to:
  /// **'Doubao web search API by Volcano Engine.'**
  String get searchProviderDoubaoDescription;

  /// No description provided for @searchProviderStepFunDescription.
  ///
  /// In en, this message translates to:
  /// **'StepFun web search via POST /v1/search.'**
  String get searchProviderStepFunDescription;

  /// No description provided for @searchProviderFirecrawlDescription.
  ///
  /// In en, this message translates to:
  /// **'Firecrawl Search API v2. API key is optional. Scrape is not supported here.'**
  String get searchProviderFirecrawlDescription;

  /// No description provided for @searchServiceNameQuerit.
  ///
  /// In en, this message translates to:
  /// **'Querit'**
  String get searchServiceNameQuerit;

  /// No description provided for @searchProviderQueritDescription.
  ///
  /// In en, this message translates to:
  /// **'Querit Search API for LLM applications. Returns real-time web results with site, time, country, and language filters.'**
  String get searchProviderQueritDescription;

  /// No description provided for @searchServiceNameSerper.
  ///
  /// In en, this message translates to:
  /// **'Serper'**
  String get searchServiceNameSerper;

  /// No description provided for @searchProviderSerperDescription.
  ///
  /// In en, this message translates to:
  /// **'Serper Google Search API. Fast web results with optional country, language, time, and page filters.'**
  String get searchProviderSerperDescription;

  /// No description provided for @searchServiceNameGrok.
  ///
  /// In en, this message translates to:
  /// **'Grok'**
  String get searchServiceNameGrok;

  /// No description provided for @searchProviderGrokDescription.
  ///
  /// In en, this message translates to:
  /// **'Grok search via xAI Responses API. Uses web and X search tools and returns cited sources.'**
  String get searchProviderGrokDescription;

  /// No description provided for @searchServicesDialogCountryOptional.
  ///
  /// In en, this message translates to:
  /// **'Country/region (optional)'**
  String get searchServicesDialogCountryOptional;

  /// No description provided for @searchServicesDialogLanguageOptional.
  ///
  /// In en, this message translates to:
  /// **'Language (optional)'**
  String get searchServicesDialogLanguageOptional;

  /// No description provided for @searchServicesDialogTimeFilterOptional.
  ///
  /// In en, this message translates to:
  /// **'Time filter (optional)'**
  String get searchServicesDialogTimeFilterOptional;

  /// No description provided for @searchServicesDialogPageOptional.
  ///
  /// In en, this message translates to:
  /// **'Page (optional)'**
  String get searchServicesDialogPageOptional;

  /// No description provided for @searchServicesDialogPageInvalid.
  ///
  /// In en, this message translates to:
  /// **'Page must be a positive integer.'**
  String get searchServicesDialogPageInvalid;

  /// No description provided for @searchServicesDialogSitesIncludeOptional.
  ///
  /// In en, this message translates to:
  /// **'Include sites (optional)'**
  String get searchServicesDialogSitesIncludeOptional;

  /// No description provided for @searchServicesDialogSitesExcludeOptional.
  ///
  /// In en, this message translates to:
  /// **'Exclude sites (optional)'**
  String get searchServicesDialogSitesExcludeOptional;

  /// No description provided for @searchServicesDialogTimeRangeOptional.
  ///
  /// In en, this message translates to:
  /// **'Time range (optional)'**
  String get searchServicesDialogTimeRangeOptional;

  /// No description provided for @searchServicesDialogCountriesOptional.
  ///
  /// In en, this message translates to:
  /// **'Countries (optional)'**
  String get searchServicesDialogCountriesOptional;

  /// No description provided for @searchServicesDialogLanguagesOptional.
  ///
  /// In en, this message translates to:
  /// **'Languages (optional)'**
  String get searchServicesDialogLanguagesOptional;

  /// No description provided for @searchServicesDialogSitesHint.
  ///
  /// In en, this message translates to:
  /// **'example.com, docs.example.com'**
  String get searchServicesDialogSitesHint;

  /// No description provided for @searchServicesDialogTimeRangeHint.
  ///
  /// In en, this message translates to:
  /// **'d7'**
  String get searchServicesDialogTimeRangeHint;

  /// No description provided for @searchServicesDialogCountriesHint.
  ///
  /// In en, this message translates to:
  /// **'united states, japan'**
  String get searchServicesDialogCountriesHint;

  /// No description provided for @searchServicesDialogLanguagesHint.
  ///
  /// In en, this message translates to:
  /// **'english, japanese'**
  String get searchServicesDialogLanguagesHint;

  /// No description provided for @searchServicesDialogCategoryOptional.
  ///
  /// In en, this message translates to:
  /// **'Category (optional)'**
  String get searchServicesDialogCategoryOptional;

  /// No description provided for @searchServicesDialogLocationOptional.
  ///
  /// In en, this message translates to:
  /// **'Location (optional)'**
  String get searchServicesDialogLocationOptional;

  /// No description provided for @searchProviderArxivDescription.
  ///
  /// In en, this message translates to:
  /// **'arXiv preprint repository for physics, math, computer science and more. No API key required.'**
  String get searchProviderArxivDescription;

  /// No description provided for @searchProviderPubMedDescription.
  ///
  /// In en, this message translates to:
  /// **'PubMed biomedical literature search with abstracts from the U.S. National Library of Medicine. No API key required (an optional key raises the rate limit).'**
  String get searchProviderPubMedDescription;

  /// No description provided for @searchProviderSemanticScholarDescription.
  ///
  /// In en, this message translates to:
  /// **'Semantic Scholar academic search with citations and AI summaries. API key optional.'**
  String get searchProviderSemanticScholarDescription;

  /// No description provided for @selectCopyPageCopiedAll.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get selectCopyPageCopiedAll;

  /// No description provided for @selectCopyPageCopyAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get selectCopyPageCopyAll;

  /// No description provided for @selectCopyPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get selectCopyPageTitle;

  /// No description provided for @messageWebViewRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get messageWebViewRefreshTooltip;

  /// No description provided for @messageWebViewForwardTooltip.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get messageWebViewForwardTooltip;

  /// No description provided for @messageWebViewOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get messageWebViewOpenInBrowser;

  /// No description provided for @messageWebViewConsoleLogs.
  ///
  /// In en, this message translates to:
  /// **'Console'**
  String get messageWebViewConsoleLogs;

  /// No description provided for @messageWebViewNoConsoleMessages.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get messageWebViewNoConsoleMessages;

  /// No description provided for @assistantEditPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get assistantEditPreviewTitle;

  /// No description provided for @imagePreviewSheetSaveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get imagePreviewSheetSaveSuccess;

  /// No description provided for @imagePreviewSheetSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String imagePreviewSheetSaveFailed(String error);

  /// No description provided for @settingsPageShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get settingsPageShare;

  /// No description provided for @imagePreviewSheetSaveImage.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get imagePreviewSheetSaveImage;

  /// No description provided for @languageDisplayTraditionalChinese.
  ///
  /// In en, this message translates to:
  /// **'Traditional Chinese'**
  String get languageDisplayTraditionalChinese;

  /// No description provided for @languageDisplaySimplifiedChinese.
  ///
  /// In en, this message translates to:
  /// **'Simplified Chinese'**
  String get languageDisplaySimplifiedChinese;

  /// No description provided for @languageDisplayEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageDisplayEnglish;

  /// No description provided for @languageDisplayJapanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get languageDisplayJapanese;

  /// No description provided for @languageDisplayKorean.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get languageDisplayKorean;

  /// No description provided for @languageDisplayFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get languageDisplayFrench;

  /// No description provided for @languageDisplayGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get languageDisplayGerman;

  /// No description provided for @languageDisplayItalian.
  ///
  /// In en, this message translates to:
  /// **'Italian'**
  String get languageDisplayItalian;

  /// No description provided for @languageDisplaySpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get languageDisplaySpanish;

  /// No description provided for @languageSelectSheetClearButton.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get languageSelectSheetClearButton;

  /// No description provided for @storageSpaceCategoryImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get storageSpaceCategoryImages;

  /// No description provided for @storageSpaceCategoryFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get storageSpaceCategoryFiles;

  /// No description provided for @storageSpaceCategoryChatData.
  ///
  /// In en, this message translates to:
  /// **'Chat Data'**
  String get storageSpaceCategoryChatData;

  /// No description provided for @storageSpaceCategoryAssistantData.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get storageSpaceCategoryAssistantData;

  /// No description provided for @storageSpaceCategoryCache.
  ///
  /// In en, this message translates to:
  /// **'Cache'**
  String get storageSpaceCategoryCache;

  /// No description provided for @storageSpaceCategoryLogs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get storageSpaceCategoryLogs;

  /// No description provided for @storageSpaceCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get storageSpaceCategoryOther;

  /// No description provided for @storageSpaceSubChatMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get storageSpaceSubChatMessages;

  /// No description provided for @storageSpaceSubChatConversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get storageSpaceSubChatConversations;

  /// No description provided for @storageSpaceSubChatToolEvents.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get storageSpaceSubChatToolEvents;

  /// No description provided for @storageSpaceSubAssistantAvatars.
  ///
  /// In en, this message translates to:
  /// **'Avatars'**
  String get storageSpaceSubAssistantAvatars;

  /// No description provided for @storageSpaceSubAssistantImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get storageSpaceSubAssistantImages;

  /// No description provided for @storageSpaceSubCacheAvatars.
  ///
  /// In en, this message translates to:
  /// **'Avatar cache'**
  String get storageSpaceSubCacheAvatars;

  /// No description provided for @storageSpaceSubCacheOther.
  ///
  /// In en, this message translates to:
  /// **'Other cache'**
  String get storageSpaceSubCacheOther;

  /// No description provided for @storageSpaceSubCacheSystem.
  ///
  /// In en, this message translates to:
  /// **'System cache'**
  String get storageSpaceSubCacheSystem;

  /// No description provided for @storageSpaceSubLogsFlutter.
  ///
  /// In en, this message translates to:
  /// **'Flutter logs'**
  String get storageSpaceSubLogsFlutter;

  /// No description provided for @storageSpaceSubLogsRequests.
  ///
  /// In en, this message translates to:
  /// **'API logs'**
  String get storageSpaceSubLogsRequests;

  /// No description provided for @storageSpaceSubLogsOther.
  ///
  /// In en, this message translates to:
  /// **'Other logs'**
  String get storageSpaceSubLogsOther;

  /// No description provided for @storageSpaceClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get storageSpaceClearConfirmTitle;

  /// No description provided for @storageSpaceClearConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Clear {targetName}?'**
  String storageSpaceClearConfirmMessage(String targetName);

  /// No description provided for @storageSpaceClearButton.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get storageSpaceClearButton;

  /// No description provided for @storageSpaceClearDone.
  ///
  /// In en, this message translates to:
  /// **'Cleared {targetName}'**
  String storageSpaceClearDone(String targetName);

  /// No description provided for @storageSpaceClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String storageSpaceClearFailed(String error);

  /// No description provided for @storageSpaceLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get storageSpaceLoadFailed;

  /// No description provided for @storageSpacePageTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storageSpacePageTitle;

  /// No description provided for @storageSpaceRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get storageSpaceRefreshTooltip;

  /// No description provided for @chatStoragePageTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat storage'**
  String get chatStoragePageTitle;

  /// No description provided for @chatStorageSqliteSection.
  ///
  /// In en, this message translates to:
  /// **'SQLite database'**
  String get chatStorageSqliteSection;

  /// No description provided for @chatStorageLegacySection.
  ///
  /// In en, this message translates to:
  /// **'Legacy Hive files'**
  String get chatStorageLegacySection;

  /// No description provided for @chatStorageDatabaseSize.
  ///
  /// In en, this message translates to:
  /// **'Database'**
  String get chatStorageDatabaseSize;

  /// No description provided for @chatStorageWalSize.
  ///
  /// In en, this message translates to:
  /// **'WAL'**
  String get chatStorageWalSize;

  /// No description provided for @chatStorageConversationsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} chats'**
  String chatStorageConversationsCount(int count);

  /// No description provided for @chatStorageMessagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} messages'**
  String chatStorageMessagesCount(int count);

  /// No description provided for @chatStoragePartsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tool parts'**
  String chatStoragePartsCount(int count);

  /// No description provided for @chatStorageLegacyImportDisabled.
  ///
  /// In en, this message translates to:
  /// **'Legacy import disabled'**
  String get chatStorageLegacyImportDisabled;

  /// No description provided for @chatStorageImportLegacy.
  ///
  /// In en, this message translates to:
  /// **'Import legacy Hive'**
  String get chatStorageImportLegacy;

  /// No description provided for @chatStorageImportLegacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Import legacy chat files?'**
  String get chatStorageImportLegacyTitle;

  /// No description provided for @chatStorageImportLegacyBody.
  ///
  /// In en, this message translates to:
  /// **'Adds missing conversations, messages, tool results, signatures, file records, and workspace bindings from the legacy Hive snapshot. Existing chats are not overwritten.'**
  String get chatStorageImportLegacyBody;

  /// No description provided for @chatStorageImportLegacyWarning.
  ///
  /// In en, this message translates to:
  /// **'Stop any active reply first. The Hive snapshot is kept; the legacy-import lock is removed only after validation succeeds.'**
  String get chatStorageImportLegacyWarning;

  /// No description provided for @chatStorageImportLegacyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get chatStorageImportLegacyConfirm;

  /// No description provided for @chatStorageImportStagePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing legacy data…'**
  String get chatStorageImportStagePreparing;

  /// No description provided for @chatStorageImportStageReading.
  ///
  /// In en, this message translates to:
  /// **'Reading legacy chat data…'**
  String get chatStorageImportStageReading;

  /// No description provided for @chatStorageImportStageMerging.
  ///
  /// In en, this message translates to:
  /// **'Merging into SQLite…'**
  String get chatStorageImportStageMerging;

  /// No description provided for @chatStorageImportStageVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying imported data…'**
  String get chatStorageImportStageVerifying;

  /// No description provided for @chatStorageImportLegacyDone.
  ///
  /// In en, this message translates to:
  /// **'Imported {conversations} conversations and {messages} messages. Kept existing data for {conflicts} conflicts.'**
  String chatStorageImportLegacyDone(
    int conversations,
    int messages,
    int conflicts,
  );

  /// No description provided for @chatStorageImportLegacyLockRemains.
  ///
  /// In en, this message translates to:
  /// **'Import completed, but the legacy-import lock could not be removed. Retry the import to clear it.'**
  String get chatStorageImportLegacyLockRemains;

  /// No description provided for @chatStorageNoLegacyFiles.
  ///
  /// In en, this message translates to:
  /// **'No legacy chat files remain.'**
  String get chatStorageNoLegacyFiles;

  /// No description provided for @chatStorageCleanupInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Legacy cleanup was interrupted; resume it after verifying the files.'**
  String get chatStorageCleanupInterrupted;

  /// No description provided for @chatStorageExportValid.
  ///
  /// In en, this message translates to:
  /// **'A verified legacy export is available.'**
  String get chatStorageExportValid;

  /// No description provided for @chatStorageExportLegacy.
  ///
  /// In en, this message translates to:
  /// **'Export legacy files'**
  String get chatStorageExportLegacy;

  /// No description provided for @chatStorageDeleteLegacy.
  ///
  /// In en, this message translates to:
  /// **'Delete legacy files'**
  String get chatStorageDeleteLegacy;

  /// No description provided for @chatStorageResumeCleanup.
  ///
  /// In en, this message translates to:
  /// **'Resume interrupted cleanup'**
  String get chatStorageResumeCleanup;

  /// No description provided for @chatStorageMaintenanceSection.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get chatStorageMaintenanceSection;

  /// No description provided for @chatStorageOptimize.
  ///
  /// In en, this message translates to:
  /// **'Optimize database'**
  String get chatStorageOptimize;

  /// No description provided for @chatStorageOptimizeWarning.
  ///
  /// In en, this message translates to:
  /// **'Stop any active reply first. Compacting the database can take a while and needs free disk space.'**
  String get chatStorageOptimizeWarning;

  /// No description provided for @chatStorageExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Exported to {path}'**
  String chatStorageExportSuccess(String path);

  /// No description provided for @chatStorageExportRequired.
  ///
  /// In en, this message translates to:
  /// **'Export the legacy files before deleting them.'**
  String get chatStorageExportRequired;

  /// No description provided for @chatStorageDeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes the legacy Hive chat files. The SQLite database is not affected.'**
  String get chatStorageDeleteWarning;

  /// No description provided for @chatStorageDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete legacy files'**
  String get chatStorageDeleteConfirm;

  /// No description provided for @chatStorageCleanupCompleted.
  ///
  /// In en, this message translates to:
  /// **'Legacy cleanup completed at {date}.'**
  String chatStorageCleanupCompleted(String date);

  /// No description provided for @chatStorageBlocked.
  ///
  /// In en, this message translates to:
  /// **'Cleanup unavailable: {reason}'**
  String chatStorageBlocked(String reason);

  /// No description provided for @chatStorageDiscardNeverMigratedWarning.
  ///
  /// In en, this message translates to:
  /// **'These files were never imported into SQLite. After export they can be discarded explicitly.'**
  String get chatStorageDiscardNeverMigratedWarning;

  /// No description provided for @chatStorageCleanupDone.
  ///
  /// In en, this message translates to:
  /// **'Legacy files deleted.'**
  String get chatStorageCleanupDone;

  /// No description provided for @chatStorageResetMarker.
  ///
  /// In en, this message translates to:
  /// **'Forget completed cleanup record'**
  String get chatStorageResetMarker;

  /// No description provided for @chatStorageResetMarkerWarning.
  ///
  /// In en, this message translates to:
  /// **'New legacy files appeared after cleanup. Forget the completed record so they can be exported and deleted again? No chat data is deleted by this step.'**
  String get chatStorageResetMarkerWarning;

  /// No description provided for @chatStorageOptimizeDone.
  ///
  /// In en, this message translates to:
  /// **'Database optimized.'**
  String get chatStorageOptimizeDone;

  /// No description provided for @chatStorageStartupBackingUp.
  ///
  /// In en, this message translates to:
  /// **'Backing up legacy chat data…'**
  String get chatStorageStartupBackingUp;

  /// No description provided for @chatStorageMigrationNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Updating chat storage'**
  String get chatStorageMigrationNotificationTitle;

  /// No description provided for @chatStorageMigrationNotificationText.
  ///
  /// In en, this message translates to:
  /// **'OmniChat is migrating your chat history. You can switch away while it finishes.'**
  String get chatStorageMigrationNotificationText;

  /// No description provided for @chatMigrationBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Back up chat history before upgrading?'**
  String get chatMigrationBackupTitle;

  /// No description provided for @chatMigrationBackupBody.
  ///
  /// In en, this message translates to:
  /// **'OmniChat will move your chat history to a new local database. This is a one-time upgrade.'**
  String get chatMigrationBackupBody;

  /// No description provided for @chatMigrationBackupRecommended.
  ///
  /// In en, this message translates to:
  /// **'We recommend saving a backup first. The archive contains the legacy chat files and a readable chats.json.'**
  String get chatMigrationBackupRecommended;

  /// No description provided for @chatMigrationBackupNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get chatMigrationBackupNow;

  /// No description provided for @chatMigrationBackupSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip without backup'**
  String get chatMigrationBackupSkip;

  /// No description provided for @chatMigrationBackupFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a backup folder'**
  String get chatMigrationBackupFolderTitle;

  /// No description provided for @chatStorageStartupTitle.
  ///
  /// In en, this message translates to:
  /// **'Preparing chat storage'**
  String get chatStorageStartupTitle;

  /// No description provided for @chatStorageStartupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your chat history stays on this device.'**
  String get chatStorageStartupSubtitle;

  /// No description provided for @chatStorageRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat storage needs attention'**
  String get chatStorageRecoveryTitle;

  /// No description provided for @chatStorageRecoveryBody.
  ///
  /// In en, this message translates to:
  /// **'A previously installed chat database is missing. Choose how to recover your chat history.'**
  String get chatStorageRecoveryBody;

  /// No description provided for @chatStorageRecoveryFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Recovery did not finish. You can retry or choose a different option below.'**
  String get chatStorageRecoveryFailedBody;

  /// No description provided for @chatStorageRecoveryRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get chatStorageRecoveryRestore;

  /// No description provided for @chatStorageRecoveryRestoreHint.
  ///
  /// In en, this message translates to:
  /// **'Only chat history and attachments will be restored. Your current settings and API keys are left untouched, so no backup password is required.'**
  String get chatStorageRecoveryRestoreHint;

  /// No description provided for @chatStorageRecoveryRebuild.
  ///
  /// In en, this message translates to:
  /// **'Rebuild from legacy Hive'**
  String get chatStorageRecoveryRebuild;

  /// No description provided for @chatStorageRecoveryRebuildHint.
  ///
  /// In en, this message translates to:
  /// **'Recreate SQLite from the untouched Hive files. A backup is recommended first.'**
  String get chatStorageRecoveryRebuildHint;

  /// No description provided for @chatStorageRecoveryReset.
  ///
  /// In en, this message translates to:
  /// **'Reset chat storage'**
  String get chatStorageRecoveryReset;

  /// No description provided for @chatStorageRecoveryResetHint.
  ///
  /// In en, this message translates to:
  /// **'Create an empty database. Hive files are kept but will not be imported automatically.'**
  String get chatStorageRecoveryResetHint;

  /// No description provided for @chatStorageRecoveryRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring backup…'**
  String get chatStorageRecoveryRestoring;

  /// No description provided for @chatStorageRecoveryRebuilding.
  ///
  /// In en, this message translates to:
  /// **'Rebuilding from legacy Hive…'**
  String get chatStorageRecoveryRebuilding;

  /// No description provided for @chatStorageRecoveryResetting.
  ///
  /// In en, this message translates to:
  /// **'Resetting chat storage…'**
  String get chatStorageRecoveryResetting;

  /// No description provided for @chatStorageRecoveryConfirmRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore this backup?'**
  String get chatStorageRecoveryConfirmRestoreTitle;

  /// No description provided for @chatStorageRecoveryConfirmRestoreBody.
  ///
  /// In en, this message translates to:
  /// **'The current SQLite chat rows will be replaced. The backup file is not modified. Provider settings are kept as-is; use Settings → Backup & Restore for a full restore.'**
  String get chatStorageRecoveryConfirmRestoreBody;

  /// No description provided for @chatStorageRecoveryConfirmRebuildTitle.
  ///
  /// In en, this message translates to:
  /// **'Rebuild from legacy Hive?'**
  String get chatStorageRecoveryConfirmRebuildTitle;

  /// No description provided for @chatStorageRecoveryConfirmRebuildBody.
  ///
  /// In en, this message translates to:
  /// **'SQLite will be recreated from the legacy Hive files. Hive files are not modified. Make a backup first if possible.'**
  String get chatStorageRecoveryConfirmRebuildBody;

  /// No description provided for @chatStorageRecoveryConfirmResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset chat storage?'**
  String get chatStorageRecoveryConfirmResetTitle;

  /// No description provided for @chatStorageRecoveryConfirmResetBody.
  ///
  /// In en, this message translates to:
  /// **'The SQLite chat database will be deleted and recreated empty. Legacy Hive files are kept, but they will not be imported automatically.'**
  String get chatStorageRecoveryConfirmResetBody;

  /// No description provided for @chatStorageRecoveryCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get chatStorageRecoveryCancel;

  /// No description provided for @chatStorageRecoveryErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Recovery failed'**
  String get chatStorageRecoveryErrorTitle;

  /// No description provided for @chatStorageRecoveryRestoreDone.
  ///
  /// In en, this message translates to:
  /// **'Chat history restored. Settings and API keys were not changed.'**
  String get chatStorageRecoveryRestoreDone;

  /// No description provided for @chatStorageRecoveryRebuildDone.
  ///
  /// In en, this message translates to:
  /// **'Chat storage rebuilt from legacy Hive.'**
  String get chatStorageRecoveryRebuildDone;

  /// No description provided for @chatStorageRecoveryResetDone.
  ///
  /// In en, this message translates to:
  /// **'Chat storage reset.'**
  String get chatStorageRecoveryResetDone;

  /// No description provided for @chatStorageStartupChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking the chat database…'**
  String get chatStorageStartupChecking;

  /// No description provided for @chatStorageStartupOpeningHive.
  ///
  /// In en, this message translates to:
  /// **'Opening legacy chat data…'**
  String get chatStorageStartupOpeningHive;

  /// No description provided for @chatStorageStartupImportingMessages.
  ///
  /// In en, this message translates to:
  /// **'Migrating conversations and messages…'**
  String get chatStorageStartupImportingMessages;

  /// No description provided for @chatStorageStartupImportingToolEvents.
  ///
  /// In en, this message translates to:
  /// **'Migrating tool results…'**
  String get chatStorageStartupImportingToolEvents;

  /// No description provided for @chatStorageStartupImportingWorkspaces.
  ///
  /// In en, this message translates to:
  /// **'Migrating workspace settings…'**
  String get chatStorageStartupImportingWorkspaces;

  /// No description provided for @chatStorageStartupValidating.
  ///
  /// In en, this message translates to:
  /// **'Validating the migrated data…'**
  String get chatStorageStartupValidating;

  /// No description provided for @chatStorageStartupOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening chat storage…'**
  String get chatStorageStartupOpening;

  /// No description provided for @chatStorageStartupCounts.
  ///
  /// In en, this message translates to:
  /// **'{conversations} chats · {messages} messages'**
  String chatStorageStartupCounts(int conversations, int messages);

  /// No description provided for @chatStorageStartupQuarantine.
  ///
  /// In en, this message translates to:
  /// **'{count} items need review'**
  String chatStorageStartupQuarantine(int count);

  /// No description provided for @chatStorageStartupInitialHint.
  ///
  /// In en, this message translates to:
  /// **'Large histories may take a moment. Keep OmniChat open until this finishes.'**
  String get chatStorageStartupInitialHint;

  /// No description provided for @chatStorageStartupFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat storage did not start'**
  String get chatStorageStartupFailedTitle;

  /// No description provided for @chatStorageStartupFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing was deleted. Retry, or copy the diagnostics for troubleshooting.'**
  String get chatStorageStartupFailedBody;

  /// No description provided for @chatStorageStartupRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get chatStorageStartupRetry;

  /// No description provided for @chatStorageStartupCopyDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Copy diagnostics'**
  String get chatStorageStartupCopyDiagnostics;

  /// No description provided for @chatStorageStartupDiagnosticsCopied.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics copied.'**
  String get chatStorageStartupDiagnosticsCopied;

  /// No description provided for @storageSpaceTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get storageSpaceTotalLabel;

  /// No description provided for @storageSpaceClearableLabel.
  ///
  /// In en, this message translates to:
  /// **'Clearable: {size}'**
  String storageSpaceClearableLabel(String size);

  /// No description provided for @storageSpaceClearableHint.
  ///
  /// In en, this message translates to:
  /// **'Clearable: {size}'**
  String storageSpaceClearableHint(String size);

  /// No description provided for @storageSpaceFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String storageSpaceFilesCount(int count);

  /// No description provided for @storageSpaceSafeToClearHint.
  ///
  /// In en, this message translates to:
  /// **'Safe'**
  String get storageSpaceSafeToClearHint;

  /// No description provided for @storageSpaceNotSafeToClearHint.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get storageSpaceNotSafeToClearHint;

  /// No description provided for @storageSpaceClearAvatarCacheButton.
  ///
  /// In en, this message translates to:
  /// **'Clear avatars'**
  String get storageSpaceClearAvatarCacheButton;

  /// No description provided for @storageSpaceClearCacheButton.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get storageSpaceClearCacheButton;

  /// No description provided for @storageSpaceClearLogsButton.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get storageSpaceClearLogsButton;

  /// No description provided for @storageSpaceBreakdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Breakdown'**
  String get storageSpaceBreakdownTitle;

  /// No description provided for @storageSpaceDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get storageSpaceDeleteConfirmTitle;

  /// No description provided for @storageSpaceDeleteUploadsConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} items?'**
  String storageSpaceDeleteUploadsConfirmMessage(int count);

  /// No description provided for @storageSpaceDeletedUploadsDone.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} items'**
  String storageSpaceDeletedUploadsDone(int count);

  /// No description provided for @storageSpaceNoUploads.
  ///
  /// In en, this message translates to:
  /// **'No uploads'**
  String get storageSpaceNoUploads;

  /// No description provided for @storageSpaceClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get storageSpaceClearSelection;

  /// No description provided for @storageSpaceSelectAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get storageSpaceSelectAll;

  /// No description provided for @storageSpaceSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String storageSpaceSelectedCount(int count);

  /// No description provided for @storageSpaceUploadsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String storageSpaceUploadsCount(int count);

  /// No description provided for @displaySettingsPageThemeSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get displaySettingsPageThemeSettingsTitle;

  /// No description provided for @displaySettingsPageLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get displaySettingsPageLanguageTitle;

  /// No description provided for @displaySettingsPageLanguageChineseLabel.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get displaySettingsPageLanguageChineseLabel;

  /// No description provided for @displaySettingsPageLanguageEnglishLabel.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get displaySettingsPageLanguageEnglishLabel;

  /// No description provided for @displaySettingsPageChatItemDisplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat View'**
  String get displaySettingsPageChatItemDisplayTitle;

  /// No description provided for @displaySettingsPageRenderingSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Rendering'**
  String get displaySettingsPageRenderingSettingsTitle;

  /// No description provided for @displaySettingsPageBehaviorStartupTitle.
  ///
  /// In en, this message translates to:
  /// **'Behavior'**
  String get displaySettingsPageBehaviorStartupTitle;

  /// No description provided for @displaySettingsPageHapticsSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get displaySettingsPageHapticsSettingsTitle;

  /// No description provided for @displaySettingsPageAndroidBackgroundChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get displaySettingsPageAndroidBackgroundChatTitle;

  /// No description provided for @androidBackgroundStatusOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get androidBackgroundStatusOff;

  /// No description provided for @androidBackgroundStatusOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get androidBackgroundStatusOn;

  /// No description provided for @androidBackgroundStatusOther.
  ///
  /// In en, this message translates to:
  /// **'Notify'**
  String get androidBackgroundStatusOther;

  /// No description provided for @displaySettingsPageChatMessageBackgroundTitle.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get displaySettingsPageChatMessageBackgroundTitle;

  /// No description provided for @displaySettingsPageChatMessageBackgroundFrosted.
  ///
  /// In en, this message translates to:
  /// **'Frosted'**
  String get displaySettingsPageChatMessageBackgroundFrosted;

  /// No description provided for @displaySettingsPageChatMessageBackgroundSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get displaySettingsPageChatMessageBackgroundSolid;

  /// No description provided for @displaySettingsPageChatMessageBackgroundDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get displaySettingsPageChatMessageBackgroundDefault;

  /// No description provided for @displaySettingsPageAppFontTitle.
  ///
  /// In en, this message translates to:
  /// **'App Font'**
  String get displaySettingsPageAppFontTitle;

  /// No description provided for @displaySettingsPageFontLocalFileLabel.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get displaySettingsPageFontLocalFileLabel;

  /// No description provided for @desktopFontFamilySystemDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get desktopFontFamilySystemDefault;

  /// No description provided for @displaySettingsPageCodeFontTitle.
  ///
  /// In en, this message translates to:
  /// **'Code Font'**
  String get displaySettingsPageCodeFontTitle;

  /// No description provided for @desktopFontFamilyMonospaceDefault.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get desktopFontFamilyMonospaceDefault;

  /// No description provided for @displaySettingsPageChatFontSizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Font Size'**
  String get displaySettingsPageChatFontSizeTitle;

  /// No description provided for @displaySettingsPageAutoScrollIdleTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto Scroll'**
  String get displaySettingsPageAutoScrollIdleTitle;

  /// No description provided for @displaySettingsPageAutoScrollDisabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get displaySettingsPageAutoScrollDisabledLabel;

  /// No description provided for @displaySettingsPageChatBackgroundMaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Mask'**
  String get displaySettingsPageChatBackgroundMaskTitle;

  /// No description provided for @fontPickerChooseLocalFile.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get fontPickerChooseLocalFile;

  /// No description provided for @fontPickerGetFromGoogleFonts.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get fontPickerGetFromGoogleFonts;

  /// No description provided for @displaySettingsPageFontResetLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get displaySettingsPageFontResetLabel;

  /// No description provided for @androidBackgroundOptionOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get androidBackgroundOptionOn;

  /// No description provided for @androidBackgroundOptionOnNotify.
  ///
  /// In en, this message translates to:
  /// **'Notify'**
  String get androidBackgroundOptionOnNotify;

  /// No description provided for @androidBackgroundOptionOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get androidBackgroundOptionOff;

  /// No description provided for @displaySettingsPageChatFontSampleText.
  ///
  /// In en, this message translates to:
  /// **'Sample'**
  String get displaySettingsPageChatFontSampleText;

  /// No description provided for @displaySettingsPageAutoScrollEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto Scroll'**
  String get displaySettingsPageAutoScrollEnableTitle;

  /// No description provided for @displaySettingsPageAutoScrollIdleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Delay'**
  String get displaySettingsPageAutoScrollIdleSubtitle;

  /// No description provided for @displaySettingsPageShowUserAvatarTitle.
  ///
  /// In en, this message translates to:
  /// **'User Avatar'**
  String get displaySettingsPageShowUserAvatarTitle;

  /// No description provided for @displaySettingsPageShowUserNameTimestampTitle.
  ///
  /// In en, this message translates to:
  /// **'User Name'**
  String get displaySettingsPageShowUserNameTimestampTitle;

  /// No description provided for @displaySettingsPageShowUserMessageActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get displaySettingsPageShowUserMessageActionsTitle;

  /// No description provided for @displaySettingsPageChatModelIconTitle.
  ///
  /// In en, this message translates to:
  /// **'Model Icon'**
  String get displaySettingsPageChatModelIconTitle;

  /// No description provided for @displaySettingsPageShowModelNameTimestampTitle.
  ///
  /// In en, this message translates to:
  /// **'Model Name'**
  String get displaySettingsPageShowModelNameTimestampTitle;

  /// No description provided for @displaySettingsPageShowTokenStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get displaySettingsPageShowTokenStatsTitle;

  /// No description provided for @displaySettingsPageEnableDollarLatexTitle.
  ///
  /// In en, this message translates to:
  /// **'Latex'**
  String get displaySettingsPageEnableDollarLatexTitle;

  /// No description provided for @displaySettingsPageEnableMathTitle.
  ///
  /// In en, this message translates to:
  /// **'Math'**
  String get displaySettingsPageEnableMathTitle;

  /// No description provided for @displaySettingsPageEnableUserMarkdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Markdown'**
  String get displaySettingsPageEnableUserMarkdownTitle;

  /// No description provided for @displaySettingsPageEnableReasoningMarkdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get displaySettingsPageEnableReasoningMarkdownTitle;

  /// No description provided for @displaySettingsPageAutoCollapseCodeBlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Collapse Code'**
  String get displaySettingsPageAutoCollapseCodeBlockTitle;

  /// No description provided for @displaySettingsPageLongImageTilingTitle.
  ///
  /// In en, this message translates to:
  /// **'Tiled Long-Image Export'**
  String get displaySettingsPageLongImageTilingTitle;

  /// No description provided for @displaySettingsPageMobileCodeBlockWrapTitle.
  ///
  /// In en, this message translates to:
  /// **'Wrap'**
  String get displaySettingsPageMobileCodeBlockWrapTitle;

  /// No description provided for @displaySettingsPageAutoCollapseCodeBlockLinesTitle.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get displaySettingsPageAutoCollapseCodeBlockLinesTitle;

  /// No description provided for @displaySettingsPageAutoCollapseCodeBlockLinesUnit.
  ///
  /// In en, this message translates to:
  /// **'lines'**
  String get displaySettingsPageAutoCollapseCodeBlockLinesUnit;

  /// No description provided for @displaySettingsPageShowThinkingCardsTitle.
  ///
  /// In en, this message translates to:
  /// **'Show Thinking Cards'**
  String get displaySettingsPageShowThinkingCardsTitle;

  /// No description provided for @displaySettingsPageShowThinkingCardsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When off, thinking-process cards are hidden in chat.'**
  String get displaySettingsPageShowThinkingCardsSubtitle;

  /// No description provided for @displaySettingsPageShowToolCardsTitle.
  ///
  /// In en, this message translates to:
  /// **'Show Tool Cards'**
  String get displaySettingsPageShowToolCardsTitle;

  /// No description provided for @displaySettingsPageShowToolCardsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When off, tool-use cards are hidden in chat.'**
  String get displaySettingsPageShowToolCardsSubtitle;

  /// No description provided for @displaySettingsPageAutoCollapseThinkingTitle.
  ///
  /// In en, this message translates to:
  /// **'Collapse Thinking'**
  String get displaySettingsPageAutoCollapseThinkingTitle;

  /// No description provided for @displaySettingsPageReplayToolResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Replay Tool Results'**
  String get displaySettingsPageReplayToolResultsTitle;

  /// No description provided for @displaySettingsPageSendToolImagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Send Tool Images'**
  String get displaySettingsPageSendToolImagesTitle;

  /// No description provided for @displaySettingsPageAnswerReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Self-Review'**
  String get displaySettingsPageAnswerReviewTitle;

  /// No description provided for @displaySettingsPageAnswerReviewDescription.
  ///
  /// In en, this message translates to:
  /// **'Self-review and revise before the final answer is sent'**
  String get displaySettingsPageAnswerReviewDescription;

  /// No description provided for @displaySettingsPageAnswerReviewOptionOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get displaySettingsPageAnswerReviewOptionOff;

  /// No description provided for @displaySettingsPageAnswerReviewOptionSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart'**
  String get displaySettingsPageAnswerReviewOptionSmart;

  /// No description provided for @displaySettingsPageAnswerReviewOptionAlways.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get displaySettingsPageAnswerReviewOptionAlways;

  /// No description provided for @displaySettingsPageAnswerReviewSmartHint.
  ///
  /// In en, this message translates to:
  /// **'Only when tool results, long answers, code, numbers, or URLs are present'**
  String get displaySettingsPageAnswerReviewSmartHint;

  /// No description provided for @displaySettingsPageAnswerReviewCostHint.
  ///
  /// In en, this message translates to:
  /// **'Self-review adds one model request and may increase latency and token cost'**
  String get displaySettingsPageAnswerReviewCostHint;

  /// No description provided for @chatAnswerReviewInProgress.
  ///
  /// In en, this message translates to:
  /// **'Self-reviewing answer…'**
  String get chatAnswerReviewInProgress;

  /// No description provided for @chatAnswerReviewRevising.
  ///
  /// In en, this message translates to:
  /// **'Revising answer…'**
  String get chatAnswerReviewRevising;

  /// No description provided for @chatAnswerReviewFailedOpen.
  ///
  /// In en, this message translates to:
  /// **'Self-review unavailable; original answer kept'**
  String get chatAnswerReviewFailedOpen;

  /// No description provided for @chatAnswerReviewCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Self-Review'**
  String get chatAnswerReviewCardTitle;

  /// No description provided for @chatAnswerReviewStatusReviewing.
  ///
  /// In en, this message translates to:
  /// **'Self-reviewing'**
  String get chatAnswerReviewStatusReviewing;

  /// No description provided for @chatAnswerReviewStatusPassed.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get chatAnswerReviewStatusPassed;

  /// No description provided for @chatAnswerReviewStatusRevising.
  ///
  /// In en, this message translates to:
  /// **'Revising'**
  String get chatAnswerReviewStatusRevising;

  /// No description provided for @chatAnswerReviewStatusRevised.
  ///
  /// In en, this message translates to:
  /// **'Revised'**
  String get chatAnswerReviewStatusRevised;

  /// No description provided for @chatAnswerReviewStatusFailedOpen.
  ///
  /// In en, this message translates to:
  /// **'Self-review unavailable'**
  String get chatAnswerReviewStatusFailedOpen;

  /// No description provided for @chatAnswerReviewStatusRevisionFailed.
  ///
  /// In en, this message translates to:
  /// **'Revision failed'**
  String get chatAnswerReviewStatusRevisionFailed;

  /// No description provided for @chatAnswerReviewStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get chatAnswerReviewStatusCancelled;

  /// No description provided for @chatAnswerReviewStatusInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Interrupted'**
  String get chatAnswerReviewStatusInterrupted;

  /// No description provided for @chatAnswerReviewIssueCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 issue} other{{count} issues}}'**
  String chatAnswerReviewIssueCount(int count);

  /// No description provided for @chatAnswerReviewDraftTitle.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get chatAnswerReviewDraftTitle;

  /// No description provided for @chatAnswerReviewDraftChars.
  ///
  /// In en, this message translates to:
  /// **'{count} chars'**
  String chatAnswerReviewDraftChars(int count);

  /// No description provided for @chatAnswerReviewDraftTruncated.
  ///
  /// In en, this message translates to:
  /// **'Draft was too long and is truncated.'**
  String get chatAnswerReviewDraftTruncated;

  /// No description provided for @chatAnswerReviewShowDraft.
  ///
  /// In en, this message translates to:
  /// **'Show full draft'**
  String get chatAnswerReviewShowDraft;

  /// No description provided for @chatAnswerReviewHideDraft.
  ///
  /// In en, this message translates to:
  /// **'Collapse draft'**
  String get chatAnswerReviewHideDraft;

  /// No description provided for @chatAnswerReviewIssuesTitle.
  ///
  /// In en, this message translates to:
  /// **'Self-review findings'**
  String get chatAnswerReviewIssuesTitle;

  /// No description provided for @chatAnswerReviewNoIssues.
  ///
  /// In en, this message translates to:
  /// **'No blocking issues found.'**
  String get chatAnswerReviewNoIssues;

  /// No description provided for @chatAnswerReviewSeverityBlocker.
  ///
  /// In en, this message translates to:
  /// **'Blocker'**
  String get chatAnswerReviewSeverityBlocker;

  /// No description provided for @chatAnswerReviewSeverityMajor.
  ///
  /// In en, this message translates to:
  /// **'Major'**
  String get chatAnswerReviewSeverityMajor;

  /// No description provided for @chatAnswerReviewSeverityMinor.
  ///
  /// In en, this message translates to:
  /// **'Minor'**
  String get chatAnswerReviewSeverityMinor;

  /// No description provided for @chatAnswerReviewLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get chatAnswerReviewLocation;

  /// No description provided for @chatAnswerReviewProblem.
  ///
  /// In en, this message translates to:
  /// **'Problem'**
  String get chatAnswerReviewProblem;

  /// No description provided for @chatAnswerReviewFix.
  ///
  /// In en, this message translates to:
  /// **'Suggested fix'**
  String get chatAnswerReviewFix;

  /// No description provided for @chatAnswerReviewDiffTitle.
  ///
  /// In en, this message translates to:
  /// **'Revision diff'**
  String get chatAnswerReviewDiffTitle;

  /// No description provided for @chatAnswerReviewDiffSummary.
  ///
  /// In en, this message translates to:
  /// **'+{added} / −{removed}'**
  String chatAnswerReviewDiffSummary(int added, int removed);

  /// No description provided for @chatAnswerReviewDiffNone.
  ///
  /// In en, this message translates to:
  /// **'The revised answer is identical to the draft.'**
  String get chatAnswerReviewDiffNone;

  /// No description provided for @chatAnswerReviewShowDiff.
  ///
  /// In en, this message translates to:
  /// **'Show diff'**
  String get chatAnswerReviewShowDiff;

  /// No description provided for @chatAnswerReviewHideDiff.
  ///
  /// In en, this message translates to:
  /// **'Hide diff'**
  String get chatAnswerReviewHideDiff;

  /// No description provided for @chatAnswerReviewReviewTime.
  ///
  /// In en, this message translates to:
  /// **'Self-review {ms} ms'**
  String chatAnswerReviewReviewTime(int ms);

  /// No description provided for @chatAnswerReviewRevisionTime.
  ///
  /// In en, this message translates to:
  /// **'Revision {ms} ms'**
  String chatAnswerReviewRevisionTime(int ms);

  /// No description provided for @chatAnswerReviewTokens.
  ///
  /// In en, this message translates to:
  /// **'{tokens} tokens'**
  String chatAnswerReviewTokens(int tokens);

  /// No description provided for @chatAnswerReviewFailTimeout.
  ///
  /// In en, this message translates to:
  /// **'Timed out'**
  String get chatAnswerReviewFailTimeout;

  /// No description provided for @chatAnswerReviewFailError.
  ///
  /// In en, this message translates to:
  /// **'Request failed'**
  String get chatAnswerReviewFailError;

  /// No description provided for @chatAnswerReviewFailEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty response'**
  String get chatAnswerReviewFailEmpty;

  /// No description provided for @chatAnswerReviewFailMalformed.
  ///
  /// In en, this message translates to:
  /// **'Could not parse the self-review verdict'**
  String get chatAnswerReviewFailMalformed;

  /// No description provided for @chatAnswerReviewFailRevisionFailed.
  ///
  /// In en, this message translates to:
  /// **'The revision failed; original answer kept'**
  String get chatAnswerReviewFailRevisionFailed;

  /// No description provided for @chatAnswerReviewFailRevisionToolCall.
  ///
  /// In en, this message translates to:
  /// **'The revision emitted an unparseable tool call; original answer kept'**
  String get chatAnswerReviewFailRevisionToolCall;

  /// No description provided for @chatAnswerReviewFailRevisionPaused.
  ///
  /// In en, this message translates to:
  /// **'The revision needs tool approval; original answer kept'**
  String get chatAnswerReviewFailRevisionPaused;

  /// No description provided for @chatAnswerReviewFailRevisionPatchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not apply localized edits cleanly; original answer kept'**
  String get chatAnswerReviewFailRevisionPatchFailed;

  /// No description provided for @chatAnswerReviewFailCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by you'**
  String get chatAnswerReviewFailCancelled;

  /// No description provided for @chatAnswerReviewFailInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Interrupted before completion'**
  String get chatAnswerReviewFailInterrupted;

  /// No description provided for @chatAnswerReviewReviewingHint.
  ///
  /// In en, this message translates to:
  /// **'Reviewing the draft answer.'**
  String get chatAnswerReviewReviewingHint;

  /// No description provided for @chatAnswerReviewGroupSummary.
  ///
  /// In en, this message translates to:
  /// **'{status} · {count} issues'**
  String chatAnswerReviewGroupSummary(String status, int count);

  /// No description provided for @displaySettingsPageShowUpdatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get displaySettingsPageShowUpdatesTitle;

  /// No description provided for @displaySettingsPageMessageNavButtonsTitle.
  ///
  /// In en, this message translates to:
  /// **'Nav'**
  String get displaySettingsPageMessageNavButtonsTitle;

  /// No description provided for @displaySettingsPageShowChatListDateTitle.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get displaySettingsPageShowChatListDateTitle;

  /// No description provided for @displaySettingsPageKeepSidebarOpenOnAssistantTapTitle.
  ///
  /// In en, this message translates to:
  /// **'Pin Sidebar'**
  String get displaySettingsPageKeepSidebarOpenOnAssistantTapTitle;

  /// No description provided for @displaySettingsPageKeepSidebarOpenOnTopicTapTitle.
  ///
  /// In en, this message translates to:
  /// **'Pin Topics'**
  String get displaySettingsPageKeepSidebarOpenOnTopicTapTitle;

  /// No description provided for @displaySettingsPageKeepAssistantListExpandedOnSidebarCloseTitle.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get displaySettingsPageKeepAssistantListExpandedOnSidebarCloseTitle;

  /// No description provided for @displaySettingsPageNewChatOnAssistantSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto New Chat'**
  String get displaySettingsPageNewChatOnAssistantSwitchTitle;

  /// No description provided for @displaySettingsPageNewChatAfterDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto New Chat'**
  String get displaySettingsPageNewChatAfterDeleteTitle;

  /// No description provided for @displaySettingsPageNewChatOnLaunchTitle.
  ///
  /// In en, this message translates to:
  /// **'New Chat on Launch'**
  String get displaySettingsPageNewChatOnLaunchTitle;

  /// No description provided for @displaySettingsPageHapticsGlobalTitle.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get displaySettingsPageHapticsGlobalTitle;

  /// No description provided for @displaySettingsPageHapticsIosSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get displaySettingsPageHapticsIosSwitchTitle;

  /// No description provided for @displaySettingsPageHapticsOnSidebarTitle.
  ///
  /// In en, this message translates to:
  /// **'Sidebar'**
  String get displaySettingsPageHapticsOnSidebarTitle;

  /// No description provided for @displaySettingsPageHapticsOnListItemTapTitle.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get displaySettingsPageHapticsOnListItemTapTitle;

  /// No description provided for @displaySettingsPageHapticsOnCardTapTitle.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get displaySettingsPageHapticsOnCardTapTitle;

  /// No description provided for @displaySettingsPageHapticsOnGenerateTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get displaySettingsPageHapticsOnGenerateTitle;

  /// No description provided for @displaySettingsPageKeepScreenOnDuringGenerationTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on during generation'**
  String get displaySettingsPageKeepScreenOnDuringGenerationTitle;

  /// No description provided for @displaySettingsPageKeepScreenOnDuringGenerationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prevent the lock screen from interrupting long mobile replies.'**
  String get displaySettingsPageKeepScreenOnDuringGenerationSubtitle;

  /// No description provided for @displaySettingsPageLongPasteAsFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste long text as file'**
  String get displaySettingsPageLongPasteAsFileTitle;

  /// No description provided for @displaySettingsPageLongPasteAsFileThresholdTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversion threshold'**
  String get displaySettingsPageLongPasteAsFileThresholdTitle;

  /// No description provided for @displaySettingsPageLongPasteAsFileThresholdUnit.
  ///
  /// In en, this message translates to:
  /// **'characters'**
  String get displaySettingsPageLongPasteAsFileThresholdUnit;

  /// No description provided for @assistantSettingsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get assistantSettingsPageTitle;

  /// No description provided for @assistantSettingsCopyButton.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get assistantSettingsCopyButton;

  /// No description provided for @assistantSettingsDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get assistantSettingsDeleteButton;

  /// No description provided for @ttsServicesPageBackButton.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get ttsServicesPageBackButton;

  /// No description provided for @ttsServicesPageTitle.
  ///
  /// In en, this message translates to:
  /// **'TTS'**
  String get ttsServicesPageTitle;

  /// No description provided for @ttsServicesPageSettingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get ttsServicesPageSettingsTooltip;

  /// No description provided for @ttsSettingsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Settings'**
  String get ttsSettingsPageTitle;

  /// No description provided for @ttsSettingsPlaybackSection.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get ttsSettingsPlaybackSection;

  /// No description provided for @ttsSettingsAutoPlayTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-play assistant replies'**
  String get ttsSettingsAutoPlayTitle;

  /// No description provided for @ttsSettingsAutoPlayDescription.
  ///
  /// In en, this message translates to:
  /// **'Automatically speak when AI finishes responding'**
  String get ttsSettingsAutoPlayDescription;

  /// No description provided for @ttsSettingsTextSelectionSection.
  ///
  /// In en, this message translates to:
  /// **'Content Filter'**
  String get ttsSettingsTextSelectionSection;

  /// No description provided for @ttsSettingsTextSelectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Speech Content'**
  String get ttsSettingsTextSelectionTitle;

  /// No description provided for @ttsSettingsTextSelectionFullText.
  ///
  /// In en, this message translates to:
  /// **'Full text'**
  String get ttsSettingsTextSelectionFullText;

  /// No description provided for @ttsSettingsTextSelectionOutsideParentheses.
  ///
  /// In en, this message translates to:
  /// **'Text outside brackets'**
  String get ttsSettingsTextSelectionOutsideParentheses;

  /// No description provided for @ttsFloatingPlayerLabel.
  ///
  /// In en, this message translates to:
  /// **'TTS player'**
  String get ttsFloatingPlayerLabel;

  /// No description provided for @ttsFloatingPauseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get ttsFloatingPauseTooltip;

  /// No description provided for @ttsFloatingResumeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get ttsFloatingResumeTooltip;

  /// No description provided for @ttsFloatingReplayTooltip.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get ttsFloatingReplayTooltip;

  /// No description provided for @ttsFloatingRewind15Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Back 15 seconds'**
  String get ttsFloatingRewind15Tooltip;

  /// No description provided for @ttsFloatingForward15Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Forward 15 seconds'**
  String get ttsFloatingForward15Tooltip;

  /// No description provided for @ttsFloatingSpeedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get ttsFloatingSpeedTooltip;

  /// No description provided for @ttsFloatingCloseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Close player'**
  String get ttsFloatingCloseTooltip;

  /// No description provided for @ttsFloatingExpandTooltip.
  ///
  /// In en, this message translates to:
  /// **'Expand playback controls'**
  String get ttsFloatingExpandTooltip;

  /// No description provided for @ttsFloatingCollapseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Collapse playback controls'**
  String get ttsFloatingCollapseTooltip;

  /// No description provided for @ttsServicesFieldLanguageTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Language Type'**
  String get ttsServicesFieldLanguageTypeLabel;

  /// No description provided for @ttsServicesFieldLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get ttsServicesFieldLanguageLabel;

  /// No description provided for @ttsServicesPageAddTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get ttsServicesPageAddTooltip;

  /// No description provided for @ttsServicesPageSystemTtsTitle.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get ttsServicesPageSystemTtsTitle;

  /// No description provided for @ttsServicesPageSystemTtsAvailableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get ttsServicesPageSystemTtsAvailableSubtitle;

  /// No description provided for @ttsServicesPageSystemTtsUnavailableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String ttsServicesPageSystemTtsUnavailableSubtitle(String error);

  /// No description provided for @ttsServicesPageSystemTtsUnavailableNotInitialized.
  ///
  /// In en, this message translates to:
  /// **'Not init'**
  String get ttsServicesPageSystemTtsUnavailableNotInitialized;

  /// No description provided for @ttsServicesPageTestSpeechText.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get ttsServicesPageTestSpeechText;

  /// No description provided for @ttsServicesPageSystemTtsSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get ttsServicesPageSystemTtsSettingsTitle;

  /// No description provided for @ttsServicesPageEngineLabel.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get ttsServicesPageEngineLabel;

  /// No description provided for @ttsServicesPageAutoLabel.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get ttsServicesPageAutoLabel;

  /// No description provided for @ttsServicesPageLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Lang'**
  String get ttsServicesPageLanguageLabel;

  /// No description provided for @ttsServicesPageSpeechRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get ttsServicesPageSpeechRateLabel;

  /// No description provided for @ttsServicesPagePitchLabel.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get ttsServicesPagePitchLabel;

  /// No description provided for @ttsServicesPageDoneButton.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get ttsServicesPageDoneButton;

  /// No description provided for @ttsServicesPageSettingsSavedMessage.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get ttsServicesPageSettingsSavedMessage;

  /// No description provided for @ttsServicesViewDetailsButton.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get ttsServicesViewDetailsButton;

  /// No description provided for @ttsServicesDialogErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get ttsServicesDialogErrorTitle;

  /// No description provided for @ttsServicesCloseButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get ttsServicesCloseButton;

  /// No description provided for @ttsServicesDialogAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get ttsServicesDialogAddTitle;

  /// No description provided for @ttsServicesDialogEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get ttsServicesDialogEditTitle;

  /// No description provided for @ttsServicesDialogProviderType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get ttsServicesDialogProviderType;

  /// No description provided for @ttsServicesFieldNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get ttsServicesFieldNameLabel;

  /// No description provided for @ttsServicesFieldApiKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get ttsServicesFieldApiKeyLabel;

  /// No description provided for @ttsServicesFieldBaseUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get ttsServicesFieldBaseUrlLabel;

  /// No description provided for @ttsServicesFieldModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get ttsServicesFieldModelLabel;

  /// No description provided for @ttsServicesFieldEmotionLabel.
  ///
  /// In en, this message translates to:
  /// **'Emotion'**
  String get ttsServicesFieldEmotionLabel;

  /// No description provided for @ttsServicesFieldSpeedLabel.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get ttsServicesFieldSpeedLabel;

  /// No description provided for @ttsServicesFieldVoiceLabel.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get ttsServicesFieldVoiceLabel;

  /// No description provided for @ttsServicesDeepSeekHint.
  ///
  /// In en, this message translates to:
  /// **'DeepSeek TTS uses /v1/tools/tts and returns 24 kHz PCM. Voices: stella (female) or tide (male).'**
  String get ttsServicesDeepSeekHint;

  /// No description provided for @ttsServicesVolcengineHint.
  ///
  /// In en, this message translates to:
  /// **'Doubao 3.0 and 2.0 use different hosts and voices. Change the base URL only when using a proxy.'**
  String get ttsServicesVolcengineHint;

  /// No description provided for @ttsServicesInvalidConfig.
  ///
  /// In en, this message translates to:
  /// **'Check the API key, base URL and voice, then try again.'**
  String get ttsServicesInvalidConfig;

  /// No description provided for @ttsServicesFieldVoiceIdLabel.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get ttsServicesFieldVoiceIdLabel;

  /// No description provided for @sttServicesPageBackButton.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get sttServicesPageBackButton;

  /// No description provided for @sttServicesPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Speech Recognition'**
  String get sttServicesPageTitle;

  /// No description provided for @sttServicesDialogAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Speech Recognition Service'**
  String get sttServicesDialogAddTitle;

  /// No description provided for @sttServicesDialogEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Speech Recognition Service'**
  String get sttServicesDialogEditTitle;

  /// No description provided for @sttServicesDialogCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sttServicesDialogCancelButton;

  /// No description provided for @sttServicesDialogAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get sttServicesDialogAddButton;

  /// No description provided for @sttServicesDialogSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get sttServicesDialogSaveButton;

  /// No description provided for @sttServicesDialogProviderType.
  ///
  /// In en, this message translates to:
  /// **'Service Type'**
  String get sttServicesDialogProviderType;

  /// No description provided for @sttServicesFieldNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sttServicesFieldNameLabel;

  /// No description provided for @sttServicesFieldApiKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get sttServicesFieldApiKeyLabel;

  /// No description provided for @sttServicesFieldBaseUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get sttServicesFieldBaseUrlLabel;

  /// No description provided for @sttServicesFieldModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get sttServicesFieldModelLabel;

  /// No description provided for @sttServicesPageSystemSttTitle.
  ///
  /// In en, this message translates to:
  /// **'System STT'**
  String get sttServicesPageSystemSttTitle;

  /// No description provided for @sttServicesPageSystemSttConfigureTooltip.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get sttServicesPageSystemSttConfigureTooltip;

  /// No description provided for @sttServicesPageNoNetworkServices.
  ///
  /// In en, this message translates to:
  /// **'Third-party speech recognition is not available yet'**
  String get sttServicesPageNoNetworkServices;

  /// No description provided for @sttServicesPageNotImplementedBadge.
  ///
  /// In en, this message translates to:
  /// **'Transcription not yet supported'**
  String get sttServicesPageNotImplementedBadge;

  /// No description provided for @sttServicesPageAddServiceTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add service'**
  String get sttServicesPageAddServiceTooltip;

  /// No description provided for @sttServicesFieldLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get sttServicesFieldLanguageLabel;

  /// No description provided for @sttServicesFieldLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. zh-TW, en, or auto'**
  String get sttServicesFieldLanguageHint;

  /// No description provided for @sttServicesFieldWorkspaceIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Workspace ID'**
  String get sttServicesFieldWorkspaceIdLabel;

  /// No description provided for @sttServicesFieldRegionLabel.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get sttServicesFieldRegionLabel;

  /// No description provided for @sttServicesFieldEndpointAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get sttServicesFieldEndpointAuto;

  /// No description provided for @sttServicesEndpointInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http(s) URL.'**
  String get sttServicesEndpointInvalid;

  /// No description provided for @sttServicesModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Recognition mode'**
  String get sttServicesModeLabel;

  /// No description provided for @sttServicesModeRealtime.
  ///
  /// In en, this message translates to:
  /// **'Real-time'**
  String get sttServicesModeRealtime;

  /// No description provided for @sttServicesModeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded audio'**
  String get sttServicesModeRecorded;

  /// No description provided for @sttServicesWorkspaceIdHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. token-plan'**
  String get sttServicesWorkspaceIdHint;

  /// No description provided for @sttServicesWorkspaceIdInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a workspace ID, not a URL.'**
  String get sttServicesWorkspaceIdInvalid;

  /// No description provided for @sttServicesQwenTokenPlanHint.
  ///
  /// In en, this message translates to:
  /// **'For Token Plan, choose Recorded audio, enter token-plan as the Workspace ID, and select the region for your key.'**
  String get sttServicesQwenTokenPlanHint;

  /// No description provided for @sttServicesDeepSeekHint.
  ///
  /// In en, this message translates to:
  /// **'DeepSeek ASR uploads one WAV of up to 120 seconds to /v1/tools/asr. Model and language are detected automatically.'**
  String get sttServicesDeepSeekHint;

  /// No description provided for @sttServicesRealtimeUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription is not supported yet.'**
  String get sttServicesRealtimeUnsupported;

  /// No description provided for @sttServicesTranscribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing…'**
  String get sttServicesTranscribing;

  /// No description provided for @sttServicesTranscriptionFailed.
  ///
  /// In en, this message translates to:
  /// **'Transcription failed: {error}'**
  String sttServicesTranscriptionFailed(String error);

  /// No description provided for @sttServicesNoSpeechDetected.
  ///
  /// In en, this message translates to:
  /// **'No speech was detected.'**
  String get sttServicesNoSpeechDetected;

  /// No description provided for @sttServicesMicrophonePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission was not granted.'**
  String get sttServicesMicrophonePermissionDenied;

  /// No description provided for @sttSystemProviderName.
  ///
  /// In en, this message translates to:
  /// **'System STT'**
  String get sttSystemProviderName;

  /// No description provided for @sttLanguageSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Speech Recognition Language'**
  String get sttLanguageSettingsTitle;

  /// No description provided for @sttLanguageAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (follow app language)'**
  String get sttLanguageAuto;

  /// No description provided for @sttLanguageNoLocalesMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch the system language list; using Auto'**
  String get sttLanguageNoLocalesMessage;

  /// No description provided for @backupPageImportFromCherryStudio.
  ///
  /// In en, this message translates to:
  /// **'Cherry'**
  String get backupPageImportFromCherryStudio;

  /// No description provided for @backupPageCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get backupPageCancel;

  /// No description provided for @backupPageOK.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get backupPageOK;

  /// No description provided for @backupPageSelectImportMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get backupPageSelectImportMode;

  /// No description provided for @backupPageOverwriteMode.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get backupPageOverwriteMode;

  /// No description provided for @backupPageOverwriteModeDescription.
  ///
  /// In en, this message translates to:
  /// **'Clear local'**
  String get backupPageOverwriteModeDescription;

  /// No description provided for @backupPageMergeMode.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get backupPageMergeMode;

  /// No description provided for @backupPageMergeModeDescription.
  ///
  /// In en, this message translates to:
  /// **'Smart merge'**
  String get backupPageMergeModeDescription;

  /// No description provided for @backupPageExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting'**
  String get backupPageExporting;

  /// No description provided for @backupPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupPageTitle;

  /// No description provided for @backupPageBackupManagement.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get backupPageBackupManagement;

  /// No description provided for @backupPageChatsLabel.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get backupPageChatsLabel;

  /// No description provided for @backupPageFilesLabel.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get backupPageFilesLabel;

  /// No description provided for @backupPageEncryptSettingsLabel.
  ///
  /// In en, this message translates to:
  /// **'Encrypt backup settings'**
  String get backupPageEncryptSettingsLabel;

  /// No description provided for @backupPageEncryptSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'Encrypts only the settings file in a backup (API keys, credentials). Chats and attachments are not encrypted; a password is required for every backup.'**
  String get backupPageEncryptSettingsHint;

  /// No description provided for @backupPageWebDavBackup.
  ///
  /// In en, this message translates to:
  /// **'WebDAV'**
  String get backupPageWebDavBackup;

  /// No description provided for @backupPageWebDavServerSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get backupPageWebDavServerSettings;

  /// No description provided for @backupPageTestConnection.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get backupPageTestConnection;

  /// No description provided for @backupPageTestDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get backupPageTestDone;

  /// No description provided for @backupPageRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get backupPageRestore;

  /// No description provided for @backupPageRestartRequired.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get backupPageRestartRequired;

  /// No description provided for @backupPageRestartContent.
  ///
  /// In en, this message translates to:
  /// **'Restart app'**
  String get backupPageRestartContent;

  /// No description provided for @backupPageBackupNow.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupPageBackupNow;

  /// No description provided for @backupPageEncryptionTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup encryption'**
  String get backupPageEncryptionTitle;

  /// No description provided for @backupPageEncryptionPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get backupPageEncryptionPassword;

  /// No description provided for @backupPageEncryptionPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Optional: encrypt the settings in this backup with AES-GCM'**
  String get backupPageEncryptionPasswordHint;

  /// No description provided for @backupPageEncryptionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get backupPageEncryptionConfirm;

  /// No description provided for @backupPageEncryptionMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get backupPageEncryptionMismatch;

  /// No description provided for @backupPageEncryptionTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get backupPageEncryptionTooShort;

  /// No description provided for @backupPageEncryptionWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password or corrupted backup'**
  String get backupPageEncryptionWrongPassword;

  /// No description provided for @backupPageEncryptionRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup'**
  String get backupPageEncryptionRequiredTitle;

  /// No description provided for @backupPageEncryptionRequiredHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the backup password to restore'**
  String get backupPageEncryptionRequiredHint;

  /// No description provided for @backupPageEncryptionInvalidBackup.
  ///
  /// In en, this message translates to:
  /// **'This backup\'s encrypted settings are damaged or unsupported'**
  String get backupPageEncryptionInvalidBackup;

  /// No description provided for @backupPageBackupUploadedEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Backup uploaded (settings encrypted)'**
  String get backupPageBackupUploadedEncrypted;

  /// No description provided for @backupPageBackupUploadedPlain.
  ///
  /// In en, this message translates to:
  /// **'Backup uploaded (settings NOT encrypted)'**
  String get backupPageBackupUploadedPlain;

  /// No description provided for @backupPageBackupUploadedToPathEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Backup uploaded to {path} (settings encrypted)'**
  String backupPageBackupUploadedToPathEncrypted(String path);

  /// No description provided for @backupPageBackupUploadedToPathPlain.
  ///
  /// In en, this message translates to:
  /// **'Backup uploaded to {path} (settings NOT encrypted)'**
  String backupPageBackupUploadedToPathPlain(String path);

  /// No description provided for @backupPageBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {detail}'**
  String backupPageBackupFailed(String detail);

  /// No description provided for @backupPageExportSavedEncrypted.
  ///
  /// In en, this message translates to:
  /// **'File saved (settings encrypted)'**
  String get backupPageExportSavedEncrypted;

  /// No description provided for @backupPageExportSavedPlain.
  ///
  /// In en, this message translates to:
  /// **'File saved (settings NOT encrypted)'**
  String get backupPageExportSavedPlain;

  /// No description provided for @backupPageExportSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save file: {detail}'**
  String backupPageExportSaveFailed(String detail);

  /// No description provided for @backupPageEncryptionPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the backup password'**
  String get backupPageEncryptionPasswordRequired;

  /// No description provided for @backupPageSettingsNotApplied.
  ///
  /// In en, this message translates to:
  /// **'Chat data was restored, but settings were not applied.'**
  String get backupPageSettingsNotApplied;

  /// No description provided for @backupPageLocalBackup.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get backupPageLocalBackup;

  /// No description provided for @backupPageImportBackupFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get backupPageImportBackupFile;

  /// No description provided for @backupPageImportFromChatbox.
  ///
  /// In en, this message translates to:
  /// **'Chatbox'**
  String get backupPageImportFromChatbox;

  /// No description provided for @backupPageRemoteBackups.
  ///
  /// In en, this message translates to:
  /// **'Remote'**
  String get backupPageRemoteBackups;

  /// No description provided for @backupPageNoBackups.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get backupPageNoBackups;

  /// No description provided for @backupPageSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get backupPageSave;

  /// No description provided for @backupPageWebDavServerUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get backupPageWebDavServerUrl;

  /// No description provided for @backupPagePassword.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get backupPagePassword;

  /// No description provided for @backupPagePath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get backupPagePath;

  /// No description provided for @instructionInjectionImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Imported {count}'**
  String instructionInjectionImportSuccess(int count);

  /// No description provided for @instructionInjectionBackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get instructionInjectionBackTooltip;

  /// No description provided for @instructionInjectionImportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get instructionInjectionImportTooltip;

  /// No description provided for @instructionInjectionAddTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get instructionInjectionAddTooltip;

  /// No description provided for @instructionInjectionAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get instructionInjectionAddTitle;

  /// No description provided for @networkProxyEnableLabel.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get networkProxyEnableLabel;

  /// No description provided for @networkProxyType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get networkProxyType;

  /// No description provided for @networkProxyServerHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get networkProxyServerHost;

  /// No description provided for @networkProxyPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get networkProxyPort;

  /// No description provided for @networkProxyUsername.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get networkProxyUsername;

  /// No description provided for @networkProxyOptionalHint.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get networkProxyOptionalHint;

  /// No description provided for @networkProxyPassword.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get networkProxyPassword;

  /// No description provided for @networkProxyPriorityNote.
  ///
  /// In en, this message translates to:
  /// **'Priority note'**
  String get networkProxyPriorityNote;

  /// No description provided for @networkProxyTestHeader.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get networkProxyTestHeader;

  /// No description provided for @networkProxyTestUrlHint.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get networkProxyTestUrlHint;

  /// No description provided for @networkProxyTesting.
  ///
  /// In en, this message translates to:
  /// **'Testing'**
  String get networkProxyTesting;

  /// No description provided for @networkProxyTestButton.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get networkProxyTestButton;

  /// No description provided for @networkProxyTestSuccess.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get networkProxyTestSuccess;

  /// No description provided for @networkProxyTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String networkProxyTestFailed(String error);

  /// No description provided for @networkProxyNoUrl.
  ///
  /// In en, this message translates to:
  /// **'No URL'**
  String get networkProxyNoUrl;

  /// No description provided for @networkProxyTypeHttps.
  ///
  /// In en, this message translates to:
  /// **'HTTPS'**
  String get networkProxyTypeHttps;

  /// No description provided for @networkProxyTypeSocks5.
  ///
  /// In en, this message translates to:
  /// **'SOCKS5'**
  String get networkProxyTypeSocks5;

  /// No description provided for @networkProxyTypeHttp.
  ///
  /// In en, this message translates to:
  /// **'HTTP'**
  String get networkProxyTypeHttp;

  /// No description provided for @assistantEditRegexDescription.
  ///
  /// In en, this message translates to:
  /// **'Regex rules'**
  String get assistantEditRegexDescription;

  /// No description provided for @assistantEditAddRegexButton.
  ///
  /// In en, this message translates to:
  /// **'Add Regex'**
  String get assistantEditAddRegexButton;

  /// No description provided for @assistantRegexUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get assistantRegexUntitled;

  /// No description provided for @assistantRegexDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get assistantRegexDeleteButton;

  /// No description provided for @assistantRegexScopeUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get assistantRegexScopeUser;

  /// No description provided for @assistantRegexScopeAssistant.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get assistantRegexScopeAssistant;

  /// No description provided for @assistantRegexScopeVisualOnly.
  ///
  /// In en, this message translates to:
  /// **'Visual'**
  String get assistantRegexScopeVisualOnly;

  /// No description provided for @assistantRegexValidationError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get assistantRegexValidationError;

  /// No description provided for @assistantRegexInvalidPattern.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get assistantRegexInvalidPattern;

  /// No description provided for @assistantRegexAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get assistantRegexAddTitle;

  /// No description provided for @assistantRegexEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get assistantRegexEditTitle;

  /// No description provided for @assistantRegexAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get assistantRegexAddAction;

  /// No description provided for @assistantRegexSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get assistantRegexSaveAction;

  /// No description provided for @assistantRegexNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get assistantRegexNameLabel;

  /// No description provided for @assistantRegexPatternLabel.
  ///
  /// In en, this message translates to:
  /// **'Regex'**
  String get assistantRegexPatternLabel;

  /// No description provided for @assistantRegexReplacementLabel.
  ///
  /// In en, this message translates to:
  /// **'Replacement'**
  String get assistantRegexReplacementLabel;

  /// No description provided for @assistantRegexScopeLabel.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get assistantRegexScopeLabel;

  /// No description provided for @assistantRegexCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantRegexCancelButton;

  /// No description provided for @themeSettingsPageDynamicColorSection.
  ///
  /// In en, this message translates to:
  /// **'Dynamic'**
  String get themeSettingsPageDynamicColorSection;

  /// No description provided for @themeSettingsPageUseDynamicColorTitle.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get themeSettingsPageUseDynamicColorTitle;

  /// No description provided for @themeSettingsPageUseDynamicColorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'System color'**
  String get themeSettingsPageUseDynamicColorSubtitle;

  /// No description provided for @themeSettingsPageUsePureBackgroundTitle.
  ///
  /// In en, this message translates to:
  /// **'Pure'**
  String get themeSettingsPageUsePureBackgroundTitle;

  /// No description provided for @themeSettingsPageUsePureBackgroundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get themeSettingsPageUsePureBackgroundSubtitle;

  /// No description provided for @fontPickerFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get fontPickerFilterHint;

  /// No description provided for @logViewerTitle.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logViewerTitle;

  /// No description provided for @logViewerEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get logViewerEmpty;

  /// No description provided for @logViewerCurrentLog.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get logViewerCurrentLog;

  /// No description provided for @logViewerExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get logViewerExport;

  /// No description provided for @chatHistoryPageTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get chatHistoryPageTitle;

  /// No description provided for @chatHistoryPageSearchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get chatHistoryPageSearchTooltip;

  /// No description provided for @chatHistoryPageDeleteAllTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete All'**
  String get chatHistoryPageDeleteAllTooltip;

  /// No description provided for @chatHistoryPageDeleteAllDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get chatHistoryPageDeleteAllDialogTitle;

  /// No description provided for @chatHistoryPageDeleteAllDialogContent.
  ///
  /// In en, this message translates to:
  /// **'Delete all?'**
  String get chatHistoryPageDeleteAllDialogContent;

  /// No description provided for @chatHistoryPageCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get chatHistoryPageCancel;

  /// No description provided for @chatHistoryPageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get chatHistoryPageDelete;

  /// No description provided for @chatHistoryPageDeletedAllSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Cleared'**
  String get chatHistoryPageDeletedAllSnackbar;

  /// No description provided for @chatHistoryPageSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get chatHistoryPageSearchHint;

  /// No description provided for @chatHistoryPageNoConversations.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get chatHistoryPageNoConversations;

  /// No description provided for @chatHistoryPagePinnedSection.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get chatHistoryPagePinnedSection;

  /// No description provided for @chatHistoryPagePinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get chatHistoryPagePinned;

  /// No description provided for @chatHistoryPagePin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get chatHistoryPagePin;

  /// No description provided for @assistantTagsCreateDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get assistantTagsCreateDialogTitle;

  /// No description provided for @assistantTagsNameHint.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get assistantTagsNameHint;

  /// No description provided for @assistantTagsCreateDialogCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantTagsCreateDialogCancel;

  /// No description provided for @assistantTagsCreateDialogOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get assistantTagsCreateDialogOk;

  /// No description provided for @assistantTagsRenameDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get assistantTagsRenameDialogTitle;

  /// No description provided for @assistantTagsRenameDialogOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get assistantTagsRenameDialogOk;

  /// No description provided for @assistantTagsDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get assistantTagsDeleteConfirmTitle;

  /// No description provided for @assistantTagsDeleteConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'Delete?'**
  String get assistantTagsDeleteConfirmContent;

  /// No description provided for @assistantTagsDeleteConfirmCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantTagsDeleteConfirmCancel;

  /// No description provided for @assistantTagsDeleteConfirmOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get assistantTagsDeleteConfirmOk;

  /// No description provided for @assistantTagsManageTitle.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get assistantTagsManageTitle;

  /// No description provided for @sideDrawerChooseAssistantTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get sideDrawerChooseAssistantTitle;

  /// No description provided for @searchServicesPageAtLeastOneServiceRequired.
  ///
  /// In en, this message translates to:
  /// **'Service required'**
  String get searchServicesPageAtLeastOneServiceRequired;

  /// No description provided for @searchServicesPageAtLeastOneSelectedRequired.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one provider selected'**
  String get searchServicesPageAtLeastOneSelectedRequired;

  /// No description provided for @modelDetailSheetChatType.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get modelDetailSheetChatType;

  /// No description provided for @modelDetailSheetEmbeddingType.
  ///
  /// In en, this message translates to:
  /// **'Embedding'**
  String get modelDetailSheetEmbeddingType;

  /// No description provided for @providerDetailPageMultiKeyModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Multi-Key'**
  String get providerDetailPageMultiKeyModeTitle;

  /// No description provided for @providerDetailPageResponseApiTitle.
  ///
  /// In en, this message translates to:
  /// **'Response API'**
  String get providerDetailPageResponseApiTitle;

  /// No description provided for @providerDetailPageVertexAiTitle.
  ///
  /// In en, this message translates to:
  /// **'Vertex AI'**
  String get providerDetailPageVertexAiTitle;

  /// No description provided for @providerDetailPageAihubmixAppCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'APP-Code'**
  String get providerDetailPageAihubmixAppCodeLabel;

  /// No description provided for @providerDetailPageAihubmixAppCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Discount code'**
  String get providerDetailPageAihubmixAppCodeHelp;

  /// No description provided for @providerDetailPageClaudePromptCachingTitle.
  ///
  /// In en, this message translates to:
  /// **'Claude Prompt Caching'**
  String get providerDetailPageClaudePromptCachingTitle;

  /// No description provided for @providerDetailPageClaudePromptCachingHelp.
  ///
  /// In en, this message translates to:
  /// **'Adds cache_control to Claude requests through Anthropic or OpenRouter.'**
  String get providerDetailPageClaudePromptCachingHelp;

  /// No description provided for @providerDetailPageClaudePromptCachingTtlTitle.
  ///
  /// In en, this message translates to:
  /// **'Cache TTL'**
  String get providerDetailPageClaudePromptCachingTtlTitle;

  /// No description provided for @providerDetailPageClaudePromptCachingTtlHelp.
  ///
  /// In en, this message translates to:
  /// **'5 minutes is the default. 1 hour costs more to write but can reduce rebuilds in long conversations.'**
  String get providerDetailPageClaudePromptCachingTtlHelp;

  /// No description provided for @providerDetailPageClaudePromptCachingTtl5m.
  ///
  /// In en, this message translates to:
  /// **'5 min'**
  String get providerDetailPageClaudePromptCachingTtl5m;

  /// No description provided for @providerDetailPageClaudePromptCachingTtl1h.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get providerDetailPageClaudePromptCachingTtl1h;

  /// No description provided for @providerDetailPageProviderTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get providerDetailPageProviderTypeTitle;

  /// No description provided for @providerDetailPageDeleteAllModelsWarning.
  ///
  /// In en, this message translates to:
  /// **'Delete all?'**
  String get providerDetailPageDeleteAllModelsWarning;

  /// No description provided for @shareProviderSheetShareButton.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareProviderSheetShareButton;

  /// No description provided for @assistantEditImageUrlDialogCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantEditImageUrlDialogCancel;

  /// No description provided for @assistantEditImageUrlDialogSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get assistantEditImageUrlDialogSave;

  /// No description provided for @assistantEditQQAvatarDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'QQ Avatar'**
  String get assistantEditQQAvatarDialogTitle;

  /// No description provided for @assistantEditQQAvatarDialogHint.
  ///
  /// In en, this message translates to:
  /// **'QQ Number'**
  String get assistantEditQQAvatarDialogHint;

  /// No description provided for @assistantEditQQAvatarRandomButton.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get assistantEditQQAvatarRandomButton;

  /// No description provided for @assistantEditQQAvatarFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get assistantEditQQAvatarFailedMessage;

  /// No description provided for @assistantEditQQAvatarDialogCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get assistantEditQQAvatarDialogCancel;

  /// No description provided for @assistantEditQQAvatarDialogSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get assistantEditQQAvatarDialogSave;

  /// No description provided for @assistantEditGalleryErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get assistantEditGalleryErrorMessage;

  /// No description provided for @assistantEditGeneralErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get assistantEditGeneralErrorMessage;

  /// No description provided for @assistantEditSystemPromptImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get assistantEditSystemPromptImportEmpty;

  /// No description provided for @assistantEditSystemPromptImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get assistantEditSystemPromptImportSuccess;

  /// No description provided for @assistantEditSystemPromptImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String assistantEditSystemPromptImportFailed(String error);

  /// No description provided for @assistantEditSampleUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get assistantEditSampleUser;

  /// No description provided for @assistantEditSampleMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get assistantEditSampleMessage;

  /// No description provided for @assistantEditSampleReply.
  ///
  /// In en, this message translates to:
  /// **'Hi'**
  String get assistantEditSampleReply;

  /// No description provided for @assistantEditSystemPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'System Prompt'**
  String get assistantEditSystemPromptTitle;

  /// No description provided for @assistantEditSystemPromptImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get assistantEditSystemPromptImportButton;

  /// No description provided for @assistantEditSystemPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get assistantEditSystemPromptHint;

  /// No description provided for @assistantEditAvailableVariables.
  ///
  /// In en, this message translates to:
  /// **'Variables'**
  String get assistantEditAvailableVariables;

  /// No description provided for @assistantEditVariableDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get assistantEditVariableDate;

  /// No description provided for @assistantEditVariableTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get assistantEditVariableTime;

  /// No description provided for @assistantEditVariableDatetime.
  ///
  /// In en, this message translates to:
  /// **'DateTime'**
  String get assistantEditVariableDatetime;

  /// No description provided for @assistantEditVariableModelId.
  ///
  /// In en, this message translates to:
  /// **'Model ID'**
  String get assistantEditVariableModelId;

  /// No description provided for @assistantEditVariableModelName.
  ///
  /// In en, this message translates to:
  /// **'Model Name'**
  String get assistantEditVariableModelName;

  /// No description provided for @assistantEditVariableLocale.
  ///
  /// In en, this message translates to:
  /// **'Locale'**
  String get assistantEditVariableLocale;

  /// No description provided for @assistantEditVariableTimezone.
  ///
  /// In en, this message translates to:
  /// **'Timezone'**
  String get assistantEditVariableTimezone;

  /// No description provided for @assistantEditVariableSystemVersion.
  ///
  /// In en, this message translates to:
  /// **'OS Version'**
  String get assistantEditVariableSystemVersion;

  /// No description provided for @assistantEditVariableDeviceInfo.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get assistantEditVariableDeviceInfo;

  /// No description provided for @assistantEditVariableBatteryLevel.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get assistantEditVariableBatteryLevel;

  /// No description provided for @assistantEditVariableNickname.
  ///
  /// In en, this message translates to:
  /// **'Nickname'**
  String get assistantEditVariableNickname;

  /// No description provided for @assistantEditVariableAssistantName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get assistantEditVariableAssistantName;

  /// No description provided for @assistantEditMessageTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get assistantEditMessageTemplateTitle;

  /// No description provided for @assistantEditVariableRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get assistantEditVariableRole;

  /// No description provided for @assistantEditVariableMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get assistantEditVariableMessage;

  /// No description provided for @assistantEditPresetAddUser.
  ///
  /// In en, this message translates to:
  /// **'Add User'**
  String get assistantEditPresetAddUser;

  /// No description provided for @assistantEditPresetAddAssistant.
  ///
  /// In en, this message translates to:
  /// **'Add AI'**
  String get assistantEditPresetAddAssistant;

  /// No description provided for @assistantEditPresetTitle.
  ///
  /// In en, this message translates to:
  /// **'Preset'**
  String get assistantEditPresetTitle;

  /// No description provided for @assistantEditPresetEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get assistantEditPresetEmpty;

  /// No description provided for @assistantEditPresetInputHintAssistant.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get assistantEditPresetInputHintAssistant;

  /// No description provided for @assistantEditPresetInputHintUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get assistantEditPresetInputHintUser;

  /// No description provided for @assistantEditPresetEditDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get assistantEditPresetEditDialogTitle;

  /// No description provided for @assistantEditMcpConnectedTag.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get assistantEditMcpConnectedTag;

  /// No description provided for @assistantEditQuickPhraseDescription.
  ///
  /// In en, this message translates to:
  /// **'Quick phrases'**
  String get assistantEditQuickPhraseDescription;

  /// No description provided for @assistantEditAddQuickPhraseButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get assistantEditAddQuickPhraseButton;

  /// No description provided for @mermaidPreviewOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Open failed'**
  String get mermaidPreviewOpenFailed;

  /// No description provided for @qrScanPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get qrScanPageTitle;

  /// No description provided for @qrScanPageInstruction.
  ///
  /// In en, this message translates to:
  /// **'Align QR code'**
  String get qrScanPageInstruction;

  /// No description provided for @defaultModelPageBackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get defaultModelPageBackTooltip;

  /// No description provided for @defaultModelPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Default Model'**
  String get defaultModelPageTitle;

  /// No description provided for @defaultModelPageTitleVars.
  ///
  /// In en, this message translates to:
  /// **'{contentVar} {localeVar}'**
  String defaultModelPageTitleVars(String contentVar, String localeVar);

  /// No description provided for @defaultModelPageTranslateVars.
  ///
  /// In en, this message translates to:
  /// **'{sourceVar} {targetVar}'**
  String defaultModelPageTranslateVars(String sourceVar, String targetVar);

  /// No description provided for @defaultModelPageSummaryVars.
  ///
  /// In en, this message translates to:
  /// **'{previousSummaryVar} {userMessagesVar}'**
  String defaultModelPageSummaryVars(
    String previousSummaryVar,
    String userMessagesVar,
  );

  /// No description provided for @messageEditPageSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get messageEditPageSave;

  /// No description provided for @chatMessageWidgetTranslating.
  ///
  /// In en, this message translates to:
  /// **'Translating...'**
  String get chatMessageWidgetTranslating;

  /// No description provided for @messageExportSheetAssistant.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get messageExportSheetAssistant;

  /// No description provided for @messageExportSheetDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get messageExportSheetDefaultTitle;

  /// No description provided for @messageExportSheetExportedAs.
  ///
  /// In en, this message translates to:
  /// **'Exported as {filename}'**
  String messageExportSheetExportedAs(String filename);

  /// No description provided for @messageExportSheetExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String messageExportSheetExportFailed(String error);

  /// No description provided for @messageExportSheetImageTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The image is too large ({size}). Export Markdown or split the export.'**
  String messageExportSheetImageTooLarge(String size);

  /// No description provided for @messageExportSheetFormatTitle.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get messageExportSheetFormatTitle;

  /// No description provided for @multiKeyPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Keys'**
  String get multiKeyPageTitle;

  /// No description provided for @multiKeyPageDeleteErrorsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete errors'**
  String get multiKeyPageDeleteErrorsTooltip;

  /// No description provided for @multiKeyPageDetect.
  ///
  /// In en, this message translates to:
  /// **'Detect'**
  String get multiKeyPageDetect;

  /// No description provided for @multiKeyPageAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get multiKeyPageAdd;

  /// No description provided for @multiKeyPageTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get multiKeyPageTotal;

  /// No description provided for @multiKeyPageNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get multiKeyPageNormal;

  /// No description provided for @multiKeyPageError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get multiKeyPageError;

  /// No description provided for @multiKeyPageStrategyPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get multiKeyPageStrategyPriority;

  /// No description provided for @multiKeyPageStrategyLeastUsed.
  ///
  /// In en, this message translates to:
  /// **'Least Used'**
  String get multiKeyPageStrategyLeastUsed;

  /// No description provided for @multiKeyPageStrategyRandom.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get multiKeyPageStrategyRandom;

  /// No description provided for @multiKeyPageStrategyRoundRobin.
  ///
  /// In en, this message translates to:
  /// **'Round Robin'**
  String get multiKeyPageStrategyRoundRobin;

  /// No description provided for @multiKeyPageStrategyTitle.
  ///
  /// In en, this message translates to:
  /// **'Strategy'**
  String get multiKeyPageStrategyTitle;

  /// No description provided for @multiKeyPageNoKeys.
  ///
  /// In en, this message translates to:
  /// **'No keys'**
  String get multiKeyPageNoKeys;

  /// No description provided for @multiKeyPageStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get multiKeyPageStatusActive;

  /// No description provided for @multiKeyPageStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get multiKeyPageStatusDisabled;

  /// No description provided for @multiKeyPageStatusError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get multiKeyPageStatusError;

  /// No description provided for @multiKeyPageStatusRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Limited'**
  String get multiKeyPageStatusRateLimited;

  /// No description provided for @multiKeyPageEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get multiKeyPageEdit;

  /// No description provided for @multiKeyPageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get multiKeyPageDelete;

  /// No description provided for @multiKeyPageDeleteSnackbarDeletedOne.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get multiKeyPageDeleteSnackbarDeletedOne;

  /// No description provided for @multiKeyPageUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get multiKeyPageUndo;

  /// No description provided for @multiKeyPageUndoRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get multiKeyPageUndoRestored;

  /// No description provided for @multiKeyPageDuplicateKeyWarning.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get multiKeyPageDuplicateKeyWarning;

  /// No description provided for @multiKeyPageImportedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Imported {n}'**
  String multiKeyPageImportedSnackbar(int n);

  /// No description provided for @multiKeyPagePleaseAddModel.
  ///
  /// In en, this message translates to:
  /// **'Add model'**
  String get multiKeyPagePleaseAddModel;

  /// No description provided for @multiKeyPageDeleteErrorsConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete errors'**
  String get multiKeyPageDeleteErrorsConfirmTitle;

  /// No description provided for @multiKeyPageDeleteErrorsConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'Delete all error keys?'**
  String get multiKeyPageDeleteErrorsConfirmContent;

  /// No description provided for @multiKeyPageDeletedErrorsSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted {n}'**
  String multiKeyPageDeletedErrorsSnackbar(int n);

  /// No description provided for @multiKeyPageAlias.
  ///
  /// In en, this message translates to:
  /// **'Alias'**
  String get multiKeyPageAlias;

  /// No description provided for @multiKeyPagePriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get multiKeyPagePriority;

  /// No description provided for @multiKeyPageSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get multiKeyPageSave;

  /// No description provided for @multiKeyPageCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get multiKeyPageCancel;

  /// No description provided for @multiKeyPageAddHint.
  ///
  /// In en, this message translates to:
  /// **'Keys'**
  String get multiKeyPageAddHint;

  /// No description provided for @codeBlockPreviewButton.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get codeBlockPreviewButton;

  /// No description provided for @codeBlockDownloadButton.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get codeBlockDownloadButton;

  /// No description provided for @codeBlockDefaultLanguage.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get codeBlockDefaultLanguage;

  /// No description provided for @htmlPreviewNotSupportedOnLinux.
  ///
  /// In en, this message translates to:
  /// **'Not on Linux'**
  String get htmlPreviewNotSupportedOnLinux;

  /// No description provided for @htmlPreviewLoadTimeout.
  ///
  /// In en, this message translates to:
  /// **'Preview took too long to load.'**
  String get htmlPreviewLoadTimeout;

  /// No description provided for @htmlPreviewLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Preview could not be loaded.'**
  String get htmlPreviewLoadFailed;

  /// No description provided for @htmlPreviewRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get htmlPreviewRetry;

  /// No description provided for @codeBlockCollapsedLines.
  ///
  /// In en, this message translates to:
  /// **'{n} lines'**
  String codeBlockCollapsedLines(int n);

  /// No description provided for @mermaidExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get mermaidExportFailed;

  /// No description provided for @mermaidPreviewOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get mermaidPreviewOpen;

  /// No description provided for @imageViewerPageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String imageViewerPageSaveFailed(String error);

  /// No description provided for @imageViewerPageSaveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get imageViewerPageSaveSuccess;

  /// No description provided for @imageViewerPageSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get imageViewerPageSaveButton;

  /// No description provided for @imageViewerPageShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String imageViewerPageShareFailed(String error);

  /// No description provided for @imageViewerPageShareFailedOpenFile.
  ///
  /// In en, this message translates to:
  /// **'Failed: {message}'**
  String imageViewerPageShareFailedOpenFile(String message);

  /// No description provided for @desktopNavTranslateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get desktopNavTranslateTooltip;

  /// No description provided for @translatePagePasteButton.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get translatePagePasteButton;

  /// No description provided for @translatePageCopyResult.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get translatePageCopyResult;

  /// No description provided for @translatePageClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get translatePageClearAll;

  /// No description provided for @translatePageInputHint.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get translatePageInputHint;

  /// No description provided for @translatePageOutputHint.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get translatePageOutputHint;

  /// No description provided for @chatMessageWidgetStopTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get chatMessageWidgetStopTooltip;

  /// No description provided for @chatMessageWidgetTranslateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get chatMessageWidgetTranslateTooltip;

  /// No description provided for @defaultModelPageUseCurrentModel.
  ///
  /// In en, this message translates to:
  /// **'Use current'**
  String get defaultModelPageUseCurrentModel;

  /// No description provided for @defaultModelPageChatModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat Model'**
  String get defaultModelPageChatModelTitle;

  /// No description provided for @defaultModelPageChatModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Default chat model'**
  String get defaultModelPageChatModelSubtitle;

  /// No description provided for @defaultModelPageTitleModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Title Model'**
  String get defaultModelPageTitleModelTitle;

  /// No description provided for @defaultModelPageTitleModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Summarize titles'**
  String get defaultModelPageTitleModelSubtitle;

  /// No description provided for @defaultModelPageSummaryModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Summary Model'**
  String get defaultModelPageSummaryModelTitle;

  /// No description provided for @defaultModelPageSummaryModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Summarize conversations'**
  String get defaultModelPageSummaryModelSubtitle;

  /// No description provided for @defaultModelPageTranslateModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Translate Model'**
  String get defaultModelPageTranslateModelTitle;

  /// No description provided for @defaultModelPageTranslateModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Translation model'**
  String get defaultModelPageTranslateModelSubtitle;

  /// No description provided for @defaultModelPageOcrModelTitle.
  ///
  /// In en, this message translates to:
  /// **'OCR Model'**
  String get defaultModelPageOcrModelTitle;

  /// No description provided for @defaultModelPageOcrModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'OCR model'**
  String get defaultModelPageOcrModelSubtitle;

  /// No description provided for @defaultModelPageTitlePromptHint.
  ///
  /// In en, this message translates to:
  /// **'Title prompt hint'**
  String get defaultModelPageTitlePromptHint;

  /// No description provided for @defaultModelPageTranslatePromptHint.
  ///
  /// In en, this message translates to:
  /// **'Translate prompt hint'**
  String get defaultModelPageTranslatePromptHint;

  /// No description provided for @defaultModelPageSummaryPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Summary prompt hint'**
  String get defaultModelPageSummaryPromptHint;

  /// No description provided for @defaultModelPageCompressModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Compress Model'**
  String get defaultModelPageCompressModelTitle;

  /// No description provided for @defaultModelPageCompressModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used for compressing conversation context; prefer fast models'**
  String get defaultModelPageCompressModelSubtitle;

  /// No description provided for @defaultModelPageCompressPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Enter prompt template for context compression'**
  String get defaultModelPageCompressPromptHint;

  /// No description provided for @defaultModelPageCompressBaseTemplate.
  ///
  /// In en, this message translates to:
  /// **'Base template'**
  String get defaultModelPageCompressBaseTemplate;

  /// No description provided for @defaultModelPageCompressReplaceTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace current template?'**
  String get defaultModelPageCompressReplaceTemplateTitle;

  /// No description provided for @defaultModelPageCompressReplaceTemplateBody.
  ///
  /// In en, this message translates to:
  /// **'Switching the base template will replace the current editor content.'**
  String get defaultModelPageCompressReplaceTemplateBody;

  /// No description provided for @defaultModelPageCompressReplaceTemplateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get defaultModelPageCompressReplaceTemplateConfirm;

  /// No description provided for @defaultModelPageGreetingModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Greeting Model'**
  String get defaultModelPageGreetingModelTitle;

  /// No description provided for @defaultModelPageGreetingModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used for generating background greeting message on App launch'**
  String get defaultModelPageGreetingModelSubtitle;

  /// No description provided for @defaultModelPageGreetingPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Enter prompt template for generating greeting message'**
  String get defaultModelPageGreetingPromptHint;

  /// No description provided for @defaultModelPageAnswerReviewModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Self-Review Model'**
  String get defaultModelPageAnswerReviewModelTitle;

  /// No description provided for @defaultModelPageAnswerReviewModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used to audit draft answers when Self-Review is enabled'**
  String get defaultModelPageAnswerReviewModelSubtitle;

  /// No description provided for @defaultModelPageAnswerReviewPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Enter custom prompt for self-review'**
  String get defaultModelPageAnswerReviewPromptHint;

  /// No description provided for @defaultModelPageAnswerReviewPromptVars.
  ///
  /// In en, this message translates to:
  /// **'Optional variables: {draftVar}, {toolsVar}. Reply PASS or REVISE.'**
  String defaultModelPageAnswerReviewPromptVars(
    String draftVar,
    String toolsVar,
  );

  /// No description provided for @defaultModelPageCompressVars.
  ///
  /// In en, this message translates to:
  /// **'Variables: conversation: {contentVar}, language: {localeVar}'**
  String defaultModelPageCompressVars(String contentVar, String localeVar);

  /// No description provided for @assistantEditEmojiDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Emoji'**
  String get assistantEditEmojiDialogTitle;

  /// No description provided for @assistantEditEmojiDialogHint.
  ///
  /// In en, this message translates to:
  /// **'Pick an emoji'**
  String get assistantEditEmojiDialogHint;

  /// No description provided for @importProviderSheetCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get importProviderSheetCancelButton;

  /// No description provided for @chatInputBarAiTeamTooltip.
  ///
  /// In en, this message translates to:
  /// **'AI Team'**
  String get chatInputBarAiTeamTooltip;

  /// No description provided for @chatInputBarImageRatioTooltip.
  ///
  /// In en, this message translates to:
  /// **'Image Ratio'**
  String get chatInputBarImageRatioTooltip;

  /// No description provided for @imageRatioOption1x1.
  ///
  /// In en, this message translates to:
  /// **'1:1 Square'**
  String get imageRatioOption1x1;

  /// No description provided for @imageRatioOption3x4.
  ///
  /// In en, this message translates to:
  /// **'3:4 Portrait'**
  String get imageRatioOption3x4;

  /// No description provided for @imageRatioOption4x3.
  ///
  /// In en, this message translates to:
  /// **'4:3 Landscape'**
  String get imageRatioOption4x3;

  /// No description provided for @imageRatioOption16x9.
  ///
  /// In en, this message translates to:
  /// **'16:9 Widescreen'**
  String get imageRatioOption16x9;

  /// No description provided for @imageRatioOption9x16.
  ///
  /// In en, this message translates to:
  /// **'9:16 Vertical'**
  String get imageRatioOption9x16;

  /// No description provided for @imageRatioOption2x3.
  ///
  /// In en, this message translates to:
  /// **'2:3 Portrait'**
  String get imageRatioOption2x3;

  /// No description provided for @imageRatioOption3x2.
  ///
  /// In en, this message translates to:
  /// **'3:2 Landscape'**
  String get imageRatioOption3x2;

  /// No description provided for @imageRatioOptionAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (follow source)'**
  String get imageRatioOptionAuto;

  /// No description provided for @aiTeamTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Team'**
  String get aiTeamTitle;

  /// No description provided for @aiTeamEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable AI Team'**
  String get aiTeamEnable;

  /// No description provided for @aiTeamShareToolResults.
  ///
  /// In en, this message translates to:
  /// **'Share tool results'**
  String get aiTeamShareToolResults;

  /// No description provided for @aiTeamShareToolResultsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pass each step\'s tool calls and outputs as reference evidence to downstream critics and the aggregator'**
  String get aiTeamShareToolResultsSubtitle;

  /// No description provided for @aiTeamProposerCount.
  ///
  /// In en, this message translates to:
  /// **'Proposer count'**
  String get aiTeamProposerCount;

  /// No description provided for @aiTeamProposerModels.
  ///
  /// In en, this message translates to:
  /// **'Proposer models'**
  String get aiTeamProposerModels;

  /// No description provided for @aiTeamAggregatorModel.
  ///
  /// In en, this message translates to:
  /// **'Aggregator model'**
  String get aiTeamAggregatorModel;

  /// No description provided for @aiTeamAggregatorUseCurrent.
  ///
  /// In en, this message translates to:
  /// **'Use current chat model'**
  String get aiTeamAggregatorUseCurrent;

  /// No description provided for @aiTeamProposalPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'Proposal prompt'**
  String get aiTeamProposalPromptLabel;

  /// No description provided for @aiTeamAggregatorPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'Aggregator prompt'**
  String get aiTeamAggregatorPromptLabel;

  /// No description provided for @aiTeamResetPrompts.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get aiTeamResetPrompts;

  /// No description provided for @aiTeamEmptyProposerSlot.
  ///
  /// In en, this message translates to:
  /// **'Not set (tap to select)'**
  String get aiTeamEmptyProposerSlot;

  /// No description provided for @aiTeamFinalAnswerLabel.
  ///
  /// In en, this message translates to:
  /// **'Collaboration Process'**
  String get aiTeamFinalAnswerLabel;

  /// No description provided for @aiTeamProposalLabel.
  ///
  /// In en, this message translates to:
  /// **'Proposal {index}'**
  String aiTeamProposalLabel(int index);

  /// No description provided for @aiTeamStopped.
  ///
  /// In en, this message translates to:
  /// **'AI Team stopped'**
  String get aiTeamStopped;

  /// No description provided for @aiTeamProposalInProgress.
  ///
  /// In en, this message translates to:
  /// **'AI Team running… Proposal {current}/{total}'**
  String aiTeamProposalInProgress(int current, int total);

  /// No description provided for @aiTeamThinkingLabel.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get aiTeamThinkingLabel;

  /// No description provided for @aiTeamToolCallsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tool Calls'**
  String get aiTeamToolCallsLabel;

  /// No description provided for @aiTeamAggregatorLabel.
  ///
  /// In en, this message translates to:
  /// **'Aggregated Answer'**
  String get aiTeamAggregatorLabel;

  /// No description provided for @aiTeamRestoreDefaultPrompt.
  ///
  /// In en, this message translates to:
  /// **'Restore default'**
  String get aiTeamRestoreDefaultPrompt;

  /// No description provided for @aiTeamAggregatorUserPrompt.
  ///
  /// In en, this message translates to:
  /// **'Please review the proposals above and synthesize them into a single, coherent final answer.'**
  String get aiTeamAggregatorUserPrompt;

  /// No description provided for @aiTeamModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Collaboration Mode'**
  String get aiTeamModeLabel;

  /// No description provided for @aiTeamModeParallel.
  ///
  /// In en, this message translates to:
  /// **'Parallel (MoA)'**
  String get aiTeamModeParallel;

  /// No description provided for @aiTeamModeChain.
  ///
  /// In en, this message translates to:
  /// **'Chain (CMoA)'**
  String get aiTeamModeChain;

  /// No description provided for @aiTeamCriticCount.
  ///
  /// In en, this message translates to:
  /// **'Auditor Count'**
  String get aiTeamCriticCount;

  /// No description provided for @aiTeamCriticPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'Critic Prompt'**
  String get aiTeamCriticPromptLabel;

  /// No description provided for @aiTeamCriticLabel.
  ///
  /// In en, this message translates to:
  /// **'Critic {index}'**
  String aiTeamCriticLabel(int index);

  /// No description provided for @aiTeamProposerPromptLabelShort.
  ///
  /// In en, this message translates to:
  /// **'Proposer Prompt'**
  String get aiTeamProposerPromptLabelShort;

  /// No description provided for @aiTeamAggregatorPromptLabelShort.
  ///
  /// In en, this message translates to:
  /// **'Aggregator Prompt'**
  String get aiTeamAggregatorPromptLabelShort;

  /// No description provided for @aiTeamCriticInProgress.
  ///
  /// In en, this message translates to:
  /// **'AI Team running… Critic {current}/{total}'**
  String aiTeamCriticInProgress(int current, int total);

  /// No description provided for @displaySettingsPageNewChatPageTitle.
  ///
  /// In en, this message translates to:
  /// **'New Chat Page'**
  String get displaySettingsPageNewChatPageTitle;

  /// No description provided for @newChatPageSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'New Chat Page Settings'**
  String get newChatPageSettingsTitle;

  /// No description provided for @newChatLogoSettingsHeader.
  ///
  /// In en, this message translates to:
  /// **'Logo Settings'**
  String get newChatLogoSettingsHeader;

  /// No description provided for @newChatLogoOptionOmnichat.
  ///
  /// In en, this message translates to:
  /// **'OmniChat Logo'**
  String get newChatLogoOptionOmnichat;

  /// No description provided for @newChatLogoOptionModel.
  ///
  /// In en, this message translates to:
  /// **'Model Icon'**
  String get newChatLogoOptionModel;

  /// No description provided for @newChatLogoOptionCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom Image'**
  String get newChatLogoOptionCustom;

  /// No description provided for @newChatLogoOptionNone.
  ///
  /// In en, this message translates to:
  /// **'Hide Logo'**
  String get newChatLogoOptionNone;

  /// No description provided for @newChatSelectImage.
  ///
  /// In en, this message translates to:
  /// **'Select Image'**
  String get newChatSelectImage;

  /// No description provided for @newChatTextSettingsHeader.
  ///
  /// In en, this message translates to:
  /// **'Bottom Text Settings'**
  String get newChatTextSettingsHeader;

  /// No description provided for @newChatTextOptionPreset.
  ///
  /// In en, this message translates to:
  /// **'Preset Greeting'**
  String get newChatTextOptionPreset;

  /// No description provided for @newChatTextOptionAiGreeting.
  ///
  /// In en, this message translates to:
  /// **'AI Dynamic Greeting'**
  String get newChatTextOptionAiGreeting;

  /// No description provided for @newChatTextOptionModelName.
  ///
  /// In en, this message translates to:
  /// **'Current Model Name'**
  String get newChatTextOptionModelName;

  /// No description provided for @newChatTextOptionCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom Text'**
  String get newChatTextOptionCustom;

  /// No description provided for @newChatTextOptionNone.
  ///
  /// In en, this message translates to:
  /// **'Hide Text'**
  String get newChatTextOptionNone;

  /// No description provided for @newChatCustomTextDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom Text Content'**
  String get newChatCustomTextDialogTitle;

  /// No description provided for @newChatCustomTextHint.
  ///
  /// In en, this message translates to:
  /// **'Enter custom text to display on new chat page'**
  String get newChatCustomTextHint;

  /// No description provided for @newChatClickToSet.
  ///
  /// In en, this message translates to:
  /// **'Tap to set'**
  String get newChatClickToSet;

  /// No description provided for @chatMessageWidgetRegenerateConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Regenerate'**
  String get chatMessageWidgetRegenerateConfirmTitle;

  /// No description provided for @chatMessageWidgetRegenerateConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'Regenerating only updates this message and keeps the messages below it. Continue?'**
  String get chatMessageWidgetRegenerateConfirmContent;

  /// No description provided for @chatMessageWidgetRegenerateConfirmCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get chatMessageWidgetRegenerateConfirmCancel;

  /// No description provided for @chatMessageWidgetRegenerateConfirmOk.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get chatMessageWidgetRegenerateConfirmOk;

  /// No description provided for @titleModelThinkingTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Thinking'**
  String get titleModelThinkingTitle;

  /// No description provided for @greetingModelThinkingTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Thinking'**
  String get greetingModelThinkingTitle;

  /// No description provided for @mcpServerEditSheetStdioOnlyDesktop.
  ///
  /// In en, this message translates to:
  /// **'STDIO is only available on desktop'**
  String get mcpServerEditSheetStdioOnlyDesktop;

  /// No description provided for @mcpServerEditSheetStdioCommandRequired.
  ///
  /// In en, this message translates to:
  /// **'Command is required for STDIO transport'**
  String get mcpServerEditSheetStdioCommandRequired;

  /// No description provided for @mcpServerEditSheetPlaywrightPreset.
  ///
  /// In en, this message translates to:
  /// **'Playwright (Browser QA)'**
  String get mcpServerEditSheetPlaywrightPreset;

  /// No description provided for @mcpServerEditSheetPlaywrightPresetHint.
  ///
  /// In en, this message translates to:
  /// **'STDIO · npx @playwright/mcp@latest — screenshots, console errors and click checks. Requires Node.js 20+.'**
  String get mcpServerEditSheetPlaywrightPresetHint;

  /// No description provided for @mcpServerEditSheetChromeDevtoolsPreset.
  ///
  /// In en, this message translates to:
  /// **'Chrome DevTools (Headless)'**
  String get mcpServerEditSheetChromeDevtoolsPreset;

  /// No description provided for @mcpServerEditSheetChromeDevtoolsPresetHint.
  ///
  /// In en, this message translates to:
  /// **'STDIO · npx chrome-devtools-mcp@1.15.0 — headless, isolated, screenshots and console checks. Requires Node.js 20+.'**
  String get mcpServerEditSheetChromeDevtoolsPresetHint;

  /// No description provided for @browserUseEnvironmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Browser Use environment'**
  String get browserUseEnvironmentTitle;

  /// No description provided for @browserUseStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking Chrome and Node.js…'**
  String get browserUseStatusChecking;

  /// No description provided for @browserUseStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get browserUseStatusReady;

  /// No description provided for @browserUseStatusMissingBrowser.
  ///
  /// In en, this message translates to:
  /// **'No Chrome / Chromium / Edge installation was found. Install Google Chrome, or set a browser executable below.'**
  String get browserUseStatusMissingBrowser;

  /// No description provided for @browserUseStatusMissingNode.
  ///
  /// In en, this message translates to:
  /// **'Node.js 20+ (npx) was not found on PATH. Install Node.js first.'**
  String get browserUseStatusMissingNode;

  /// No description provided for @browserUseStatusMissingBoth.
  ///
  /// In en, this message translates to:
  /// **'Neither a browser (Chrome/Chromium/Edge) nor Node.js (npx) was found. Install both first.'**
  String get browserUseStatusMissingBoth;

  /// No description provided for @browserUseStatusUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Browser Use is only available on Windows, macOS and Linux.'**
  String get browserUseStatusUnsupported;

  /// No description provided for @browserUseExecutablePathLabel.
  ///
  /// In en, this message translates to:
  /// **'Custom browser executable (optional)'**
  String get browserUseExecutablePathLabel;

  /// No description provided for @browserUseExecutablePathHint.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect when empty'**
  String get browserUseExecutablePathHint;

  /// No description provided for @browserUseRecheck.
  ///
  /// In en, this message translates to:
  /// **'Recheck'**
  String get browserUseRecheck;

  /// No description provided for @browserUseIsolatedNote.
  ///
  /// In en, this message translates to:
  /// **'Runs headless with --isolated: a clean browser profile with no everyday cookies or logins. Best for public pages or a local dev server.'**
  String get browserUseIsolatedNote;

  /// No description provided for @browserUseScopedToolsBadge.
  ///
  /// In en, this message translates to:
  /// **'On-demand built-in tools: Chrome DevTools MCP'**
  String get browserUseScopedToolsBadge;

  /// No description provided for @mcpTransportOptionStdio.
  ///
  /// In en, this message translates to:
  /// **'STDIO'**
  String get mcpTransportOptionStdio;

  /// No description provided for @mcpServerEditSheetStdioCommandLabel.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get mcpServerEditSheetStdioCommandLabel;

  /// No description provided for @mcpServerEditSheetStdioArgumentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Arguments'**
  String get mcpServerEditSheetStdioArgumentsLabel;

  /// No description provided for @mcpServerEditSheetStdioWorkingDirectoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Working Directory'**
  String get mcpServerEditSheetStdioWorkingDirectoryLabel;

  /// No description provided for @mcpServerEditSheetStdioEnvironmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Environment Variables'**
  String get mcpServerEditSheetStdioEnvironmentTitle;

  /// No description provided for @mcpServerEditSheetStdioEnvNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mcpServerEditSheetStdioEnvNameLabel;

  /// No description provided for @mcpServerEditSheetStdioEnvValueLabel.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get mcpServerEditSheetStdioEnvValueLabel;

  /// No description provided for @mcpServerEditSheetStdioAddEnv.
  ///
  /// In en, this message translates to:
  /// **'Add Environment Variable'**
  String get mcpServerEditSheetStdioAddEnv;

  /// No description provided for @mcpServerEditSheetCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get mcpServerEditSheetCancel;

  /// No description provided for @sideDrawerDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Topic'**
  String get sideDrawerDeleteConfirmTitle;

  /// No description provided for @sideDrawerDeleteConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{title}\"? This cannot be undone.'**
  String sideDrawerDeleteConfirmContent(String title);

  /// No description provided for @chatMessageWidgetDeleteConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get chatMessageWidgetDeleteConfirmDelete;

  /// No description provided for @helloWorld.
  ///
  /// In en, this message translates to:
  /// **'你好，世界！'**
  String get helloWorld;

  /// No description provided for @settingsPageDisplaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'界面主题与字号等外观设置'**
  String get settingsPageDisplaySubtitle;

  /// No description provided for @settingsPageAssistantSubtitle.
  ///
  /// In en, this message translates to:
  /// **'默认项目与对话风格'**
  String get settingsPageAssistantSubtitle;

  /// No description provided for @settingsPageHotkeys.
  ///
  /// In en, this message translates to:
  /// **'Keyboard Shortcuts'**
  String get settingsPageHotkeys;

  /// No description provided for @languageSelectSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'选择翻译语言'**
  String get languageSelectSheetTitle;

  /// No description provided for @assistantEditDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'删除'**
  String get assistantEditDeleteTooltip;

  /// No description provided for @assistantEditUseAssistantAvatarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'在聊天中使用项目头像和名字而不是模型头像和名字'**
  String get assistantEditUseAssistantAvatarSubtitle;

  /// No description provided for @assistantEditConfigureButton.
  ///
  /// In en, this message translates to:
  /// **'配置'**
  String get assistantEditConfigureButton;

  /// No description provided for @desktopNavChatTooltip.
  ///
  /// In en, this message translates to:
  /// **'聊天'**
  String get desktopNavChatTooltip;

  /// No description provided for @desktopNavStorageTooltip.
  ///
  /// In en, this message translates to:
  /// **'存储'**
  String get desktopNavStorageTooltip;

  /// No description provided for @desktopNavThemeToggleTooltip.
  ///
  /// In en, this message translates to:
  /// **'主题切换'**
  String get desktopNavThemeToggleTooltip;

  /// No description provided for @desktopNavSettingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'设置'**
  String get desktopNavSettingsTooltip;

  /// No description provided for @assistantEditAvatarImportQQ.
  ///
  /// In en, this message translates to:
  /// **'QQ头像'**
  String get assistantEditAvatarImportQQ;

  /// No description provided for @notificationChatCompletedTitle.
  ///
  /// In en, this message translates to:
  /// **'生成完成'**
  String get notificationChatCompletedTitle;

  /// No description provided for @notificationChatCompletedBody.
  ///
  /// In en, this message translates to:
  /// **'项目回复已生成'**
  String get notificationChatCompletedBody;

  /// No description provided for @multiKeyPageAccuracy.
  ///
  /// In en, this message translates to:
  /// **'正确率'**
  String get multiKeyPageAccuracy;

  /// No description provided for @multiKeyPageEditAlias.
  ///
  /// In en, this message translates to:
  /// **'编辑别名'**
  String get multiKeyPageEditAlias;

  /// No description provided for @assistantSettingsEditButton.
  ///
  /// In en, this message translates to:
  /// **'编辑'**
  String get assistantSettingsEditButton;

  /// No description provided for @hotkeyToggleAppVisibility.
  ///
  /// In en, this message translates to:
  /// **'Show/Hide App'**
  String get hotkeyToggleAppVisibility;

  /// No description provided for @hotkeyCloseWindow.
  ///
  /// In en, this message translates to:
  /// **'Close Window'**
  String get hotkeyCloseWindow;

  /// No description provided for @hotkeyOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get hotkeyOpenSettings;

  /// No description provided for @hotkeyNewTopic.
  ///
  /// In en, this message translates to:
  /// **'New Topic'**
  String get hotkeyNewTopic;

  /// No description provided for @hotkeySwitchModel.
  ///
  /// In en, this message translates to:
  /// **'Switch Model'**
  String get hotkeySwitchModel;

  /// No description provided for @hotkeyToggleAssistantPanel.
  ///
  /// In en, this message translates to:
  /// **'Toggle Assistants Panel'**
  String get hotkeyToggleAssistantPanel;

  /// No description provided for @hotkeyToggleTopicPanel.
  ///
  /// In en, this message translates to:
  /// **'Toggle Topics Panel'**
  String get hotkeyToggleTopicPanel;

  /// No description provided for @hotkeysPressShortcut.
  ///
  /// In en, this message translates to:
  /// **'Press a shortcut'**
  String get hotkeysPressShortcut;

  /// No description provided for @hotkeysResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get hotkeysResetDefault;

  /// No description provided for @hotkeysClearShortcut.
  ///
  /// In en, this message translates to:
  /// **'Clear shortcut'**
  String get hotkeysClearShortcut;

  /// No description provided for @hotkeysResetAll.
  ///
  /// In en, this message translates to:
  /// **'Reset all shortcuts to defaults'**
  String get hotkeysResetAll;

  /// No description provided for @displaySettingsPageLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'选择界面语言'**
  String get displaySettingsPageLanguageSubtitle;

  /// No description provided for @backupPageWebDavTab.
  ///
  /// In en, this message translates to:
  /// **'WebDAV 备份'**
  String get backupPageWebDavTab;

  /// No description provided for @backupPageImportExportTab.
  ///
  /// In en, this message translates to:
  /// **'导入和导出'**
  String get backupPageImportExportTab;

  /// No description provided for @backupPageSelectImportModeDescription.
  ///
  /// In en, this message translates to:
  /// **'请选择如何导入备份数据：'**
  String get backupPageSelectImportModeDescription;

  /// No description provided for @backupPageBackup.
  ///
  /// In en, this message translates to:
  /// **'立即备份'**
  String get backupPageBackup;

  /// No description provided for @backupPageExportToFileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'导出APP数据为文件'**
  String get backupPageExportToFileSubtitle;

  /// No description provided for @backupPageImportBackupFileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'导入本地备份文件'**
  String get backupPageImportBackupFileSubtitle;

  /// No description provided for @backupPageImportFromOtherApps.
  ///
  /// In en, this message translates to:
  /// **'从其他APP导入'**
  String get backupPageImportFromOtherApps;

  /// No description provided for @backupPageImportFromRikkaHub.
  ///
  /// In en, this message translates to:
  /// **'从 RikkaHub 导入'**
  String get backupPageImportFromRikkaHub;

  /// No description provided for @backupPageNotSupportedYet.
  ///
  /// In en, this message translates to:
  /// **'暂不支持'**
  String get backupPageNotSupportedYet;

  /// No description provided for @backupPageRestoreTooltip.
  ///
  /// In en, this message translates to:
  /// **'恢复'**
  String get backupPageRestoreTooltip;

  /// No description provided for @backupPageDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'删除'**
  String get backupPageDeleteTooltip;

  /// No description provided for @mermaidExportPng.
  ///
  /// In en, this message translates to:
  /// **'导出 PNG'**
  String get mermaidExportPng;

  /// No description provided for @bottomToolsSheetConfigurePrompt.
  ///
  /// In en, this message translates to:
  /// **'设置提示词'**
  String get bottomToolsSheetConfigurePrompt;

  /// No description provided for @bottomToolsSheetResetDefault.
  ///
  /// In en, this message translates to:
  /// **'重置为默认'**
  String get bottomToolsSheetResetDefault;

  /// No description provided for @messageMoreSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'更多操作'**
  String get messageMoreSheetTitle;

  /// No description provided for @messageMoreSheetNotImplemented.
  ///
  /// In en, this message translates to:
  /// **'暂未实现'**
  String get messageMoreSheetNotImplemented;

  /// No description provided for @reasoningBudgetSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'思维链强度'**
  String get reasoningBudgetSheetTitle;

  /// No description provided for @reasoningBudgetSheetCurrentLevel.
  ///
  /// In en, this message translates to:
  /// **'当前档位：{level}'**
  String reasoningBudgetSheetCurrentLevel(Object level);

  /// No description provided for @reasoningBudgetSheetOffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'关闭推理功能，直接回答'**
  String get reasoningBudgetSheetOffSubtitle;

  /// No description provided for @reasoningBudgetSheetAutoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'由模型自动决定推理级别'**
  String get reasoningBudgetSheetAutoSubtitle;

  /// No description provided for @reasoningBudgetSheetLightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'使用少量推理来回答问题'**
  String get reasoningBudgetSheetLightSubtitle;

  /// No description provided for @reasoningBudgetSheetMediumSubtitle.
  ///
  /// In en, this message translates to:
  /// **'使用较多推理来回答问题'**
  String get reasoningBudgetSheetMediumSubtitle;

  /// No description provided for @reasoningBudgetSheetHeavySubtitle.
  ///
  /// In en, this message translates to:
  /// **'使用大量推理来回答问题，适合复杂问题'**
  String get reasoningBudgetSheetHeavySubtitle;

  /// No description provided for @reasoningBudgetSheetCustomLabel.
  ///
  /// In en, this message translates to:
  /// **'自定义推理预算 (tokens)'**
  String get reasoningBudgetSheetCustomLabel;

  /// No description provided for @reasoningBudgetSheetCustomHint.
  ///
  /// In en, this message translates to:
  /// **'例如：2048 (-1 自动，0 关闭)'**
  String get reasoningBudgetSheetCustomHint;

  /// No description provided for @chatMessageWidgetResendTooltip.
  ///
  /// In en, this message translates to:
  /// **'重新发送'**
  String get chatMessageWidgetResendTooltip;

  /// No description provided for @chatMessageWidgetMoreTooltip.
  ///
  /// In en, this message translates to:
  /// **'更多'**
  String get chatMessageWidgetMoreTooltip;

  /// No description provided for @chatMessageWidgetRegenerateTooltip.
  ///
  /// In en, this message translates to:
  /// **'重新生成'**
  String get chatMessageWidgetRegenerateTooltip;

  /// No description provided for @chatMessageWidgetSpeakTooltip.
  ///
  /// In en, this message translates to:
  /// **'朗读'**
  String get chatMessageWidgetSpeakTooltip;

  /// No description provided for @chatMessageWidgetBuiltinSearchHideNote.
  ///
  /// In en, this message translates to:
  /// **'隐藏内置搜索工具卡片'**
  String get chatMessageWidgetBuiltinSearchHideNote;

  /// No description provided for @sideDrawerHistory.
  ///
  /// In en, this message translates to:
  /// **'聊天历史'**
  String get sideDrawerHistory;

  /// No description provided for @sideDrawerSettings.
  ///
  /// In en, this message translates to:
  /// **'设置'**
  String get sideDrawerSettings;

  /// No description provided for @sideDrawerImportFromQQ.
  ///
  /// In en, this message translates to:
  /// **'QQ头像'**
  String get sideDrawerImportFromQQ;

  /// No description provided for @sideDrawerQQAvatarDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'使用QQ头像'**
  String get sideDrawerQQAvatarDialogTitle;

  /// No description provided for @sideDrawerQQAvatarInputHint.
  ///
  /// In en, this message translates to:
  /// **'输入QQ号码（5-12位）'**
  String get sideDrawerQQAvatarInputHint;

  /// No description provided for @sideDrawerQQAvatarFetchFailed.
  ///
  /// In en, this message translates to:
  /// **'获取随机QQ头像失败，请重试'**
  String get sideDrawerQQAvatarFetchFailed;

  /// No description provided for @sideDrawerRandomQQ.
  ///
  /// In en, this message translates to:
  /// **'随机QQ'**
  String get sideDrawerRandomQQ;

  /// No description provided for @sideDrawerRename.
  ///
  /// In en, this message translates to:
  /// **'重命名'**
  String get sideDrawerRename;

  /// No description provided for @mcpConversationSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'MCP服务器'**
  String get mcpConversationSheetTitle;

  /// No description provided for @mcpConversationSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'选择在此项目中启用的服务'**
  String get mcpConversationSheetSubtitle;

  /// No description provided for @mcpConversationSheetSelectAll.
  ///
  /// In en, this message translates to:
  /// **'全选'**
  String get mcpConversationSheetSelectAll;

  /// No description provided for @mcpConversationSheetClearAll.
  ///
  /// In en, this message translates to:
  /// **'全不选'**
  String get mcpConversationSheetClearAll;

  /// No description provided for @mcpConversationSheetNoRunning.
  ///
  /// In en, this message translates to:
  /// **'暂无已启动的 MCP 服务器'**
  String get mcpConversationSheetNoRunning;

  /// No description provided for @mcpConversationSheetConnected.
  ///
  /// In en, this message translates to:
  /// **'已连接'**
  String get mcpConversationSheetConnected;

  /// No description provided for @mcpConversationSheetToolsCount.
  ///
  /// In en, this message translates to:
  /// **'工具: {enabled}/{total}'**
  String mcpConversationSheetToolsCount(Object enabled, Object total);

  /// No description provided for @modelDetailSheetModelIdDisabledHint.
  ///
  /// In en, this message translates to:
  /// **'{modelId}'**
  String modelDetailSheetModelIdDisabledHint(Object modelId);

  /// No description provided for @modelDetailSheetSearchTool.
  ///
  /// In en, this message translates to:
  /// **'搜索'**
  String get modelDetailSheetSearchTool;

  /// No description provided for @modelDetailSheetSearchToolDescription.
  ///
  /// In en, this message translates to:
  /// **'启用 Google 搜索集成'**
  String get modelDetailSheetSearchToolDescription;

  /// No description provided for @modelDetailSheetModelIdExistsError.
  ///
  /// In en, this message translates to:
  /// **'模型 ID 已存在'**
  String get modelDetailSheetModelIdExistsError;

  /// No description provided for @providerDetailPageSaveButton.
  ///
  /// In en, this message translates to:
  /// **'保存'**
  String get providerDetailPageSaveButton;

  /// No description provided for @providerDetailPageSavedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'已保存'**
  String get providerDetailPageSavedSnackbar;

  /// No description provided for @providersPageModelsCountSuffix.
  ///
  /// In en, this message translates to:
  /// **' models'**
  String get providersPageModelsCountSuffix;

  /// No description provided for @providersPageModelsCountSingleSuffix.
  ///
  /// In en, this message translates to:
  /// **'个模型'**
  String get providersPageModelsCountSingleSuffix;

  /// No description provided for @addProviderSheetCancelButton.
  ///
  /// In en, this message translates to:
  /// **'取消'**
  String get addProviderSheetCancelButton;

  /// No description provided for @importProviderSheetInputHint.
  ///
  /// In en, this message translates to:
  /// **'ai-provider:v1:...'**
  String get importProviderSheetInputHint;

  /// No description provided for @desktopProviderContextMenuShare.
  ///
  /// In en, this message translates to:
  /// **'分享'**
  String get desktopProviderContextMenuShare;

  /// No description provided for @desktopProviderShareCopyText.
  ///
  /// In en, this message translates to:
  /// **'复制文字'**
  String get desktopProviderShareCopyText;

  /// No description provided for @desktopProviderShareCopyQr.
  ///
  /// In en, this message translates to:
  /// **'复制二维码'**
  String get desktopProviderShareCopyQr;

  /// No description provided for @providerModelsGetButton.
  ///
  /// In en, this message translates to:
  /// **'获取'**
  String get providerModelsGetButton;

  /// No description provided for @providerDetailPageCapsVision.
  ///
  /// In en, this message translates to:
  /// **'视觉'**
  String get providerDetailPageCapsVision;

  /// No description provided for @providerDetailPageCapsImage.
  ///
  /// In en, this message translates to:
  /// **'生图'**
  String get providerDetailPageCapsImage;

  /// No description provided for @providerDetailPageCapsTool.
  ///
  /// In en, this message translates to:
  /// **'工具'**
  String get providerDetailPageCapsTool;

  /// No description provided for @providerDetailPageCapsReasoning.
  ///
  /// In en, this message translates to:
  /// **'推理'**
  String get providerDetailPageCapsReasoning;

  /// No description provided for @searchServicesPageEdit.
  ///
  /// In en, this message translates to:
  /// **'编辑'**
  String get searchServicesPageEdit;

  /// No description provided for @searchServicesPageEditServiceTooltip.
  ///
  /// In en, this message translates to:
  /// **'编辑服务'**
  String get searchServicesPageEditServiceTooltip;

  /// No description provided for @searchServicesPageDeleteServiceTooltip.
  ///
  /// In en, this message translates to:
  /// **'删除服务'**
  String get searchServicesPageDeleteServiceTooltip;

  /// No description provided for @searchServicesAddDialogServiceType.
  ///
  /// In en, this message translates to:
  /// **'服务类型'**
  String get searchServicesAddDialogServiceType;

  /// No description provided for @searchServicesAddDialogBingLocal.
  ///
  /// In en, this message translates to:
  /// **'本地'**
  String get searchServicesAddDialogBingLocal;

  /// No description provided for @searchServicesAddDialogCancel.
  ///
  /// In en, this message translates to:
  /// **'取消'**
  String get searchServicesAddDialogCancel;

  /// No description provided for @searchServicesEditDialogEdit.
  ///
  /// In en, this message translates to:
  /// **'编辑'**
  String get searchServicesEditDialogEdit;

  /// No description provided for @searchServicesEditDialogCancel.
  ///
  /// In en, this message translates to:
  /// **'取消'**
  String get searchServicesEditDialogCancel;

  /// No description provided for @searchSettingsSheetBuiltinSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'是否启用模型内置的搜索功能'**
  String get searchSettingsSheetBuiltinSearchDescription;

  /// No description provided for @searchSettingsSheetClaudeDynamicSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in Search (New)'**
  String get searchSettingsSheetClaudeDynamicSearchTitle;

  /// No description provided for @searchSettingsSheetClaudeDynamicSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'Use `web_search_20260209` with dynamic filtering on supported official Claude models.'**
  String get searchSettingsSheetClaudeDynamicSearchDescription;

  /// No description provided for @searchSettingsSheetWebSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'是否启用网页搜索'**
  String get searchSettingsSheetWebSearchDescription;

  /// No description provided for @aboutPageEasterEggMessage.
  ///
  /// In en, this message translates to:
  /// **'\n（好吧现在还没彩蛋）'**
  String get aboutPageEasterEggMessage;

  /// No description provided for @displaySettingsPageShowUserAvatarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'是否在聊天消息中显示用户头像'**
  String get displaySettingsPageShowUserAvatarSubtitle;

  /// No description provided for @displaySettingsPageShowUserNameTimestampSubtitle.
  ///
  /// In en, this message translates to:
  /// **'是否在聊天消息中显示用户名称和时间戳'**
  String get displaySettingsPageShowUserNameTimestampSubtitle;

  /// No description provided for @displaySettingsPageShowUserMessageActionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'在用户消息下方显示复制、重发与更多按钮'**
  String get displaySettingsPageShowUserMessageActionsSubtitle;

  /// No description provided for @displaySettingsPageShowModelNameTimestampSubtitle.
  ///
  /// In en, this message translates to:
  /// **'是否在聊天消息中显示模型名称和时间戳'**
  String get displaySettingsPageShowModelNameTimestampSubtitle;

  /// No description provided for @displaySettingsPageChatModelIconSubtitle.
  ///
  /// In en, this message translates to:
  /// **'是否在聊天消息中显示模型图标'**
  String get displaySettingsPageChatModelIconSubtitle;

  /// No description provided for @displaySettingsPageShowTokenStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'显示 token 用量与消息数量'**
  String get displaySettingsPageShowTokenStatsSubtitle;

  /// No description provided for @displaySettingsPageAutoCollapseThinkingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'思考完成后自动折叠，保持界面简洁'**
  String get displaySettingsPageAutoCollapseThinkingSubtitle;

  /// No description provided for @displaySettingsPageReplayToolResultsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'将上一轮的工具调用与结果随历史一并发送给模型，让模型记住工具执行结果'**
  String get displaySettingsPageReplayToolResultsSubtitle;

  /// No description provided for @displaySettingsPageShowChatListDateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'在左侧对话列表中显示日期分组标签'**
  String get displaySettingsPageShowChatListDateSubtitle;

  /// No description provided for @displaySettingsPageShowUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show app update notifications'**
  String get displaySettingsPageShowUpdatesSubtitle;

  /// No description provided for @displaySettingsPageMessageNavButtonsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'滚动时显示快速跳转按钮'**
  String get displaySettingsPageMessageNavButtonsSubtitle;

  /// No description provided for @displaySettingsPageHapticsOnSidebarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'打开/关闭侧边栏时启用触觉反馈'**
  String get displaySettingsPageHapticsOnSidebarSubtitle;

  /// No description provided for @displaySettingsPageHapticsOnGenerateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'生成消息时启用触觉反馈'**
  String get displaySettingsPageHapticsOnGenerateSubtitle;

  /// No description provided for @displaySettingsPageAutoSwitchTopicsTitle.
  ///
  /// In en, this message translates to:
  /// **'自动切换话题'**
  String get displaySettingsPageAutoSwitchTopicsTitle;

  /// No description provided for @desktopDisplaySettingsTopicPositionTitle.
  ///
  /// In en, this message translates to:
  /// **'Topics Panel Position'**
  String get desktopDisplaySettingsTopicPositionTitle;

  /// No description provided for @desktopDisplaySettingsTopicPositionLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get desktopDisplaySettingsTopicPositionLeft;

  /// No description provided for @desktopDisplaySettingsTopicPositionRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get desktopDisplaySettingsTopicPositionRight;

  /// No description provided for @displaySettingsPageNewChatOnLaunchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'应用启动时自动创建新对话'**
  String get displaySettingsPageNewChatOnLaunchSubtitle;

  /// No description provided for @displaySettingsPageThemeColorTitle.
  ///
  /// In en, this message translates to:
  /// **'主题颜色'**
  String get displaySettingsPageThemeColorTitle;

  /// No description provided for @desktopSettingsFontsTitle.
  ///
  /// In en, this message translates to:
  /// **'字体设置'**
  String get desktopSettingsFontsTitle;

  /// No description provided for @displaySettingsPageTrayTitle.
  ///
  /// In en, this message translates to:
  /// **'Tray'**
  String get displaySettingsPageTrayTitle;

  /// No description provided for @displaySettingsPageTrayShowTrayTitle.
  ///
  /// In en, this message translates to:
  /// **'Show tray icon'**
  String get displaySettingsPageTrayShowTrayTitle;

  /// No description provided for @displaySettingsPageTrayMinimizeOnCloseTitle.
  ///
  /// In en, this message translates to:
  /// **'Minimize to tray on close'**
  String get displaySettingsPageTrayMinimizeOnCloseTitle;

  /// No description provided for @desktopFontAppLabel.
  ///
  /// In en, this message translates to:
  /// **'应用字体'**
  String get desktopFontAppLabel;

  /// No description provided for @desktopFontCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'代码字体'**
  String get desktopFontCodeLabel;

  /// No description provided for @desktopFontFilterHint.
  ///
  /// In en, this message translates to:
  /// **'输入以过滤字体…'**
  String get desktopFontFilterHint;

  /// No description provided for @desktopFontLoading.
  ///
  /// In en, this message translates to:
  /// **'正在加载字体…'**
  String get desktopFontLoading;

  /// No description provided for @displaySettingsPageOtherSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'其他设置'**
  String get displaySettingsPageOtherSettingsTitle;

  /// No description provided for @themeSettingsPageColorPalettesSection.
  ///
  /// In en, this message translates to:
  /// **'配色方案'**
  String get themeSettingsPageColorPalettesSection;

  /// No description provided for @ttsServicesPageAddNotImplemented.
  ///
  /// In en, this message translates to:
  /// **'新增 TTS 服务暂未实现'**
  String get ttsServicesPageAddNotImplemented;

  /// No description provided for @ttsServicesPageConfigureTooltip.
  ///
  /// In en, this message translates to:
  /// **'配置'**
  String get ttsServicesPageConfigureTooltip;

  /// No description provided for @ttsServicesPageTestVoiceTooltip.
  ///
  /// In en, this message translates to:
  /// **'测试语音'**
  String get ttsServicesPageTestVoiceTooltip;

  /// No description provided for @ttsServicesPageStopTooltip.
  ///
  /// In en, this message translates to:
  /// **'停止'**
  String get ttsServicesPageStopTooltip;

  /// No description provided for @ttsServicesPageDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'删除'**
  String get ttsServicesPageDeleteTooltip;

  /// No description provided for @ttsServicesPageNetworkSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'网络 TTS'**
  String get ttsServicesPageNetworkSectionTitle;

  /// No description provided for @ttsServicesPageNoNetworkServices.
  ///
  /// In en, this message translates to:
  /// **'暂无语音服务'**
  String get ttsServicesPageNoNetworkServices;

  /// No description provided for @ttsServicesDialogCancelButton.
  ///
  /// In en, this message translates to:
  /// **'取消'**
  String get ttsServicesDialogCancelButton;

  /// No description provided for @ttsServicesDialogAddButton.
  ///
  /// In en, this message translates to:
  /// **'添加'**
  String get ttsServicesDialogAddButton;

  /// No description provided for @ttsServicesDialogSaveButton.
  ///
  /// In en, this message translates to:
  /// **'保存'**
  String get ttsServicesDialogSaveButton;

  /// No description provided for @imageViewerPageShareButton.
  ///
  /// In en, this message translates to:
  /// **'分享图片'**
  String get imageViewerPageShareButton;

  /// No description provided for @displaySettingsPageEnableDollarLatexSubtitle.
  ///
  /// In en, this message translates to:
  /// **'将 \$...\$ 之间的内容按行内数学公式渲染'**
  String get displaySettingsPageEnableDollarLatexSubtitle;

  /// No description provided for @displaySettingsPageEnableMathSubtitle.
  ///
  /// In en, this message translates to:
  /// **'渲染 LaTeX 数学公式（行内与块级）'**
  String get displaySettingsPageEnableMathSubtitle;

  /// No description provided for @quickPhraseEditButton.
  ///
  /// In en, this message translates to:
  /// **'编辑'**
  String get quickPhraseEditButton;

  /// No description provided for @quickPhraseMenuTitle.
  ///
  /// In en, this message translates to:
  /// **'快捷短语'**
  String get quickPhraseMenuTitle;

  /// No description provided for @assistantEditManageQuickPhraseButton.
  ///
  /// In en, this message translates to:
  /// **'管理快捷短语'**
  String get assistantEditManageQuickPhraseButton;

  /// No description provided for @assistantEditMemorySwitchDescription.
  ///
  /// In en, this message translates to:
  /// **'允许项目主动存储并在对话间引用用户相关信息'**
  String get assistantEditMemorySwitchDescription;

  /// No description provided for @assistantEditRecentChatsSwitchDescription.
  ///
  /// In en, this message translates to:
  /// **'在新对话中引用最近的对话标题以增强上下文'**
  String get assistantEditRecentChatsSwitchDescription;

  /// No description provided for @assistantEditPresetRoleUser.
  ///
  /// In en, this message translates to:
  /// **'用户'**
  String get assistantEditPresetRoleUser;

  /// No description provided for @assistantEditPresetRoleAssistant.
  ///
  /// In en, this message translates to:
  /// **'项目'**
  String get assistantEditPresetRoleAssistant;

  /// No description provided for @assistantTagsCreateButton.
  ///
  /// In en, this message translates to:
  /// **'创建'**
  String get assistantTagsCreateButton;

  /// No description provided for @assistantTagsRenameButton.
  ///
  /// In en, this message translates to:
  /// **'重命名'**
  String get assistantTagsRenameButton;

  /// No description provided for @assistantTagsDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'删除'**
  String get assistantTagsDeleteButton;

  /// No description provided for @mcpTransportTagStdio.
  ///
  /// In en, this message translates to:
  /// **'STDIO'**
  String get mcpTransportTagStdio;

  /// No description provided for @networkProxySettingsHeader.
  ///
  /// In en, this message translates to:
  /// **'代理设置'**
  String get networkProxySettingsHeader;

  /// No description provided for @desktopShowProviderInModelCapsule.
  ///
  /// In en, this message translates to:
  /// **'模型胶囊显示供应商'**
  String get desktopShowProviderInModelCapsule;

  /// No description provided for @logViewerOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'打开日志目录'**
  String get logViewerOpenFolder;

  /// No description provided for @settingsPageStatistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get settingsPageStatistics;

  /// No description provided for @statsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statsPageTitle;

  /// No description provided for @statsPageRangeAllTime.
  ///
  /// In en, this message translates to:
  /// **'All Time'**
  String get statsPageRangeAllTime;

  /// No description provided for @statsPageRangeLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 Days'**
  String get statsPageRangeLast30Days;

  /// No description provided for @statsPageRangePreviousMonth.
  ///
  /// In en, this message translates to:
  /// **'Last Month'**
  String get statsPageRangePreviousMonth;

  /// No description provided for @statsPageRangePreviousQuarter.
  ///
  /// In en, this message translates to:
  /// **'Last Quarter'**
  String get statsPageRangePreviousQuarter;

  /// No description provided for @statsPageRangeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get statsPageRangeCustom;

  /// No description provided for @statsPageHeatmapTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat Heatmap'**
  String get statsPageHeatmapTitle;

  /// No description provided for @statsPageHeatmapLess.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get statsPageHeatmapLess;

  /// No description provided for @statsPageHeatmapMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get statsPageHeatmapMore;

  /// No description provided for @statsPageSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get statsPageSummaryTitle;

  /// No description provided for @statsPageTotalConversations.
  ///
  /// In en, this message translates to:
  /// **'Total Conversations'**
  String get statsPageTotalConversations;

  /// No description provided for @statsPageTotalMessages.
  ///
  /// In en, this message translates to:
  /// **'Total Messages'**
  String get statsPageTotalMessages;

  /// No description provided for @statsPageInputTokens.
  ///
  /// In en, this message translates to:
  /// **'Input Tokens'**
  String get statsPageInputTokens;

  /// No description provided for @statsPageOutputTokens.
  ///
  /// In en, this message translates to:
  /// **'Output Tokens'**
  String get statsPageOutputTokens;

  /// No description provided for @statsPageCachedTokens.
  ///
  /// In en, this message translates to:
  /// **'Cached Tokens'**
  String get statsPageCachedTokens;

  /// No description provided for @statsPageLaunchCount.
  ///
  /// In en, this message translates to:
  /// **'App Launches'**
  String get statsPageLaunchCount;

  /// No description provided for @statsPageUsageTrendTitle.
  ///
  /// In en, this message translates to:
  /// **'Usage Trend'**
  String get statsPageUsageTrendTitle;

  /// No description provided for @statsPageModelUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Model Usage'**
  String get statsPageModelUsageTitle;

  /// No description provided for @statsPageAssistantUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Project Usage'**
  String get statsPageAssistantUsageTitle;

  /// No description provided for @statsPageModelColumn.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get statsPageModelColumn;

  /// No description provided for @statsPageAssistantColumn.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get statsPageAssistantColumn;

  /// No description provided for @statsPageMessagesColumn.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get statsPageMessagesColumn;

  /// No description provided for @statsPageTopicsColumn.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get statsPageTopicsColumn;

  /// No description provided for @statsPageEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No statistics yet'**
  String get statsPageEmptyTitle;

  /// No description provided for @statsPageShowAllTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get statsPageShowAllTooltip;

  /// No description provided for @statsPageClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get statsPageClose;

  /// No description provided for @statsPageUnknownProvider.
  ///
  /// In en, this message translates to:
  /// **'Unknown Provider'**
  String get statsPageUnknownProvider;

  /// No description provided for @statsPageUnknownAssistant.
  ///
  /// In en, this message translates to:
  /// **'Default Project'**
  String get statsPageUnknownAssistant;

  /// No description provided for @statsPageUnknownModel.
  ///
  /// In en, this message translates to:
  /// **'Unknown Model'**
  String get statsPageUnknownModel;

  /// No description provided for @statsPageCustomRangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom Range'**
  String get statsPageCustomRangeTitle;

  /// No description provided for @statsPageCustomRangeStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get statsPageCustomRangeStart;

  /// No description provided for @statsPageCustomRangeEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get statsPageCustomRangeEnd;

  /// No description provided for @statsPageCustomRangeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get statsPageCustomRangeCancel;

  /// No description provided for @statsPageCustomRangeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get statsPageCustomRangeApply;

  /// No description provided for @tokenDetailTotalTokens.
  ///
  /// In en, this message translates to:
  /// **'{count} tokens'**
  String tokenDetailTotalTokens(int count);

  /// No description provided for @workspaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Workspace'**
  String get workspaceTitle;

  /// No description provided for @workspaceNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set (using the default private directory)'**
  String get workspaceNotSet;

  /// No description provided for @workspaceChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get workspaceChooseFolder;

  /// No description provided for @workspaceUseDefaultDirectory.
  ///
  /// In en, this message translates to:
  /// **'Use default directory'**
  String get workspaceUseDefaultDirectory;

  /// No description provided for @workspaceClear.
  ///
  /// In en, this message translates to:
  /// **'Clear workspace'**
  String get workspaceClear;

  /// No description provided for @workspaceDoNotUse.
  ///
  /// In en, this message translates to:
  /// **'Do not use workspace'**
  String get workspaceDoNotUse;

  /// No description provided for @workspaceUseProjectDirectory.
  ///
  /// In en, this message translates to:
  /// **'Use project default directory'**
  String get workspaceUseProjectDirectory;

  /// No description provided for @workspaceDefaultDirectorySettings.
  ///
  /// In en, this message translates to:
  /// **'Default working directory'**
  String get workspaceDefaultDirectorySettings;

  /// No description provided for @workspaceEnableToggle.
  ///
  /// In en, this message translates to:
  /// **'Enable workspace'**
  String get workspaceEnableToggle;

  /// No description provided for @workspaceDisabledHint.
  ///
  /// In en, this message translates to:
  /// **'Workspace disabled'**
  String get workspaceDisabledHint;

  /// No description provided for @workspaceDirectoryMenu.
  ///
  /// In en, this message translates to:
  /// **'Workspace directory'**
  String get workspaceDirectoryMenu;

  /// No description provided for @workspaceToolsMenu.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get workspaceToolsMenu;

  /// No description provided for @workspaceToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get workspaceToolsTitle;

  /// No description provided for @workspaceToolsDescription.
  ///
  /// In en, this message translates to:
  /// **'Disabled tools are not offered to the model. File tools are off while the workspace is disabled.'**
  String get workspaceToolsDescription;

  /// No description provided for @workspacePermissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get workspacePermissionsTitle;

  /// No description provided for @workspaceFilesOutsideAllowAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Files outside workspace'**
  String get workspaceFilesOutsideAllowAllTitle;

  /// No description provided for @workspaceFilesOutsideAllowAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask before reading or writing outside the workspace. Turn on to allow all.'**
  String get workspaceFilesOutsideAllowAllSubtitle;

  /// No description provided for @workspaceShellAllowAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Shell commands'**
  String get workspaceShellAllowAllTitle;

  /// No description provided for @workspaceShellAllowAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask before running shell commands. Turn on to allow all.'**
  String get workspaceShellAllowAllSubtitle;

  /// No description provided for @addonsWriteTodosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep a todo list for multi-step tasks'**
  String get addonsWriteTodosSubtitle;

  /// No description provided for @addonsAskUserSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Let the assistant ask clarifying questions'**
  String get addonsAskUserSubtitle;

  /// No description provided for @addonsSubagentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Delegate self-contained subtasks to an isolated helper; only the final result comes back'**
  String get addonsSubagentSubtitle;

  /// No description provided for @builtInToolWriteTodosName.
  ///
  /// In en, this message translates to:
  /// **'Write Todos'**
  String get builtInToolWriteTodosName;

  /// No description provided for @builtInToolAskUserName.
  ///
  /// In en, this message translates to:
  /// **'Ask User'**
  String get builtInToolAskUserName;

  /// No description provided for @builtInToolSubagentName.
  ///
  /// In en, this message translates to:
  /// **'Subagents'**
  String get builtInToolSubagentName;

  /// No description provided for @workspaceDefaultDirectoryPrivate.
  ///
  /// In en, this message translates to:
  /// **'App private directory'**
  String get workspaceDefaultDirectoryPrivate;

  /// No description provided for @workspaceUseAppPrivateDirectory.
  ///
  /// In en, this message translates to:
  /// **'Use app private directory'**
  String get workspaceUseAppPrivateDirectory;

  /// No description provided for @workspaceDefaultDirectoryDescription.
  ///
  /// In en, this message translates to:
  /// **'This applies to projects and conversations that use the default directory.'**
  String get workspaceDefaultDirectoryDescription;

  /// No description provided for @workspaceFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get workspaceFiles;

  /// No description provided for @workspaceDiskUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Disk usage'**
  String get workspaceDiskUsageTitle;

  /// No description provided for @workspaceDiskUsageSummary.
  ///
  /// In en, this message translates to:
  /// **'{size} · {count, plural, =1{1 file} other{{count} files}}'**
  String workspaceDiskUsageSummary(String size, int count);

  /// No description provided for @workspaceDiskUsageHint.
  ///
  /// In en, this message translates to:
  /// **'Workspace files only.'**
  String get workspaceDiskUsageHint;

  /// No description provided for @workspaceDiskUsageLoading.
  ///
  /// In en, this message translates to:
  /// **'Measuring workspace usage…'**
  String get workspaceDiskUsageLoading;

  /// No description provided for @workspaceDiskUsageError.
  ///
  /// In en, this message translates to:
  /// **'Unable to measure this workspace.'**
  String get workspaceDiskUsageError;

  /// No description provided for @workspaceDiskUsagePartial.
  ///
  /// In en, this message translates to:
  /// **'Partial scan: stopped after {count} entries.'**
  String workspaceDiskUsagePartial(int count);

  /// No description provided for @workspaceDiskUsageRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh disk usage'**
  String get workspaceDiskUsageRefresh;

  /// No description provided for @workspaceToolsDeveloperWriteLimit.
  ///
  /// In en, this message translates to:
  /// **'Developer mode raises the per-file write limit to 2 MB (default 512 KB).'**
  String get workspaceToolsDeveloperWriteLimit;

  /// No description provided for @workspaceSelectFolderDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Select workspace'**
  String get workspaceSelectFolderDialogTitle;

  /// No description provided for @workspaceFileBrowserEmpty.
  ///
  /// In en, this message translates to:
  /// **'This directory is empty.'**
  String get workspaceFileBrowserEmpty;

  /// No description provided for @workspaceFileBrowserReadError.
  ///
  /// In en, this message translates to:
  /// **'Unable to read this directory: {error}'**
  String workspaceFileBrowserReadError(Object error);

  /// No description provided for @workspaceFileBrowserOpenError.
  ///
  /// In en, this message translates to:
  /// **'Unable to open entry: {error}'**
  String workspaceFileBrowserOpenError(Object error);

  /// No description provided for @chatMessageWidgetShowInFolder.
  ///
  /// In en, this message translates to:
  /// **'Show in folder'**
  String get chatMessageWidgetShowInFolder;

  /// No description provided for @workspaceShowInFolderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This folder can\'t be opened with the system file manager.'**
  String get workspaceShowInFolderUnavailable;

  /// No description provided for @chatMessageWidgetOpenExternally.
  ///
  /// In en, this message translates to:
  /// **'Open externally'**
  String get chatMessageWidgetOpenExternally;

  /// No description provided for @chatMessageWidgetDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get chatMessageWidgetDownload;

  /// No description provided for @chatMessageWidgetFileActions.
  ///
  /// In en, this message translates to:
  /// **'File actions'**
  String get chatMessageWidgetFileActions;

  /// No description provided for @markdownTableLabel.
  ///
  /// In en, this message translates to:
  /// **'Table'**
  String get markdownTableLabel;

  /// No description provided for @markdownTableExportMarkdownButton.
  ///
  /// In en, this message translates to:
  /// **'Export Markdown'**
  String get markdownTableExportMarkdownButton;

  /// No description provided for @markdownAlertNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get markdownAlertNoteTitle;

  /// No description provided for @markdownAlertTipTitle.
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get markdownAlertTipTitle;

  /// No description provided for @markdownAlertImportantTitle.
  ///
  /// In en, this message translates to:
  /// **'Important'**
  String get markdownAlertImportantTitle;

  /// No description provided for @markdownAlertWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get markdownAlertWarningTitle;

  /// No description provided for @markdownAlertCautionTitle.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get markdownAlertCautionTitle;

  /// No description provided for @mermaidImageTab.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get mermaidImageTab;

  /// No description provided for @mermaidCodeTab.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get mermaidCodeTab;

  /// No description provided for @webView2NotAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'WebView2 unavailable'**
  String get webView2NotAvailableTitle;

  /// No description provided for @webView2NotAvailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Microsoft Edge WebView2 Runtime is missing, so this content cannot be displayed here. Install the WebView2 Runtime and try again, or open it in your external browser.'**
  String get webView2NotAvailableMessage;

  /// No description provided for @webView2InstallAction.
  ///
  /// In en, this message translates to:
  /// **'Install WebView2 Runtime'**
  String get webView2InstallAction;

  /// No description provided for @aboutPageAiContentPolicy.
  ///
  /// In en, this message translates to:
  /// **'AI Content Policy'**
  String get aboutPageAiContentPolicy;

  /// No description provided for @aiContentPolicyDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Responses are generated by AI and may be inaccurate, outdated, biased, or inappropriate. Always verify important information before relying on it.'**
  String get aiContentPolicyDisclaimer;

  /// No description provided for @aiContentPolicyReportAction.
  ///
  /// In en, this message translates to:
  /// **'Open GitHub Issues'**
  String get aiContentPolicyReportAction;

  /// No description provided for @aiContentPolicyReportHint.
  ///
  /// In en, this message translates to:
  /// **'To report harmful or inappropriate content, please open an issue on GitHub.'**
  String get aiContentPolicyReportHint;

  /// No description provided for @softStopMaxStepsNote.
  ///
  /// In en, this message translates to:
  /// **'The run reached its step limit and stopped; send a message to continue.'**
  String get softStopMaxStepsNote;

  /// No description provided for @softStopTokenBudgetNote.
  ///
  /// In en, this message translates to:
  /// **'The run reached its token budget and stopped; send a message to continue.'**
  String get softStopTokenBudgetNote;

  /// No description provided for @modelDetailReasoningSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Reasoning effort override'**
  String get modelDetailReasoningSectionTitle;

  /// No description provided for @modelDetailReasoningModeInherited.
  ///
  /// In en, this message translates to:
  /// **'Follow built-in rules'**
  String get modelDetailReasoningModeInherited;

  /// No description provided for @modelDetailReasoningModeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get modelDetailReasoningModeCustom;

  /// No description provided for @modelDetailReasoningDescription.
  ///
  /// In en, this message translates to:
  /// **'Override which reasoning effort levels are offered for this model. Leave on \"Follow built-in rules\" unless the model is missing levels or rejects a level.'**
  String get modelDetailReasoningDescription;

  /// No description provided for @modelDetailReasoningEffortsLabel.
  ///
  /// In en, this message translates to:
  /// **'Supported effort levels'**
  String get modelDetailReasoningEffortsLabel;

  /// No description provided for @modelDetailReasoningOffFallbackLabel.
  ///
  /// In en, this message translates to:
  /// **'When reasoning is Off, send'**
  String get modelDetailReasoningOffFallbackLabel;

  /// No description provided for @modelDetailReasoningOffFallbackOmit.
  ///
  /// In en, this message translates to:
  /// **'Omit the parameter'**
  String get modelDetailReasoningOffFallbackOmit;

  /// No description provided for @modelDetailReasoningAlwaysThinking.
  ///
  /// In en, this message translates to:
  /// **'Model always reasons (hide Off)'**
  String get modelDetailReasoningAlwaysThinking;

  /// No description provided for @modelDetailReasoningStripSampling.
  ///
  /// In en, this message translates to:
  /// **'Strip temperature / top_p while reasoning'**
  String get modelDetailReasoningStripSampling;

  /// No description provided for @modelDetailReasoningAdaptive.
  ///
  /// In en, this message translates to:
  /// **'Adaptive thinking (Claude)'**
  String get modelDetailReasoningAdaptive;

  /// No description provided for @modelDetailReasoningResetToBuiltin.
  ///
  /// In en, this message translates to:
  /// **'Reset to built-in'**
  String get modelDetailReasoningResetToBuiltin;

  /// No description provided for @modelDetailReasoningProbeButton.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect levels'**
  String get modelDetailReasoningProbeButton;

  /// No description provided for @modelDetailReasoningProbeUnsupportedTransport.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect supports OpenAI-compatible providers only'**
  String get modelDetailReasoningProbeUnsupportedTransport;

  /// No description provided for @modelDetailReasoningProbeRunning.
  ///
  /// In en, this message translates to:
  /// **'Probing effort levels…'**
  String get modelDetailReasoningProbeRunning;

  /// No description provided for @modelDetailReasoningProbeFailed.
  ///
  /// In en, this message translates to:
  /// **'Probe failed: model unreachable or unauthorized'**
  String get modelDetailReasoningProbeFailed;

  /// No description provided for @modelDetailReasoningProbeResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Detection result'**
  String get modelDetailReasoningProbeResultTitle;

  /// No description provided for @modelDetailReasoningProbeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply detected levels'**
  String get modelDetailReasoningProbeApply;

  /// No description provided for @modelDetailReasoningProbeKeepCurrent.
  ///
  /// In en, this message translates to:
  /// **'Keep current settings'**
  String get modelDetailReasoningProbeKeepCurrent;

  /// No description provided for @modelDetailReasoningProbeCancelled.
  ///
  /// In en, this message translates to:
  /// **'Detection cancelled'**
  String get modelDetailReasoningProbeCancelled;

  /// No description provided for @modelDetailReasoningWireLabel.
  ///
  /// In en, this message translates to:
  /// **'Reasoning parameter format'**
  String get modelDetailReasoningWireLabel;

  /// No description provided for @modelDetailReasoningWireDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose how reasoning parameters are written for this model. A wrong format can be rejected by the provider (400). A custom body overrides this setting.'**
  String get modelDetailReasoningWireDescription;

  /// No description provided for @modelDetailReasoningWireAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (detect from provider)'**
  String get modelDetailReasoningWireAuto;

  /// No description provided for @modelDetailReasoningWireChatEffort.
  ///
  /// In en, this message translates to:
  /// **'reasoning_effort'**
  String get modelDetailReasoningWireChatEffort;

  /// No description provided for @modelDetailReasoningWireChatReasoningEffortObj.
  ///
  /// In en, this message translates to:
  /// **'reasoning.effort'**
  String get modelDetailReasoningWireChatReasoningEffortObj;

  /// No description provided for @modelDetailReasoningWireChatReasoningBudgetObj.
  ///
  /// In en, this message translates to:
  /// **'reasoning.enabled + max_tokens'**
  String get modelDetailReasoningWireChatReasoningBudgetObj;

  /// No description provided for @modelDetailReasoningWireChatThinkingBudget.
  ///
  /// In en, this message translates to:
  /// **'thinking.type + budget_tokens'**
  String get modelDetailReasoningWireChatThinkingBudget;

  /// No description provided for @modelDetailReasoningWireChatEnableThinking.
  ///
  /// In en, this message translates to:
  /// **'enable_thinking + thinking_budget'**
  String get modelDetailReasoningWireChatEnableThinking;

  /// No description provided for @modelDetailReasoningWireChatThinkingMode.
  ///
  /// In en, this message translates to:
  /// **'thinking_mode'**
  String get modelDetailReasoningWireChatThinkingMode;

  /// No description provided for @modelDetailReasoningWireChatTemplateKwargs.
  ///
  /// In en, this message translates to:
  /// **'chat_template_kwargs.thinking'**
  String get modelDetailReasoningWireChatTemplateKwargs;

  /// No description provided for @modelDetailReasoningWireNone.
  ///
  /// In en, this message translates to:
  /// **'Don\'t send'**
  String get modelDetailReasoningWireNone;

  /// No description provided for @modelDetailReasoningWireResponsesEffort.
  ///
  /// In en, this message translates to:
  /// **'reasoning.effort'**
  String get modelDetailReasoningWireResponsesEffort;

  /// No description provided for @modelDetailReasoningWireClaudeBudget.
  ///
  /// In en, this message translates to:
  /// **'thinking.budget_tokens'**
  String get modelDetailReasoningWireClaudeBudget;

  /// No description provided for @modelDetailReasoningWireClaudeAdaptive.
  ///
  /// In en, this message translates to:
  /// **'adaptive + output_config.effort'**
  String get modelDetailReasoningWireClaudeAdaptive;

  /// No description provided for @modelDetailReasoningWireClaudeAdaptiveBetweenTools.
  ///
  /// In en, this message translates to:
  /// **'adaptive / between_tools'**
  String get modelDetailReasoningWireClaudeAdaptiveBetweenTools;

  /// No description provided for @modelDetailReasoningWireGeminiBudget.
  ///
  /// In en, this message translates to:
  /// **'thinkingBudget'**
  String get modelDetailReasoningWireGeminiBudget;

  /// No description provided for @modelDetailReasoningWireGeminiLevel.
  ///
  /// In en, this message translates to:
  /// **'thinkingLevel'**
  String get modelDetailReasoningWireGeminiLevel;

  /// No description provided for @modelDetailReasoningWireToggleOnlyNote.
  ///
  /// In en, this message translates to:
  /// **'This format only maps on/off; it does not support budget tiers.'**
  String get modelDetailReasoningWireToggleOnlyNote;

  /// No description provided for @settingsPageSkills.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get settingsPageSkills;

  /// No description provided for @skillsTitle.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get skillsTitle;

  /// No description provided for @skillsPreloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Preload skills'**
  String get skillsPreloadTitle;

  /// No description provided for @skillsPreloadDescription.
  ///
  /// In en, this message translates to:
  /// **'Load skill descriptions into the LLM context so it can invoke skills on its own. When off, you can still invoke a skill with the /skill command.'**
  String get skillsPreloadDescription;

  /// No description provided for @skillsInstalledSection.
  ///
  /// In en, this message translates to:
  /// **'Installed ({count})'**
  String skillsInstalledSection(int count);

  /// No description provided for @skillsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'No skills installed yet. Add, import, or download from GitHub.'**
  String get skillsEmptyMessage;

  /// No description provided for @skillsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading skills…'**
  String get skillsLoading;

  /// No description provided for @skillsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Failed to load skills'**
  String get skillsLoadError;

  /// No description provided for @skillsAddTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add skill'**
  String get skillsAddTooltip;

  /// No description provided for @skillsAddTitle.
  ///
  /// In en, this message translates to:
  /// **'New Skill'**
  String get skillsAddTitle;

  /// No description provided for @skillsImportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import skill files'**
  String get skillsImportTooltip;

  /// No description provided for @skillsImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Imported {count}'**
  String skillsImportSuccess(int count);

  /// No description provided for @skillsImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed'**
  String get skillsImportFailed;

  /// No description provided for @skillsGithubTooltip.
  ///
  /// In en, this message translates to:
  /// **'Download from GitHub'**
  String get skillsGithubTooltip;

  /// No description provided for @skillsDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete skill'**
  String get skillsDeleteTooltip;

  /// No description provided for @skillsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete skill \"{name}\"? The whole folder will be removed.'**
  String skillsDeleteConfirm(String name);

  /// No description provided for @skillsDeleteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Removed skill \"{name}\"'**
  String skillsDeleteSuccess(String name);

  /// No description provided for @skillsDeleteShadowedProject.
  ///
  /// In en, this message translates to:
  /// **'Removed the global skill \"{name}\", but a same-named read-only project skill remains in the workspace — the input-bar skills menu still lists it.'**
  String skillsDeleteShadowedProject(String name);

  /// No description provided for @skillsDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed'**
  String get skillsDeleteFailed;

  /// No description provided for @skillsOverwriteConfirm.
  ///
  /// In en, this message translates to:
  /// **'A skill named \"{name}\" already exists. Overwrite it?'**
  String skillsOverwriteConfirm(String name);

  /// No description provided for @skillsConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get skillsConfirmButton;

  /// No description provided for @skillNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get skillNameLabel;

  /// No description provided for @skillNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Lowercase letters, digits and single hyphens only (e.g. my-skill).'**
  String get skillNameInvalid;

  /// No description provided for @skillDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get skillDescriptionLabel;

  /// No description provided for @skillBodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Instructions (Markdown)'**
  String get skillBodyLabel;

  /// No description provided for @skillScopeGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global'**
  String get skillScopeGlobal;

  /// No description provided for @skillScopeProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get skillScopeProject;

  /// No description provided for @skillSourceManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get skillSourceManual;

  /// No description provided for @skillSourceFile.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get skillSourceFile;

  /// No description provided for @skillSourceGithub.
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get skillSourceGithub;

  /// No description provided for @skillSourceExternal.
  ///
  /// In en, this message translates to:
  /// **'External'**
  String get skillSourceExternal;

  /// No description provided for @skillFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String skillFilesCount(int count);

  /// No description provided for @skillsFolderConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Install skill folder'**
  String get skillsFolderConfirmTitle;

  /// No description provided for @skillsFolderConfirmFiles.
  ///
  /// In en, this message translates to:
  /// **'This SKILL.md sits next to {count} file(s). Install the whole folder?'**
  String skillsFolderConfirmFiles(int count);

  /// No description provided for @skillsFolderConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'Cancel imports the SKILL.md alone (without the other files).'**
  String get skillsFolderConfirmHint;

  /// No description provided for @skillsImportFolderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import a skill folder'**
  String get skillsImportFolderTooltip;

  /// No description provided for @skillsImportFolderDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Select a skill folder'**
  String get skillsImportFolderDialogTitle;

  /// No description provided for @skillsImportFolderConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Install skill folder'**
  String get skillsImportFolderConfirmTitle;

  /// No description provided for @skillsImportFolderConfirmFiles.
  ///
  /// In en, this message translates to:
  /// **'This folder holds {count} file(s). Install it as one skill?'**
  String skillsImportFolderConfirmFiles(int count);

  /// No description provided for @skillsImportFolderConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'Cancel installs nothing.'**
  String get skillsImportFolderConfirmHint;

  /// No description provided for @skillsImportFolderNoSkillMd.
  ///
  /// In en, this message translates to:
  /// **'No SKILL.md in the selected folder — nothing was imported.'**
  String get skillsImportFolderNoSkillMd;

  /// No description provided for @skillsImportFolderMultipleSkills.
  ///
  /// In en, this message translates to:
  /// **'That folder contains several skills — pick a single skill folder.'**
  String get skillsImportFolderMultipleSkills;

  /// No description provided for @skillsImportFolderUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The selected folder could not be read — nothing was imported.'**
  String get skillsImportFolderUnreadable;

  /// No description provided for @skillsMobileFileImportNote.
  ///
  /// In en, this message translates to:
  /// **'On iOS, importing a file installs the SKILL.md alone — a skill\'s attachments come in through GitHub download.'**
  String get skillsMobileFileImportNote;

  /// No description provided for @skillsMobilePickUnresolvedNote.
  ///
  /// In en, this message translates to:
  /// **'That file\'s folder could not be read, so the SKILL.md was installed alone — pick the same SKILL.md through Internal storage instead, or use GitHub download, to bring a skill\'s attachments along.'**
  String get skillsMobilePickUnresolvedNote;

  /// No description provided for @skillsGithubDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Download skills from GitHub'**
  String get skillsGithubDialogTitle;

  /// No description provided for @skillsGithubRepoHint.
  ///
  /// In en, this message translates to:
  /// **'owner/repo or GitHub URL'**
  String get skillsGithubRepoHint;

  /// No description provided for @skillsGithubListButton.
  ///
  /// In en, this message translates to:
  /// **'List skills'**
  String get skillsGithubListButton;

  /// No description provided for @skillsGithubListing.
  ///
  /// In en, this message translates to:
  /// **'Loading repository…'**
  String get skillsGithubListing;

  /// No description provided for @skillsGithubDownloadButton.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get skillsGithubDownloadButton;

  /// No description provided for @skillsGithubDownloadSuccess.
  ///
  /// In en, this message translates to:
  /// **'Installed skill \"{name}\"'**
  String skillsGithubDownloadSuccess(String name);

  /// No description provided for @skillsGithubError404.
  ///
  /// In en, this message translates to:
  /// **'Repository not found. It may be private — only public repositories are supported.'**
  String get skillsGithubError404;

  /// No description provided for @skillsGithubRateLimit.
  ///
  /// In en, this message translates to:
  /// **'GitHub API rate limit reached (60 unauthenticated requests/hour). Try again later.'**
  String get skillsGithubRateLimit;

  /// No description provided for @skillsGithubInvalidRepo.
  ///
  /// In en, this message translates to:
  /// **'Invalid repository. Use owner/repo or a github.com URL.'**
  String get skillsGithubInvalidRepo;

  /// No description provided for @skillsGithubNoSkills.
  ///
  /// In en, this message translates to:
  /// **'No folders containing SKILL.md found in this repository.'**
  String get skillsGithubNoSkills;

  /// No description provided for @skillsGithubTruncated.
  ///
  /// In en, this message translates to:
  /// **'The repository listing was truncated by GitHub; some skills may be missing.'**
  String get skillsGithubTruncated;

  /// No description provided for @skillsGithubListFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to list skills'**
  String get skillsGithubListFailed;

  /// No description provided for @skillsFormatHelp.
  ///
  /// In en, this message translates to:
  /// **'A skill is a folder under .agents/skills/ containing a SKILL.md with YAML frontmatter (name must equal the folder name). Skills are compatible with Claude Code and other tools. In chat, type /skill <name> or use the skills button to load one.'**
  String get skillsFormatHelp;

  /// No description provided for @skillsInvocationEmptyPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Follow the instructions in the skill loaded above.'**
  String get skillsInvocationEmptyPlaceholder;

  /// No description provided for @skillsDesktopDeleteHint.
  ///
  /// In en, this message translates to:
  /// **'Global skills live in {path}. That directory is shared with Claude Code and other tools, so in-app deletion is disabled — remove a skill by deleting its folder.'**
  String skillsDesktopDeleteHint(String path);

  /// No description provided for @skillsProjectHint.
  ///
  /// In en, this message translates to:
  /// **'Project skills are auto-discovered from .agents/skills/ in the conversation workspace and are read-only.'**
  String get skillsProjectHint;

  /// No description provided for @skillsNoBackupNote.
  ///
  /// In en, this message translates to:
  /// **'Skills are plain files on disk and are not included in backups.'**
  String get skillsNoBackupNote;

  /// No description provided for @skillsOpenFolderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Open skills folder'**
  String get skillsOpenFolderTooltip;

  /// No description provided for @chatInputBarSkillsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get chatInputBarSkillsTooltip;

  /// No description provided for @skillInvocationFailed.
  ///
  /// In en, this message translates to:
  /// **'Skill \"{name}\" is not installed'**
  String skillInvocationFailed(String name);

  /// No description provided for @chatMessageWidgetSkillLoad.
  ///
  /// In en, this message translates to:
  /// **'Load skill: {name}'**
  String chatMessageWidgetSkillLoad(String name);

  /// No description provided for @chatMessageWidgetSkillToken.
  ///
  /// In en, this message translates to:
  /// **'Skill: {name}'**
  String chatMessageWidgetSkillToken(String name);

  /// No description provided for @chatMessageWidgetWebFetch.
  ///
  /// In en, this message translates to:
  /// **'Read: {url}'**
  String chatMessageWidgetWebFetch(String url);

  /// No description provided for @searchWebFetchSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Web Fetch'**
  String get searchWebFetchSectionTitle;

  /// No description provided for @searchWebFetchEnabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Web Fetch'**
  String get searchWebFetchEnabledTitle;

  /// No description provided for @searchWebFetchEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Let the model read web pages with the built-in web_fetch tool.'**
  String get searchWebFetchEnabledDescription;

  /// No description provided for @searchWebFetchSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Fetch source'**
  String get searchWebFetchSourceTitle;

  /// No description provided for @searchWebFetchSourceLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get searchWebFetchSourceLocal;

  /// No description provided for @searchWebFetchSourceFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow search'**
  String get searchWebFetchSourceFollow;

  /// No description provided for @searchWebFetchSourceProvider.
  ///
  /// In en, this message translates to:
  /// **'Specific provider'**
  String get searchWebFetchSourceProvider;

  /// No description provided for @searchWebFetchAllowPostTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow POST'**
  String get searchWebFetchAllowPostTitle;

  /// No description provided for @searchWebFetchAllowPostDescription.
  ///
  /// In en, this message translates to:
  /// **'POST requests may change server state. Only enable this when you need to call an API endpoint.'**
  String get searchWebFetchAllowPostDescription;

  /// No description provided for @searchWebFetchAllowPrivateHostsTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow private addresses'**
  String get searchWebFetchAllowPrivateHostsTitle;

  /// No description provided for @searchWebFetchAllowPrivateHostsDescription.
  ///
  /// In en, this message translates to:
  /// **'Only enable this on a network you trust. It allows requests to localhost and LAN services.'**
  String get searchWebFetchAllowPrivateHostsDescription;

  /// No description provided for @searchWebFetchTier2Note.
  ///
  /// In en, this message translates to:
  /// **'With a provider source, the URL is sent to that provider and billed by its plan.'**
  String get searchWebFetchTier2Note;

  /// No description provided for @addProviderSheetAccountTab.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get addProviderSheetAccountTab;

  /// No description provided for @oauthSignInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get oauthSignInButton;

  /// No description provided for @oauthAddAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get oauthAddAnotherAccount;

  /// No description provided for @oauthWaitingBrowser.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the browser. Finish signing in there and return to OmniChat.'**
  String get oauthWaitingBrowser;

  /// No description provided for @oauthOpenBrowserAgain.
  ///
  /// In en, this message translates to:
  /// **'Open sign-in page'**
  String get oauthOpenBrowserAgain;

  /// No description provided for @oauthCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get oauthCancel;

  /// No description provided for @oauthManualHint.
  ///
  /// In en, this message translates to:
  /// **'Paste the authorization code, code#state, or the full callback URL'**
  String get oauthManualHint;

  /// No description provided for @oauthManualSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit code'**
  String get oauthManualSubmit;

  /// No description provided for @oauthManualWaiting.
  ///
  /// In en, this message translates to:
  /// **'Automatic callback did not complete. Paste the code from the browser instead.'**
  String get oauthManualWaiting;

  /// No description provided for @oauthDeviceRequesting.
  ///
  /// In en, this message translates to:
  /// **'Requesting a device code...'**
  String get oauthDeviceRequesting;

  /// No description provided for @oauthDeviceWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for confirmation on the device page...'**
  String get oauthDeviceWaiting;

  /// No description provided for @oauthExchanging.
  ///
  /// In en, this message translates to:
  /// **'Exchanging the authorization code...'**
  String get oauthExchanging;

  /// No description provided for @oauthDeviceCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter this code on the provider page:'**
  String get oauthDeviceCodeHint;

  /// No description provided for @oauthOpenDevicePage.
  ///
  /// In en, this message translates to:
  /// **'Open device page'**
  String get oauthOpenDevicePage;

  /// No description provided for @oauthSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed'**
  String get oauthSignInFailed;

  /// No description provided for @oauthRiskNotice.
  ///
  /// In en, this message translates to:
  /// **'This signs in with a subscription account through an unofficial client. Provider terms may change and the account risk is yours.'**
  String get oauthRiskNotice;

  /// No description provided for @oauthDisabledNotice.
  ///
  /// In en, this message translates to:
  /// **'Provider account sign-in is turned off. Enable it on the account page to sign in.'**
  String get oauthDisabledNotice;

  /// No description provided for @oauthClaudeAccount.
  ///
  /// In en, this message translates to:
  /// **'Claude subscription account'**
  String get oauthClaudeAccount;

  /// No description provided for @oauthGrokAccount.
  ///
  /// In en, this message translates to:
  /// **'Grok subscription account'**
  String get oauthGrokAccount;

  /// No description provided for @oauthKimiAccount.
  ///
  /// In en, this message translates to:
  /// **'Kimi Code subscription account'**
  String get oauthKimiAccount;

  /// No description provided for @oauthChatGptAccount.
  ///
  /// In en, this message translates to:
  /// **'ChatGPT subscription account'**
  String get oauthChatGptAccount;

  /// No description provided for @oauthConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get oauthConnected;

  /// No description provided for @oauthNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get oauthNotSignedIn;

  /// No description provided for @oauthLoginRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign-in required'**
  String get oauthLoginRequired;

  /// No description provided for @oauthChatRecoveryReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready to retry'**
  String get oauthChatRecoveryReadyTitle;

  /// No description provided for @oauthChatRecoveryBody.
  ///
  /// In en, this message translates to:
  /// **'The subscription account for {provider} needs to sign in again. Sign in, then press Retry. This turn is not re-sent automatically.'**
  String oauthChatRecoveryBody(String provider);

  /// No description provided for @oauthChatRecoveryNotice.
  ///
  /// In en, this message translates to:
  /// **'This turn stopped because the account needed to sign in again.'**
  String get oauthChatRecoveryNotice;

  /// No description provided for @oauthChatRecoverySignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get oauthChatRecoverySignIn;

  /// No description provided for @oauthChatRecoveryRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get oauthChatRecoveryRetry;

  /// No description provided for @oauthChatRecoveryDone.
  ///
  /// In en, this message translates to:
  /// **'Signed in. Press Retry to continue this turn.'**
  String get oauthChatRecoveryDone;

  /// No description provided for @oauthSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get oauthSignedIn;

  /// No description provided for @oauthPlanLabel.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get oauthPlanLabel;

  /// No description provided for @oauthUsageSession.
  ///
  /// In en, this message translates to:
  /// **'5-hour window'**
  String get oauthUsageSession;

  /// No description provided for @oauthUsageMonthly.
  ///
  /// In en, this message translates to:
  /// **'30-day window'**
  String get oauthUsageMonthly;

  /// No description provided for @oauthUsageWindow.
  ///
  /// In en, this message translates to:
  /// **'Usage window'**
  String get oauthUsageWindow;

  /// No description provided for @oauthCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get oauthCopyCode;

  /// No description provided for @oauthAuthorizationCode.
  ///
  /// In en, this message translates to:
  /// **'Authorization code'**
  String get oauthAuthorizationCode;

  /// No description provided for @oauthUsageWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly window'**
  String get oauthUsageWeekly;

  /// No description provided for @oauthUsageScoped.
  ///
  /// In en, this message translates to:
  /// **'Model window'**
  String get oauthUsageScoped;

  /// No description provided for @oauthUsageCredits.
  ///
  /// In en, this message translates to:
  /// **'Credit meter'**
  String get oauthUsageCredits;

  /// No description provided for @oauthUsageOnDemand.
  ///
  /// In en, this message translates to:
  /// **'On-demand'**
  String get oauthUsageOnDemand;

  /// No description provided for @oauthUsageAdvisory.
  ///
  /// In en, this message translates to:
  /// **'Estimated'**
  String get oauthUsageAdvisory;

  /// No description provided for @oauthUsageExtra.
  ///
  /// In en, this message translates to:
  /// **'Extra usage'**
  String get oauthUsageExtra;

  /// No description provided for @oauthUsageResets.
  ///
  /// In en, this message translates to:
  /// **'Resets {time}'**
  String oauthUsageResets(String time);

  /// No description provided for @oauthStageRequestDeviceCode.
  ///
  /// In en, this message translates to:
  /// **'Requesting the device code'**
  String get oauthStageRequestDeviceCode;

  /// No description provided for @oauthStageWaitDeviceAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Waiting for authorization'**
  String get oauthStageWaitDeviceAuthorization;

  /// No description provided for @oauthStagePrepareBrowser.
  ///
  /// In en, this message translates to:
  /// **'Opening the sign-in page'**
  String get oauthStagePrepareBrowser;

  /// No description provided for @oauthStageBrowserAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the sign-in page'**
  String get oauthStageBrowserAuthorization;

  /// No description provided for @oauthStageExchangeToken.
  ///
  /// In en, this message translates to:
  /// **'Exchanging the code'**
  String get oauthStageExchangeToken;

  /// No description provided for @oauthStageRefreshToken.
  ///
  /// In en, this message translates to:
  /// **'Refreshing the token'**
  String get oauthStageRefreshToken;

  /// No description provided for @oauthTransportDns.
  ///
  /// In en, this message translates to:
  /// **'DNS lookup failed'**
  String get oauthTransportDns;

  /// No description provided for @oauthTransportTls.
  ///
  /// In en, this message translates to:
  /// **'TLS handshake failed'**
  String get oauthTransportTls;

  /// No description provided for @oauthTransportProxy.
  ///
  /// In en, this message translates to:
  /// **'Proxy connection failed'**
  String get oauthTransportProxy;

  /// No description provided for @oauthTransportConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection failed'**
  String get oauthTransportConnection;

  /// No description provided for @oauthTransportConnectionTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out'**
  String get oauthTransportConnectionTimeout;

  /// No description provided for @oauthTransportSendTimeout.
  ///
  /// In en, this message translates to:
  /// **'Request send timed out'**
  String get oauthTransportSendTimeout;

  /// No description provided for @oauthTransportReceiveTimeout.
  ///
  /// In en, this message translates to:
  /// **'Response timed out'**
  String get oauthTransportReceiveTimeout;

  /// No description provided for @oauthTransportRequestTimeout.
  ///
  /// In en, this message translates to:
  /// **'Request timed out'**
  String get oauthTransportRequestTimeout;

  /// No description provided for @oauthRefreshUsage.
  ///
  /// In en, this message translates to:
  /// **'Refresh usage'**
  String get oauthRefreshUsage;

  /// No description provided for @oauthSyncModels.
  ///
  /// In en, this message translates to:
  /// **'Sync models'**
  String get oauthSyncModels;

  /// No description provided for @oauthSyncSuccess.
  ///
  /// In en, this message translates to:
  /// **'Models updated ({count})'**
  String oauthSyncSuccess(int count);

  /// No description provided for @oauthSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Model sync failed'**
  String get oauthSyncFailed;

  /// No description provided for @oauthModelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Models ({count})'**
  String oauthModelsTitle(int count);

  /// No description provided for @oauthModelsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No models synced yet. Use Sync models.'**
  String get oauthModelsEmpty;

  /// No description provided for @oauthPromptCaching.
  ///
  /// In en, this message translates to:
  /// **'Prompt caching'**
  String get oauthPromptCaching;

  /// No description provided for @oauthPromptCacheTtl5m.
  ///
  /// In en, this message translates to:
  /// **'5 minutes'**
  String get oauthPromptCacheTtl5m;

  /// No description provided for @oauthPromptCacheTtl1h.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get oauthPromptCacheTtl1h;

  /// No description provided for @oauthEndpointLabel.
  ///
  /// In en, this message translates to:
  /// **'Endpoint'**
  String get oauthEndpointLabel;

  /// No description provided for @oauthSignedInAccountId.
  ///
  /// In en, this message translates to:
  /// **'Account ID'**
  String get oauthSignedInAccountId;

  /// No description provided for @oauthLogout.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get oauthLogout;

  /// No description provided for @oauthLogoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign out of this account? The synced model list is kept.'**
  String get oauthLogoutConfirm;

  /// No description provided for @searchServiceNameAnySearch.
  ///
  /// In en, this message translates to:
  /// **'AnySearch'**
  String get searchServiceNameAnySearch;

  /// No description provided for @searchServiceNameDeepSeekSearch.
  ///
  /// In en, this message translates to:
  /// **'DeepSeek Search'**
  String get searchServiceNameDeepSeekSearch;

  /// No description provided for @searchServiceNameParallel.
  ///
  /// In en, this message translates to:
  /// **'Parallel'**
  String get searchServiceNameParallel;

  /// No description provided for @searchServiceNameYou.
  ///
  /// In en, this message translates to:
  /// **'You.com'**
  String get searchServiceNameYou;

  /// No description provided for @searchServiceNameExaMcp.
  ///
  /// In en, this message translates to:
  /// **'Exa MCP'**
  String get searchServiceNameExaMcp;

  /// No description provided for @searchProviderAnySearchDescription.
  ///
  /// In en, this message translates to:
  /// **'AnySearch unified search API. Works without a key on the free per-IP quota.'**
  String get searchProviderAnySearchDescription;

  /// No description provided for @searchProviderDeepSeekSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'DeepSeek Search API with optional page fetch. Billed per successful call.'**
  String get searchProviderDeepSeekSearchDescription;

  /// No description provided for @searchProviderParallelDescription.
  ///
  /// In en, this message translates to:
  /// **'Parallel AI search with fast and advanced modes, plus page extraction.'**
  String get searchProviderParallelDescription;

  /// No description provided for @searchProviderYouDescription.
  ///
  /// In en, this message translates to:
  /// **'You.com Search API with highlights or snippets, plus page contents.'**
  String get searchProviderYouDescription;

  /// No description provided for @searchProviderExaMcpDescription.
  ///
  /// In en, this message translates to:
  /// **'Exa\'s hosted MCP server. API key optional; page fetch and search share one endpoint.'**
  String get searchProviderExaMcpDescription;

  /// No description provided for @searchServicesDialogMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get searchServicesDialogMode;

  /// No description provided for @searchServicesDialogContentMode.
  ///
  /// In en, this message translates to:
  /// **'Content mode'**
  String get searchServicesDialogContentMode;

  /// No description provided for @searchServicesDialogZone.
  ///
  /// In en, this message translates to:
  /// **'Zone'**
  String get searchServicesDialogZone;

  /// No description provided for @searchSettingsSheetBuiltinFetchTitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in web fetch'**
  String get searchSettingsSheetBuiltinFetchTitle;

  /// No description provided for @searchSettingsSheetBuiltinFetchDescription.
  ///
  /// In en, this message translates to:
  /// **'Let this provider read URLs. While on, the client web_fetch tool is hidden to avoid duplicate tools.'**
  String get searchSettingsSheetBuiltinFetchDescription;

  /// No description provided for @searchSettingsSheetBuiltinFetchCostNote.
  ///
  /// In en, this message translates to:
  /// **'URLs are sent to the provider and billed by it.'**
  String get searchSettingsSheetBuiltinFetchCostNote;

  /// No description provided for @searchSettingsSheetBuiltinFetchAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced settings'**
  String get searchSettingsSheetBuiltinFetchAdvanced;

  /// No description provided for @searchSettingsSheetBuiltinFetchSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get searchSettingsSheetBuiltinFetchSave;

  /// No description provided for @searchSettingsSheetWebFetchMaxContentTokens.
  ///
  /// In en, this message translates to:
  /// **'Max content tokens'**
  String get searchSettingsSheetWebFetchMaxContentTokens;

  /// No description provided for @searchSettingsSheetWebFetchMaxUses.
  ///
  /// In en, this message translates to:
  /// **'Max uses'**
  String get searchSettingsSheetWebFetchMaxUses;

  /// No description provided for @searchSettingsSheetWebFetchAllowedDomains.
  ///
  /// In en, this message translates to:
  /// **'Allowed domains (comma separated)'**
  String get searchSettingsSheetWebFetchAllowedDomains;

  /// No description provided for @searchSettingsSheetWebFetchBlockedDomains.
  ///
  /// In en, this message translates to:
  /// **'Blocked domains (comma separated)'**
  String get searchSettingsSheetWebFetchBlockedDomains;

  /// No description provided for @searchSettingsSheetWebFetchEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine (OpenRouter, optional)'**
  String get searchSettingsSheetWebFetchEngine;

  /// No description provided for @openCodeErrorMissingSession.
  ///
  /// In en, this message translates to:
  /// **'OpenCode rejected the request because the session header was missing. Please update OmniChat.'**
  String get openCodeErrorMissingSession;

  /// No description provided for @openCodeErrorFreeTier.
  ///
  /// In en, this message translates to:
  /// **'OpenCode free models only work in the official OpenCode client. Use a paid or Go model.'**
  String get openCodeErrorFreeTier;

  /// No description provided for @openCodeErrorInsufficientBalance.
  ///
  /// In en, this message translates to:
  /// **'Your OpenCode balance is insufficient.'**
  String get openCodeErrorInsufficientBalance;

  /// No description provided for @openCodeErrorProtocolUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This model does not support the current API protocol. Try enabling the Responses API.'**
  String get openCodeErrorProtocolUnsupported;

  /// No description provided for @messageUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Usage & cost'**
  String get messageUsageTitle;

  /// No description provided for @messageUsageTokens.
  ///
  /// In en, this message translates to:
  /// **'Tokens'**
  String get messageUsageTokens;

  /// No description provided for @messageUsageCostSection.
  ///
  /// In en, this message translates to:
  /// **'Cost'**
  String get messageUsageCostSection;

  /// No description provided for @messageUsageFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get messageUsageFree;

  /// No description provided for @messageUsageAllowance.
  ///
  /// In en, this message translates to:
  /// **'Go allowance'**
  String get messageUsageAllowance;

  /// No description provided for @messageUsageListCost.
  ///
  /// In en, this message translates to:
  /// **'List price'**
  String get messageUsageListCost;

  /// No description provided for @messageUsageCost.
  ///
  /// In en, this message translates to:
  /// **'Charged'**
  String get messageUsageCost;

  /// No description provided for @messageUsageEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated'**
  String get messageUsageEstimated;

  /// No description provided for @messageUsageBillingSource.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get messageUsageBillingSource;

  /// No description provided for @messageUsageInputTokens.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get messageUsageInputTokens;

  /// No description provided for @messageUsageOutputTokens.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get messageUsageOutputTokens;

  /// No description provided for @messageUsageReasoningTokens.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get messageUsageReasoningTokens;

  /// No description provided for @messageUsageCacheReadTokens.
  ///
  /// In en, this message translates to:
  /// **'Cache read'**
  String get messageUsageCacheReadTokens;

  /// No description provided for @messageUsageCacheWrite5mTokens.
  ///
  /// In en, this message translates to:
  /// **'Cache write 5m'**
  String get messageUsageCacheWrite5mTokens;

  /// No description provided for @messageUsageCacheWrite1hTokens.
  ///
  /// In en, this message translates to:
  /// **'Cache write 1h'**
  String get messageUsageCacheWrite1hTokens;

  /// No description provided for @messageUsageProviderEstimate.
  ///
  /// In en, this message translates to:
  /// **'Provider price estimate'**
  String get messageUsageProviderEstimate;

  /// No description provided for @messageUsageReferenceEstimate.
  ///
  /// In en, this message translates to:
  /// **'models.dev reference estimate'**
  String get messageUsageReferenceEstimate;

  /// No description provided for @messageUsageByokFee.
  ///
  /// In en, this message translates to:
  /// **'Service fee'**
  String get messageUsageByokFee;

  /// No description provided for @messageUsageByokUpstreamNote.
  ///
  /// In en, this message translates to:
  /// **'Upstream model usage is billed separately by your provider.'**
  String get messageUsageByokUpstreamNote;

  /// No description provided for @messageUsageUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get messageUsageUnknown;

  /// No description provided for @messageUsageUnknownMissingPrice.
  ///
  /// In en, this message translates to:
  /// **'Price data unavailable'**
  String get messageUsageUnknownMissingPrice;

  /// No description provided for @messageUsageUnknownIncompleteUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage details incomplete'**
  String get messageUsageUnknownIncompleteUsage;

  /// No description provided for @messageUsageUnknownUnsupportedPricing.
  ///
  /// In en, this message translates to:
  /// **'Pricing not supported'**
  String get messageUsageUnknownUnsupportedPricing;

  /// No description provided for @messageUsageUnknownUntrustedHost.
  ///
  /// In en, this message translates to:
  /// **'No supported price source for this endpoint'**
  String get messageUsageUnknownUntrustedHost;

  /// No description provided for @messageUsageUnknownOAuthSubscription.
  ///
  /// In en, this message translates to:
  /// **'OAuth subscription endpoints do not use per-token official pricing'**
  String get messageUsageUnknownOAuthSubscription;

  /// No description provided for @messageUsageUnknownVertexAI.
  ///
  /// In en, this message translates to:
  /// **'Vertex AI pricing is not supported for automatic estimates'**
  String get messageUsageUnknownVertexAI;

  /// No description provided for @messageUsagePriceSource.
  ///
  /// In en, this message translates to:
  /// **'Price source'**
  String get messageUsagePriceSource;

  /// No description provided for @messageUsagePriceUpdated.
  ///
  /// In en, this message translates to:
  /// **'Price data date'**
  String get messageUsagePriceUpdated;

  /// No description provided for @messageUsagePriceModel.
  ///
  /// In en, this message translates to:
  /// **'Pricing model'**
  String get messageUsagePriceModel;

  /// No description provided for @messageUsageTotalTokens.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get messageUsageTotalTokens;

  /// No description provided for @messageUsageCacheHitRate.
  ///
  /// In en, this message translates to:
  /// **'Cache hit {percent}%'**
  String messageUsageCacheHitRate(int percent);

  /// No description provided for @messageUsageStatsTooltipHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to view usage details'**
  String get messageUsageStatsTooltipHint;

  /// No description provided for @messageUsageEstimateDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Token estimate only; platform fees, per-request charges, tools, search and media are excluded.'**
  String get messageUsageEstimateDisclaimer;

  /// No description provided for @messageUsageCacheWriteTokens.
  ///
  /// In en, this message translates to:
  /// **'Cache write'**
  String get messageUsageCacheWriteTokens;

  /// No description provided for @messageUsageProviderEstimateShort.
  ///
  /// In en, this message translates to:
  /// **'Estimate'**
  String get messageUsageProviderEstimateShort;

  /// No description provided for @messageUsageCustomEstimate.
  ///
  /// In en, this message translates to:
  /// **'Custom price estimate'**
  String get messageUsageCustomEstimate;

  /// No description provided for @messageUsageCustomSource.
  ///
  /// In en, this message translates to:
  /// **'Custom price'**
  String get messageUsageCustomSource;

  /// No description provided for @messageUsageMixedEstimate.
  ///
  /// In en, this message translates to:
  /// **'Mixed estimate'**
  String get messageUsageMixedEstimate;

  /// No description provided for @messageUsageMixedSource.
  ///
  /// In en, this message translates to:
  /// **'Mixed (actual + estimated)'**
  String get messageUsageMixedSource;

  /// No description provided for @messageUsageUnknownMixedRounds.
  ///
  /// In en, this message translates to:
  /// **'Some rounds could not be priced'**
  String get messageUsageUnknownMixedRounds;

  /// No description provided for @messageUsageUnknownLegacy.
  ///
  /// In en, this message translates to:
  /// **'This message has no usage/cost record'**
  String get messageUsageUnknownLegacy;

  /// No description provided for @modelDetailSheetPricingLabel.
  ///
  /// In en, this message translates to:
  /// **'Unit prices'**
  String get modelDetailSheetPricingLabel;

  /// No description provided for @modelDetailSheetPricingUnit.
  ///
  /// In en, this message translates to:
  /// **'USD / 1M'**
  String get modelDetailSheetPricingUnit;

  /// No description provided for @modelDetailSheetPricingInputLabel.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get modelDetailSheetPricingInputLabel;

  /// No description provided for @modelDetailSheetPricingOutputLabel.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get modelDetailSheetPricingOutputLabel;

  /// No description provided for @modelDetailSheetPricingCacheReadLabel.
  ///
  /// In en, this message translates to:
  /// **'Cache read'**
  String get modelDetailSheetPricingCacheReadLabel;

  /// No description provided for @modelDetailSheetPricingCacheWriteLabel.
  ///
  /// In en, this message translates to:
  /// **'Cache write'**
  String get modelDetailSheetPricingCacheWriteLabel;

  /// No description provided for @modelDetailSheetPricingCacheToggle.
  ///
  /// In en, this message translates to:
  /// **'Cache read / write'**
  String get modelDetailSheetPricingCacheToggle;

  /// No description provided for @modelDetailSheetPricingAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get modelDetailSheetPricingAuto;

  /// No description provided for @modelDetailSheetPricingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No automatic price'**
  String get modelDetailSheetPricingUnavailable;

  /// No description provided for @modelDetailSheetPricingOverrideNote.
  ///
  /// In en, this message translates to:
  /// **'Custom prices are used for estimates only; provider-reported charges still take precedence.'**
  String get modelDetailSheetPricingOverrideNote;

  /// No description provided for @modelDetailSheetPricingInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid non-negative price'**
  String get modelDetailSheetPricingInvalid;

  /// No description provided for @modelDetailSheetPricingTieredHint.
  ///
  /// In en, this message translates to:
  /// **'Includes long-context tiers'**
  String get modelDetailSheetPricingTieredHint;

  /// No description provided for @modelDetailSheetPricingTieredOverrideNote.
  ///
  /// In en, this message translates to:
  /// **'Overridden buckets use your fixed price across all tiers; other buckets follow automatic tiers.'**
  String get modelDetailSheetPricingTieredOverrideNote;

  /// No description provided for @modelDetailSheetPricingOAuthNote.
  ///
  /// In en, this message translates to:
  /// **'OAuth subscriptions may not have automatic token prices; you can still enter custom estimate prices.'**
  String get modelDetailSheetPricingOAuthNote;

  /// No description provided for @modelDetailSheetPricingOpenCodeNote.
  ///
  /// In en, this message translates to:
  /// **'Reported OpenCode charges take precedence; custom prices only affect estimates.'**
  String get modelDetailSheetPricingOpenCodeNote;

  /// No description provided for @contextCostTotal.
  ///
  /// In en, this message translates to:
  /// **'Conversation cost'**
  String get contextCostTotal;

  /// No description provided for @contextCostEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated conversation cost'**
  String get contextCostEstimated;

  /// No description provided for @contextCostPartial.
  ///
  /// In en, this message translates to:
  /// **'Conversation cost (incomplete)'**
  String get contextCostPartial;

  /// No description provided for @contextCostUnknown.
  ///
  /// In en, this message translates to:
  /// **'Cost unavailable'**
  String get contextCostUnknown;

  /// No description provided for @contextCostPartialKnown.
  ///
  /// In en, this message translates to:
  /// **'Priced so far: {amount}'**
  String contextCostPartialKnown(String amount);

  /// No description provided for @contextCostUnknownCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 message could not be priced} other{{count} messages could not be priced}}'**
  String contextCostUnknownCount(int count);

  /// No description provided for @contextCostActualBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Actual {actual} · Estimated ~{estimated}'**
  String contextCostActualBreakdown(String actual, String estimated);

  /// No description provided for @contextCostByokFee.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter BYOK fee {amount} (upstream billed separately)'**
  String contextCostByokFee(String amount);

  /// No description provided for @contextCostGoAllowance.
  ///
  /// In en, this message translates to:
  /// **'Go allowance {amount}'**
  String contextCostGoAllowance(String amount);

  /// No description provided for @contextCostNoUsage.
  ///
  /// In en, this message translates to:
  /// **'No usage data for this conversation'**
  String get contextCostNoUsage;

  /// No description provided for @storageSpaceSubCachePricing.
  ///
  /// In en, this message translates to:
  /// **'Pricing cache'**
  String get storageSpaceSubCachePricing;

  /// No description provided for @settingsPageMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get settingsPageMemory;

  /// No description provided for @memorySettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get memorySettingsTitle;

  /// No description provided for @memorySettingsMaxItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Entries injected per type'**
  String get memorySettingsMaxItemsTitle;

  /// No description provided for @memorySettingsMaxItemsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Current cap: {count}. Extra entries switch that type to summary mode; the model can page through them with memory_read.'**
  String memorySettingsMaxItemsSubtitle(int count);

  /// No description provided for @memorySettingsFullInjectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Inject all entries'**
  String get memorySettingsFullInjectionTitle;

  /// No description provided for @memorySettingsFullInjectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Selected types ignore the per-type cap.'**
  String get memorySettingsFullInjectionSubtitle;

  /// No description provided for @memorySettingsOrganizeModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Organize model'**
  String get memorySettingsOrganizeModelTitle;

  /// No description provided for @memorySettingsOrganizeModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only used by the manual Organize memory action.'**
  String get memorySettingsOrganizeModelSubtitle;

  /// No description provided for @memorySettingsMigrated.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} legacy memories'**
  String memorySettingsMigrated(int count);

  /// No description provided for @memorySettingsCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get memorySettingsCustom;

  /// No description provided for @memorySettingsGlobalEntriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Global memories'**
  String get memorySettingsGlobalEntriesTitle;

  /// No description provided for @memorySettingsNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get memorySettingsNotSet;

  /// No description provided for @memorySettingsReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get memorySettingsReset;

  /// No description provided for @memoryWriteScopeTitle.
  ///
  /// In en, this message translates to:
  /// **'Write scope'**
  String get memoryWriteScopeTitle;

  /// No description provided for @memoryWriteScopeAlwaysGlobal.
  ///
  /// In en, this message translates to:
  /// **'Always global'**
  String get memoryWriteScopeAlwaysGlobal;

  /// No description provided for @memoryWriteScopeAlwaysAssistant.
  ///
  /// In en, this message translates to:
  /// **'Always this assistant'**
  String get memoryWriteScopeAlwaysAssistant;

  /// No description provided for @memoryWriteScopeToolDefaultGlobal.
  ///
  /// In en, this message translates to:
  /// **'Model chooses (default global)'**
  String get memoryWriteScopeToolDefaultGlobal;

  /// No description provided for @memoryWriteScopeToolDefaultAssistant.
  ///
  /// In en, this message translates to:
  /// **'Model chooses (default this assistant)'**
  String get memoryWriteScopeToolDefaultAssistant;

  /// No description provided for @memoryDedupeTitle.
  ///
  /// In en, this message translates to:
  /// **'Dedupe mode'**
  String get memoryDedupeTitle;

  /// No description provided for @memoryDedupeStrict.
  ///
  /// In en, this message translates to:
  /// **'Strict (exact match)'**
  String get memoryDedupeStrict;

  /// No description provided for @memoryDedupeLlm.
  ///
  /// In en, this message translates to:
  /// **'Smart (LLM merge)'**
  String get memoryDedupeLlm;

  /// No description provided for @memoryOrganizeButton.
  ///
  /// In en, this message translates to:
  /// **'Organize memory'**
  String get memoryOrganizeButton;

  /// No description provided for @memoryOrganizeRunning.
  ///
  /// In en, this message translates to:
  /// **'Organizing…'**
  String get memoryOrganizeRunning;

  /// No description provided for @memoryOrganizeNoModel.
  ///
  /// In en, this message translates to:
  /// **'Select an organize model in Settings → Memory first.'**
  String get memoryOrganizeNoModel;

  /// No description provided for @memoryOrganizeNoModelShort.
  ///
  /// In en, this message translates to:
  /// **'No model'**
  String get memoryOrganizeNoModelShort;

  /// No description provided for @memoryOrganizeNoHistory.
  ///
  /// In en, this message translates to:
  /// **'No conversation history for this assistant yet.'**
  String get memoryOrganizeNoHistory;

  /// No description provided for @memoryOrganizeFailed.
  ///
  /// In en, this message translates to:
  /// **'Memory organization failed. Try again later.'**
  String get memoryOrganizeFailed;

  /// No description provided for @memoryOrganizeGated.
  ///
  /// In en, this message translates to:
  /// **'Nothing new worth remembering.'**
  String get memoryOrganizeGated;

  /// No description provided for @memoryOrganizeSummary.
  ///
  /// In en, this message translates to:
  /// **'Extracted {extracted}, merged {merged}, skipped {skipped}'**
  String memoryOrganizeSummary(int extracted, int merged, int skipped);

  /// No description provided for @memoryArchivedTitle.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get memoryArchivedTitle;

  /// No description provided for @memoryRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get memoryRestore;

  /// No description provided for @memoryDeleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get memoryDeleteForever;

  /// No description provided for @memoryEditType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get memoryEditType;

  /// No description provided for @memoryEditScope.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get memoryEditScope;

  /// No description provided for @memoryEditContentHint.
  ///
  /// In en, this message translates to:
  /// **'Memory content'**
  String get memoryEditContentHint;

  /// No description provided for @memoryTypeIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get memoryTypeIdentity;

  /// No description provided for @memoryTypeWorkflow.
  ///
  /// In en, this message translates to:
  /// **'Workflow'**
  String get memoryTypeWorkflow;

  /// No description provided for @memoryTypeVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get memoryTypeVoice;

  /// No description provided for @memoryTypeInstruction.
  ///
  /// In en, this message translates to:
  /// **'Instruction'**
  String get memoryTypeInstruction;

  /// No description provided for @memoryScopeGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global'**
  String get memoryScopeGlobal;

  /// No description provided for @memoryScopeAssistant.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get memoryScopeAssistant;

  /// No description provided for @chatMessageWidgetMemoryRead.
  ///
  /// In en, this message translates to:
  /// **'Read memories'**
  String get chatMessageWidgetMemoryRead;

  /// No description provided for @chatMessageWidgetMemoryUpdate.
  ///
  /// In en, this message translates to:
  /// **'Updated memory'**
  String get chatMessageWidgetMemoryUpdate;

  /// No description provided for @chatMessageWidgetMemoryEdit.
  ///
  /// In en, this message translates to:
  /// **'Edited memory'**
  String get chatMessageWidgetMemoryEdit;

  /// No description provided for @chatMessageWidgetMemoryDelete.
  ///
  /// In en, this message translates to:
  /// **'Archived memory'**
  String get chatMessageWidgetMemoryDelete;

  /// No description provided for @devPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Site preview'**
  String get devPreviewTitle;

  /// No description provided for @devPreviewMenuEntry.
  ///
  /// In en, this message translates to:
  /// **'Preview site'**
  String get devPreviewMenuEntry;

  /// No description provided for @devPreviewOpenInPanel.
  ///
  /// In en, this message translates to:
  /// **'Open in preview panel'**
  String get devPreviewOpenInPanel;

  /// No description provided for @devPreviewEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing open yet'**
  String get devPreviewEmptyTitle;

  /// No description provided for @devPreviewEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Preview a real page, not just a file. CSS, JS, images and fonts load from the workspace root, and the page reloads automatically after edits.'**
  String get devPreviewEmptyHint;

  /// No description provided for @devPreviewEntryPoints.
  ///
  /// In en, this message translates to:
  /// **'HTML pages in this workspace'**
  String get devPreviewEntryPoints;

  /// No description provided for @devPreviewNoEntryPoints.
  ///
  /// In en, this message translates to:
  /// **'No HTML files found yet. Ask the model to create index.html, then rescan.'**
  String get devPreviewNoEntryPoints;

  /// No description provided for @devPreviewRescan.
  ///
  /// In en, this message translates to:
  /// **'Rescan'**
  String get devPreviewRescan;

  /// No description provided for @devPreviewOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the preview server. Check that the workspace folder is accessible, then retry.'**
  String get devPreviewOpenFailed;

  /// No description provided for @devPreviewSessionClosed.
  ///
  /// In en, this message translates to:
  /// **'Preview server stopped. Reopen the preview to continue.'**
  String get devPreviewSessionClosed;

  /// No description provided for @devPreviewWorkspaceMissing.
  ///
  /// In en, this message translates to:
  /// **'Enable the workspace for this conversation first.'**
  String get devPreviewWorkspaceMissing;

  /// No description provided for @devPreviewNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Site preview is not available on Linux. Open the page in your browser instead.'**
  String get devPreviewNotSupported;

  /// No description provided for @devPreviewConsoleTitle.
  ///
  /// In en, this message translates to:
  /// **'Console'**
  String get devPreviewConsoleTitle;

  /// No description provided for @devPreviewConsoleErrors.
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get devPreviewConsoleErrors;

  /// No description provided for @devPreviewConsoleWarnings.
  ///
  /// In en, this message translates to:
  /// **'Warnings'**
  String get devPreviewConsoleWarnings;

  /// No description provided for @devPreviewConsoleAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get devPreviewConsoleAll;

  /// No description provided for @devPreviewConsoleClear.
  ///
  /// In en, this message translates to:
  /// **'Clear console'**
  String get devPreviewConsoleClear;

  /// No description provided for @devPreviewConsoleClose.
  ///
  /// In en, this message translates to:
  /// **'Hide console'**
  String get devPreviewConsoleClose;

  /// No description provided for @devPreviewViewportDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get devPreviewViewportDesktop;

  /// No description provided for @devPreviewViewportTablet.
  ///
  /// In en, this message translates to:
  /// **'Tablet'**
  String get devPreviewViewportTablet;

  /// No description provided for @devPreviewViewportMobile.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get devPreviewViewportMobile;

  /// No description provided for @contextUsageEstimatedBadge.
  ///
  /// In en, this message translates to:
  /// **'≈ estimated'**
  String get contextUsageEstimatedBadge;

  /// No description provided for @toolNameFileRead.
  ///
  /// In en, this message translates to:
  /// **'Read file'**
  String get toolNameFileRead;

  /// No description provided for @toolNameFileWrite.
  ///
  /// In en, this message translates to:
  /// **'Write file'**
  String get toolNameFileWrite;

  /// No description provided for @toolNameFileAppend.
  ///
  /// In en, this message translates to:
  /// **'Append to file'**
  String get toolNameFileAppend;

  /// No description provided for @toolNameFileEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit file'**
  String get toolNameFileEdit;

  /// No description provided for @toolNameFilePatch.
  ///
  /// In en, this message translates to:
  /// **'Apply patch'**
  String get toolNameFilePatch;

  /// No description provided for @toolNameFileDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete file'**
  String get toolNameFileDelete;

  /// No description provided for @toolNameFileList.
  ///
  /// In en, this message translates to:
  /// **'List folder'**
  String get toolNameFileList;

  /// No description provided for @toolNameFileMkdir.
  ///
  /// In en, this message translates to:
  /// **'Create folder'**
  String get toolNameFileMkdir;

  /// No description provided for @toolNameFileInfo.
  ///
  /// In en, this message translates to:
  /// **'File info'**
  String get toolNameFileInfo;

  /// No description provided for @toolNameFileMove.
  ///
  /// In en, this message translates to:
  /// **'Move file'**
  String get toolNameFileMove;

  /// No description provided for @toolNameFileCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy file'**
  String get toolNameFileCopy;

  /// No description provided for @toolNameFileSearch.
  ///
  /// In en, this message translates to:
  /// **'Find files'**
  String get toolNameFileSearch;

  /// No description provided for @toolNameFileGrep.
  ///
  /// In en, this message translates to:
  /// **'Search contents'**
  String get toolNameFileGrep;

  /// No description provided for @toolNameFileViewImage.
  ///
  /// In en, this message translates to:
  /// **'View image'**
  String get toolNameFileViewImage;

  /// No description provided for @toolNameFileExtractText.
  ///
  /// In en, this message translates to:
  /// **'Extract text'**
  String get toolNameFileExtractText;

  /// No description provided for @toolNameFileExtractZip.
  ///
  /// In en, this message translates to:
  /// **'Extract archive'**
  String get toolNameFileExtractZip;

  /// No description provided for @toolNameFileCreatePdf.
  ///
  /// In en, this message translates to:
  /// **'Create PDF'**
  String get toolNameFileCreatePdf;

  /// No description provided for @toolNameConsoleErrors.
  ///
  /// In en, this message translates to:
  /// **'Read console errors'**
  String get toolNameConsoleErrors;

  /// No description provided for @toolNameShellRun.
  ///
  /// In en, this message translates to:
  /// **'Run shell command'**
  String get toolNameShellRun;

  /// No description provided for @toolNameSearchWeb.
  ///
  /// In en, this message translates to:
  /// **'Web search'**
  String get toolNameSearchWeb;

  /// No description provided for @toolNameWebFetch.
  ///
  /// In en, this message translates to:
  /// **'Read page'**
  String get toolNameWebFetch;

  /// No description provided for @toolNameSkill.
  ///
  /// In en, this message translates to:
  /// **'Load skill'**
  String get toolNameSkill;

  /// No description provided for @toolNameRecentChatsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search past chats'**
  String get toolNameRecentChatsSearch;

  /// No description provided for @toolNameRecentChatsRead.
  ///
  /// In en, this message translates to:
  /// **'Read past chat'**
  String get toolNameRecentChatsRead;

  /// No description provided for @toolNameBuiltinSearch.
  ///
  /// In en, this message translates to:
  /// **'Built-in search'**
  String get toolNameBuiltinSearch;

  /// No description provided for @toolNameIllustrate.
  ///
  /// In en, this message translates to:
  /// **'Find images'**
  String get toolNameIllustrate;

  /// No description provided for @toolGroupRead.
  ///
  /// In en, this message translates to:
  /// **'Read & inspect'**
  String get toolGroupRead;

  /// No description provided for @toolGroupReadDescription.
  ///
  /// In en, this message translates to:
  /// **'Open, list, and inspect files in the workspace.'**
  String get toolGroupReadDescription;

  /// No description provided for @toolGroupWrite.
  ///
  /// In en, this message translates to:
  /// **'Write & edit'**
  String get toolGroupWrite;

  /// No description provided for @toolGroupWriteDescription.
  ///
  /// In en, this message translates to:
  /// **'Create, edit, patch, and organize file content.'**
  String get toolGroupWriteDescription;

  /// No description provided for @toolGroupSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get toolGroupSearch;

  /// No description provided for @toolGroupSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'Find files by name or search inside their contents.'**
  String get toolGroupSearchDescription;

  /// No description provided for @toolGroupOrganize.
  ///
  /// In en, this message translates to:
  /// **'Organize'**
  String get toolGroupOrganize;

  /// No description provided for @toolGroupOrganizeDescription.
  ///
  /// In en, this message translates to:
  /// **'Delete, move, and copy files or folders.'**
  String get toolGroupOrganizeDescription;

  /// No description provided for @toolGroupDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get toolGroupDocuments;

  /// No description provided for @toolGroupDocumentsDescription.
  ///
  /// In en, this message translates to:
  /// **'Extract text, unpack archives, and render PDFs.'**
  String get toolGroupDocumentsDescription;

  /// No description provided for @toolGroupSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get toolGroupSystem;

  /// No description provided for @toolGroupSystemDescription.
  ///
  /// In en, this message translates to:
  /// **'Shell commands and live-preview console output.'**
  String get toolGroupSystemDescription;

  /// No description provided for @toolGroupOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get toolGroupOther;

  /// No description provided for @toolGroupOtherDescription.
  ///
  /// In en, this message translates to:
  /// **'Tools without a display group yet.'**
  String get toolGroupOtherDescription;

  /// No description provided for @toolDescFilePatch.
  ///
  /// In en, this message translates to:
  /// **'Applies a unified diff to one file; the path argument wins over the diff header.'**
  String get toolDescFilePatch;

  /// No description provided for @toolDescFileExtractText.
  ///
  /// In en, this message translates to:
  /// **'Extracts text from PDF, DOCX, PPTX, or XLSX, page by page.'**
  String get toolDescFileExtractText;

  /// No description provided for @toolDescFileExtractZip.
  ///
  /// In en, this message translates to:
  /// **'Unpacks a .zip inside the workspace; entries are boundary-checked.'**
  String get toolDescFileExtractZip;

  /// No description provided for @toolDescFileCreatePdf.
  ///
  /// In en, this message translates to:
  /// **'Renders Markdown to a PDF with correct Chinese text.'**
  String get toolDescFileCreatePdf;

  /// No description provided for @toolDescConsoleErrors.
  ///
  /// In en, this message translates to:
  /// **'Reads console errors captured by the live site preview.'**
  String get toolDescConsoleErrors;

  /// No description provided for @chatMessageWidgetToolImageNotSent.
  ///
  /// In en, this message translates to:
  /// **'Image not sent to model'**
  String get chatMessageWidgetToolImageNotSent;

  /// No description provided for @chatMessageWidgetToolImageNotSentModel.
  ///
  /// In en, this message translates to:
  /// **'This model cannot receive images.'**
  String get chatMessageWidgetToolImageNotSentModel;

  /// No description provided for @chatMessageWidgetToolImageNotSentSetting.
  ///
  /// In en, this message translates to:
  /// **'Tool image sending is off in settings.'**
  String get chatMessageWidgetToolImageNotSentSetting;

  /// No description provided for @chatMessageWidgetToolImageNotSentTransport.
  ///
  /// In en, this message translates to:
  /// **'This provider cannot receive images in tool results.'**
  String get chatMessageWidgetToolImageNotSentTransport;

  /// No description provided for @chatMessageWidgetToolImageNotSentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The image was missing, changed, or could not be read.'**
  String get chatMessageWidgetToolImageNotSentUnavailable;

  /// No description provided for @chatMessageWidgetToolImageNotSentProvider.
  ///
  /// In en, this message translates to:
  /// **'The provider rejected the image; retried without it.'**
  String get chatMessageWidgetToolImageNotSentProvider;

  /// No description provided for @chatMessageWidgetToolImageNotSentLimit.
  ///
  /// In en, this message translates to:
  /// **'The per-request image limit was reached.'**
  String get chatMessageWidgetToolImageNotSentLimit;

  /// No description provided for @chatMessageWidgetGeneratedImage.
  ///
  /// In en, this message translates to:
  /// **'Generated image'**
  String get chatMessageWidgetGeneratedImage;

  /// No description provided for @toolNameShellExec.
  ///
  /// In en, this message translates to:
  /// **'Run shell command'**
  String get toolNameShellExec;

  /// No description provided for @androidShellTitle.
  ///
  /// In en, this message translates to:
  /// **'Android Shell'**
  String get androidShellTitle;

  /// No description provided for @androidShellPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Android Shell (PRoot)'**
  String get androidShellPageTitle;

  /// No description provided for @androidShellStatusNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get androidShellStatusNotInstalled;

  /// No description provided for @androidShellStatusNeedsRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair needed'**
  String get androidShellStatusNeedsRepair;

  /// No description provided for @androidShellStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get androidShellStatusReady;

  /// No description provided for @androidShellStatusInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing'**
  String get androidShellStatusInstalling;

  /// No description provided for @androidShellStatusUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported on this device'**
  String get androidShellStatusUnsupported;

  /// No description provided for @androidShellEnvironmentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'PRoot Ubuntu environment for workspace shell commands.'**
  String get androidShellEnvironmentSubtitle;

  /// No description provided for @androidShellInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get androidShellInstall;

  /// No description provided for @androidShellRepair.
  ///
  /// In en, this message translates to:
  /// **'Reinstall'**
  String get androidShellRepair;

  /// No description provided for @androidShellCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get androidShellCancel;

  /// No description provided for @androidShellRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get androidShellRemove;

  /// No description provided for @androidShellRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Android Shell?'**
  String get androidShellRemoveTitle;

  /// No description provided for @androidShellRemoveMessage.
  ///
  /// In en, this message translates to:
  /// **'This deletes the installed Ubuntu rootfs and its runtime files. Workspace files are not affected.'**
  String get androidShellRemoveMessage;

  /// No description provided for @androidShellRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get androidShellRemoveConfirm;

  /// No description provided for @androidShellVersion.
  ///
  /// In en, this message translates to:
  /// **'Installed at'**
  String get androidShellVersion;

  /// No description provided for @androidShellDiskUsage.
  ///
  /// In en, this message translates to:
  /// **'Installed size'**
  String get androidShellDiskUsage;

  /// No description provided for @androidShellFreeSpace.
  ///
  /// In en, this message translates to:
  /// **'Free space'**
  String get androidShellFreeSpace;

  /// No description provided for @androidShellInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing Android Shell…'**
  String get androidShellInstalling;

  /// No description provided for @androidShellStageVerify.
  ///
  /// In en, this message translates to:
  /// **'Verifying package…'**
  String get androidShellStageVerify;

  /// No description provided for @androidShellStageExtract.
  ///
  /// In en, this message translates to:
  /// **'Extracting rootfs…'**
  String get androidShellStageExtract;

  /// No description provided for @androidShellStagePatch.
  ///
  /// In en, this message translates to:
  /// **'Configuring rootfs…'**
  String get androidShellStagePatch;

  /// No description provided for @androidShellStageActivate.
  ///
  /// In en, this message translates to:
  /// **'Activating rootfs…'**
  String get androidShellStageActivate;

  /// No description provided for @androidShellStageReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get androidShellStageReady;

  /// No description provided for @androidShellForegroundOnly.
  ///
  /// In en, this message translates to:
  /// **'Foreground only'**
  String get androidShellForegroundOnly;

  /// No description provided for @androidShellForegroundOnlyBody.
  ///
  /// In en, this message translates to:
  /// **'One command runs at a time. Background jobs are not supported, and closing the app may stop a running command.'**
  String get androidShellForegroundOnlyBody;

  /// No description provided for @androidShellNotSandbox.
  ///
  /// In en, this message translates to:
  /// **'Not a security sandbox'**
  String get androidShellNotSandbox;

  /// No description provided for @androidShellNotSandboxBody.
  ///
  /// In en, this message translates to:
  /// **'Commands run with the app\'s permissions and can access the bound workspace. Approve only commands you trust.'**
  String get androidShellNotSandboxBody;

  /// No description provided for @androidShellExternal.
  ///
  /// In en, this message translates to:
  /// **'Shared-storage limits'**
  String get androidShellExternal;

  /// No description provided for @androidShellExternalBody.
  ///
  /// In en, this message translates to:
  /// **'External workspaces are mounted read/write but do not support executable bits or symlinks (FUSE noexec). Keep scripts and builds in the app-private workspace. If an external workspace cannot be read, grant All files access in Android Settings → Special app access.'**
  String get androidShellExternalBody;

  /// No description provided for @androidShellLicenses.
  ///
  /// In en, this message translates to:
  /// **'Third-party notices'**
  String get androidShellLicenses;

  /// No description provided for @androidShellLicensesBody.
  ///
  /// In en, this message translates to:
  /// **'PRoot (GPL-2.0-or-later), libtalloc (LGPL-3.0-or-later), libandroid-shmem (Apache-2.0), and the Ubuntu Base rootfs. Source and license details are in THIRD_PARTY_NOTICES.md.'**
  String get androidShellLicensesBody;

  /// No description provided for @androidShellUnsupportedBody.
  ///
  /// In en, this message translates to:
  /// **'This build requires an arm64 Android device with the PRoot native libraries. The tool stays disabled elsewhere.'**
  String get androidShellUnsupportedBody;

  /// No description provided for @androidShellInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Android Shell installation failed: {error}'**
  String androidShellInstallFailed(String error);

  /// No description provided for @composerQueueTooltip.
  ///
  /// In en, this message translates to:
  /// **'Queue (Enter)'**
  String get composerQueueTooltip;

  /// No description provided for @composerSendNowTooltip.
  ///
  /// In en, this message translates to:
  /// **'Send now (Ctrl/Cmd+Enter)'**
  String get composerSendNowTooltip;

  /// No description provided for @composerSendNowAttachmentsHint.
  ///
  /// In en, this message translates to:
  /// **'Attachments can only be queued'**
  String get composerSendNowAttachmentsHint;

  /// No description provided for @composerSendNowCommandHint.
  ///
  /// In en, this message translates to:
  /// **'Slash commands can only be queued'**
  String get composerSendNowCommandHint;

  /// No description provided for @composerSendNowDelegationHint.
  ///
  /// In en, this message translates to:
  /// **'Subagent mentions can only be queued'**
  String get composerSendNowDelegationHint;

  /// No description provided for @composerSendNowConversationHint.
  ///
  /// In en, this message translates to:
  /// **'Conversation references can only be queued'**
  String get composerSendNowConversationHint;

  /// No description provided for @composerSendNowTeamHint.
  ///
  /// In en, this message translates to:
  /// **'Unavailable during AI Team'**
  String get composerSendNowTeamHint;

  /// Queue dock header; n is the number of queued messages
  ///
  /// In en, this message translates to:
  /// **'{n} queued'**
  String queueDockTitle(int n);

  /// No description provided for @queueDockPausedHint.
  ///
  /// In en, this message translates to:
  /// **'Paused — a stopped turn doesn\'t auto-resume; tap Resume or send a message'**
  String get queueDockPausedHint;

  /// No description provided for @queueDockResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get queueDockResume;

  /// No description provided for @queueDockSendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get queueDockSendNow;

  /// No description provided for @queueDockSendNowIdle.
  ///
  /// In en, this message translates to:
  /// **'Only while a turn is running'**
  String get queueDockSendNowIdle;

  /// No description provided for @queueDockEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit text'**
  String get queueDockEdit;

  /// No description provided for @queueDockEditSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get queueDockEditSave;

  /// No description provided for @queueDockRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get queueDockRemove;

  /// No description provided for @queueDockPromote.
  ///
  /// In en, this message translates to:
  /// **'Move to front'**
  String get queueDockPromote;

  /// No description provided for @queueDockSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Queued message failed to send; moved back to the front'**
  String get queueDockSendFailed;

  /// No description provided for @subagentTraceMore.
  ///
  /// In en, this message translates to:
  /// **'(+{count} more)'**
  String subagentTraceMore(String count);

  /// Expandable per-tool trace of a subagent run.
  ///
  /// In en, this message translates to:
  /// **'Helper trace'**
  String get subagentTraceTitle;

  /// No description provided for @subagentTraceSteps.
  ///
  /// In en, this message translates to:
  /// **'{count} steps'**
  String subagentTraceSteps(String count);

  /// No description provided for @subagentTraceToolCalls.
  ///
  /// In en, this message translates to:
  /// **'{count} calls'**
  String subagentTraceToolCalls(String count);

  /// No description provided for @subagentTraceTokens.
  ///
  /// In en, this message translates to:
  /// **'{tokens} tokens'**
  String subagentTraceTokens(String tokens);

  /// No description provided for @subagentTraceEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tool calls recorded.'**
  String get subagentTraceEmpty;

  /// No description provided for @subagentTraceRunning.
  ///
  /// In en, this message translates to:
  /// **'Running…'**
  String get subagentTraceRunning;

  /// No description provided for @subagentTraceStepMeta.
  ///
  /// In en, this message translates to:
  /// **'{ms} ms · {chars} chars'**
  String subagentTraceStepMeta(String ms, String chars);

  /// No description provided for @subagentTraceRunningTool.
  ///
  /// In en, this message translates to:
  /// **'Running {tool}…'**
  String subagentTraceRunningTool(String tool);

  /// No description provided for @subagentDelegatedTo.
  ///
  /// In en, this message translates to:
  /// **'Delegated to {name}'**
  String subagentDelegatedTo(String name);

  /// No description provided for @subagentDelegatedContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get subagentDelegatedContinue;

  /// No description provided for @subagentDelegatedContinueHint.
  ///
  /// In en, this message translates to:
  /// **'Ask a follow-up in this session'**
  String get subagentDelegatedContinueHint;

  /// No description provided for @subagentDelegatedFailed.
  ///
  /// In en, this message translates to:
  /// **'The subagent could not complete this task.'**
  String get subagentDelegatedFailed;

  /// No description provided for @subagentDelegatedEmpty.
  ///
  /// In en, this message translates to:
  /// **'The subagent returned no result.'**
  String get subagentDelegatedEmpty;

  /// No description provided for @toolNameDelegateSubagent.
  ///
  /// In en, this message translates to:
  /// **'Delegated subagent'**
  String get toolNameDelegateSubagent;

  /// Settings page listing named subagent profiles.
  ///
  /// In en, this message translates to:
  /// **'Subagent profiles'**
  String get subagentProfilesTitle;

  /// No description provided for @subagentProfilesDescription.
  ///
  /// In en, this message translates to:
  /// **'Named helpers decide the tool set, permissions and model used by spawn_subagent.'**
  String get subagentProfilesDescription;

  /// Subagent settings: how many helpers may run at once.
  ///
  /// In en, this message translates to:
  /// **'Maximum parallelism'**
  String get subagentMaxConcurrencyTitle;

  /// No description provided for @subagentMaxConcurrencySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only pure-read helpers (file and web reads) may run in parallel within one workspace; helpers that write, use an MCP tool or run shell commands always serialize, and a provider that answers HTTP 429 falls back to one helper at a time.'**
  String get subagentMaxConcurrencySubtitle;

  /// No description provided for @subagentMaxConcurrencySerialOption.
  ///
  /// In en, this message translates to:
  /// **'1 · serial'**
  String get subagentMaxConcurrencySerialOption;

  /// No description provided for @subagentProfileNew.
  ///
  /// In en, this message translates to:
  /// **'New profile'**
  String get subagentProfileNew;

  /// No description provided for @subagentProfileEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get subagentProfileEdit;

  /// No description provided for @subagentProfileName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get subagentProfileName;

  /// No description provided for @subagentProfileNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Test runner'**
  String get subagentProfileNameHint;

  /// No description provided for @subagentProfileDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get subagentProfileDescriptionLabel;

  /// No description provided for @subagentProfileInstructions.
  ///
  /// In en, this message translates to:
  /// **'Instructions'**
  String get subagentProfileInstructions;

  /// No description provided for @subagentProfileInstructionsHint.
  ///
  /// In en, this message translates to:
  /// **'Extra guidance injected into the helper\'s system prompt.'**
  String get subagentProfileInstructionsHint;

  /// No description provided for @subagentProfileAllowedTools.
  ///
  /// In en, this message translates to:
  /// **'Allowed tools'**
  String get subagentProfileAllowedTools;

  /// No description provided for @subagentProfileToolsAll.
  ///
  /// In en, this message translates to:
  /// **'All tools'**
  String get subagentProfileToolsAll;

  /// No description provided for @subagentProfileToolsCustom.
  ///
  /// In en, this message translates to:
  /// **'Only selected tools'**
  String get subagentProfileToolsCustom;

  /// No description provided for @subagentProfileToolsNone.
  ///
  /// In en, this message translates to:
  /// **'No tools'**
  String get subagentProfileToolsNone;

  /// No description provided for @subagentProfileToolsNoneShort.
  ///
  /// In en, this message translates to:
  /// **'No tools'**
  String get subagentProfileToolsNoneShort;

  /// No description provided for @subagentProfileToolsScopedMcp.
  ///
  /// In en, this message translates to:
  /// **'Chrome DevTools'**
  String get subagentProfileToolsScopedMcp;

  /// No description provided for @subagentProfileToolsAllHint.
  ///
  /// In en, this message translates to:
  /// **'Allows every eligible child tool (including read and web tools when Read-only is enabled).'**
  String get subagentProfileToolsAllHint;

  /// No description provided for @subagentProfileToolsCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Only the checked tools and custom tool names below may run. All other tools are blocked.'**
  String get subagentProfileToolsCustomHint;

  /// No description provided for @subagentProfileToolsNoneHint.
  ///
  /// In en, this message translates to:
  /// **'Disables all tools for this profile (pure reasoning from the prompt and inherited context).'**
  String get subagentProfileToolsNoneHint;

  /// No description provided for @subagentProfileToolsScopedOnly.
  ///
  /// In en, this message translates to:
  /// **'Only Chrome DevTools'**
  String get subagentProfileToolsScopedOnly;

  /// No description provided for @subagentProfileToolsScopedOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Uses the on-demand Chrome DevTools MCP tools only; no parent tools are added. Tick read-only tools below if you also want workspace context.'**
  String get subagentProfileToolsScopedOnlyHint;

  /// No description provided for @subagentProfileToolsCustomEmptyWarning.
  ///
  /// In en, this message translates to:
  /// **'No tools selected yet — saving now will disable all tools for this profile.'**
  String get subagentProfileToolsCustomEmptyWarning;

  /// No description provided for @subagentProfileReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get subagentProfileReadOnly;

  /// No description provided for @subagentProfileReadOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Always blocks write, shell, and memory-write tools. Read and web tools stay available unless restricted below.'**
  String get subagentProfileReadOnlySubtitle;

  /// No description provided for @subagentProfileModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get subagentProfileModel;

  /// No description provided for @subagentProfileProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get subagentProfileProvider;

  /// No description provided for @subagentProfileFollowConversation.
  ///
  /// In en, this message translates to:
  /// **'Follow conversation'**
  String get subagentProfileFollowConversation;

  /// No description provided for @subagentProfileMaxSteps.
  ///
  /// In en, this message translates to:
  /// **'Max steps'**
  String get subagentProfileMaxSteps;

  /// No description provided for @subagentProfileMaxStepsHint.
  ///
  /// In en, this message translates to:
  /// **'Default 50 (leave empty for default)'**
  String get subagentProfileMaxStepsHint;

  /// No description provided for @subagentProfileTokenBudget.
  ///
  /// In en, this message translates to:
  /// **'Token budget'**
  String get subagentProfileTokenBudget;

  /// No description provided for @subagentProfileTokenBudgetHint.
  ///
  /// In en, this message translates to:
  /// **'Unlimited (leave empty for no limit)'**
  String get subagentProfileTokenBudgetHint;

  /// No description provided for @subagentProfileDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get subagentProfileDelete;

  /// No description provided for @subagentProfileDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this profile?'**
  String get subagentProfileDeleteConfirm;

  /// No description provided for @subagentProfileDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get subagentProfileDuplicate;

  /// No description provided for @subagentProfileReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get subagentProfileReset;

  /// No description provided for @subagentProfileSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get subagentProfileSave;

  /// No description provided for @subagentProfileCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get subagentProfileCancel;

  /// No description provided for @subagentProfileBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get subagentProfileBuiltIn;

  /// No description provided for @subagentProfileCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get subagentProfileCustom;

  /// No description provided for @subagentProfileNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get subagentProfileNameRequired;

  /// No description provided for @subagentProfileIdInvalid.
  ///
  /// In en, this message translates to:
  /// **'ID must be lowercase letters, numbers, - or _ (max 40).'**
  String get subagentProfileIdInvalid;

  /// No description provided for @subagentProfileIdInUse.
  ///
  /// In en, this message translates to:
  /// **'A profile with this name already exists. Choose another name.'**
  String get subagentProfileIdInUse;

  /// No description provided for @subagentProfileModelPair.
  ///
  /// In en, this message translates to:
  /// **'Choose both a provider and a model, or follow the conversation.'**
  String get subagentProfileModelPair;

  /// No description provided for @subagentProfileCustomTools.
  ///
  /// In en, this message translates to:
  /// **'Other tool names'**
  String get subagentProfileCustomTools;

  /// No description provided for @subagentProfileCustomToolsHint.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated; use this for MCP or memory tools.'**
  String get subagentProfileCustomToolsHint;

  /// No description provided for @subagentProfileWriteBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked by read-only.'**
  String get subagentProfileWriteBlocked;

  /// No description provided for @subagentProfileProviderMissing.
  ///
  /// In en, this message translates to:
  /// **'The selected provider is no longer available (deleted or disabled). Choose another one or follow the conversation.'**
  String get subagentProfileProviderMissing;

  /// No description provided for @subagentProfileNoEnabledModels.
  ///
  /// In en, this message translates to:
  /// **'No enabled models for this provider. Add or enable a model in Providers first.'**
  String get subagentProfileNoEnabledModels;

  /// No description provided for @subagentProfileModelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This model is no longer enabled. Pick another model.'**
  String get subagentProfileModelUnavailable;

  /// No description provided for @subagentProfileMaxStepsRange.
  ///
  /// In en, this message translates to:
  /// **'Max steps must be a positive number.'**
  String get subagentProfileMaxStepsRange;

  /// No description provided for @subagentProfileTokenBudgetRange.
  ///
  /// In en, this message translates to:
  /// **'Token budget must be a positive number.'**
  String get subagentProfileTokenBudgetRange;

  /// No description provided for @subagentProfileValueTooLong.
  ///
  /// In en, this message translates to:
  /// **'This value is too long.'**
  String get subagentProfileValueTooLong;

  /// No description provided for @subagentProfileIdReserved.
  ///
  /// In en, this message translates to:
  /// **'This id is reserved by a built-in profile.'**
  String get subagentProfileIdReserved;

  /// No description provided for @subagentProfileLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Limit reached (20 profiles).'**
  String get subagentProfileLimitReached;

  /// No description provided for @subagentProfileToolsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tools'**
  String subagentProfileToolsCount(String count);

  /// No description provided for @addonsSubagentEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable subagents'**
  String get addonsSubagentEnable;

  /// No description provided for @addonsSubagentProfileCount.
  ///
  /// In en, this message translates to:
  /// **'{count} profiles'**
  String addonsSubagentProfileCount(String count);

  /// No description provided for @addonsSubagentPickHint.
  ///
  /// In en, this message translates to:
  /// **'Pick a profile to insert an @mention.'**
  String get addonsSubagentPickHint;

  /// No description provided for @subagentProfileContextMode.
  ///
  /// In en, this message translates to:
  /// **'Context inheritance'**
  String get subagentProfileContextMode;

  /// No description provided for @subagentProfileContextNone.
  ///
  /// In en, this message translates to:
  /// **'Isolated (none)'**
  String get subagentProfileContextNone;

  /// No description provided for @subagentProfileContextToolResults.
  ///
  /// In en, this message translates to:
  /// **'Tool results only'**
  String get subagentProfileContextToolResults;

  /// No description provided for @subagentProfileContextConversationOnly.
  ///
  /// In en, this message translates to:
  /// **'Conversation only'**
  String get subagentProfileContextConversationOnly;

  /// No description provided for @subagentProfileContextConversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation + tool results'**
  String get subagentProfileContextConversation;

  /// No description provided for @subagentProfileContextFull.
  ///
  /// In en, this message translates to:
  /// **'Full fork (prompt cache)'**
  String get subagentProfileContextFull;

  /// No description provided for @subagentProfileContextNoneHint.
  ///
  /// In en, this message translates to:
  /// **'Starts fresh with only the task and workspace brief.'**
  String get subagentProfileContextNoneHint;

  /// No description provided for @subagentProfileContextToolResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Shares recent parent tool outputs without parent reasoning (best for reviewers).'**
  String get subagentProfileContextToolResultsHint;

  /// No description provided for @subagentProfileContextConversationOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Shares a bounded snapshot of recent conversation prose without raw tool outputs.'**
  String get subagentProfileContextConversationOnlyHint;

  /// No description provided for @subagentProfileContextConversationHint.
  ///
  /// In en, this message translates to:
  /// **'Shares a bounded summary of recent conversation and tool outputs (uses more tokens).'**
  String get subagentProfileContextConversationHint;

  /// No description provided for @subagentProfileContextFullHint.
  ///
  /// In en, this message translates to:
  /// **'Inherits the parent prompt, tools, and memory verbatim so same-model runs share prompt cache (cross-model falls back to Conversation + tool results).'**
  String get subagentProfileContextFullHint;

  /// No description provided for @composerAutocompleteNoSkills.
  ///
  /// In en, this message translates to:
  /// **'No matching skills'**
  String get composerAutocompleteNoSkills;

  /// No description provided for @composerAutocompleteNoSubagents.
  ///
  /// In en, this message translates to:
  /// **'No matching subagents'**
  String get composerAutocompleteNoSubagents;

  /// No description provided for @composerAutocompleteNoConversations.
  ///
  /// In en, this message translates to:
  /// **'No matching conversations'**
  String get composerAutocompleteNoConversations;

  /// No description provided for @composerAutocompleteConversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get composerAutocompleteConversations;

  /// No description provided for @composerAutocompleteConversationsHint.
  ///
  /// In en, this message translates to:
  /// **'Reference an earlier conversation'**
  String get composerAutocompleteConversationsHint;

  /// No description provided for @toolNameReadConversation.
  ///
  /// In en, this message translates to:
  /// **'Read conversation'**
  String get toolNameReadConversation;

  /// No description provided for @defaultModelPageImageModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Image generation model'**
  String get defaultModelPageImageModelTitle;

  /// No description provided for @defaultModelPageImageModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used by the generate_image tool. OpenAI-compatible image models, Gemini Nano Banana (8K and transparent output on Nano Banana 3), xAI Grok Imagine, Seedream (Ark), Qwen-Image and OpenRouter image models.'**
  String get defaultModelPageImageModelSubtitle;

  /// No description provided for @defaultModelPageImageModelNone.
  ///
  /// In en, this message translates to:
  /// **'Not set — choose a model when needed'**
  String get defaultModelPageImageModelNone;

  /// No description provided for @defaultModelPageImageModelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Selected model is not available for image generation. Choose another model.'**
  String get defaultModelPageImageModelUnavailable;

  /// No description provided for @defaultModelPageImageModelEmpty.
  ///
  /// In en, this message translates to:
  /// **'No compatible image model. Add an image model (OpenAI-compatible, Gemini Nano Banana, xAI Grok Imagine, Seedream, Qwen-Image or OpenRouter) in Provider settings.'**
  String get defaultModelPageImageModelEmpty;

  /// No description provided for @defaultModelPageImageModelEditUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Selected model can generate images but cannot use source images. Choose a model that accepts reference images.'**
  String get defaultModelPageImageModelEditUnsupported;

  /// No description provided for @builtInToolGenerateImageName.
  ///
  /// In en, this message translates to:
  /// **'Image generation'**
  String get builtInToolGenerateImageName;

  /// No description provided for @addonsGenerateImageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generate images, or use source images as references.'**
  String get addonsGenerateImageSubtitle;

  /// No description provided for @addonsGenerateImageNoModel.
  ///
  /// In en, this message translates to:
  /// **'No model'**
  String get addonsGenerateImageNoModel;

  /// No description provided for @toolNameGenerateImage.
  ///
  /// In en, this message translates to:
  /// **'Generate image'**
  String get toolNameGenerateImage;

  /// No description provided for @imageToolSelectModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose an image model'**
  String get imageToolSelectModelTitle;

  /// No description provided for @imageToolSelectModelBody.
  ///
  /// In en, this message translates to:
  /// **'Select an image model to continue. The model is used only for image generation and image-to-image.'**
  String get imageToolSelectModelBody;

  /// No description provided for @imageToolSelectModelButton.
  ///
  /// In en, this message translates to:
  /// **'Select model'**
  String get imageToolSelectModelButton;

  /// No description provided for @imageToolSelectedModel.
  ///
  /// In en, this message translates to:
  /// **'Selected: {model}'**
  String imageToolSelectedModel(String model);

  /// No description provided for @imageToolRetryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get imageToolRetryButton;

  /// No description provided for @imageToolNoCompatibleModels.
  ///
  /// In en, this message translates to:
  /// **'No compatible image model. Add one in Provider settings.'**
  String get imageToolNoCompatibleModels;

  /// No description provided for @imageToolOpenProviderSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Provider settings'**
  String get imageToolOpenProviderSettings;

  /// No description provided for @imageToolSourceCount.
  ///
  /// In en, this message translates to:
  /// **'With {count} source images'**
  String imageToolSourceCount(int count);

  /// No description provided for @imageToolResendHint.
  ///
  /// In en, this message translates to:
  /// **'Model selected. Send your request again to continue.'**
  String get imageToolResendHint;

  /// No description provided for @subagentProfileImageGeneration.
  ///
  /// In en, this message translates to:
  /// **'Image generation'**
  String get subagentProfileImageGeneration;

  /// No description provided for @subagentProfileImageGenerationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow this profile to call generate_image. Uses the model in Settings > Default Models. Read-only profiles cannot use it.'**
  String get subagentProfileImageGenerationSubtitle;

  /// No description provided for @subagentProfileImageGenerationNoModel.
  ///
  /// In en, this message translates to:
  /// **'No image model selected. Choose one in Default Models before using this profile.'**
  String get subagentProfileImageGenerationNoModel;

  /// No description provided for @sketchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sketch'**
  String get sketchTooltip;

  /// No description provided for @sketchTitle.
  ///
  /// In en, this message translates to:
  /// **'Sketch'**
  String get sketchTitle;

  /// No description provided for @sketchInsert.
  ///
  /// In en, this message translates to:
  /// **'Insert'**
  String get sketchInsert;

  /// No description provided for @sketchCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sketchCancel;

  /// No description provided for @sketchDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard sketch?'**
  String get sketchDiscardTitle;

  /// No description provided for @sketchDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'Your drawing will be lost.'**
  String get sketchDiscardBody;

  /// No description provided for @sketchDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get sketchDiscardConfirm;

  /// No description provided for @sketchUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get sketchUndo;

  /// No description provided for @sketchRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get sketchRedo;

  /// No description provided for @sketchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get sketchClear;

  /// No description provided for @sketchClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear canvas?'**
  String get sketchClearConfirmTitle;

  /// No description provided for @sketchClearConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You can undo this with the undo button.'**
  String get sketchClearConfirmBody;

  /// No description provided for @sketchPaper.
  ///
  /// In en, this message translates to:
  /// **'Canvas'**
  String get sketchPaper;

  /// No description provided for @sketchPaperSquare.
  ///
  /// In en, this message translates to:
  /// **'Square (1:1)'**
  String get sketchPaperSquare;

  /// No description provided for @sketchPaper4x3.
  ///
  /// In en, this message translates to:
  /// **'Landscape (4:3)'**
  String get sketchPaper4x3;

  /// No description provided for @sketchPaper3x4.
  ///
  /// In en, this message translates to:
  /// **'Portrait (3:4)'**
  String get sketchPaper3x4;

  /// No description provided for @sketchPaper16x9.
  ///
  /// In en, this message translates to:
  /// **'Wide (16:9)'**
  String get sketchPaper16x9;

  /// No description provided for @sketchPaper9x16.
  ///
  /// In en, this message translates to:
  /// **'Tall (9:16)'**
  String get sketchPaper9x16;

  /// No description provided for @sketchPaperFit.
  ///
  /// In en, this message translates to:
  /// **'Fit screen'**
  String get sketchPaperFit;

  /// No description provided for @sketchBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get sketchBackground;

  /// No description provided for @sketchBackgroundPick.
  ///
  /// In en, this message translates to:
  /// **'Use a photo'**
  String get sketchBackgroundPick;

  /// No description provided for @sketchBackgroundRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove background'**
  String get sketchBackgroundRemove;

  /// No description provided for @sketchBackgroundDecodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this image.'**
  String get sketchBackgroundDecodeFailed;

  /// No description provided for @sketchBackgroundTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Image is too large (max 20 MB).'**
  String get sketchBackgroundTooLarge;

  /// No description provided for @sketchToolPen.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get sketchToolPen;

  /// No description provided for @sketchToolMarker.
  ///
  /// In en, this message translates to:
  /// **'Marker'**
  String get sketchToolMarker;

  /// No description provided for @sketchToolFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat pen'**
  String get sketchToolFlat;

  /// No description provided for @sketchToolCalligraphy.
  ///
  /// In en, this message translates to:
  /// **'Calligraphy brush'**
  String get sketchToolCalligraphy;

  /// No description provided for @sketchToolHighlighter.
  ///
  /// In en, this message translates to:
  /// **'Highlighter'**
  String get sketchToolHighlighter;

  /// No description provided for @sketchToolDashed.
  ///
  /// In en, this message translates to:
  /// **'Dashed'**
  String get sketchToolDashed;

  /// No description provided for @sketchToolEraser.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get sketchToolEraser;

  /// No description provided for @sketchToolText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get sketchToolText;

  /// No description provided for @sketchToolSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get sketchToolSelect;

  /// No description provided for @sketchWidth.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get sketchWidth;

  /// No description provided for @sketchCustomColor.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get sketchCustomColor;

  /// No description provided for @sketchTextHint.
  ///
  /// In en, this message translates to:
  /// **'Enter text'**
  String get sketchTextHint;

  /// No description provided for @sketchTextConfirm.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get sketchTextConfirm;

  /// No description provided for @sketchDeleteSelection.
  ///
  /// In en, this message translates to:
  /// **'Delete selection'**
  String get sketchDeleteSelection;

  /// No description provided for @sketchCanvasLabel.
  ///
  /// In en, this message translates to:
  /// **'Drawing canvas'**
  String get sketchCanvasLabel;

  /// No description provided for @sketchEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Draw something here'**
  String get sketchEmptyHint;

  /// No description provided for @sketchAnnotateHint.
  ///
  /// In en, this message translates to:
  /// **'Draw on the image'**
  String get sketchAnnotateHint;

  /// No description provided for @sketchExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting…'**
  String get sketchExporting;

  /// No description provided for @sketchCanvasFull.
  ///
  /// In en, this message translates to:
  /// **'Canvas is full.'**
  String get sketchCanvasFull;

  /// No description provided for @sketchExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t export the sketch.'**
  String get sketchExportFailed;

  /// No description provided for @sketchExportTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Sketch is too large.'**
  String get sketchExportTooLarge;

  /// No description provided for @sketchSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the sketch: {error}'**
  String sketchSaveFailed(String error);

  /// No description provided for @sketchAnnotateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Draw on this image'**
  String get sketchAnnotateTooltip;

  /// No description provided for @sketchAnnotateUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This image can\'t be annotated.'**
  String get sketchAnnotateUnsupported;

  /// No description provided for @sketchChangePaperConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Change canvas?'**
  String get sketchChangePaperConfirmTitle;

  /// No description provided for @sketchChangePaperConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Changing the canvas or background clears the drawing. This can\'t be undone.'**
  String get sketchChangePaperConfirmBody;

  /// No description provided for @sketchChangePaperConfirm.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get sketchChangePaperConfirm;

  /// No description provided for @sketchToolCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get sketchToolCrop;

  /// No description provided for @sketchCropTitle.
  ///
  /// In en, this message translates to:
  /// **'Crop image'**
  String get sketchCropTitle;

  /// No description provided for @sketchCropApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get sketchCropApply;

  /// No description provided for @sketchCropReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get sketchCropReset;

  /// No description provided for @sketchCropRatioFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get sketchCropRatioFree;

  /// No description provided for @sketchCropRatioOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get sketchCropRatioOriginal;

  /// No description provided for @sketchWidthThin.
  ///
  /// In en, this message translates to:
  /// **'Thin'**
  String get sketchWidthThin;

  /// No description provided for @sketchWidthMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get sketchWidthMedium;

  /// No description provided for @sketchWidthThick.
  ///
  /// In en, this message translates to:
  /// **'Thick'**
  String get sketchWidthThick;

  /// No description provided for @videoModelBadge.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoModelBadge;

  /// No description provided for @videoComposerHintNoContext.
  ///
  /// In en, this message translates to:
  /// **'Describe the video (each generation is independent and does not read chat history).'**
  String get videoComposerHintNoContext;

  /// No description provided for @videoOptionAspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Aspect ratio'**
  String get videoOptionAspectRatio;

  /// No description provided for @videoOptionDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get videoOptionDuration;

  /// No description provided for @videoOptionResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get videoOptionResolution;

  /// No description provided for @videoOptionAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get videoOptionAuto;

  /// No description provided for @videoOptionAutoFromFirstFrame.
  ///
  /// In en, this message translates to:
  /// **'Auto (from first frame)'**
  String get videoOptionAutoFromFirstFrame;

  /// No description provided for @videoInputModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Input mode'**
  String get videoInputModeTitle;

  /// No description provided for @videoInputModeText.
  ///
  /// In en, this message translates to:
  /// **'Text only'**
  String get videoInputModeText;

  /// No description provided for @videoInputModeFrames.
  ///
  /// In en, this message translates to:
  /// **'First/last frames'**
  String get videoInputModeFrames;

  /// No description provided for @videoInputModeReferences.
  ///
  /// In en, this message translates to:
  /// **'Reference images'**
  String get videoInputModeReferences;

  /// No description provided for @videoFirstFrame.
  ///
  /// In en, this message translates to:
  /// **'First frame'**
  String get videoFirstFrame;

  /// No description provided for @videoLastFrame.
  ///
  /// In en, this message translates to:
  /// **'Last frame'**
  String get videoLastFrame;

  /// No description provided for @videoReferenceCount.
  ///
  /// In en, this message translates to:
  /// **'{count}/{max}'**
  String videoReferenceCount(int count, int max);

  /// No description provided for @videoGenerateButton.
  ///
  /// In en, this message translates to:
  /// **'Generate video'**
  String get videoGenerateButton;

  /// No description provided for @videoJobSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting…'**
  String get videoJobSubmitting;

  /// No description provided for @videoJobGenerating.
  ///
  /// In en, this message translates to:
  /// **'Generating video…'**
  String get videoJobGenerating;

  /// No description provided for @videoJobDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading video…'**
  String get videoJobDownloading;

  /// No description provided for @videoJobSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Video ready'**
  String get videoJobSucceeded;

  /// No description provided for @videoJobFailed.
  ///
  /// In en, this message translates to:
  /// **'Generation failed'**
  String get videoJobFailed;

  /// No description provided for @videoJobCancelled.
  ///
  /// In en, this message translates to:
  /// **'Generation cancelled'**
  String get videoJobCancelled;

  /// No description provided for @videoJobInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Generation interrupted'**
  String get videoJobInterrupted;

  /// No description provided for @videoJobCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get videoJobCancel;

  /// No description provided for @videoJobRetryDownload.
  ///
  /// In en, this message translates to:
  /// **'Retry download'**
  String get videoJobRetryDownload;

  /// No description provided for @videoJobRegenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate again'**
  String get videoJobRegenerate;

  /// No description provided for @videoJobRegenerateCostHint.
  ///
  /// In en, this message translates to:
  /// **'Generating again starts a new job and may be billed again.'**
  String get videoJobRegenerateCostHint;

  /// No description provided for @videoJobOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the video.'**
  String get videoJobOpenFailed;

  /// No description provided for @videoJobFileMissing.
  ///
  /// In en, this message translates to:
  /// **'The local video file is no longer available.'**
  String get videoJobFileMissing;

  /// No description provided for @videoJobStillGenerating.
  ///
  /// In en, this message translates to:
  /// **'The video is still generating.'**
  String get videoJobStillGenerating;

  /// No description provided for @videoSourceTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Source images exceed the size limit (max 10 MB each, 20 MB total).'**
  String get videoSourceTooLarge;

  /// No description provided for @videoFirstFrameRequired.
  ///
  /// In en, this message translates to:
  /// **'Select a first frame to continue.'**
  String get videoFirstFrameRequired;

  /// No description provided for @videoModelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This video model is unavailable. Check provider settings.'**
  String get videoModelUnavailable;

  /// No description provided for @videoErrorAuth.
  ///
  /// In en, this message translates to:
  /// **'Video authentication failed. Check the provider API key.'**
  String get videoErrorAuth;

  /// No description provided for @videoErrorQuota.
  ///
  /// In en, this message translates to:
  /// **'Video quota or balance is insufficient.'**
  String get videoErrorQuota;

  /// No description provided for @videoErrorRateLimit.
  ///
  /// In en, this message translates to:
  /// **'Video rate limit reached. Wait a moment and try again.'**
  String get videoErrorRateLimit;

  /// No description provided for @videoErrorFailed.
  ///
  /// In en, this message translates to:
  /// **'Video generation failed.'**
  String get videoErrorFailed;

  /// No description provided for @videoJobLocalQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued on this device'**
  String get videoJobLocalQueued;

  /// No description provided for @videoJobRemoteQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued in the cloud'**
  String get videoJobRemoteQueued;

  /// No description provided for @videoConversationGenerating.
  ///
  /// In en, this message translates to:
  /// **'Video generating'**
  String get videoConversationGenerating;

  /// No description provided for @videoConversationDone.
  ///
  /// In en, this message translates to:
  /// **'Video ready'**
  String get videoConversationDone;

  /// No description provided for @videoSaveAs.
  ///
  /// In en, this message translates to:
  /// **'Save as…'**
  String get videoSaveAs;

  /// No description provided for @videoShowInFolder.
  ///
  /// In en, this message translates to:
  /// **'Show in folder'**
  String get videoShowInFolder;

  /// No description provided for @videoLoadPrompt.
  ///
  /// In en, this message translates to:
  /// **'Load prompt to edit'**
  String get videoLoadPrompt;

  /// No description provided for @videoSwapFrames.
  ///
  /// In en, this message translates to:
  /// **'Swap first/last'**
  String get videoSwapFrames;

  /// No description provided for @videoSendBlockedTextStreaming.
  ///
  /// In en, this message translates to:
  /// **'Stop or wait for the current text reply first.'**
  String get videoSendBlockedTextStreaming;

  /// No description provided for @videoDocumentNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Video models do not support document attachments. Remove them to send.'**
  String get videoDocumentNotSupported;

  /// No description provided for @videoBudgetUsage.
  ///
  /// In en, this message translates to:
  /// **'{used} / {max} MB'**
  String videoBudgetUsage(String used, String max);

  /// No description provided for @videoProtocolLabel.
  ///
  /// In en, this message translates to:
  /// **'Video protocol'**
  String get videoProtocolLabel;

  /// No description provided for @videoProtocolAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get videoProtocolAuto;

  /// No description provided for @videoProtocolArk.
  ///
  /// In en, this message translates to:
  /// **'Ark Video'**
  String get videoProtocolArk;

  /// No description provided for @videoProtocolRelayHint.
  ///
  /// In en, this message translates to:
  /// **'This model may be on a self-hosted relay. To use the Ark video protocol, choose Ark Video in Advanced settings.'**
  String get videoProtocolRelayHint;

  /// No description provided for @videoImageSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose image source'**
  String get videoImageSourceTitle;

  /// No description provided for @videoErrorRestoredInterrupted.
  ///
  /// In en, this message translates to:
  /// **'This generation was interrupted when the app closed. Generate again to retry.'**
  String get videoErrorRestoredInterrupted;

  /// No description provided for @videoErrorTaskExpired.
  ///
  /// In en, this message translates to:
  /// **'The remote video task has expired.'**
  String get videoErrorTaskExpired;

  /// No description provided for @videoDurationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String videoDurationSeconds(int seconds);

  /// No description provided for @videoOptionNotSupported.
  ///
  /// In en, this message translates to:
  /// **'This option is not supported by the selected model.'**
  String get videoOptionNotSupported;

  /// No description provided for @videoImageNotSupported.
  ///
  /// In en, this message translates to:
  /// **'This model cannot use the attached image. Remove it or change the input mode.'**
  String get videoImageNotSupported;

  /// No description provided for @videoImageSlotFull.
  ///
  /// In en, this message translates to:
  /// **'The frame slots are already full.'**
  String get videoImageSlotFull;

  /// No description provided for @videoReferenceLimit.
  ///
  /// In en, this message translates to:
  /// **'Reached the reference image limit; extra images were ignored.'**
  String get videoReferenceLimit;

  /// No description provided for @videoJobPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get videoJobPlay;

  /// No description provided for @videoJobShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get videoJobShare;

  /// No description provided for @videoJobMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get videoJobMore;

  /// No description provided for @videoJobCopyPrompt.
  ///
  /// In en, this message translates to:
  /// **'Copy prompt'**
  String get videoJobCopyPrompt;

  /// No description provided for @videoJobDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get videoJobDelete;

  /// No description provided for @videoJobPrompt.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get videoJobPrompt;

  /// No description provided for @videoJobOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get videoJobOptions;

  /// No description provided for @videoJobModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get videoJobModel;

  /// No description provided for @videoJobMissingSources.
  ///
  /// In en, this message translates to:
  /// **'Some source images are missing from disk ({count}).'**
  String videoJobMissingSources(int count);

  /// No description provided for @videoJobDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete video?'**
  String get videoJobDeleteTitle;

  /// No description provided for @videoJobDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the video, its prompt, and local files.'**
  String get videoJobDeleteBody;

  /// No description provided for @storageSpaceCategoryVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get storageSpaceCategoryVideos;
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
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hans':
            return AppLocalizationsZhHans();
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
