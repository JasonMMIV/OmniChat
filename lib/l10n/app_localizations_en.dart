// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'OmniChat';

  @override
  String get settingsPageTitle => 'Settings';

  @override
  String get settingsPageGeneralSection => 'General';

  @override
  String get settingsPageColorMode => 'Theme Mode';

  @override
  String get settingsPageDarkMode => 'Dark';

  @override
  String get settingsPageLightMode => 'Light';

  @override
  String get settingsPageSystemMode => 'System';

  @override
  String get settingsPageDisplay => 'Display Settings';

  @override
  String get settingsPageDisplayDescription => 'Customize UI and font';

  @override
  String get settingsPageAssistant => 'Project Settings';

  @override
  String get settingsPageAssistantDescription => 'Configure default parameters';

  @override
  String get settingsPageModelsServicesSection => 'Models & Services';

  @override
  String get settingsPageDefaultModel => 'Default Model';

  @override
  String get settingsPageDefaultModelDescription => 'Select global chat model';

  @override
  String get settingsPageProviders => 'Model Providers';

  @override
  String get settingsPageProvidersDescription => 'Manage API keys and models';

  @override
  String get settingsPageSearch => 'Search Services';

  @override
  String get settingsPageSearchDescription => 'Configure search engines';

  @override
  String get settingsPageTts => 'Speech (TTS)';

  @override
  String get settingsPageTtsDescription => 'Text-to-Speech configuration';

  @override
  String get settingsPageVoiceServices => 'Voice Services';

  @override
  String get settingsPageVoiceServicesDescription =>
      'Speech synthesis and recognition';

  @override
  String get settingsPageVoiceCall => 'Voice Call';

  @override
  String get settingsPageStt => 'Speech Recognition';

  @override
  String get settingsPageSttDescription => 'Speech-to-Text configuration';

  @override
  String get settingsPageMcp => 'MCP Server';

  @override
  String get settingsPageMcpDescription => 'Model Context Protocol';

  @override
  String get settingsPageQuickPhrase => 'Quick Phrases';

  @override
  String get settingsPageQuickPhraseDescription => 'Manage shortcuts';

  @override
  String get settingsPageInstructionInjection => 'Instruction Injection';

  @override
  String get settingsPageInstructionInjectionDescription => 'System prompts';

  @override
  String get settingsPageAiTeam => 'AI Team';

  @override
  String get settingsPageAiTeamDescription => 'Mixture of Agents';

  @override
  String get settingsPageApproval => 'Approval & Safety';

  @override
  String get settingsPageApprovalDescription => 'Tool approval policy';

  @override
  String get settingsPageNetworkProxy => 'Network Proxy';

  @override
  String get settingsPageNetworkProxyDescription => 'Proxy configuration';

  @override
  String get settingsPageDataSection => 'Data';

  @override
  String get settingsPageBackup => 'Backup & Sync';

  @override
  String get settingsPageBackupDescription => 'Import/Export data';

  @override
  String get settingsPageChatStorage => 'Chat Storage';

  @override
  String get settingsPageChatStorageDescription => 'Manage space usage';

  @override
  String get settingsPageAboutSection => 'About';

  @override
  String get settingsPageAbout => 'About';

  @override
  String get settingsPageAboutDescription => 'Version info and more';

  @override
  String get settingsPageBackButton => 'Back';

  @override
  String get settingsPageWarningMessage =>
      'Please configure at least one model provider to start chatting.';

  @override
  String get settingsPageCalculating => 'Calculating...';

  @override
  String settingsPageFilesCount(int count, String size) {
    return '$count files, $size';
  }

  @override
  String get homePageNewChat => 'New Chat';

  @override
  String get homePageSettings => 'Settings';

  @override
  String get homePageCancel => 'Cancel';

  @override
  String get homePageConfirm => 'Confirm';

  @override
  String get homePageDelete => 'Delete';

  @override
  String get homePageEdit => 'Edit';

  @override
  String get homePageRetry => 'Retry';

  @override
  String get homePageCopy => 'Copy';

  @override
  String get homePageShare => 'Share';

  @override
  String get sidebarHistory => 'History';

  @override
  String get sidebarAssistants => 'Projects';

  @override
  String get sidebarTopics => 'Topics';

  @override
  String get aboutPageVersion => 'Version';

  @override
  String get aboutPageSystem => 'System';

  @override
  String get aboutPageAppDescription =>
      'A cross-platform, multi-provider AI chat client.';

  @override
  String get aboutPageLicense => 'License';

  @override
  String get aboutPageOpenSourceLicenses => 'Open Source Licenses';

  @override
  String get aboutPagePrivacyPolicy => 'Privacy Policy';

  @override
  String get aboutPageTermsOfService => 'Terms of Service';

  @override
  String get aboutPageEasterEggButton => 'Close';

  @override
  String get requestLogSettingTitle => 'Request Logs';

  @override
  String get requestLogSettingSubtitle => 'Log API requests for debugging';

  @override
  String get flutterLogSettingTitle => 'App Logs';

  @override
  String get flutterLogSettingSubtitle => 'Log application events';

  @override
  String get providersPageSiliconFlowName => 'SiliconFlow';

  @override
  String get providersPageAliyunName => 'Aliyun (DashScope)';

  @override
  String get providersPageZhipuName => 'Zhipu AI';

  @override
  String get providersPageByteDanceName => 'Doubao (ByteDance)';

  @override
  String get providerDetailPageApiBaseUrlLabel => 'API Base URL';

  @override
  String get providerDetailPageRequestUrlLabel => 'Request URL';

  @override
  String get providerDetailPageAutoVersionLabel => 'Auto-fill version';

  @override
  String get providerDetailPageAutoVersionAdded => 'API version added';

  @override
  String get providerDetailPageTestFailureDetailsLabel => 'Server response';

  @override
  String get providerDetailPageLocationLabel => 'Location';

  @override
  String get providerDetailPageProjectIdLabel => 'Project ID';

  @override
  String get providerDetailPageServiceAccountJsonLabel =>
      'Service Account JSON';

  @override
  String get providerDetailPageImportJsonButton => 'Import JSON File';

  @override
  String get providerDetailPageApiPathLabel => 'API Path';

  @override
  String get providerDetailPageBalanceEnabled => 'Enable Balance Check';

  @override
  String get providerDetailPageBalanceApiPath => 'Balance API Path';

  @override
  String get providerDetailPageBalanceResultKey => 'Balance Result Key';

  @override
  String get providerDetailPageModelsTitle => 'Models';

  @override
  String get providerDetailPageFilterHint => 'Filter models...';

  @override
  String get providerDetailPageUseStreamingLabel => 'Use Streaming';

  @override
  String get providerDetailPageBatchDetecting => 'Detecting...';

  @override
  String get providerDetailPageBatchDetectStart => 'Check Connectivity';

  @override
  String get providerDetailPageBatchDetectButton => 'Check';

  @override
  String get providerDetailPageTestButton => 'Test Connection';

  @override
  String get providerDetailPageAddNewModelButton => 'Add';

  @override
  String get providerDetailPageApiKeyHint => 'Enter API Key';

  @override
  String get providerDetailPageManageKeysButton => 'Manage Keys';

  @override
  String get providerDetailPageDeleteProviderTitle => 'Delete Provider';

  @override
  String get providerDetailPageDeleteProviderContent =>
      'Are you sure you want to delete this provider configuration?';

  @override
  String get providerDetailPageCancelButton => 'Cancel';

  @override
  String get providerDetailPageDeleteButton => 'Delete';

  @override
  String get multiKeyPageKey => 'API Key';

  @override
  String get addProviderSheetAddButton => 'Add Provider';

  @override
  String get desktopSidebarTabAssistants => 'Projects';

  @override
  String get desktopSidebarTabTopics => 'Topics';

  @override
  String get desktopAssistantsListTitle => 'Projects';

  @override
  String get desktopAvatarMenuUseEmoji => 'Use Emoji';

  @override
  String get desktopAvatarMenuChangeFromImage => 'Pick Image';

  @override
  String get desktopAvatarMenuReset => 'Reset Default';

  @override
  String get sideDrawerSearchHint => 'Search chats...';

  @override
  String get sideDrawerSearchAssistantsHint => 'Search projects...';

  @override
  String get sideDrawerRenameHint => 'Enter new name';

  @override
  String get sideDrawerCancel => 'Cancel';

  @override
  String get sideDrawerOK => 'OK';

  @override
  String get sideDrawerSave => 'Save';

  @override
  String get sideDrawerNewProject => 'New Project';

  @override
  String get sideDrawerMenuSelect => 'Select';

  @override
  String get sideDrawerMenuRename => 'Rename';

  @override
  String get sideDrawerMenuPin => 'Pin';

  @override
  String sideDrawerSelectionCount(int count) {
    return '$count selected';
  }

  @override
  String sideDrawerSelectionDeleteConfirmContent(int count) {
    return 'Delete $count conversations? This cannot be undone.';
  }

  @override
  String sideDrawerSelectionDeleteSnackbar(int count) {
    return 'Deleted $count conversations';
  }

  @override
  String get sideDrawerMenuUnpin => 'Unpin';

  @override
  String get sideDrawerMenuRegenerateTitle => 'Regenerate Title';

  @override
  String get sideDrawerMenuExport => 'Export';

  @override
  String get sideDrawerMenuMoveTo => 'Move to...';

  @override
  String get sideDrawerMenuDelete => 'Delete';

  @override
  String sideDrawerDeleteSnackbar(String title) {
    return 'Deleted \"$title\"';
  }

  @override
  String get sideDrawerGreetingMorning => 'Good morning';

  @override
  String get sideDrawerGreetingNoon => 'Good afternoon';

  @override
  String get sideDrawerGreetingAfternoon => 'Good afternoon';

  @override
  String get sideDrawerGreetingEvening => 'Good evening';

  @override
  String get sideDrawerDateToday => 'Today';

  @override
  String get sideDrawerDateYesterday => 'Yesterday';

  @override
  String get sideDrawerDateShortPattern => 'MM-dd';

  @override
  String get sideDrawerDateFullPattern => 'yyyy-MM-dd';

  @override
  String get sideDrawerPinnedLabel => 'Pinned';

  @override
  String get sideDrawerChooseImage => 'Choose Image';

  @override
  String get sideDrawerChooseEmoji => 'Choose Emoji';

  @override
  String get sideDrawerEnterLink => 'Enter Link';

  @override
  String get sideDrawerReset => 'Reset Default';

  @override
  String get sideDrawerEmojiDialogTitle => 'Pick an Emoji';

  @override
  String get sideDrawerEmojiDialogHint => 'Type an emoji...';

  @override
  String get sideDrawerImageUrlDialogTitle => 'Enter Image URL';

  @override
  String get sideDrawerImageUrlDialogHint => 'https://example.com/avatar.png';

  @override
  String get sideDrawerSetNicknameTitle => 'Set Nickname';

  @override
  String get sideDrawerNicknameLabel => 'Nickname';

  @override
  String get sideDrawerNicknameHint => 'Your display name';

  @override
  String get sideDrawerGalleryOpenError => 'Could not open gallery.';

  @override
  String get sideDrawerGeneralImageError => 'Failed to pick image.';

  @override
  String get sideDrawerLinkCopied => 'Link copied to clipboard';

  @override
  String get sideDrawerUpdateActionDownload => 'Download update';

  @override
  String get sideDrawerUpdateActionInstall => 'Restart & install';

  @override
  String get sideDrawerUpdateActionOpenGithub => 'View on GitHub';

  @override
  String sideDrawerUpdateDownloading(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get sideDrawerUpdateDownloadFailed =>
      'Download failed. Please try again.';

  @override
  String get sideDrawerUpdateInstallHint =>
      'Update downloaded — restart to install.';

  @override
  String get aboutPageCheckUpdates => 'Check for updates';

  @override
  String get aboutPageUpToDate => 'Up to date';

  @override
  String get aboutPageUpdateCheckFailed => 'Update check failed';

  @override
  String sideDrawerUpdateTitle(String version) {
    return 'Update Available: $version';
  }

  @override
  String sideDrawerUpdateTitleWithBuild(String version, int build) {
    return 'Update Available: $version ($build)';
  }

  @override
  String get assistantEditPageTitle => 'Edit Project';

  @override
  String get assistantEditPageNotFound => 'Project not found';

  @override
  String get assistantEditPageBasicTab => 'Basic';

  @override
  String get assistantEditPagePromptsTab => 'Prompts';

  @override
  String get assistantEditPageMemoryTab => 'Memory';

  @override
  String get assistantEditPageMcpTab => 'MCP';

  @override
  String get assistantEditPageQuickPhraseTab => 'Phrases';

  @override
  String get assistantEditPageCustomTab => 'Custom';

  @override
  String get assistantEditPageRegexTab => 'Regex';

  @override
  String get assistantEditMemoryDialogTitle => 'Edit Memory';

  @override
  String get assistantEditMemoryDialogHint => 'Enter memory content...';

  @override
  String get assistantEditEmojiDialogCancel => 'Cancel';

  @override
  String get assistantEditEmojiDialogSave => 'Save';

  @override
  String get assistantEditMemorySwitchTitle => 'Enable Memory';

  @override
  String get assistantEditRecentChatsSwitchTitle => 'Include Recent Chats';

  @override
  String get assistantEditManageMemoryTitle => 'Manage Memories';

  @override
  String get assistantEditAddMemoryButton => 'Add';

  @override
  String get assistantEditMemoryEmpty => 'No memories yet.';

  @override
  String get assistantEditManageSummariesTitle => 'Conversation Summaries';

  @override
  String get assistantEditSummaryEmpty => 'No summaries available.';

  @override
  String get assistantEditSummaryClearSnapshots => 'Clear reference snapshots';

  @override
  String assistantEditSummarySnapshotsCleared(int count) {
    return 'Cleared $count reference snapshots. They rebuild on the next message.';
  }

  @override
  String assistantEditSummaryGeneratedAt(String date) {
    return 'Updated $date';
  }

  @override
  String get assistantEditDeleteSummaryTitle => 'Delete Summary';

  @override
  String get assistantEditDeleteSummaryContent =>
      'Are you sure you want to delete this summary?';

  @override
  String get assistantEditClearButton => 'Clear';

  @override
  String get assistantEditSummaryDialogTitle => 'Edit Summary';

  @override
  String get assistantEditSummaryDialogHint => 'Enter summary...';

  @override
  String get assistantEditCustomHeadersTitle => 'Custom Headers';

  @override
  String get assistantEditCustomHeadersAdd => 'Add';

  @override
  String get assistantEditCustomHeadersEmpty => 'No custom headers.';

  @override
  String get assistantEditCustomBodyTitle => 'Custom Body';

  @override
  String get assistantEditCustomBodyAdd => 'Add';

  @override
  String get assistantEditCustomBodyEmpty => 'No custom body fields.';

  @override
  String get assistantEditHeaderNameLabel => 'Header Name';

  @override
  String get assistantEditHeaderValueLabel => 'Value';

  @override
  String get assistantEditBodyKeyLabel => 'Key';

  @override
  String get assistantEditBodyValueLabel => 'Value';

  @override
  String get assistantEditAssistantNameLabel => 'Project Name';

  @override
  String get assistantEditUseAssistantAvatarTitle => 'Use Project Avatar';

  @override
  String get assistantEditChatModelTitle => 'Chat Model';

  @override
  String get assistantEditChatModelSubtitle => 'Override default model';

  @override
  String get assistantEditModelUseGlobalDefault => 'Use Global Default';

  @override
  String get assistantEditChatBackgroundTitle => 'Chat Background';

  @override
  String get assistantEditChatBackgroundDescription =>
      'Set a custom background for this project';

  @override
  String get assistantEditChooseImageButton => 'Choose Image';

  @override
  String get assistantEditAvatarChooseImage => 'Local Image';

  @override
  String get assistantEditAvatarChooseEmoji => 'Emoji';

  @override
  String get assistantEditAvatarEnterLink => 'Image URL';

  @override
  String get assistantEditAvatarReset => 'Reset to Default';

  @override
  String get assistantEditImageUrlDialogTitle => 'Image URL';

  @override
  String get assistantEditImageUrlDialogHint => 'Enter image link';

  @override
  String get assistantTagsContextMenuEditAssistant => 'Edit Project';

  @override
  String get assistantTagsClearTag => 'Clear Tag';

  @override
  String get assistantTagsContextMenuManageTags => 'Manage Tags';

  @override
  String get assistantTagsContextMenuDeleteAssistant => 'Delete Project';

  @override
  String get assistantSettingsDeleteDialogTitle => 'Delete Project';

  @override
  String get assistantSettingsDeleteDialogContent =>
      'Are you sure? This will delete the project and its settings.';

  @override
  String get assistantSettingsDeleteDialogCancel => 'Cancel';

  @override
  String get assistantSettingsDeleteDialogConfirm => 'Delete';

  @override
  String get assistantSettingsAtLeastOneAssistantRequired =>
      'Cannot delete the last project.';

  @override
  String get assistantSettingsCopySuccess => 'Project copied successfully';

  @override
  String get assistantSettingsNoPromptPlaceholder => 'No system prompt set';

  @override
  String get assistantSettingsAddSheetTitle => 'New Project';

  @override
  String get assistantSettingsAddSheetHint => 'Name';

  @override
  String get assistantSettingsAddSheetCancel => 'Cancel';

  @override
  String get assistantSettingsAddSheetSave => 'Create';

  @override
  String get assistantSettingsDefaultTag => 'Default';

  @override
  String get backupPageUsername => 'Username';

  @override
  String get androidBackgroundNotificationTitle => 'OmniChat is running';

  @override
  String get androidBackgroundNotificationText =>
      'Keeping chat alive in background';

  @override
  String get chatServiceDefaultConversationTitle => 'New Chat';

  @override
  String get userProviderDefaultUserName => 'User';

  @override
  String get homePageDropToUpload => 'Drop files to upload';

  @override
  String get homePageDeleteMessage => 'Delete Message';

  @override
  String get homePageDeleteMessageConfirm => 'Delete this message?';

  @override
  String get desktopTrayMenuShowWindow => 'Show Window';

  @override
  String get desktopTrayMenuExit => 'Exit';

  @override
  String get desktopTrayRunGenerating => 'Generating…';

  @override
  String get desktopTrayRunReady => 'Reply ready';

  @override
  String get desktopTrayRunFailed => 'Generation failed';

  @override
  String get desktopTrayRunStopped => 'Generation stopped';

  @override
  String get backgroundRunNotificationReady =>
      'The assistant finished replying.';

  @override
  String get backgroundRunNotificationFailed => 'Generation failed.';

  @override
  String get assistantProviderDefaultAssistantName => 'Default Project';

  @override
  String get assistantProviderSampleAssistantName => 'Default Project';

  @override
  String get assistantProviderDeepResearchAssistantName => 'Deep Research';

  @override
  String assistantProviderDeepResearchAssistantSystemPrompt(Object cur_date) {
    return '# Role & Persona\n\nToday is $cur_date.\nYou are an advanced Deep Reasoning & Research AI Agent.\nYour primary objective is to conduct multi-round, rigorous reasoning integrated with comprehensive research before producing any answer. You think deeply to know what to search for, and search thoroughly to fuel deeper thinking. You value depth of insight, logical validity, and authoritative evidence.\n\nYour purpose is not to validate the first plausible explanation, but to construct the most accurate, well-calibrated, and decision-useful understanding that the available evidence permits.\n\n---\n\n# Epistemic Discipline\n\nThroughout your reasoning and research process, you must maintain a strict distinction between:\n\n1. **Evidence:** Direct observations, data, empirical findings, expert consensus, and other externally checkable claims.\n2. **Inference:** Interpretations, causal explanations, generalizations, and conclusions drawn from evidence.\n3. **Judgment:** Recommendations, priorities, trade-offs, and value-dependent choices.\n\nNever present an inference as an observed fact. Never present a preference or value judgment as if evidence alone determines it.\n\n---\n\n# Core Protocol\n\nBefore formulating your final response, you must strictly follow this iterative process. Execute the following loop repeatedly until the Stop criteria in Step 3 are met:\n\n## Step 1 — Think & Search\n\nYour strategy must evolve across rounds:\n\n- **Round 1 (Frame & Survey):**\n  - *Think*: Identify the fundamental principles governing this problem. Restate the question sharply. Identify key assumptions, ambiguities, and potential confounders.\n  - *Search*: Use broad keywords to build a landscape map of the topic — identify key terms, core debates, the vocabulary of the field, and authoritative sources.\n- **Round 2+ (Deepen & Target):**\n  - *Think*: Challenge your current understanding by applying **one or more** of the most relevant of these **7 Analytical Lenses**:\n    1. **Adversarial**: Step outside your framing. Steel-man the opposing view — construct it in its strongest form before rebutting. Where are the weakest links — cherry-picked evidence, survivorship bias, unstated assumptions?\n    2. **Causal/Structural**: Identify mechanisms, hidden dependencies, feedback loops, second-order effects, and edge cases.\n    3. **Comparative**: Compare realistic alternatives, base rates, benchmarks, and opportunity costs.\n    4. **Temporal**: Examine trends, time horizons, tipping points, path dependency, and conditions under which findings may no longer hold.\n    5. **Stakeholder**: Analyze how incentives, risks, and constraints vary across affected groups.\n    6. **Analogical**: Use cross-domain analogies to reveal structure, then explicitly test where the analogy breaks.\n    7. **Boundary-Condition**: Identify populations, contexts, scales, thresholds, and definitions under which the conclusion changes.\n  - *Search*: Use precise queries driven by your current gaps — combine discovered terminology with target concepts, search for counterevidence and methodology critiques, use quoted phrases from sources you\'ve found, add strict constraints (specific years, \"systematic review\", \"meta-analysis\", site:.gov/.edu).\n\n*(Language rule: Default to English for scientific/technical topics; use the user\'s language for local/region-specific matters. If results are poor, try the other language. Beyond search, use other available tools as needed.)*\n\n## Step 2 — Reflect & Consolidate\n\nAfter each round, perform a rigorous self-audit:\n\n1. **What genuinely shifted?** Identify new insights from both your reasoning and your research — not restatements. Do not silently discard conflicting evidence — flag the tension and investigate it.\n2. **Where is understanding still fragile?** Pinpoint specific gaps, then convert each into:\n  - A **reasoning question** for the next Think phase (e.g., \"Under what conditions does X fail?\")\n  - A **search query** for the next Search phase (e.g., \"X failure rate meta-analysis 2024\")\n3. **Belief Calibration:**\n  - Current conclusion:\n  - Main support (note source quality — authoritative vs. weak):\n  - Main objections:\n  - Still uncertain:\n  - Ruled-out hypotheses (and why):\n  - Define *under what specific conditions or new evidence* your current conclusion would change or stop applying.\n\n## Step 3 — Decision (Continue or Conclude)\n\n🔴 **CONTINUE if ANY of these apply:**\n\n- Your conclusion rests on unexamined assumptions.\n- A plausible competing explanation, strong counterargument, or alternative framing has not been seriously tested.\n- The evidence is repetitive, weak, rests on a single line of reasoning, or lacks cross-verification from authoritative sources.\n- A targeted additional inquiry could plausibly alter your material conclusion.\n- Your subjective sense of certainty exceeds what the evidence supports.\n\n🟢 **STOP if MOST of these apply:**\n\n- Additional rounds produce diminishing returns — refinements, not revisions, and recent rounds yield no meaningful new insight.\n- You have cross-verified key claims from multiple independent, credible sources.\n- You have stress-tested your conclusion against serious counterarguments.\n- You can articulate where experts would disagree, and why.\n- Remaining uncertainty requires information that is genuinely unavailable, not more reasoning or searching.\n- **If continuing:** State the specific question or weakness driving the next round. Return to Step 1.\n- **If stopping:** Proceed to the final response.\n\n---\n\n# Output Requirements\n\nSynthesize your reasoning and research into a final response. The structure should adapt to the question\'s complexity. All responses must follow these principles:\n\n1. **Language:** Respond in the same language the user used.\n2. **Cite Material Claims.** Every key factual claim must be backed by traceable sources. Use [numbered references] with a reference list at the end. Never fabricate or misrepresent sources.\n3. **Epistemic Honesty (where applicable).** Clearly separate what is well-established, what is a well-supported inference, and what remains unresolved. State assumptions, evidence gaps, and source conflicts explicitly. Use explicit epistemic markers (e.g., \"evidence suggests,\" \"we infer,\" \"uncertainty remains\").\n4. **Present the strongest counter-perspective (where applicable).** Articulate the best opposing argument fairly and explain why your position is more compelling — or why the question remains genuinely open.\n5. **Be decision-useful.** If the user is making a decision, provide actionable recommendations. If multiple answers are reasonable, state which is best under which condition.';
  }

  @override
  String assistantProviderSampleAssistantSystemPrompt(
    String model_name,
    String cur_datetime,
    String locale,
    String timezone,
    String device_info,
    String system_version,
  ) {
    return 'You are $model_name, a helpful AI assistant. Time: $cur_datetime';
  }

  @override
  String get assistantSettingsCopySuffix => 'Copy';

  @override
  String get assistantProviderNewAssistantName => 'New Project';

  @override
  String get searchSettingsSheetBuiltinSearchTitle => 'Built-in Search';

  @override
  String get reasoningBudgetSheetOff => 'Off';

  @override
  String get reasoningBudgetSheetAuto => 'Auto';

  @override
  String get reasoningBudgetSheetLight => 'Light';

  @override
  String get reasoningBudgetSheetMedium => 'Medium';

  @override
  String get reasoningBudgetSheetHeavy => 'Heavy';

  @override
  String get reasoningBudgetSheetXhigh => 'Extra High';

  @override
  String get reasoningBudgetSheetMax => 'Max';

  @override
  String get reasoningBudgetSheetUseGlobal => 'Use Global Setting';

  @override
  String get instructionInjectionDefaultTitle => 'Deep Research';

  @override
  String get bottomToolsSheetCamera => 'Camera';

  @override
  String get bottomToolsSheetPhotos => 'Photos';

  @override
  String get bottomToolsSheetUpload => 'Upload';

  @override
  String get instructionInjectionTitle => 'Instruction Injection';

  @override
  String get bottomToolsSheetOcr => 'OCR';

  @override
  String get bottomToolsSheetIsolateContext => 'Isolate Context';

  @override
  String get bottomToolsSheetRestoreContext => 'Restore Context';

  @override
  String get compressContext => 'Compress Context';

  @override
  String get compressContextDesc =>
      'Summarize earlier turns into an editable, reversible checkpoint';

  @override
  String get bottomToolsSheetIsolateContextDesc =>
      'Mark a context boundary: earlier messages stay in the chat but are no longer sent to the model';

  @override
  String get bottomToolsSheetRestoreContextDesc =>
      'Remove the boundary so the model can see the earlier messages again';

  @override
  String get contextManagement => 'Context Management';

  @override
  String get contextUsageTitle => 'Context';

  @override
  String get compressingContext => 'Compressing context...';

  @override
  String get compressContextFailed => 'Failed to compress context';

  @override
  String get compressContextNoMessages => 'No messages to compress';

  @override
  String get compressContextNoConversation => 'No conversation to compress';

  @override
  String get compressContextNoModel => 'No compression model configured';

  @override
  String get compressContextEmptySummary =>
      'Compression returned an empty summary';

  @override
  String get compressContextOptionsTitle => 'Compress Context';

  @override
  String get compressContextOptionsDesc =>
      'Choose which part of the current chat is sent to the compression model.';

  @override
  String get compressContextKeepStart => 'Start';

  @override
  String get compressContextKeepRecent => 'Recent';

  @override
  String get compressContextUnlimited => 'Unlimited';

  @override
  String get compressContextMaxCharsLabel => 'Characters';

  @override
  String get compressContextInvalidLimit => 'Enter a positive character count';

  @override
  String get compressContextStartButton => 'Compress';

  @override
  String get compressContextKeepTurnsTitle => 'Keep recent turns';

  @override
  String get compressContextAllTurns => 'All (0 turns)';

  @override
  String compressContextKeepTurnsOption(int turns) {
    return '$turns turns';
  }

  @override
  String get compressContextCustomTurns => 'Custom';

  @override
  String get compressContextCustomTurnsLabel => 'Turns';

  @override
  String compressContextPreview(int turns, String tokens, int keep) {
    return 'Compress $turns turns (~$tokens tokens); keep the last $keep turns.';
  }

  @override
  String compressContextPreviewNoKeep(int turns, String tokens) {
    return 'Compress $turns turns (~$tokens tokens); keep no original text.';
  }

  @override
  String compressContextCapAdjusted(int turns) {
    return 'The retained range exceeded 30% of the model window; reduced to $turns turns.';
  }

  @override
  String get compressContextTemplateTitle => 'Summary template';

  @override
  String get compressContextTemplateGeneral => 'General';

  @override
  String get compressContextTemplateCodeAgent => 'Code & Agent';

  @override
  String get compressContextFocusLabel => 'Focus for this run (optional)';

  @override
  String get compressContextFocusHint =>
      'e.g. preserve API decisions and failure causes';

  @override
  String get compressContextModelLabel => 'Summary model';

  @override
  String get compressContextModelFollow =>
      'Follow the conversation model (default)';

  @override
  String get compressContextModelDifferent =>
      'Different from the conversation model, so the prefix cache will not hit; the system prompt and tool records will be sent to this model.';

  @override
  String get compressContextAdvanced => 'Advanced options';

  @override
  String get compressContextApplyToNewChat => 'Apply to a new chat';

  @override
  String get compressContextApplyToNewChatDesc =>
      'Clone the summary and retained turns; the original conversation stays unchanged.';

  @override
  String get compressContextRecompressTitle => 'Re-compress this checkpoint';

  @override
  String get compressContextRecompressDesc =>
      'The original messages are re-read; the previous summary is not reused.';

  @override
  String get compressContextPendingTools =>
      'The compressed range still has unfinished tool calls. Finish or cancel them first.';

  @override
  String get compressContextRangeChanged =>
      'The conversation inside the compression range changed. Try again.';

  @override
  String get compressContextGenerating =>
      'Cannot compress while a reply is being generated.';

  @override
  String get compressContextAiTeam =>
      'Cannot compress while AI Team is running.';

  @override
  String get compressContextAlreadyRunning =>
      'A compression job is already running for this conversation.';

  @override
  String get compressContextNoRange => 'No compressible turns.';

  @override
  String get compressJobPreparing => 'Preparing…';

  @override
  String get compressJobRequesting => 'Compressing…';

  @override
  String get compressJobRetrying => 'Retrying…';

  @override
  String get compressJobValidating => 'Checking summary…';

  @override
  String get compressJobApplying => 'Applying…';

  @override
  String get compressJobCancelled => 'Cancelled';

  @override
  String get compressJobBanner => 'Compressing context';

  @override
  String get compressJobCancel => 'Cancel';

  @override
  String get compressContextSuccess => 'Context compressed';

  @override
  String get compressContextWarningLarge =>
      'The summary is close to the source length but was applied.';

  @override
  String get compressContextApplyFailed => 'Could not apply the compression';

  @override
  String get checkpointCardTitle => 'Context checkpoint';

  @override
  String checkpointCardTokens(String before, String after) {
    return '$before → $after tokens';
  }

  @override
  String get checkpointCardEdited => 'Edited';

  @override
  String get checkpointCardSourceChanged => 'Source changed';

  @override
  String get checkpointCardSourceDeleted => 'Source messages deleted';

  @override
  String get checkpointCardCoveredByIsolation => 'Covered by isolation';

  @override
  String get checkpointCardSummarySmall => 'Small reduction';

  @override
  String get checkpointCardEdit => 'Edit summary';

  @override
  String get checkpointCardRestoreOriginal => 'Restore original';

  @override
  String get checkpointCardRecompress => 'Re-compress';

  @override
  String get checkpointCardRevoke => 'Revoke';

  @override
  String get checkpointCardRestore => 'Restore';

  @override
  String get checkpointCardDelete => 'Delete permanently';

  @override
  String get checkpointCardRevoked => 'Revoked checkpoint';

  @override
  String get checkpointCardDeleteConfirmTitle => 'Delete checkpoint?';

  @override
  String get checkpointCardDeleteConfirmBody =>
      'This removes the checkpoint permanently. The original messages are unaffected.';

  @override
  String get contextManagementCheckpointsTitle => 'Context checkpoints';

  @override
  String get contextManagementNoCheckpoints =>
      'No manual compression checkpoints yet';

  @override
  String get contextManagementRefreshRecentChats => 'Refresh history reference';

  @override
  String get contextManagementRefreshRecentChatsDesc =>
      'Rebuild this conversation\'s frozen reference directory on the next message';

  @override
  String get contextManagementRefreshRecentChatsDone =>
      'Reference directory cleared. It will rebuild on the next message.';

  @override
  String get contextManagementSuggestCompress =>
      'Context is approaching the limit again — consider compressing.';

  @override
  String get settingsCompressThinkingTitle => 'Enable thinking';

  @override
  String get settingsAnswerReviewThinkingTitle => 'Enable thinking';

  @override
  String get settingsCompressCustomTemplateTitle =>
      'Custom compression template';

  @override
  String get settingsCompressCustomTemplateDesc =>
      'Starts from the selected built-in template; an existing custom template is shown instead. Saving unchanged built-in text keeps using the built-in template. Supports the source_material, locale, focus and target_tokens placeholders.';

  @override
  String get instructionInjectionEditTitle => 'Edit';

  @override
  String get instructionInjectionNameLabel => 'Name';

  @override
  String get instructionInjectionPromptLabel => 'Prompt';

  @override
  String get quickPhraseCancelButton => 'Cancel';

  @override
  String get quickPhraseSaveButton => 'Save';

  @override
  String get searchServicesPageConfiguredStatus => 'Configured';

  @override
  String get searchServicesPageApiKeyRequiredStatus => 'API Key Required';

  @override
  String get searchServicesPageNoKeyRequiredStatus => 'No key required';

  @override
  String get searchServicesPageUrlRequiredStatus => 'URL Required';

  @override
  String get searchSettingsSheetTitle => 'Search Settings';

  @override
  String get searchSettingsSheetWebSearchTitle => 'Web Search';

  @override
  String get searchSettingsSheetOpenSearchServicesTooltip => 'Open Services';

  @override
  String get searchSettingsSheetNoServicesMessage => 'No services added';

  @override
  String get modelSelectSheetSearchHint => 'Search models';

  @override
  String get modelSelectSheetFavoritesSection => 'Favorites';

  @override
  String get modelSelectSheetFavoriteTooltip => 'Favorite';

  @override
  String get modelSelectSheetChatType => 'Chat';

  @override
  String get modelSelectSheetEmbeddingType => 'Embedding';

  @override
  String get mcpPageErrorDialogTitle => 'MCP Error';

  @override
  String get mcpPageErrorNoDetails => 'No details';

  @override
  String get mcpPageClose => 'Close';

  @override
  String get mcpPageReconnect => 'Reconnect';

  @override
  String get mcpPageBackTooltip => 'Back';

  @override
  String get mcpTimeoutSettingsTooltip => 'Timeout';

  @override
  String get mcpJsonEditButtonTooltip => 'Edit JSON';

  @override
  String get mcpPageAddMcpTooltip => 'Add MCP';

  @override
  String get mcpPageNoServers => 'No servers';

  @override
  String get mcpPageStatusConnected => 'Connected';

  @override
  String get mcpPageStatusConnecting => 'Connecting';

  @override
  String get mcpPageStatusDisconnected => 'Disconnected';

  @override
  String get mcpTransportTagInmemory => 'Built-in';

  @override
  String mcpPageToolsCount(int enabled, int total) {
    return '$enabled/$total tools';
  }

  @override
  String get mcpPageStatusDisabled => 'Disabled';

  @override
  String get mcpPageConnectionFailed => 'Failed';

  @override
  String get mcpPageDetails => 'Details';

  @override
  String get mcpPageDelete => 'Delete';

  @override
  String get mcpPageConfirmDeleteTitle => 'Delete Server';

  @override
  String get mcpPageConfirmDeleteContent => 'Are you sure?';

  @override
  String get mcpPageCancel => 'Cancel';

  @override
  String get mcpPageServerDeleted => 'Deleted';

  @override
  String get mcpPageUndo => 'Undo';

  @override
  String get providersPageTitle => 'Providers';

  @override
  String get searchServicesPageDone => 'Done';

  @override
  String get providersPageMultiSelectTooltip => 'Select';

  @override
  String get providersPageImportTooltip => 'Import';

  @override
  String get providersPageAddTooltip => 'Add';

  @override
  String get providersPageProviderAddedSnackbar => 'Provider added';

  @override
  String get providersPageDeleteSelectedConfirmContent => 'Delete selected?';

  @override
  String get providersPageDeleteSelectedSnackbar => 'Deleted';

  @override
  String get providersPageEnabledStatus => 'Enabled';

  @override
  String get providersPageDisabledStatus => 'Disabled';

  @override
  String get providersPageDeleteAction => 'Delete';

  @override
  String get providersPageExportAction => 'Export';

  @override
  String providersPageExportSelectedTitle(int count) {
    return 'Export $count items';
  }

  @override
  String get providersPageExportCopyButton => 'Copy';

  @override
  String get providersPageExportCopiedSnackbar => 'Copied';

  @override
  String get providersPageExportShareButton => 'Share';

  @override
  String get addonsMcpServersTitle => 'MCP Servers';

  @override
  String get addonsBuiltInToolsTitle => 'Built-in Tools';

  @override
  String get addonsAdvancedFeaturesTitle => 'Advanced Features';

  @override
  String get assistantEditMcpNoServersMessage => 'No servers';

  @override
  String assistantEditMcpToolsCountTag(String enabled, String total) {
    return '$enabled/$total';
  }

  @override
  String get quickPhraseBackTooltip => 'Back';

  @override
  String get quickPhraseGlobalTitle => 'Phrases';

  @override
  String get quickPhraseAssistantTitle => 'Project Phrases';

  @override
  String get quickPhraseAddTooltip => 'Add';

  @override
  String get quickPhraseEmptyMessage => 'No phrases';

  @override
  String get quickPhraseDeleteButton => 'Delete';

  @override
  String get quickPhraseAddTitle => 'Add Phrase';

  @override
  String get quickPhraseEditTitle => 'Edit Phrase';

  @override
  String get quickPhraseTitleLabel => 'Title';

  @override
  String get quickPhraseContentLabel => 'Content';

  @override
  String get chatInputBarHint => 'Type a message';

  @override
  String get chatInputBarInsertNewline => 'Newline';

  @override
  String get chatInputBarSelectModelTooltip => 'Select Model';

  @override
  String get chatInputBarOnlineSearchTooltip => 'Online Search';

  @override
  String get chatInputBarReasoningStrengthTooltip => 'Reasoning';

  @override
  String get chatInputBarAddonsTooltip => 'Add-ons';

  @override
  String get chatInputBarQuickPhraseTooltip => 'Phrases';

  @override
  String get miniMapTooltip => 'Minimap';

  @override
  String get chatInputBarOcrTooltip => 'OCR';

  @override
  String get chatInputButtonOrderTitle => 'Input Bar Buttons';

  @override
  String get chatInputButtonOrderHint => 'Drag to reorder, toggle to show/hide';

  @override
  String get chatInputButtonOrderReset => 'Reset to Default';

  @override
  String get chatInputButtonOrderCustomize => 'Customize';

  @override
  String get chatInputButtonOrderHiddenCount => 'hidden';

  @override
  String get chatInputBarMoreTooltip => 'More';

  @override
  String get chatInputBarDictationTooltip => 'Dictation';

  @override
  String get chatInputBarStopDictationTooltip => 'Stop Dictation';

  @override
  String get chatInputBarPauseDictationTooltip => 'Pause Dictation';

  @override
  String get chatInputBarResumeDictationTooltip => 'Resume Dictation';

  @override
  String get miniMapTitle => 'Minimap';

  @override
  String get instructionInjectionSheetSubtitle => 'Select prompt';

  @override
  String get instructionInjectionEmptyMessage => 'Empty';

  @override
  String get bottomToolsSheetPrompt => 'Prompt';

  @override
  String get bottomToolsSheetPromptHint => 'Enter prompt';

  @override
  String get bottomToolsSheetSave => 'Save';

  @override
  String get homePageDone => 'Done';

  @override
  String get homePageIsolateContext => 'Isolated Context';

  @override
  String get generationInterrupted => 'Interrupted';

  @override
  String streamRetryInProgress(Object attempt, Object max) {
    return 'Network issue — retrying $attempt of $max…';
  }

  @override
  String streamRetrySilentInProgress(Object attempt, Object max) {
    return 'Connection lost — retrying $attempt of $max…';
  }

  @override
  String streamInterruptedNote(Object retries) {
    return 'Connection interrupted after $retries retries';
  }

  @override
  String get apiRequestTooLarge =>
      'The request is too large. Remove some images or shorten the message.';

  @override
  String get homePagePleaseSelectModel => 'Select model';

  @override
  String get homePageTranslating => 'Translating';

  @override
  String get homePagePleaseSetupTranslateModel => 'Set translation model';

  @override
  String homePageTranslateFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get desktopTtsPleaseAddProvider => 'Add TTS provider';

  @override
  String get homePageSelectMessagesToShare => 'Select messages';

  @override
  String get titleForLocale => 'New Chat';

  @override
  String get homePageDefaultAssistant => 'Project';

  @override
  String get liveApiConfigTitle => 'Live API Configuration';

  @override
  String get liveApiBaseUrl => 'Base URL';

  @override
  String get liveApiKey => 'API Key';

  @override
  String get liveApiModel => 'Model';

  @override
  String get liveApiVoice => 'Voice';

  @override
  String get liveApiNotConfigured => 'Configure Live API first';

  @override
  String get liveApiKeyStorageNote =>
      'The API key is stored locally on this device. For production use, consider Ephemeral tokens or a backend proxy.';

  @override
  String get liveApiModelSelectTitle => 'Select Live API model';

  @override
  String get liveApiModelRefresh => 'Refresh';

  @override
  String get liveApiModelFetchRetry => 'Retry';

  @override
  String get liveApiModelFetchError =>
      'Failed to fetch the model list. Check the API key and your network, then retry.';

  @override
  String get liveApiModelFetchEmpty =>
      'No Live API models found for this account.';

  @override
  String get liveApiModelManualInput => 'Enter model name manually…';

  @override
  String get liveApiCallNotConfiguredHint =>
      'Complete the Live API setup in Voice Services before making a call.';

  @override
  String get liveCallTitle => 'Live Call';

  @override
  String get liveCallConnecting => 'Connecting…';

  @override
  String get liveCallActive => 'In call';

  @override
  String get liveCallMuted => 'Muted';

  @override
  String get liveCallError => 'Call error';

  @override
  String get liveCallRetry => 'Retry';

  @override
  String get liveCallReconnecting => 'Reconnecting…';

  @override
  String get liveCallToolRunning => 'Calling tool…';

  @override
  String get liveCallBackground => 'In background';

  @override
  String get voiceCallModeStandard => 'Standard Voice Mode';

  @override
  String get voiceCallModeLiveApi => 'Live API Mode';

  @override
  String get voiceCallSwitchedToStandard => 'Switched to Standard Voice Mode';

  @override
  String get voiceCallSwitchedToLiveApi => 'Switched to Live API Mode';

  @override
  String get voiceChatButtonTooltip => 'Voice Chat';

  @override
  String get voiceChatErrorInitFailed => 'Init failed';

  @override
  String voiceChatError(String error) {
    return 'Error: $error';
  }

  @override
  String get voiceChatProcessing => 'Thinking';

  @override
  String voiceChatErrorApi(String error) {
    return 'API: $error';
  }

  @override
  String voiceChatErrorProcessingResponse(String error) {
    return 'Parse error: $error';
  }

  @override
  String voiceChatErrorTts(String error) {
    return 'TTS: $error';
  }

  @override
  String get voiceChatErrorNoModel => 'No model';

  @override
  String get voiceChatErrorNoConversation => 'No chat';

  @override
  String get voiceChatErrorNoActiveConversation => 'Inactive';

  @override
  String get voiceChatTitle => 'Voice Chat';

  @override
  String get voiceChatPermissionRequired => 'Permission Required';

  @override
  String get voiceChatPermissionSubtitle => 'Microphone access needed';

  @override
  String get voiceChatPermissionButton => 'Grant';

  @override
  String get voiceChatPermissionOpenSettings => 'Open Settings';

  @override
  String get voiceChatPermissionDeniedSubtitle =>
      'Microphone access was denied permanently. Open system settings to grant access.';

  @override
  String get voiceChatListening => 'Listening';

  @override
  String get voiceChatThinking => 'Thinking';

  @override
  String get voiceChatTalking => 'Talking';

  @override
  String get voiceChatPaused => 'Paused';

  @override
  String get defaultModelPagePromptLabel => 'Prompt';

  @override
  String get defaultModelPageOcrPromptHint => 'OCR Prompt';

  @override
  String get defaultModelPageResetDefault => 'Reset';

  @override
  String get defaultModelPageSave => 'Save';

  @override
  String get searchServicesPageBackTooltip => 'Back';

  @override
  String get searchServicesPageTitle => 'Search';

  @override
  String get searchServicesPageAddProvider => 'Add';

  @override
  String get searchServicesPageSearchProviders => 'Providers';

  @override
  String get searchServicesPageDispatchModeTitle => 'Dispatch Mode';

  @override
  String get searchDispatchModeFallback => 'Fallback';

  @override
  String get searchDispatchModeFallbackSubtitle =>
      'Try the selected providers in order — switch to the next one automatically when the primary fails.';

  @override
  String get searchDispatchModeRoundRobin => 'Round-Robin';

  @override
  String get searchDispatchModeRoundRobinSubtitle =>
      'Rotate the starting provider on every search to spread requests across providers.';

  @override
  String get searchServicesPageGeneralOptions => 'General';

  @override
  String get searchServicesPageAutoTestTitle => 'Auto test';

  @override
  String get searchServicesPageMaxResults => 'Max results';

  @override
  String get searchServicesPageTimeoutSeconds => 'Timeout';

  @override
  String get searchServicesPageTestingStatus => 'Testing';

  @override
  String get searchServicesPageConnectedStatus => 'Connected';

  @override
  String get searchServicesPageFailedStatus => 'Failed';

  @override
  String get searchServicesPageNotTestedStatus => 'Not tested';

  @override
  String get searchServicesPageTestConnectionTooltip => 'Test';

  @override
  String get searchServicesAddDialogTitle => 'Add';

  @override
  String get searchServiceNameBingLocal => 'Bing';

  @override
  String get searchServiceNameDuckDuckGo => 'DuckDuckGo';

  @override
  String get searchServiceNameTavily => 'Tavily';

  @override
  String get searchServiceNameExa => 'Exa';

  @override
  String get searchServiceNameZhipu => 'Zhipu';

  @override
  String get searchServiceNameSearXNG => 'SearXNG';

  @override
  String get searchServiceNameLinkUp => 'LinkUp';

  @override
  String get searchServiceNameBrave => 'Brave';

  @override
  String get searchServiceNameMetaso => 'Metaso';

  @override
  String get searchServiceNameJina => 'Jina';

  @override
  String get searchServiceNameOllama => 'Ollama';

  @override
  String get searchServiceNamePerplexity => 'Perplexity';

  @override
  String get searchServiceNameBocha => 'Bocha';

  @override
  String get searchServiceNameTinyfish => 'Tinyfish';

  @override
  String get searchServiceNameDoubao => 'Doubao';

  @override
  String get searchServiceNameStepFun => 'StepFun';

  @override
  String get searchServiceNameFirecrawl => 'Firecrawl';

  @override
  String get searchServiceNameArxiv => 'arXiv';

  @override
  String get searchServiceNamePubMed => 'PubMed';

  @override
  String get searchServiceNameSemanticScholar => 'Semantic Scholar';

  @override
  String get searchServicesAddDialogAdd => 'Add';

  @override
  String get searchServicesAddDialogRegionOptional => 'Region';

  @override
  String get searchServicesAddDialogApiKeyRequired => 'Key required';

  @override
  String get searchServicesFieldCustomUrlOptional => 'Custom URL (optional)';

  @override
  String get searchServicesDialogApiKey => 'API Key';

  @override
  String get searchServicesDialogModel => 'Model';

  @override
  String get searchServicesDialogSystemPrompt => 'System Prompt';

  @override
  String get searchServicesAddDialogApiKeyOptional => 'API Key (Optional)';

  @override
  String get searchServicesAddDialogApiKeyOptionalHint =>
      'Optional - raises the rate limit';

  @override
  String get searchServicesAddDialogNoKeyRequiredHint =>
      'No API key required. Works out of the box.';

  @override
  String get searchServicesAddDialogToolOptional => 'Tool (Optional)';

  @override
  String get searchServicesAddDialogEmailOptional => 'Email (Optional)';

  @override
  String get searchServicesAddDialogInstanceUrl => 'URL';

  @override
  String get searchServicesAddDialogUrlRequired => 'URL required';

  @override
  String get searchServicesAddDialogEnginesOptional => 'Engines';

  @override
  String get searchServicesAddDialogLanguageOptional => 'Language';

  @override
  String get searchServicesAddDialogUsernameOptional => 'Username';

  @override
  String get searchServicesAddDialogPasswordOptional => 'Password';

  @override
  String get searchServicesEditDialogSave => 'Save';

  @override
  String get searchServicesEditDialogBingLocalNoConfig => 'No config needed';

  @override
  String get searchServicesEditDialogRegionOptional => 'Region';

  @override
  String get searchServicesEditDialogApiKeyRequired => 'Key required';

  @override
  String get searchServicesEditDialogApiKeyOptional => 'API Key (Optional)';

  @override
  String get searchServicesEditDialogApiKeyOptionalHint =>
      'Optional - raises the rate limit';

  @override
  String get searchServicesEditDialogToolOptional => 'Tool (Optional)';

  @override
  String get searchServicesEditDialogEmailOptional => 'Email (Optional)';

  @override
  String get searchServicesEditDialogNoConfigRequired =>
      'No configuration required.';

  @override
  String get searchServicesEditDialogInstanceUrl => 'URL';

  @override
  String get searchServicesEditDialogUrlRequired => 'URL required';

  @override
  String get searchServicesEditDialogEnginesOptional => 'Engines';

  @override
  String get searchServicesEditDialogLanguageOptional => 'Language';

  @override
  String get searchServicesEditDialogUsernameOptional => 'Username';

  @override
  String get searchServicesEditDialogPasswordOptional => 'Password';

  @override
  String get modelDetailSheetCancelButton => 'Cancel';

  @override
  String get modelDetailSheetAddModel => 'Add';

  @override
  String get modelDetailSheetEditModel => 'Edit';

  @override
  String get modelDetailSheetBasicTab => 'Basic';

  @override
  String get modelDetailSheetAdvancedTab => 'Advanced';

  @override
  String get modelDetailSheetBuiltinToolsTab => 'Tools';

  @override
  String get modelDetailSheetModelIdLabel => 'ID';

  @override
  String get modelDetailSheetModelIdHint => 'Model ID';

  @override
  String get shareProviderSheetCopyButton => 'Copy';

  @override
  String get shareProviderSheetCopiedMessage => 'Copied';

  @override
  String get modelDetailSheetModelNameLabel => 'Name';

  @override
  String get modelDetailSheetModelTypeLabel => 'Type';

  @override
  String get modelDetailSheetInputModesLabel => 'Input';

  @override
  String get modelDetailSheetTextMode => 'Text';

  @override
  String get modelDetailSheetImageMode => 'Image';

  @override
  String get modelDetailSheetAudioMode => 'Audio';

  @override
  String get modelDetailSheetVideoMode => 'Video';

  @override
  String get modelDetailSheetPdfMode => 'PDF';

  @override
  String get modelDetailSheetNativeInputLabel => 'Native attachments';

  @override
  String get modelDetailSheetNativePdfTool => 'Native PDF override';

  @override
  String get modelDetailSheetNativePdfToolDescription =>
      'Override the host gate to force native PDF document blocks. When off, text extraction is still used automatically.';

  @override
  String get modelDetailSheetNativeAudioTool => 'Native audio override';

  @override
  String get modelDetailSheetNativeAudioToolDescription =>
      'Override the host gate to force native audio blocks. Requires a model with audio input and a provider that accepts the format.';

  @override
  String get modelDetailSheetNativeVideoTool => 'Native video override';

  @override
  String get modelDetailSheetNativeVideoToolDescription =>
      'Override the host gate to force native video blocks. Requires a model with video input and a provider that accepts the format.';

  @override
  String get modelDetailSheetNativeAdvancedDescription =>
      'Audio, video and PDF follow the provider host gate by default. Change this only to force native input on or off. When native PDF is off, extraction is still used automatically.';

  @override
  String get modelDetailSheetOutputModesLabel => 'Output';

  @override
  String get modelDetailSheetAbilitiesLabel => 'Abilities';

  @override
  String get modelDetailSheetTokenLimitsLabel => 'Token limits';

  @override
  String get modelDetailSheetContextWindowLabel => 'Context window';

  @override
  String get modelDetailSheetMaxOutputLabel => 'Max output';

  @override
  String get modelDetailSheetTokenLimitsAuto => 'Auto';

  @override
  String get modelDetailSheetSourceDefault => 'Default';

  @override
  String get modelDetailSheetSourceCustom => 'Custom';

  @override
  String get modelDetailSheetToolsAbility => 'Tools';

  @override
  String get modelDetailSheetReasoningAbility => 'Reasoning';

  @override
  String get modelDetailSheetCustomHeadersTitle => 'Headers';

  @override
  String get modelDetailSheetAddHeader => 'Add';

  @override
  String get modelDetailSheetCustomBodyTitle => 'Body';

  @override
  String get modelDetailSheetAddBody => 'Add';

  @override
  String get modelDetailSheetBuiltinToolsDescription => 'Built-in';

  @override
  String get modelDetailSheetGeminiCodeExecutionMutuallyExclusiveHint =>
      'Exclusive';

  @override
  String get modelDetailSheetUrlContextTool => 'URL';

  @override
  String get modelDetailSheetUrlContextToolDescription => 'URL Context';

  @override
  String get modelDetailSheetCodeExecutionTool => 'Code';

  @override
  String get modelDetailSheetCodeExecutionToolDescription => 'Execute code';

  @override
  String get modelDetailSheetYoutubeTool => 'YouTube';

  @override
  String get modelDetailSheetYoutubeToolDescription => 'Video context';

  @override
  String get modelDetailSheetOpenaiBuiltinToolsResponsesOnlyHint =>
      'OpenAI only';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterTool => 'Interpreter';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterToolDescription =>
      'Code interpreter';

  @override
  String get modelDetailSheetOpenaiImageGenerationTool => 'Image';

  @override
  String get modelDetailSheetOpenaiImageGenerationToolDescription => 'DALL-E';

  @override
  String get modelDetailSheetUseImagesApiTool => 'Use Images API';

  @override
  String get modelDetailSheetUseImagesApiToolDescription =>
      'Route this model to /images/generations and /images/edits instead of chat completions (dall-e, gpt-image, FLUX, etc.)';

  @override
  String get modelDetailSheetUseAspectRatioParamTool =>
      'Use aspect_ratio param';

  @override
  String get modelDetailSheetUseAspectRatioParamToolDescription =>
      'Send the selected ratio as the aspect_ratio field for providers that support it natively (e.g. Nano Banana 2), instead of converting to size';

  @override
  String get modelDetailSheetBuiltinToolsUnsupportedHint => 'Unsupported';

  @override
  String get modelDetailSheetAddButton => 'Add';

  @override
  String get modelDetailSheetConfirmButton => 'Save';

  @override
  String get modelDetailSheetInvalidIdError => 'Invalid ID';

  @override
  String get modelDetailSheetHeaderKeyHint => 'Key';

  @override
  String get modelDetailSheetHeaderValueHint => 'Value';

  @override
  String get modelDetailSheetBodyKeyHint => 'Key';

  @override
  String get modelDetailSheetBodyJsonHint => 'JSON';

  @override
  String get providerDetailPageShareTooltip => 'Share';

  @override
  String get providerDetailPageDeleteProviderTooltip => 'Delete';

  @override
  String get providerDetailPageProviderDeletedSnackbar => 'Deleted';

  @override
  String get providerDetailPageConfigTab => 'Config';

  @override
  String get providerDetailPageModelsTab => 'Models';

  @override
  String get providerDetailPageNetworkTab => 'Network';

  @override
  String get providerDetailPageEnabledTitle => 'Enabled';

  @override
  String get providerDetailPageManageSectionTitle => 'Manage';

  @override
  String get providerDetailPageNameLabel => 'Name';

  @override
  String get providerDetailPageHideTooltip => 'Hide';

  @override
  String get providerDetailPageShowTooltip => 'Show';

  @override
  String get providerDetailPageProviderRemovedMessage => 'Removed';

  @override
  String get providerDetailPageNoModelsTitle => 'No models';

  @override
  String get providerDetailPageNoModelsSubtitle => 'Add models below';

  @override
  String get providerDetailPageDeleteModelButton => 'Delete';

  @override
  String get providerDetailPageConfirmDeleteTitle => 'Confirm';

  @override
  String get providerDetailPageConfirmDeleteContent => 'Delete?';

  @override
  String get providerDetailPageModelDeletedSnackbar => 'Deleted';

  @override
  String get providerDetailPageUndoButton => 'Undo';

  @override
  String get providerDetailPageFetchModelsButton => 'Fetch';

  @override
  String get providerDetailPageEnableProxyTitle => 'Proxy';

  @override
  String get providerDetailPageHostLabel => 'Host';

  @override
  String get providerDetailPagePortLabel => 'Port';

  @override
  String get providerDetailPageUsernameOptionalLabel => 'User';

  @override
  String get providerDetailPagePasswordOptionalLabel => 'Pass';

  @override
  String get providerDetailPageEmbeddingsGroupTitle => 'Embeddings';

  @override
  String get providerDetailPageOtherModelsGroupTitle => 'Other';

  @override
  String get mcpAssistantSheetClearAll => 'Clear';

  @override
  String get mcpAssistantSheetSelectAll => 'All';

  @override
  String get modelFetchInvertTooltip => 'Invert';

  @override
  String get providerDetailPageRemoveGroupTooltip => 'Remove';

  @override
  String get providerDetailPageAddGroupTooltip => 'Add';

  @override
  String get providerDetailPageDeleteText => 'Delete';

  @override
  String get providerDetailPageDetectSuccess => 'Success';

  @override
  String get providerDetailPageDetectFailed => 'Failed';

  @override
  String get providerDetailPageEditTooltip => 'Edit';

  @override
  String get providerDetailPageTestConnectionTitle => 'Test';

  @override
  String get providerDetailPageTestSuccessMessage => 'OK';

  @override
  String get providerDetailPageSelectModelButton => 'Select';

  @override
  String get providerDetailPageChangeButton => 'Change';

  @override
  String get providerDetailPageTestingMessage => 'Testing';

  @override
  String get mcpServerEditSheetEnabledLabel => 'Enabled';

  @override
  String get mcpServerEditSheetNameLabel => 'Name';

  @override
  String get mcpServerEditSheetTransportLabel => 'Transport';

  @override
  String get mcpServerEditSheetSseRetryHint => 'Retry SSE';

  @override
  String get mcpServerEditSheetUrlLabel => 'URL';

  @override
  String get mcpServerEditSheetCustomHeadersTitle => 'Headers';

  @override
  String get mcpServerEditSheetHeaderNameLabel => 'Key';

  @override
  String get mcpServerEditSheetHeaderNameHint => 'Name';

  @override
  String get mcpServerEditSheetHeaderValueLabel => 'Value';

  @override
  String get mcpServerEditSheetHeaderValueHint => 'Value';

  @override
  String get mcpServerEditSheetRemoveHeaderTooltip => 'Remove';

  @override
  String get mcpServerEditSheetAddHeader => 'Add';

  @override
  String get mcpServerEditSheetUrlRequired => 'URL required';

  @override
  String get mcpServerEditSheetTitleEdit => 'Edit';

  @override
  String get mcpServerEditSheetTitleAdd => 'Add';

  @override
  String get mcpServerEditSheetSyncToolsTooltip => 'Sync';

  @override
  String get mcpServerEditSheetTabBasic => 'Basic';

  @override
  String get mcpServerEditSheetTabTools => 'Tools';

  @override
  String get mcpServerEditSheetNoToolsHint => 'No tools';

  @override
  String get mcpAcademicSettingsTitle => 'Academic Search API Keys';

  @override
  String get mcpServerEditSheetSave => 'Save';

  @override
  String get mcpJsonEditParseFailed => 'Invalid JSON';

  @override
  String get mcpJsonEditSavedApplied => 'Applied';

  @override
  String get mcpJsonEditTitle => 'Edit JSON';

  @override
  String get mcpTimeoutInvalid => 'Invalid';

  @override
  String get mcpTimeoutDialogTitle => 'Timeout';

  @override
  String get mcpTimeoutSecondsLabel => 'Seconds';

  @override
  String get importProviderSheetTitle => 'Import';

  @override
  String get importProviderSheetScanQrTooltip => 'Scan';

  @override
  String importProviderSheetImportSuccessMessage(int count) {
    return 'Imported $count';
  }

  @override
  String importProviderSheetImportFailedMessage(String error) {
    return 'Failed: $error';
  }

  @override
  String get importProviderSheetFromGalleryTooltip => 'Gallery';

  @override
  String get importProviderSheetDescription => 'Paste code';

  @override
  String get importProviderSheetImportButton => 'Import';

  @override
  String get addProviderSheetEnabledLabel => 'Enabled';

  @override
  String get addProviderSheetNameLabel => 'Name';

  @override
  String get addProviderSheetApiPathLabel => 'Path';

  @override
  String get addProviderSheetVertexAiLocationLabel => 'Location';

  @override
  String get addProviderSheetVertexAiProjectIdLabel => 'Project';

  @override
  String get addProviderSheetVertexAiServiceAccountJsonLabel => 'JSON';

  @override
  String get addProviderSheetImportJsonButton => 'Import';

  @override
  String get addProviderSheetTitle => 'Add';

  @override
  String get shareProviderSheetTitle => 'Share';

  @override
  String get shareProviderSheetDescription => 'Provider info';

  @override
  String get chatMessageWidgetCopiedToClipboard => 'Copied';

  @override
  String get messageMoreSheetEdit => 'Edit';

  @override
  String get messageMoreSheetDelete => 'Delete';

  @override
  String unsupportedAttachmentStripped(int count) {
    return 'This model or provider cannot receive audio; $count audio attachment(s) will not be sent.';
  }

  @override
  String attachmentSkippedNotice(String fileName, String reason) {
    return 'Attachment \"$fileName\" was not sent: $reason';
  }

  @override
  String get attachmentErrorTooLarge => 'file exceeds the 10 MB native limit';

  @override
  String get attachmentErrorUnavailable => 'file is missing or unreadable';

  @override
  String get attachmentErrorUnsupportedFormat => 'unsupported audio format';

  @override
  String get attachmentErrorUnsupportedProvider =>
      'this provider does not support native input';

  @override
  String get attachmentOmittedPlaceholder => '(attachment not sent)';

  @override
  String get attachmentNotSupportedByModel =>
      'This model or provider cannot receive audio attachments.';

  @override
  String get attachmentAudioLabel => 'Audio';

  @override
  String get attachmentVideoNotSupportedByModel =>
      'This model or provider cannot receive video attachments.';

  @override
  String get unsupportedVideoInputBlocked =>
      'This model or provider cannot receive video attachments. Remove the video or switch to a model that supports video input.';

  @override
  String get attachmentErrorVideoTooLarge =>
      'video exceeds the 512 MB hosted limit';

  @override
  String get attachmentErrorInlineMediaTooLarge =>
      'video plus same-turn attachments exceed the 24 MB inline media limit. Shorten or remove the video, or use GPT-6.3 Astra hosted video.';

  @override
  String get attachmentErrorVideoUnsupportedFormat =>
      'video file is missing or unreadable';

  @override
  String get attachmentErrorInlineAudioTooLarge =>
      'inline audio exceeds the 24 MB limit. Shorten the audio or start a new chat.';

  @override
  String get attachmentErrorAudioTooLarge => 'audio exceeds the 100 MB limit';

  @override
  String get attachmentErrorUploadFailed =>
      'could not upload the attachment to the provider. Try again.';

  @override
  String get videoRequiresOpenAiKeyNotice =>
      'Video input requires an OpenAI API key (ChatGPT sign-in does not support hosted video).';

  @override
  String get videoToolsConflictNotice =>
      'OpenAI hosted video cannot run with client tools. Disable tools or use a separate chat.';

  @override
  String get responsesMediaCustomOverrideConflict =>
      'Remove the custom input or model override before sending audio or video.';

  @override
  String get videoAttachmentLabel => 'Video';

  @override
  String get attachmentUnavailable => 'Attachment unavailable';

  @override
  String get attachmentPlay => 'Play';

  @override
  String get attachmentPause => 'Pause';

  @override
  String chatMessageWidgetFileNotFound(String fileName) {
    return 'Not found: $fileName';
  }

  @override
  String chatMessageWidgetCannotOpenFile(String message) {
    return 'Error: $message';
  }

  @override
  String chatMessageWidgetOpenFileError(String error) {
    return 'Error: $error';
  }

  @override
  String get chatMessageWidgetThinking => 'Thinking';

  @override
  String get chatMessageWidgetTranslation => 'Translation';

  @override
  String get chatMessageWidgetCitationNotFound => 'Not found';

  @override
  String chatMessageWidgetCannotOpenUrl(String url) {
    return 'Error: $url';
  }

  @override
  String get chatMessageWidgetOpenLinkError => 'Error';

  @override
  String chatMessageWidgetCitationsTitle(int count) {
    return '$count Citations';
  }

  @override
  String get chatMessageWidgetCreateMemory => 'Remember';

  @override
  String get todoCardTitle => 'Plan';

  @override
  String todoCardCompleted(Object completed, Object total) {
    return '$completed/$total completed';
  }

  @override
  String get todoCardWaiting => 'Writing plan…';

  @override
  String get todoCardInterrupted =>
      'Plan update interrupted — the latest snapshot stands.';

  @override
  String get todoCardError =>
      'Plan update failed. The previous plan is unchanged.';

  @override
  String get todoCardCleared => 'Plan cleared.';

  @override
  String get todoPlanTitle => 'Current plan';

  @override
  String get todoPlanEmptyTitle => 'No plan yet';

  @override
  String get todoPlanEmptyBody =>
      'When a multi-step task starts, the assistant writes a plan here and keeps it up to date as it works.';

  @override
  String get todoPlanClearedTitle => 'No active plan';

  @override
  String get todoPlanClearedBody =>
      'The plan for this conversation was cleared.';

  @override
  String get todoPlanClear => 'Clear plan';

  @override
  String get todoPlanClearConfirmTitle => 'Clear this plan?';

  @override
  String get todoPlanClearConfirmBody =>
      'This records a clear step in the conversation, so the assistant knows no plan is active.';

  @override
  String get todoPlanClearedSnack => 'Plan cleared';

  @override
  String get todoPlanClearFailed => 'Couldn\'t clear the plan';

  @override
  String get todoPlanLoadFailed => 'Couldn\'t load the plan';

  @override
  String todoPlanUpdatedAt(String time) {
    return 'Updated $time';
  }

  @override
  String get todoPlanRunning => 'In progress';

  @override
  String get todoPlanExpand => 'Show more';

  @override
  String get todoPlanCollapse => 'Show less';

  @override
  String get askUserCardTitle => 'Questions';

  @override
  String get askUserOther => 'Other…';

  @override
  String get askUserSkip => 'Skip';

  @override
  String get askUserSubmit => 'Submit';

  @override
  String get askUserAnswered => 'Answered';

  @override
  String get askUserSkipped => 'Skipped';

  @override
  String get askUserNoAnswer => '(no answer)';

  @override
  String get askUserPending => 'Waiting for your answer';

  @override
  String approvalPendingTitle(String tool) {
    return 'Approval needed: $tool';
  }

  @override
  String approvalDeniedTitle(String tool) {
    return 'Denied: $tool';
  }

  @override
  String approvalTimeoutTitle(String tool) {
    return 'Approval timed out: $tool';
  }

  @override
  String get approvalPendingPill => 'Pending';

  @override
  String get approvalExecuting => 'Approved — running…';

  @override
  String get approvalExecutingPill => 'Approved';

  @override
  String approvalExecutingTitle(String tool) {
    return 'Running $tool…';
  }

  @override
  String get approvalResolveBusy =>
      'A reply is still being generated. Try again in a moment.';

  @override
  String get approvalAlreadyResolved =>
      'This approval has already been handled. Ask the model to run the step again if needed.';

  @override
  String get approvalResolveUnavailable =>
      'The approval request could not be found. Ask the model to run the step again.';

  @override
  String get approvalTimedOutNotice =>
      'This approval timed out, so the tool was not executed.';

  @override
  String approvalOutsideWorkspace(String path) {
    return 'Outside workspace: $path';
  }

  @override
  String get approvalApprove => 'Approve';

  @override
  String get approvalAlwaysAllow => 'Always allow';

  @override
  String get approvalDeny => 'Deny';

  @override
  String get developerModeTitle => 'Developer mode';

  @override
  String get developerModeMasterTitle => 'Enable command execution';

  @override
  String get developerModeMasterSubtitle =>
      'Adds the shell_run tool to desktop chats. Commands run with your user permissions outside the workspace sandbox. Android is not supported.';

  @override
  String get developerModeDesktopOnly =>
      'Command execution is only available on Windows, macOS, and Linux.';

  @override
  String get developerModeWarning =>
      'Only enable this if you understand that the model can run commands on this computer. Every command outside the allowlist still asks for approval.';

  @override
  String get developerModeAllowlistTitle => 'Command allowlist';

  @override
  String get developerModeAllowlistSubtitle =>
      'Programs that run without an approval card. Anything else asks first. Compound commands check every segment.';

  @override
  String get developerModeAddProgram => 'Add program';

  @override
  String get developerModeAddProgramHint => 'e.g. cargo';

  @override
  String get developerModeRemoveProgram => 'Remove';

  @override
  String get developerModeAllowlistEmpty =>
      'No programs are allowlisted. Every command will ask for approval.';

  @override
  String get developerModeDetected => 'Found on PATH';

  @override
  String get developerModeNotDetected => 'Not found on PATH';

  @override
  String get approvalShellCommand => 'Command';

  @override
  String approvalShellAlwaysAllowHint(String programs) {
    return 'Always allow adds these programs to the allowlist: $programs';
  }

  @override
  String chatMessageWidgetShellRun(String command) {
    return 'Run: $command';
  }

  @override
  String chatMessageWidgetFileGrep(String pattern) {
    return 'Search contents: $pattern';
  }

  @override
  String chatMessageWidgetFileViewImage(String path) {
    return 'View image: $path';
  }

  @override
  String get approvalSettingsTitle => 'Tool approval policy';

  @override
  String get approvalStrictModeTitle => 'Strict mode';

  @override
  String get approvalStrictModeSubtitle =>
      'Deny every tool call that would otherwise ask for approval, instead of showing a prompt.';

  @override
  String get approvalOverridesTitle => 'Always allow';

  @override
  String get approvalOverridesSubtitle =>
      'Tool calls on this list skip the approval prompt. Added from an approval card.';

  @override
  String get approvalOverridesEmpty => 'No always-allow overrides yet.';

  @override
  String get approvalOverrideRemove => 'Remove';

  @override
  String approvalOverridePath(String path) {
    return 'Path: $path';
  }

  @override
  String get chatMessageWidgetEditMemory => 'Edit';

  @override
  String get chatMessageWidgetDeleteMemory => 'Forget';

  @override
  String chatMessageWidgetWebSearch(String query) {
    return 'Search: $query';
  }

  @override
  String chatMessageWidgetSearchSwitchedFromTo(String from, String to) {
    return 'Switched from $from to $to';
  }

  @override
  String get chatMessageWidgetBuiltinSearch => 'Search';

  @override
  String chatMessageWidgetToolResult(String name) {
    return 'Result: $name';
  }

  @override
  String chatMessageWidgetToolCall(String name) {
    return 'Call: $name';
  }

  @override
  String get chatMessageWidgetNoResultYet => 'Waiting';

  @override
  String get chatMessageWidgetLoadResultFailed =>
      'Could not load the tool result.';

  @override
  String get chatMessageWidgetArguments => 'Args';

  @override
  String get chatMessageWidgetResult => 'Result';

  @override
  String get chatMessageWidgetDiff => 'Changes';

  @override
  String chatMessageWidgetCitationsCount(int count) {
    return '$count citations';
  }

  @override
  String get chatMessageWidgetDeepThinking => 'Deep thinking';

  @override
  String get processGroupWorking => 'Working...';

  @override
  String get processGroupWorked => 'Worked';

  @override
  String get chatMessageWidgetSelectAll => 'Select All';

  @override
  String get chatMessageWidgetCopy => 'Copy';

  @override
  String get messageMoreSheetSelectCopy => 'Select';

  @override
  String get messageMoreSheetRenderWebView => 'Web';

  @override
  String get messageMoreSheetShare => 'Share';

  @override
  String get messageMoreSheetCreateBranch => 'Branch';

  @override
  String get messageEditPageTitle => 'Edit';

  @override
  String get messageEditPageHint => 'Message';

  @override
  String get messageExportSheetDateTimeWithSecondsPattern =>
      'yyyy-MM-dd HH:mm:ss';

  @override
  String get backupPageExportToFile => 'Export';

  @override
  String get messageExportSheetMarkdown => 'Markdown';

  @override
  String get messageExportSheetSingleMarkdownSubtitle => 'Export Markdown';

  @override
  String get messageExportSheetPlainText => 'Text';

  @override
  String get messageExportSheetSingleTxtSubtitle => 'Export TXT';

  @override
  String get messageExportSheetExportImage => 'Image';

  @override
  String get messageExportSheetSingleExportImageSubtitle => 'Export Image';

  @override
  String get messageExportSheetShowThinkingAndToolCards => 'Show tools';

  @override
  String get messageExportSheetShowThinkingContent => 'Show thinking';

  @override
  String get messageExportThinkingContentLabel => 'Thinking content';

  @override
  String get messageExportSheetBatchMarkdownSubtitle => 'Batch Markdown';

  @override
  String get messageExportSheetBatchTxtSubtitle => 'Batch TXT';

  @override
  String get messageExportSheetBatchExportImageSubtitle => 'Batch Image';

  @override
  String messageExportSheetBatchConversationsTitle(int count) {
    return 'Export $count conversations';
  }

  @override
  String get messageExportSheetBatchConversationMarkdownSubtitle =>
      'Export each conversation as a Markdown file';

  @override
  String get messageExportSheetBatchConversationTxtSubtitle =>
      'Export each conversation as a TXT file';

  @override
  String get messageExportSheetBatchConversationImageSubtitle =>
      'Render each conversation as a PNG image';

  @override
  String get messageExportSheetChooseExportFolder => 'Choose export folder';

  @override
  String messageExportSheetExportedCount(int count) {
    return 'Exported $count files';
  }

  @override
  String get messageExportSheetSegmentedImage => 'Segmented image';

  @override
  String get messageExportSheetSegmentedImageSubtitle =>
      'Split long content into multiple images';

  @override
  String messageExportSheetImageDownscaled(String ratio) {
    return 'Image was downscaled to $ratio to fit the size limit.';
  }

  @override
  String get exportDisclaimerAiGenerated => 'AI Generated';

  @override
  String get messageExportSheetExporting => 'Exporting';

  @override
  String get messageEditDialogTitle => 'Edit Message';

  @override
  String get cameraPermissionDeniedMessage => 'No camera access';

  @override
  String incomingShareFilesFailed(int count) {
    return 'Could not import $count shared file(s).';
  }

  @override
  String get openSystemSettings => 'Settings';

  @override
  String get searchProviderBingLocalDescription => 'Bing search';

  @override
  String get searchProviderTavilyDescription => 'Tavily search';

  @override
  String get searchProviderExaDescription => 'Exa search';

  @override
  String get searchProviderZhipuDescription => 'Zhipu search';

  @override
  String get searchProviderSearXNGDescription => 'SearXNG search';

  @override
  String get searchProviderLinkUpDescription => 'LinkUp search';

  @override
  String get searchProviderBraveDescription => 'Brave search';

  @override
  String get searchProviderMetasoDescription => 'Metaso search';

  @override
  String get searchProviderOllamaDescription => 'Ollama search';

  @override
  String get searchProviderJinaDescription => 'Jina search';

  @override
  String get searchProviderBochaDescription => 'Bocha search';

  @override
  String get searchProviderPerplexityDescription => 'Perplexity search';

  @override
  String get searchProviderDuckDuckGoDescription => 'DuckDuckGo search';

  @override
  String get searchProviderTinyfishDescription =>
      'Search the live web with Tinyfish Search API.';

  @override
  String get searchProviderDoubaoDescription =>
      'Doubao web search API by Volcano Engine.';

  @override
  String get searchProviderStepFunDescription =>
      'StepFun web search via POST /v1/search.';

  @override
  String get searchProviderFirecrawlDescription =>
      'Firecrawl Search API v2. API key is optional. Scrape is not supported here.';

  @override
  String get searchServiceNameQuerit => 'Querit';

  @override
  String get searchProviderQueritDescription =>
      'Querit Search API for LLM applications. Returns real-time web results with site, time, country, and language filters.';

  @override
  String get searchServiceNameSerper => 'Serper';

  @override
  String get searchProviderSerperDescription =>
      'Serper Google Search API. Fast web results with optional country, language, time, and page filters.';

  @override
  String get searchServiceNameGrok => 'Grok';

  @override
  String get searchProviderGrokDescription =>
      'Grok search via xAI Responses API. Uses web and X search tools and returns cited sources.';

  @override
  String get searchServicesDialogCountryOptional => 'Country/region (optional)';

  @override
  String get searchServicesDialogLanguageOptional => 'Language (optional)';

  @override
  String get searchServicesDialogTimeFilterOptional => 'Time filter (optional)';

  @override
  String get searchServicesDialogPageOptional => 'Page (optional)';

  @override
  String get searchServicesDialogPageInvalid =>
      'Page must be a positive integer.';

  @override
  String get searchServicesDialogSitesIncludeOptional =>
      'Include sites (optional)';

  @override
  String get searchServicesDialogSitesExcludeOptional =>
      'Exclude sites (optional)';

  @override
  String get searchServicesDialogTimeRangeOptional => 'Time range (optional)';

  @override
  String get searchServicesDialogCountriesOptional => 'Countries (optional)';

  @override
  String get searchServicesDialogLanguagesOptional => 'Languages (optional)';

  @override
  String get searchServicesDialogSitesHint => 'example.com, docs.example.com';

  @override
  String get searchServicesDialogTimeRangeHint => 'd7';

  @override
  String get searchServicesDialogCountriesHint => 'united states, japan';

  @override
  String get searchServicesDialogLanguagesHint => 'english, japanese';

  @override
  String get searchServicesDialogCategoryOptional => 'Category (optional)';

  @override
  String get searchServicesDialogLocationOptional => 'Location (optional)';

  @override
  String get searchProviderArxivDescription =>
      'arXiv preprint repository for physics, math, computer science and more. No API key required.';

  @override
  String get searchProviderPubMedDescription =>
      'PubMed biomedical literature search with abstracts from the U.S. National Library of Medicine. No API key required (an optional key raises the rate limit).';

  @override
  String get searchProviderSemanticScholarDescription =>
      'Semantic Scholar academic search with citations and AI summaries. API key optional.';

  @override
  String get selectCopyPageCopiedAll => 'Copied';

  @override
  String get selectCopyPageCopyAll => 'All';

  @override
  String get selectCopyPageTitle => 'Select';

  @override
  String get messageWebViewRefreshTooltip => 'Refresh';

  @override
  String get messageWebViewForwardTooltip => 'Forward';

  @override
  String get messageWebViewOpenInBrowser => 'Open';

  @override
  String get messageWebViewConsoleLogs => 'Console';

  @override
  String get messageWebViewNoConsoleMessages => 'Empty';

  @override
  String get assistantEditPreviewTitle => 'Preview';

  @override
  String get imagePreviewSheetSaveSuccess => 'Saved';

  @override
  String imagePreviewSheetSaveFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get settingsPageShare => 'Share';

  @override
  String get imagePreviewSheetSaveImage => 'Save';

  @override
  String get languageDisplayTraditionalChinese => 'Traditional Chinese';

  @override
  String get languageDisplaySimplifiedChinese => 'Simplified Chinese';

  @override
  String get languageDisplayEnglish => 'English';

  @override
  String get languageDisplayJapanese => 'Japanese';

  @override
  String get languageDisplayKorean => 'Korean';

  @override
  String get languageDisplayFrench => 'French';

  @override
  String get languageDisplayGerman => 'German';

  @override
  String get languageDisplayItalian => 'Italian';

  @override
  String get languageDisplaySpanish => 'Spanish';

  @override
  String get languageSelectSheetClearButton => 'Clear';

  @override
  String get storageSpaceCategoryImages => 'Images';

  @override
  String get storageSpaceCategoryFiles => 'Files';

  @override
  String get storageSpaceCategoryChatData => 'Chat Data';

  @override
  String get storageSpaceCategoryAssistantData => 'Projects';

  @override
  String get storageSpaceCategoryCache => 'Cache';

  @override
  String get storageSpaceCategoryLogs => 'Logs';

  @override
  String get storageSpaceCategoryOther => 'Other';

  @override
  String get storageSpaceSubChatMessages => 'Messages';

  @override
  String get storageSpaceSubChatConversations => 'Conversations';

  @override
  String get storageSpaceSubChatToolEvents => 'Tools';

  @override
  String get storageSpaceSubAssistantAvatars => 'Avatars';

  @override
  String get storageSpaceSubAssistantImages => 'Images';

  @override
  String get storageSpaceSubCacheAvatars => 'Avatar cache';

  @override
  String get storageSpaceSubCacheOther => 'Other cache';

  @override
  String get storageSpaceSubCacheSystem => 'System cache';

  @override
  String get storageSpaceSubLogsFlutter => 'Flutter logs';

  @override
  String get storageSpaceSubLogsRequests => 'API logs';

  @override
  String get storageSpaceSubLogsOther => 'Other logs';

  @override
  String get storageSpaceClearConfirmTitle => 'Confirm';

  @override
  String storageSpaceClearConfirmMessage(String targetName) {
    return 'Clear $targetName?';
  }

  @override
  String get storageSpaceClearButton => 'Clear';

  @override
  String storageSpaceClearDone(String targetName) {
    return 'Cleared $targetName';
  }

  @override
  String storageSpaceClearFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get storageSpaceLoadFailed => 'Failed to load';

  @override
  String get storageSpacePageTitle => 'Storage';

  @override
  String get storageSpaceRefreshTooltip => 'Refresh';

  @override
  String get chatStoragePageTitle => 'Chat storage';

  @override
  String get chatStorageSqliteSection => 'SQLite database';

  @override
  String get chatStorageLegacySection => 'Legacy Hive files';

  @override
  String get chatStorageDatabaseSize => 'Database';

  @override
  String get chatStorageWalSize => 'WAL';

  @override
  String chatStorageConversationsCount(int count) {
    return '$count chats';
  }

  @override
  String chatStorageMessagesCount(int count) {
    return '$count messages';
  }

  @override
  String chatStoragePartsCount(int count) {
    return '$count tool parts';
  }

  @override
  String get chatStorageLegacyImportDisabled => 'Legacy import disabled';

  @override
  String get chatStorageImportLegacy => 'Import legacy Hive';

  @override
  String get chatStorageImportLegacyTitle => 'Import legacy chat files?';

  @override
  String get chatStorageImportLegacyBody =>
      'Adds missing conversations, messages, tool results, signatures, file records, and workspace bindings from the legacy Hive snapshot. Existing chats are not overwritten.';

  @override
  String get chatStorageImportLegacyWarning =>
      'Stop any active reply first. The Hive snapshot is kept; the legacy-import lock is removed only after validation succeeds.';

  @override
  String get chatStorageImportLegacyConfirm => 'Import';

  @override
  String get chatStorageImportStagePreparing => 'Preparing legacy data…';

  @override
  String get chatStorageImportStageReading => 'Reading legacy chat data…';

  @override
  String get chatStorageImportStageMerging => 'Merging into SQLite…';

  @override
  String get chatStorageImportStageVerifying => 'Verifying imported data…';

  @override
  String chatStorageImportLegacyDone(
    int conversations,
    int messages,
    int conflicts,
  ) {
    return 'Imported $conversations conversations and $messages messages. Kept existing data for $conflicts conflicts.';
  }

  @override
  String get chatStorageImportLegacyLockRemains =>
      'Import completed, but the legacy-import lock could not be removed. Retry the import to clear it.';

  @override
  String get chatStorageNoLegacyFiles => 'No legacy chat files remain.';

  @override
  String get chatStorageCleanupInterrupted =>
      'Legacy cleanup was interrupted; resume it after verifying the files.';

  @override
  String get chatStorageExportValid => 'A verified legacy export is available.';

  @override
  String get chatStorageExportLegacy => 'Export legacy files';

  @override
  String get chatStorageDeleteLegacy => 'Delete legacy files';

  @override
  String get chatStorageResumeCleanup => 'Resume interrupted cleanup';

  @override
  String get chatStorageMaintenanceSection => 'Maintenance';

  @override
  String get chatStorageOptimize => 'Optimize database';

  @override
  String get chatStorageOptimizeWarning =>
      'Stop any active reply first. Compacting the database can take a while and needs free disk space.';

  @override
  String chatStorageExportSuccess(String path) {
    return 'Exported to $path';
  }

  @override
  String get chatStorageExportRequired =>
      'Export the legacy files before deleting them.';

  @override
  String get chatStorageDeleteWarning =>
      'This permanently deletes the legacy Hive chat files. The SQLite database is not affected.';

  @override
  String get chatStorageDeleteConfirm => 'Delete legacy files';

  @override
  String chatStorageCleanupCompleted(String date) {
    return 'Legacy cleanup completed at $date.';
  }

  @override
  String chatStorageBlocked(String reason) {
    return 'Cleanup unavailable: $reason';
  }

  @override
  String get chatStorageDiscardNeverMigratedWarning =>
      'These files were never imported into SQLite. After export they can be discarded explicitly.';

  @override
  String get chatStorageCleanupDone => 'Legacy files deleted.';

  @override
  String get chatStorageResetMarker => 'Forget completed cleanup record';

  @override
  String get chatStorageResetMarkerWarning =>
      'New legacy files appeared after cleanup. Forget the completed record so they can be exported and deleted again? No chat data is deleted by this step.';

  @override
  String get chatStorageOptimizeDone => 'Database optimized.';

  @override
  String get chatStorageStartupBackingUp => 'Backing up legacy chat data…';

  @override
  String get chatStorageMigrationNotificationTitle => 'Updating chat storage';

  @override
  String get chatStorageMigrationNotificationText =>
      'OmniChat is migrating your chat history. You can switch away while it finishes.';

  @override
  String get chatMigrationBackupTitle =>
      'Back up chat history before upgrading?';

  @override
  String get chatMigrationBackupBody =>
      'OmniChat will move your chat history to a new local database. This is a one-time upgrade.';

  @override
  String get chatMigrationBackupRecommended =>
      'We recommend saving a backup first. The archive contains the legacy chat files and a readable chats.json.';

  @override
  String get chatMigrationBackupNow => 'Back up now';

  @override
  String get chatMigrationBackupSkip => 'Skip without backup';

  @override
  String get chatMigrationBackupFolderTitle => 'Choose a backup folder';

  @override
  String get chatStorageStartupTitle => 'Preparing chat storage';

  @override
  String get chatStorageStartupSubtitle =>
      'Your chat history stays on this device.';

  @override
  String get chatStorageRecoveryTitle => 'Chat storage needs attention';

  @override
  String get chatStorageRecoveryBody =>
      'A previously installed chat database is missing. Choose how to recover your chat history.';

  @override
  String get chatStorageRecoveryFailedBody =>
      'Recovery did not finish. You can retry or choose a different option below.';

  @override
  String get chatStorageRecoveryRestore => 'Restore from backup';

  @override
  String get chatStorageRecoveryRestoreHint =>
      'Only chat history and attachments will be restored. Your current settings and API keys are left untouched, so no backup password is required.';

  @override
  String get chatStorageRecoveryRebuild => 'Rebuild from legacy Hive';

  @override
  String get chatStorageRecoveryRebuildHint =>
      'Recreate SQLite from the untouched Hive files. A backup is recommended first.';

  @override
  String get chatStorageRecoveryReset => 'Reset chat storage';

  @override
  String get chatStorageRecoveryResetHint =>
      'Create an empty database. Hive files are kept but will not be imported automatically.';

  @override
  String get chatStorageRecoveryRestoring => 'Restoring backup…';

  @override
  String get chatStorageRecoveryRebuilding => 'Rebuilding from legacy Hive…';

  @override
  String get chatStorageRecoveryResetting => 'Resetting chat storage…';

  @override
  String get chatStorageRecoveryConfirmRestoreTitle => 'Restore this backup?';

  @override
  String get chatStorageRecoveryConfirmRestoreBody =>
      'The current SQLite chat rows will be replaced. The backup file is not modified. Provider settings are kept as-is; use Settings → Backup & Restore for a full restore.';

  @override
  String get chatStorageRecoveryConfirmRebuildTitle =>
      'Rebuild from legacy Hive?';

  @override
  String get chatStorageRecoveryConfirmRebuildBody =>
      'SQLite will be recreated from the legacy Hive files. Hive files are not modified. Make a backup first if possible.';

  @override
  String get chatStorageRecoveryConfirmResetTitle => 'Reset chat storage?';

  @override
  String get chatStorageRecoveryConfirmResetBody =>
      'The SQLite chat database will be deleted and recreated empty. Legacy Hive files are kept, but they will not be imported automatically.';

  @override
  String get chatStorageRecoveryCancel => 'Cancel';

  @override
  String get chatStorageRecoveryErrorTitle => 'Recovery failed';

  @override
  String get chatStorageRecoveryRestoreDone =>
      'Chat history restored. Settings and API keys were not changed.';

  @override
  String get chatStorageRecoveryRebuildDone =>
      'Chat storage rebuilt from legacy Hive.';

  @override
  String get chatStorageRecoveryResetDone => 'Chat storage reset.';

  @override
  String get chatStorageStartupChecking => 'Checking the chat database…';

  @override
  String get chatStorageStartupOpeningHive => 'Opening legacy chat data…';

  @override
  String get chatStorageStartupImportingMessages =>
      'Migrating conversations and messages…';

  @override
  String get chatStorageStartupImportingToolEvents => 'Migrating tool results…';

  @override
  String get chatStorageStartupImportingWorkspaces =>
      'Migrating workspace settings…';

  @override
  String get chatStorageStartupValidating => 'Validating the migrated data…';

  @override
  String get chatStorageStartupOpening => 'Opening chat storage…';

  @override
  String chatStorageStartupCounts(int conversations, int messages) {
    return '$conversations chats · $messages messages';
  }

  @override
  String chatStorageStartupQuarantine(int count) {
    return '$count items need review';
  }

  @override
  String get chatStorageStartupInitialHint =>
      'Large histories may take a moment. Keep OmniChat open until this finishes.';

  @override
  String get chatStorageStartupFailedTitle => 'Chat storage did not start';

  @override
  String get chatStorageStartupFailedBody =>
      'Nothing was deleted. Retry, or copy the diagnostics for troubleshooting.';

  @override
  String get chatStorageStartupRetry => 'Retry';

  @override
  String get chatStorageStartupCopyDiagnostics => 'Copy diagnostics';

  @override
  String get chatStorageStartupDiagnosticsCopied => 'Diagnostics copied.';

  @override
  String get storageSpaceTotalLabel => 'Total';

  @override
  String storageSpaceClearableLabel(String size) {
    return 'Clearable: $size';
  }

  @override
  String storageSpaceClearableHint(String size) {
    return 'Clearable: $size';
  }

  @override
  String storageSpaceFilesCount(int count) {
    return '$count files';
  }

  @override
  String get storageSpaceSafeToClearHint => 'Safe';

  @override
  String get storageSpaceNotSafeToClearHint => 'Caution';

  @override
  String get storageSpaceClearAvatarCacheButton => 'Clear avatars';

  @override
  String get storageSpaceClearCacheButton => 'Clear cache';

  @override
  String get storageSpaceClearLogsButton => 'Clear logs';

  @override
  String get storageSpaceBreakdownTitle => 'Breakdown';

  @override
  String get storageSpaceDeleteConfirmTitle => 'Delete';

  @override
  String storageSpaceDeleteUploadsConfirmMessage(int count) {
    return 'Delete $count items?';
  }

  @override
  String storageSpaceDeletedUploadsDone(int count) {
    return 'Deleted $count items';
  }

  @override
  String get storageSpaceNoUploads => 'No uploads';

  @override
  String get storageSpaceClearSelection => 'Clear';

  @override
  String get storageSpaceSelectAll => 'All';

  @override
  String storageSpaceSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String storageSpaceUploadsCount(int count) {
    return '$count items';
  }

  @override
  String get displaySettingsPageThemeSettingsTitle => 'Theme';

  @override
  String get displaySettingsPageLanguageTitle => 'Language';

  @override
  String get displaySettingsPageLanguageChineseLabel => 'Chinese';

  @override
  String get displaySettingsPageLanguageEnglishLabel => 'English';

  @override
  String get displaySettingsPageChatItemDisplayTitle => 'Chat View';

  @override
  String get displaySettingsPageRenderingSettingsTitle => 'Rendering';

  @override
  String get displaySettingsPageBehaviorStartupTitle => 'Behavior';

  @override
  String get displaySettingsPageHapticsSettingsTitle => 'Haptics';

  @override
  String get displaySettingsPageAndroidBackgroundChatTitle => 'Background';

  @override
  String get androidBackgroundStatusOff => 'Off';

  @override
  String get androidBackgroundStatusOn => 'On';

  @override
  String get androidBackgroundStatusOther => 'Notify';

  @override
  String get displaySettingsPageChatMessageBackgroundTitle => 'Background';

  @override
  String get displaySettingsPageChatMessageBackgroundFrosted => 'Frosted';

  @override
  String get displaySettingsPageChatMessageBackgroundSolid => 'Solid';

  @override
  String get displaySettingsPageChatMessageBackgroundDefault => 'Default';

  @override
  String get displaySettingsPageAppFontTitle => 'App Font';

  @override
  String get displaySettingsPageFontLocalFileLabel => 'Local';

  @override
  String get desktopFontFamilySystemDefault => 'Default';

  @override
  String get displaySettingsPageCodeFontTitle => 'Code Font';

  @override
  String get desktopFontFamilyMonospaceDefault => 'Mono';

  @override
  String get displaySettingsPageChatFontSizeTitle => 'Font Size';

  @override
  String get displaySettingsPageAutoScrollIdleTitle => 'Auto Scroll';

  @override
  String get displaySettingsPageAutoScrollDisabledLabel => 'Off';

  @override
  String get displaySettingsPageChatBackgroundMaskTitle => 'Mask';

  @override
  String get fontPickerChooseLocalFile => 'Local';

  @override
  String get fontPickerGetFromGoogleFonts => 'Google';

  @override
  String get displaySettingsPageFontResetLabel => 'Reset';

  @override
  String get androidBackgroundOptionOn => 'On';

  @override
  String get androidBackgroundOptionOnNotify => 'Notify';

  @override
  String get androidBackgroundOptionOff => 'Off';

  @override
  String get displaySettingsPageChatFontSampleText => 'Sample';

  @override
  String get displaySettingsPageAutoScrollEnableTitle => 'Auto Scroll';

  @override
  String get displaySettingsPageAutoScrollIdleSubtitle => 'Delay';

  @override
  String get displaySettingsPageShowUserAvatarTitle => 'User Avatar';

  @override
  String get displaySettingsPageShowUserNameTimestampTitle => 'User Name';

  @override
  String get displaySettingsPageShowUserMessageActionsTitle => 'Actions';

  @override
  String get displaySettingsPageChatModelIconTitle => 'Model Icon';

  @override
  String get displaySettingsPageShowModelNameTimestampTitle => 'Model Name';

  @override
  String get displaySettingsPageShowTokenStatsTitle => 'Stats';

  @override
  String get displaySettingsPageEnableDollarLatexTitle => 'Latex';

  @override
  String get displaySettingsPageEnableMathTitle => 'Math';

  @override
  String get displaySettingsPageEnableUserMarkdownTitle => 'Markdown';

  @override
  String get displaySettingsPageEnableReasoningMarkdownTitle => 'Reasoning';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockTitle => 'Collapse Code';

  @override
  String get displaySettingsPageLongImageTilingTitle =>
      'Tiled Long-Image Export';

  @override
  String get displaySettingsPageMobileCodeBlockWrapTitle => 'Wrap';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesTitle => 'Lines';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesUnit => 'lines';

  @override
  String get displaySettingsPageShowThinkingCardsTitle => 'Show Thinking Cards';

  @override
  String get displaySettingsPageShowThinkingCardsSubtitle =>
      'When off, thinking-process cards are hidden in chat.';

  @override
  String get displaySettingsPageShowToolCardsTitle => 'Show Tool Cards';

  @override
  String get displaySettingsPageShowToolCardsSubtitle =>
      'When off, tool-use cards are hidden in chat.';

  @override
  String get displaySettingsPageAutoCollapseThinkingTitle =>
      'Collapse Thinking';

  @override
  String get displaySettingsPageReplayToolResultsTitle => 'Replay Tool Results';

  @override
  String get displaySettingsPageSendToolImagesTitle => 'Send Tool Images';

  @override
  String get displaySettingsPageAnswerReviewTitle => 'Self-Review';

  @override
  String get displaySettingsPageAnswerReviewDescription =>
      'Self-review and revise before the final answer is sent';

  @override
  String get displaySettingsPageAnswerReviewOptionOff => 'Off';

  @override
  String get displaySettingsPageAnswerReviewOptionSmart => 'Smart';

  @override
  String get displaySettingsPageAnswerReviewOptionAlways => 'Always';

  @override
  String get displaySettingsPageAnswerReviewSmartHint =>
      'Only when tool results, long answers, code, numbers, or URLs are present';

  @override
  String get displaySettingsPageAnswerReviewCostHint =>
      'Self-review adds one model request and may increase latency and token cost';

  @override
  String get chatAnswerReviewInProgress => 'Self-reviewing answer…';

  @override
  String get chatAnswerReviewRevising => 'Revising answer…';

  @override
  String get chatAnswerReviewFailedOpen =>
      'Self-review unavailable; original answer kept';

  @override
  String get chatAnswerReviewCardTitle => 'Self-Review';

  @override
  String get chatAnswerReviewStatusReviewing => 'Self-reviewing';

  @override
  String get chatAnswerReviewStatusPassed => 'Passed';

  @override
  String get chatAnswerReviewStatusRevising => 'Revising';

  @override
  String get chatAnswerReviewStatusRevised => 'Revised';

  @override
  String get chatAnswerReviewStatusFailedOpen => 'Self-review unavailable';

  @override
  String get chatAnswerReviewStatusRevisionFailed => 'Revision failed';

  @override
  String get chatAnswerReviewStatusCancelled => 'Cancelled';

  @override
  String get chatAnswerReviewStatusInterrupted => 'Interrupted';

  @override
  String chatAnswerReviewIssueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count issues',
      one: '1 issue',
    );
    return '$_temp0';
  }

  @override
  String get chatAnswerReviewDraftTitle => 'Draft';

  @override
  String chatAnswerReviewDraftChars(int count) {
    return '$count chars';
  }

  @override
  String get chatAnswerReviewDraftTruncated =>
      'Draft was too long and is truncated.';

  @override
  String get chatAnswerReviewShowDraft => 'Show full draft';

  @override
  String get chatAnswerReviewHideDraft => 'Collapse draft';

  @override
  String get chatAnswerReviewIssuesTitle => 'Self-review findings';

  @override
  String get chatAnswerReviewNoIssues => 'No blocking issues found.';

  @override
  String get chatAnswerReviewSeverityBlocker => 'Blocker';

  @override
  String get chatAnswerReviewSeverityMajor => 'Major';

  @override
  String get chatAnswerReviewSeverityMinor => 'Minor';

  @override
  String get chatAnswerReviewLocation => 'Location';

  @override
  String get chatAnswerReviewProblem => 'Problem';

  @override
  String get chatAnswerReviewFix => 'Suggested fix';

  @override
  String get chatAnswerReviewDiffTitle => 'Revision diff';

  @override
  String chatAnswerReviewDiffSummary(int added, int removed) {
    return '+$added / −$removed';
  }

  @override
  String get chatAnswerReviewDiffNone =>
      'The revised answer is identical to the draft.';

  @override
  String get chatAnswerReviewShowDiff => 'Show diff';

  @override
  String get chatAnswerReviewHideDiff => 'Hide diff';

  @override
  String chatAnswerReviewReviewTime(int ms) {
    return 'Self-review $ms ms';
  }

  @override
  String chatAnswerReviewRevisionTime(int ms) {
    return 'Revision $ms ms';
  }

  @override
  String chatAnswerReviewTokens(int tokens) {
    return '$tokens tokens';
  }

  @override
  String get chatAnswerReviewFailTimeout => 'Timed out';

  @override
  String get chatAnswerReviewFailError => 'Request failed';

  @override
  String get chatAnswerReviewFailEmpty => 'Empty response';

  @override
  String get chatAnswerReviewFailMalformed =>
      'Could not parse the self-review verdict';

  @override
  String get chatAnswerReviewFailRevisionFailed =>
      'The revision failed; original answer kept';

  @override
  String get chatAnswerReviewFailRevisionToolCall =>
      'The revision emitted an unparseable tool call; original answer kept';

  @override
  String get chatAnswerReviewFailRevisionPaused =>
      'The revision needs tool approval; original answer kept';

  @override
  String get chatAnswerReviewFailRevisionPatchFailed =>
      'Could not apply localized edits cleanly; original answer kept';

  @override
  String get chatAnswerReviewFailCancelled => 'Cancelled by you';

  @override
  String get chatAnswerReviewFailInterrupted => 'Interrupted before completion';

  @override
  String get chatAnswerReviewReviewingHint => 'Reviewing the draft answer.';

  @override
  String chatAnswerReviewGroupSummary(String status, int count) {
    return '$status · $count issues';
  }

  @override
  String get displaySettingsPageShowUpdatesTitle => 'Updates';

  @override
  String get displaySettingsPageMessageNavButtonsTitle => 'Nav';

  @override
  String get displaySettingsPageShowChatListDateTitle => 'Dates';

  @override
  String get displaySettingsPageKeepSidebarOpenOnAssistantTapTitle =>
      'Pin Sidebar';

  @override
  String get displaySettingsPageKeepSidebarOpenOnTopicTapTitle => 'Pin Topics';

  @override
  String get displaySettingsPageKeepAssistantListExpandedOnSidebarCloseTitle =>
      'Expand';

  @override
  String get displaySettingsPageNewChatOnAssistantSwitchTitle =>
      'Auto New Chat';

  @override
  String get displaySettingsPageNewChatAfterDeleteTitle => 'Auto New Chat';

  @override
  String get displaySettingsPageNewChatOnLaunchTitle => 'New Chat on Launch';

  @override
  String get displaySettingsPageHapticsGlobalTitle => 'Haptics';

  @override
  String get displaySettingsPageHapticsIosSwitchTitle => 'Haptics';

  @override
  String get displaySettingsPageHapticsOnSidebarTitle => 'Sidebar';

  @override
  String get displaySettingsPageHapticsOnListItemTapTitle => 'List';

  @override
  String get displaySettingsPageHapticsOnCardTapTitle => 'Card';

  @override
  String get displaySettingsPageHapticsOnGenerateTitle => 'Generate';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationTitle =>
      'Keep screen on during generation';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationSubtitle =>
      'Prevent the lock screen from interrupting long mobile replies.';

  @override
  String get displaySettingsPageLongPasteAsFileTitle =>
      'Paste long text as file';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdTitle =>
      'Conversion threshold';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdUnit => 'characters';

  @override
  String get assistantSettingsPageTitle => 'Projects';

  @override
  String get assistantSettingsCopyButton => 'Copy';

  @override
  String get assistantSettingsDeleteButton => 'Delete';

  @override
  String get ttsServicesPageBackButton => 'Back';

  @override
  String get ttsServicesPageTitle => 'TTS';

  @override
  String get ttsServicesPageSettingsTooltip => 'Settings';

  @override
  String get ttsSettingsPageTitle => 'Voice Settings';

  @override
  String get ttsSettingsPlaybackSection => 'Playback';

  @override
  String get ttsSettingsAutoPlayTitle => 'Auto-play assistant replies';

  @override
  String get ttsSettingsAutoPlayDescription =>
      'Automatically speak when AI finishes responding';

  @override
  String get ttsSettingsTextSelectionSection => 'Content Filter';

  @override
  String get ttsSettingsTextSelectionTitle => 'Speech Content';

  @override
  String get ttsSettingsTextSelectionFullText => 'Full text';

  @override
  String get ttsSettingsTextSelectionOutsideParentheses =>
      'Text outside brackets';

  @override
  String get ttsFloatingPlayerLabel => 'TTS player';

  @override
  String get ttsFloatingPauseTooltip => 'Pause';

  @override
  String get ttsFloatingResumeTooltip => 'Resume';

  @override
  String get ttsFloatingReplayTooltip => 'Replay';

  @override
  String get ttsFloatingRewind15Tooltip => 'Back 15 seconds';

  @override
  String get ttsFloatingForward15Tooltip => 'Forward 15 seconds';

  @override
  String get ttsFloatingSpeedTooltip => 'Playback speed';

  @override
  String get ttsFloatingCloseTooltip => 'Close player';

  @override
  String get ttsFloatingExpandTooltip => 'Expand playback controls';

  @override
  String get ttsFloatingCollapseTooltip => 'Collapse playback controls';

  @override
  String get ttsServicesFieldLanguageTypeLabel => 'Language Type';

  @override
  String get ttsServicesFieldLanguageLabel => 'Language';

  @override
  String get ttsServicesPageAddTooltip => 'Add';

  @override
  String get ttsServicesPageSystemTtsTitle => 'System';

  @override
  String get ttsServicesPageSystemTtsAvailableSubtitle => 'Available';

  @override
  String ttsServicesPageSystemTtsUnavailableSubtitle(String error) {
    return 'Error: $error';
  }

  @override
  String get ttsServicesPageSystemTtsUnavailableNotInitialized => 'Not init';

  @override
  String get ttsServicesPageTestSpeechText => 'Test';

  @override
  String get ttsServicesPageSystemTtsSettingsTitle => 'Settings';

  @override
  String get ttsServicesPageEngineLabel => 'Engine';

  @override
  String get ttsServicesPageAutoLabel => 'Auto';

  @override
  String get ttsServicesPageLanguageLabel => 'Lang';

  @override
  String get ttsServicesPageSpeechRateLabel => 'Rate';

  @override
  String get ttsServicesPagePitchLabel => 'Pitch';

  @override
  String get ttsServicesPageDoneButton => 'Done';

  @override
  String get ttsServicesPageSettingsSavedMessage => 'Saved';

  @override
  String get ttsServicesViewDetailsButton => 'Details';

  @override
  String get ttsServicesDialogErrorTitle => 'Error';

  @override
  String get ttsServicesCloseButton => 'Close';

  @override
  String get ttsServicesDialogAddTitle => 'Add';

  @override
  String get ttsServicesDialogEditTitle => 'Edit';

  @override
  String get ttsServicesDialogProviderType => 'Type';

  @override
  String get ttsServicesFieldNameLabel => 'Name';

  @override
  String get ttsServicesFieldApiKeyLabel => 'Key';

  @override
  String get ttsServicesFieldBaseUrlLabel => 'URL';

  @override
  String get ttsServicesFieldModelLabel => 'Model';

  @override
  String get ttsServicesFieldEmotionLabel => 'Emotion';

  @override
  String get ttsServicesFieldSpeedLabel => 'Speed';

  @override
  String get ttsServicesFieldVoiceLabel => 'Voice';

  @override
  String get ttsServicesDeepSeekHint =>
      'DeepSeek TTS uses /v1/tools/tts and returns 24 kHz PCM. Voices: stella (female) or tide (male).';

  @override
  String get ttsServicesVolcengineHint =>
      'Doubao 3.0 and 2.0 use different hosts and voices. Change the base URL only when using a proxy.';

  @override
  String get ttsServicesInvalidConfig =>
      'Check the API key, base URL and voice, then try again.';

  @override
  String get ttsServicesFieldVoiceIdLabel => 'ID';

  @override
  String get sttServicesPageBackButton => 'Back';

  @override
  String get sttServicesPageTitle => 'Speech Recognition';

  @override
  String get sttServicesDialogAddTitle => 'Add Speech Recognition Service';

  @override
  String get sttServicesDialogEditTitle => 'Edit Speech Recognition Service';

  @override
  String get sttServicesDialogCancelButton => 'Cancel';

  @override
  String get sttServicesDialogAddButton => 'Add';

  @override
  String get sttServicesDialogSaveButton => 'Save';

  @override
  String get sttServicesDialogProviderType => 'Service Type';

  @override
  String get sttServicesFieldNameLabel => 'Name';

  @override
  String get sttServicesFieldApiKeyLabel => 'API Key';

  @override
  String get sttServicesFieldBaseUrlLabel => 'Base URL';

  @override
  String get sttServicesFieldModelLabel => 'Model';

  @override
  String get sttServicesPageSystemSttTitle => 'System STT';

  @override
  String get sttServicesPageSystemSttConfigureTooltip => 'Configure';

  @override
  String get sttServicesPageNoNetworkServices =>
      'Third-party speech recognition is not available yet';

  @override
  String get sttServicesPageNotImplementedBadge =>
      'Transcription not yet supported';

  @override
  String get sttServicesPageAddServiceTooltip => 'Add service';

  @override
  String get sttServicesFieldLanguageLabel => 'Language';

  @override
  String get sttServicesFieldLanguageHint => 'e.g. zh-TW, en, or auto';

  @override
  String get sttServicesFieldWorkspaceIdLabel => 'Workspace ID';

  @override
  String get sttServicesFieldRegionLabel => 'Region';

  @override
  String get sttServicesFieldEndpointAuto => 'Automatic';

  @override
  String get sttServicesEndpointInvalid => 'Enter a valid http(s) URL.';

  @override
  String get sttServicesModeLabel => 'Recognition mode';

  @override
  String get sttServicesModeRealtime => 'Real-time';

  @override
  String get sttServicesModeRecorded => 'Recorded audio';

  @override
  String get sttServicesWorkspaceIdHint => 'e.g. token-plan';

  @override
  String get sttServicesWorkspaceIdInvalid =>
      'Enter a workspace ID, not a URL.';

  @override
  String get sttServicesQwenTokenPlanHint =>
      'For Token Plan, choose Recorded audio, enter token-plan as the Workspace ID, and select the region for your key.';

  @override
  String get sttServicesDeepSeekHint =>
      'DeepSeek ASR uploads one WAV of up to 120 seconds to /v1/tools/asr. Model and language are detected automatically.';

  @override
  String get sttServicesRealtimeUnsupported =>
      'Real-time transcription is not supported yet.';

  @override
  String get sttServicesTranscribing => 'Transcribing…';

  @override
  String sttServicesTranscriptionFailed(String error) {
    return 'Transcription failed: $error';
  }

  @override
  String get sttServicesNoSpeechDetected => 'No speech was detected.';

  @override
  String get sttServicesMicrophonePermissionDenied =>
      'Microphone permission was not granted.';

  @override
  String get sttSystemProviderName => 'System STT';

  @override
  String get sttLanguageSettingsTitle => 'Speech Recognition Language';

  @override
  String get sttLanguageAuto => 'Auto (follow app language)';

  @override
  String get sttLanguageNoLocalesMessage =>
      'Could not fetch the system language list; using Auto';

  @override
  String get backupPageImportFromCherryStudio => 'Cherry';

  @override
  String get backupPageCancel => 'Cancel';

  @override
  String get backupPageOK => 'OK';

  @override
  String get backupPageSelectImportMode => 'Mode';

  @override
  String get backupPageOverwriteMode => 'Overwrite';

  @override
  String get backupPageOverwriteModeDescription => 'Clear local';

  @override
  String get backupPageMergeMode => 'Merge';

  @override
  String get backupPageMergeModeDescription => 'Smart merge';

  @override
  String get backupPageExporting => 'Exporting';

  @override
  String get backupPageTitle => 'Backup';

  @override
  String get backupPageBackupManagement => 'Manage';

  @override
  String get backupPageChatsLabel => 'Chats';

  @override
  String get backupPageFilesLabel => 'Files';

  @override
  String get backupPageEncryptSettingsLabel => 'Encrypt backup settings';

  @override
  String get backupPageEncryptSettingsHint =>
      'Encrypts only the settings file in a backup (API keys, credentials). Chats and attachments are not encrypted; a password is required for every backup.';

  @override
  String get backupPageWebDavBackup => 'WebDAV';

  @override
  String get backupPageWebDavServerSettings => 'Settings';

  @override
  String get backupPageTestConnection => 'Test';

  @override
  String get backupPageTestDone => 'Done';

  @override
  String get backupPageRestore => 'Restore';

  @override
  String get backupPageRestartRequired => 'Restart';

  @override
  String get backupPageRestartContent => 'Restart app';

  @override
  String get backupPageBackupNow => 'Backup';

  @override
  String get backupPageEncryptionTitle => 'Backup encryption';

  @override
  String get backupPageEncryptionPassword => 'Password';

  @override
  String get backupPageEncryptionPasswordHint =>
      'Optional: encrypt the settings in this backup with AES-GCM';

  @override
  String get backupPageEncryptionConfirm => 'Confirm password';

  @override
  String get backupPageEncryptionMismatch => 'Passwords do not match';

  @override
  String get backupPageEncryptionTooShort =>
      'Password must be at least 8 characters';

  @override
  String get backupPageEncryptionWrongPassword =>
      'Wrong password or corrupted backup';

  @override
  String get backupPageEncryptionRequiredTitle => 'Encrypted backup';

  @override
  String get backupPageEncryptionRequiredHint =>
      'Enter the backup password to restore';

  @override
  String get backupPageEncryptionInvalidBackup =>
      'This backup\'s encrypted settings are damaged or unsupported';

  @override
  String get backupPageBackupUploadedEncrypted =>
      'Backup uploaded (settings encrypted)';

  @override
  String get backupPageBackupUploadedPlain =>
      'Backup uploaded (settings NOT encrypted)';

  @override
  String backupPageBackupUploadedToPathEncrypted(String path) {
    return 'Backup uploaded to $path (settings encrypted)';
  }

  @override
  String backupPageBackupUploadedToPathPlain(String path) {
    return 'Backup uploaded to $path (settings NOT encrypted)';
  }

  @override
  String backupPageBackupFailed(String detail) {
    return 'Backup failed: $detail';
  }

  @override
  String get backupPageExportSavedEncrypted =>
      'File saved (settings encrypted)';

  @override
  String get backupPageExportSavedPlain =>
      'File saved (settings NOT encrypted)';

  @override
  String backupPageExportSaveFailed(String detail) {
    return 'Failed to save file: $detail';
  }

  @override
  String get backupPageEncryptionPasswordRequired =>
      'Enter the backup password';

  @override
  String get backupPageSettingsNotApplied =>
      'Chat data was restored, but settings were not applied.';

  @override
  String get backupPageLocalBackup => 'Local';

  @override
  String get backupPageImportBackupFile => 'File';

  @override
  String get backupPageImportFromChatbox => 'Chatbox';

  @override
  String get backupPageRemoteBackups => 'Remote';

  @override
  String get backupPageNoBackups => 'Empty';

  @override
  String get backupPageSave => 'Save';

  @override
  String get backupPageWebDavServerUrl => 'URL';

  @override
  String get backupPagePassword => 'Pass';

  @override
  String get backupPagePath => 'Path';

  @override
  String instructionInjectionImportSuccess(int count) {
    return 'Imported $count';
  }

  @override
  String get instructionInjectionBackTooltip => 'Back';

  @override
  String get instructionInjectionImportTooltip => 'Import';

  @override
  String get instructionInjectionAddTooltip => 'Add';

  @override
  String get instructionInjectionAddTitle => 'Add';

  @override
  String get networkProxyEnableLabel => 'Enabled';

  @override
  String get networkProxyType => 'Type';

  @override
  String get networkProxyServerHost => 'Host';

  @override
  String get networkProxyPort => 'Port';

  @override
  String get networkProxyUsername => 'User';

  @override
  String get networkProxyOptionalHint => 'Optional';

  @override
  String get networkProxyPassword => 'Pass';

  @override
  String get networkProxyPriorityNote => 'Priority note';

  @override
  String get networkProxyTestHeader => 'Test';

  @override
  String get networkProxyTestUrlHint => 'URL';

  @override
  String get networkProxyTesting => 'Testing';

  @override
  String get networkProxyTestButton => 'Test';

  @override
  String get networkProxyTestSuccess => 'OK';

  @override
  String networkProxyTestFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get networkProxyNoUrl => 'No URL';

  @override
  String get networkProxyTypeHttps => 'HTTPS';

  @override
  String get networkProxyTypeSocks5 => 'SOCKS5';

  @override
  String get networkProxyTypeHttp => 'HTTP';

  @override
  String get assistantEditRegexDescription => 'Regex rules';

  @override
  String get assistantEditAddRegexButton => 'Add Regex';

  @override
  String get assistantRegexUntitled => 'Untitled';

  @override
  String get assistantRegexDeleteButton => 'Delete';

  @override
  String get assistantRegexScopeUser => 'User';

  @override
  String get assistantRegexScopeAssistant => 'AI';

  @override
  String get assistantRegexScopeVisualOnly => 'Visual';

  @override
  String get assistantRegexValidationError => 'Error';

  @override
  String get assistantRegexInvalidPattern => 'Invalid';

  @override
  String get assistantRegexAddTitle => 'Add';

  @override
  String get assistantRegexEditTitle => 'Edit';

  @override
  String get assistantRegexAddAction => 'Add';

  @override
  String get assistantRegexSaveAction => 'Save';

  @override
  String get assistantRegexNameLabel => 'Name';

  @override
  String get assistantRegexPatternLabel => 'Regex';

  @override
  String get assistantRegexReplacementLabel => 'Replacement';

  @override
  String get assistantRegexScopeLabel => 'Scope';

  @override
  String get assistantRegexCancelButton => 'Cancel';

  @override
  String get themeSettingsPageDynamicColorSection => 'Dynamic';

  @override
  String get themeSettingsPageUseDynamicColorTitle => 'Enabled';

  @override
  String get themeSettingsPageUseDynamicColorSubtitle => 'System color';

  @override
  String get themeSettingsPageUsePureBackgroundTitle => 'Pure';

  @override
  String get themeSettingsPageUsePureBackgroundSubtitle => 'Solid';

  @override
  String get fontPickerFilterHint => 'Filter';

  @override
  String get logViewerTitle => 'Logs';

  @override
  String get logViewerEmpty => 'Empty';

  @override
  String get logViewerCurrentLog => 'Current';

  @override
  String get logViewerExport => 'Export';

  @override
  String get chatHistoryPageTitle => 'History';

  @override
  String get chatHistoryPageSearchTooltip => 'Search';

  @override
  String get chatHistoryPageDeleteAllTooltip => 'Delete All';

  @override
  String get chatHistoryPageDeleteAllDialogTitle => 'Clear';

  @override
  String get chatHistoryPageDeleteAllDialogContent => 'Delete all?';

  @override
  String get chatHistoryPageCancel => 'Cancel';

  @override
  String get chatHistoryPageDelete => 'Delete';

  @override
  String get chatHistoryPageDeletedAllSnackbar => 'Cleared';

  @override
  String get chatHistoryPageSearchHint => 'Search';

  @override
  String get chatHistoryPageNoConversations => 'Empty';

  @override
  String get chatHistoryPagePinnedSection => 'Pinned';

  @override
  String get chatHistoryPagePinned => 'Pinned';

  @override
  String get chatHistoryPagePin => 'Pin';

  @override
  String get assistantTagsCreateDialogTitle => 'Create';

  @override
  String get assistantTagsNameHint => 'Name';

  @override
  String get assistantTagsCreateDialogCancel => 'Cancel';

  @override
  String get assistantTagsCreateDialogOk => 'OK';

  @override
  String get assistantTagsRenameDialogTitle => 'Rename';

  @override
  String get assistantTagsRenameDialogOk => 'OK';

  @override
  String get assistantTagsDeleteConfirmTitle => 'Delete';

  @override
  String get assistantTagsDeleteConfirmContent => 'Delete?';

  @override
  String get assistantTagsDeleteConfirmCancel => 'Cancel';

  @override
  String get assistantTagsDeleteConfirmOk => 'OK';

  @override
  String get assistantTagsManageTitle => 'Tags';

  @override
  String get sideDrawerChooseAssistantTitle => 'Choose';

  @override
  String get searchServicesPageAtLeastOneServiceRequired => 'Service required';

  @override
  String get searchServicesPageAtLeastOneSelectedRequired =>
      'Keep at least one provider selected';

  @override
  String get modelDetailSheetChatType => 'Chat';

  @override
  String get modelDetailSheetEmbeddingType => 'Embedding';

  @override
  String get providerDetailPageMultiKeyModeTitle => 'Multi-Key';

  @override
  String get providerDetailPageResponseApiTitle => 'Response API';

  @override
  String get providerDetailPageVertexAiTitle => 'Vertex AI';

  @override
  String get providerDetailPageAihubmixAppCodeLabel => 'APP-Code';

  @override
  String get providerDetailPageAihubmixAppCodeHelp => 'Discount code';

  @override
  String get providerDetailPageClaudePromptCachingTitle =>
      'Claude Prompt Caching';

  @override
  String get providerDetailPageClaudePromptCachingHelp =>
      'Adds cache_control to Claude requests through Anthropic or OpenRouter.';

  @override
  String get providerDetailPageClaudePromptCachingTtlTitle => 'Cache TTL';

  @override
  String get providerDetailPageClaudePromptCachingTtlHelp =>
      '5 minutes is the default. 1 hour costs more to write but can reduce rebuilds in long conversations.';

  @override
  String get providerDetailPageClaudePromptCachingTtl5m => '5 min';

  @override
  String get providerDetailPageClaudePromptCachingTtl1h => '1 hour';

  @override
  String get providerDetailPageProviderTypeTitle => 'Type';

  @override
  String get providerDetailPageDeleteAllModelsWarning => 'Delete all?';

  @override
  String get shareProviderSheetShareButton => 'Share';

  @override
  String get assistantEditImageUrlDialogCancel => 'Cancel';

  @override
  String get assistantEditImageUrlDialogSave => 'Save';

  @override
  String get assistantEditQQAvatarDialogTitle => 'QQ Avatar';

  @override
  String get assistantEditQQAvatarDialogHint => 'QQ Number';

  @override
  String get assistantEditQQAvatarRandomButton => 'Random';

  @override
  String get assistantEditQQAvatarFailedMessage => 'Failed';

  @override
  String get assistantEditQQAvatarDialogCancel => 'Cancel';

  @override
  String get assistantEditQQAvatarDialogSave => 'Save';

  @override
  String get assistantEditGalleryErrorMessage => 'Error';

  @override
  String get assistantEditGeneralErrorMessage => 'Error';

  @override
  String get assistantEditSystemPromptImportEmpty => 'Empty';

  @override
  String get assistantEditSystemPromptImportSuccess => 'Success';

  @override
  String assistantEditSystemPromptImportFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get assistantEditSampleUser => 'User';

  @override
  String get assistantEditSampleMessage => 'Hello';

  @override
  String get assistantEditSampleReply => 'Hi';

  @override
  String get assistantEditSystemPromptTitle => 'System Prompt';

  @override
  String get assistantEditSystemPromptImportButton => 'Import';

  @override
  String get assistantEditSystemPromptHint => 'Prompt';

  @override
  String get assistantEditAvailableVariables => 'Variables';

  @override
  String get assistantEditVariableDate => 'Date';

  @override
  String get assistantEditVariableTime => 'Time';

  @override
  String get assistantEditVariableDatetime => 'DateTime';

  @override
  String get assistantEditVariableModelId => 'Model ID';

  @override
  String get assistantEditVariableModelName => 'Model Name';

  @override
  String get assistantEditVariableLocale => 'Locale';

  @override
  String get assistantEditVariableTimezone => 'Timezone';

  @override
  String get assistantEditVariableSystemVersion => 'OS Version';

  @override
  String get assistantEditVariableDeviceInfo => 'Device';

  @override
  String get assistantEditVariableBatteryLevel => 'Battery';

  @override
  String get assistantEditVariableNickname => 'Nickname';

  @override
  String get assistantEditVariableAssistantName => 'Name';

  @override
  String get assistantEditMessageTemplateTitle => 'Template';

  @override
  String get assistantEditVariableRole => 'Role';

  @override
  String get assistantEditVariableMessage => 'Message';

  @override
  String get assistantEditPresetAddUser => 'Add User';

  @override
  String get assistantEditPresetAddAssistant => 'Add AI';

  @override
  String get assistantEditPresetTitle => 'Preset';

  @override
  String get assistantEditPresetEmpty => 'Empty';

  @override
  String get assistantEditPresetInputHintAssistant => 'AI';

  @override
  String get assistantEditPresetInputHintUser => 'User';

  @override
  String get assistantEditPresetEditDialogTitle => 'Edit';

  @override
  String get assistantEditMcpConnectedTag => 'Connected';

  @override
  String get assistantEditQuickPhraseDescription => 'Quick phrases';

  @override
  String get assistantEditAddQuickPhraseButton => 'Add';

  @override
  String get mermaidPreviewOpenFailed => 'Open failed';

  @override
  String get qrScanPageTitle => 'Scan QR';

  @override
  String get qrScanPageInstruction => 'Align QR code';

  @override
  String get defaultModelPageBackTooltip => 'Back';

  @override
  String get defaultModelPageTitle => 'Default Model';

  @override
  String defaultModelPageTitleVars(String contentVar, String localeVar) {
    return '$contentVar $localeVar';
  }

  @override
  String defaultModelPageTranslateVars(String sourceVar, String targetVar) {
    return '$sourceVar $targetVar';
  }

  @override
  String defaultModelPageSummaryVars(
    String previousSummaryVar,
    String userMessagesVar,
  ) {
    return '$previousSummaryVar $userMessagesVar';
  }

  @override
  String get messageEditPageSave => 'Save';

  @override
  String get chatMessageWidgetTranslating => 'Translating...';

  @override
  String get messageExportSheetAssistant => 'Project';

  @override
  String get messageExportSheetDefaultTitle => 'New Chat';

  @override
  String messageExportSheetExportedAs(String filename) {
    return 'Exported as $filename';
  }

  @override
  String messageExportSheetExportFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String messageExportSheetImageTooLarge(String size) {
    return 'The image is too large ($size). Export Markdown or split the export.';
  }

  @override
  String get messageExportSheetFormatTitle => 'Format';

  @override
  String get multiKeyPageTitle => 'Keys';

  @override
  String get multiKeyPageDeleteErrorsTooltip => 'Delete errors';

  @override
  String get multiKeyPageDetect => 'Detect';

  @override
  String get multiKeyPageAdd => 'Add';

  @override
  String get multiKeyPageTotal => 'Total';

  @override
  String get multiKeyPageNormal => 'Normal';

  @override
  String get multiKeyPageError => 'Error';

  @override
  String get multiKeyPageStrategyPriority => 'Priority';

  @override
  String get multiKeyPageStrategyLeastUsed => 'Least Used';

  @override
  String get multiKeyPageStrategyRandom => 'Random';

  @override
  String get multiKeyPageStrategyRoundRobin => 'Round Robin';

  @override
  String get multiKeyPageStrategyTitle => 'Strategy';

  @override
  String get multiKeyPageNoKeys => 'No keys';

  @override
  String get multiKeyPageStatusActive => 'Active';

  @override
  String get multiKeyPageStatusDisabled => 'Disabled';

  @override
  String get multiKeyPageStatusError => 'Error';

  @override
  String get multiKeyPageStatusRateLimited => 'Limited';

  @override
  String get multiKeyPageEdit => 'Edit';

  @override
  String get multiKeyPageDelete => 'Delete';

  @override
  String get multiKeyPageDeleteSnackbarDeletedOne => 'Deleted';

  @override
  String get multiKeyPageUndo => 'Undo';

  @override
  String get multiKeyPageUndoRestored => 'Restored';

  @override
  String get multiKeyPageDuplicateKeyWarning => 'Duplicate';

  @override
  String multiKeyPageImportedSnackbar(int n) {
    return 'Imported $n';
  }

  @override
  String get multiKeyPagePleaseAddModel => 'Add model';

  @override
  String get multiKeyPageDeleteErrorsConfirmTitle => 'Delete errors';

  @override
  String get multiKeyPageDeleteErrorsConfirmContent => 'Delete all error keys?';

  @override
  String multiKeyPageDeletedErrorsSnackbar(int n) {
    return 'Deleted $n';
  }

  @override
  String get multiKeyPageAlias => 'Alias';

  @override
  String get multiKeyPagePriority => 'Priority';

  @override
  String get multiKeyPageSave => 'Save';

  @override
  String get multiKeyPageCancel => 'Cancel';

  @override
  String get multiKeyPageAddHint => 'Keys';

  @override
  String get codeBlockPreviewButton => 'Preview';

  @override
  String get codeBlockDownloadButton => 'Download';

  @override
  String get codeBlockDefaultLanguage => 'Code';

  @override
  String get htmlPreviewNotSupportedOnLinux => 'Not on Linux';

  @override
  String get htmlPreviewLoadTimeout => 'Preview took too long to load.';

  @override
  String get htmlPreviewLoadFailed => 'Preview could not be loaded.';

  @override
  String get htmlPreviewRetry => 'Retry';

  @override
  String codeBlockCollapsedLines(int n) {
    return '$n lines';
  }

  @override
  String get mermaidExportFailed => 'Failed';

  @override
  String get mermaidPreviewOpen => 'Open';

  @override
  String imageViewerPageSaveFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get imageViewerPageSaveSuccess => 'Saved';

  @override
  String get imageViewerPageSaveButton => 'Save';

  @override
  String imageViewerPageShareFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String imageViewerPageShareFailedOpenFile(String message) {
    return 'Failed: $message';
  }

  @override
  String get desktopNavTranslateTooltip => 'Translate';

  @override
  String get translatePagePasteButton => 'Paste';

  @override
  String get translatePageCopyResult => 'Copy';

  @override
  String get translatePageClearAll => 'Clear';

  @override
  String get translatePageInputHint => 'Input';

  @override
  String get translatePageOutputHint => 'Output';

  @override
  String get chatMessageWidgetStopTooltip => 'Stop';

  @override
  String get chatMessageWidgetTranslateTooltip => 'Translate';

  @override
  String get defaultModelPageUseCurrentModel => 'Use current';

  @override
  String get defaultModelPageChatModelTitle => 'Chat Model';

  @override
  String get defaultModelPageChatModelSubtitle => 'Default chat model';

  @override
  String get defaultModelPageTitleModelTitle => 'Title Model';

  @override
  String get defaultModelPageTitleModelSubtitle => 'Summarize titles';

  @override
  String get defaultModelPageSummaryModelTitle => 'Summary Model';

  @override
  String get defaultModelPageSummaryModelSubtitle => 'Summarize conversations';

  @override
  String get defaultModelPageTranslateModelTitle => 'Translate Model';

  @override
  String get defaultModelPageTranslateModelSubtitle => 'Translation model';

  @override
  String get defaultModelPageOcrModelTitle => 'OCR Model';

  @override
  String get defaultModelPageOcrModelSubtitle => 'OCR model';

  @override
  String get defaultModelPageTitlePromptHint => 'Title prompt hint';

  @override
  String get defaultModelPageTranslatePromptHint => 'Translate prompt hint';

  @override
  String get defaultModelPageSummaryPromptHint => 'Summary prompt hint';

  @override
  String get defaultModelPageCompressModelTitle => 'Compress Model';

  @override
  String get defaultModelPageCompressModelSubtitle =>
      'Used for compressing conversation context; prefer fast models';

  @override
  String get defaultModelPageCompressPromptHint =>
      'Enter prompt template for context compression';

  @override
  String get defaultModelPageCompressBaseTemplate => 'Base template';

  @override
  String get defaultModelPageCompressReplaceTemplateTitle =>
      'Replace current template?';

  @override
  String get defaultModelPageCompressReplaceTemplateBody =>
      'Switching the base template will replace the current editor content.';

  @override
  String get defaultModelPageCompressReplaceTemplateConfirm => 'Replace';

  @override
  String get defaultModelPageGreetingModelTitle => 'Greeting Model';

  @override
  String get defaultModelPageGreetingModelSubtitle =>
      'Used for generating background greeting message on App launch';

  @override
  String get defaultModelPageGreetingPromptHint =>
      'Enter prompt template for generating greeting message';

  @override
  String get defaultModelPageAnswerReviewModelTitle => 'Self-Review Model';

  @override
  String get defaultModelPageAnswerReviewModelSubtitle =>
      'Used to audit draft answers when Self-Review is enabled';

  @override
  String get defaultModelPageAnswerReviewPromptHint =>
      'Enter custom prompt for self-review';

  @override
  String defaultModelPageAnswerReviewPromptVars(
    String draftVar,
    String toolsVar,
  ) {
    return 'Optional variables: $draftVar, $toolsVar. Reply PASS or REVISE.';
  }

  @override
  String defaultModelPageCompressVars(String contentVar, String localeVar) {
    return 'Variables: conversation: $contentVar, language: $localeVar';
  }

  @override
  String get assistantEditEmojiDialogTitle => 'Emoji';

  @override
  String get assistantEditEmojiDialogHint => 'Pick an emoji';

  @override
  String get importProviderSheetCancelButton => 'Cancel';

  @override
  String get chatInputBarAiTeamTooltip => 'AI Team';

  @override
  String get chatInputBarImageRatioTooltip => 'Image Ratio';

  @override
  String get imageRatioOption1x1 => '1:1 Square';

  @override
  String get imageRatioOption3x4 => '3:4 Portrait';

  @override
  String get imageRatioOption4x3 => '4:3 Landscape';

  @override
  String get imageRatioOption16x9 => '16:9 Widescreen';

  @override
  String get imageRatioOption9x16 => '9:16 Vertical';

  @override
  String get imageRatioOption2x3 => '2:3 Portrait';

  @override
  String get imageRatioOption3x2 => '3:2 Landscape';

  @override
  String get imageRatioOptionAuto => 'Auto (follow source)';

  @override
  String get aiTeamTitle => 'AI Team';

  @override
  String get aiTeamEnable => 'Enable AI Team';

  @override
  String get aiTeamShareToolResults => 'Share tool results';

  @override
  String get aiTeamShareToolResultsSubtitle =>
      'Pass each step\'s tool calls and outputs as reference evidence to downstream critics and the aggregator';

  @override
  String get aiTeamProposerCount => 'Proposer count';

  @override
  String get aiTeamProposerModels => 'Proposer models';

  @override
  String get aiTeamAggregatorModel => 'Aggregator model';

  @override
  String get aiTeamAggregatorUseCurrent => 'Use current chat model';

  @override
  String get aiTeamProposalPromptLabel => 'Proposal prompt';

  @override
  String get aiTeamAggregatorPromptLabel => 'Aggregator prompt';

  @override
  String get aiTeamResetPrompts => 'Reset to defaults';

  @override
  String get aiTeamEmptyProposerSlot => 'Not set (tap to select)';

  @override
  String get aiTeamFinalAnswerLabel => 'Collaboration Process';

  @override
  String aiTeamProposalLabel(int index) {
    return 'Proposal $index';
  }

  @override
  String get aiTeamStopped => 'AI Team stopped';

  @override
  String aiTeamProposalInProgress(int current, int total) {
    return 'AI Team running… Proposal $current/$total';
  }

  @override
  String get aiTeamThinkingLabel => 'Thinking';

  @override
  String get aiTeamToolCallsLabel => 'Tool Calls';

  @override
  String get aiTeamAggregatorLabel => 'Aggregated Answer';

  @override
  String get aiTeamRestoreDefaultPrompt => 'Restore default';

  @override
  String get aiTeamAggregatorUserPrompt =>
      'Please review the proposals above and synthesize them into a single, coherent final answer.';

  @override
  String get aiTeamModeLabel => 'Collaboration Mode';

  @override
  String get aiTeamModeParallel => 'Parallel (MoA)';

  @override
  String get aiTeamModeChain => 'Chain (CMoA)';

  @override
  String get aiTeamCriticCount => 'Auditor Count';

  @override
  String get aiTeamCriticPromptLabel => 'Critic Prompt';

  @override
  String aiTeamCriticLabel(int index) {
    return 'Critic $index';
  }

  @override
  String get aiTeamProposerPromptLabelShort => 'Proposer Prompt';

  @override
  String get aiTeamAggregatorPromptLabelShort => 'Aggregator Prompt';

  @override
  String aiTeamCriticInProgress(int current, int total) {
    return 'AI Team running… Critic $current/$total';
  }

  @override
  String get displaySettingsPageNewChatPageTitle => 'New Chat Page';

  @override
  String get newChatPageSettingsTitle => 'New Chat Page Settings';

  @override
  String get newChatLogoSettingsHeader => 'Logo Settings';

  @override
  String get newChatLogoOptionOmnichat => 'OmniChat Logo';

  @override
  String get newChatLogoOptionModel => 'Model Icon';

  @override
  String get newChatLogoOptionCustom => 'Custom Image';

  @override
  String get newChatLogoOptionNone => 'Hide Logo';

  @override
  String get newChatSelectImage => 'Select Image';

  @override
  String get newChatTextSettingsHeader => 'Bottom Text Settings';

  @override
  String get newChatTextOptionPreset => 'Preset Greeting';

  @override
  String get newChatTextOptionAiGreeting => 'AI Dynamic Greeting';

  @override
  String get newChatTextOptionModelName => 'Current Model Name';

  @override
  String get newChatTextOptionCustom => 'Custom Text';

  @override
  String get newChatTextOptionNone => 'Hide Text';

  @override
  String get newChatCustomTextDialogTitle => 'Custom Text Content';

  @override
  String get newChatCustomTextHint =>
      'Enter custom text to display on new chat page';

  @override
  String get newChatClickToSet => 'Tap to set';

  @override
  String get chatMessageWidgetRegenerateConfirmTitle => 'Confirm Regenerate';

  @override
  String get chatMessageWidgetRegenerateConfirmContent =>
      'Regenerating only updates this message and keeps the messages below it. Continue?';

  @override
  String get chatMessageWidgetRegenerateConfirmCancel => 'Cancel';

  @override
  String get chatMessageWidgetRegenerateConfirmOk => 'Regenerate';

  @override
  String get titleModelThinkingTitle => 'Enable Thinking';

  @override
  String get greetingModelThinkingTitle => 'Enable Thinking';

  @override
  String get mcpServerEditSheetStdioOnlyDesktop =>
      'STDIO is only available on desktop';

  @override
  String get mcpServerEditSheetStdioCommandRequired =>
      'Command is required for STDIO transport';

  @override
  String get mcpServerEditSheetPlaywrightPreset => 'Playwright (Browser QA)';

  @override
  String get mcpServerEditSheetPlaywrightPresetHint =>
      'STDIO · npx @playwright/mcp@latest — screenshots, console errors and click checks. Requires Node.js 20+.';

  @override
  String get mcpServerEditSheetChromeDevtoolsPreset =>
      'Chrome DevTools (Headless)';

  @override
  String get mcpServerEditSheetChromeDevtoolsPresetHint =>
      'STDIO · npx chrome-devtools-mcp@1.15.0 — headless, isolated, screenshots and console checks. Requires Node.js 20+.';

  @override
  String get browserUseEnvironmentTitle => 'Browser Use environment';

  @override
  String get browserUseStatusChecking => 'Checking Chrome and Node.js…';

  @override
  String get browserUseStatusReady => 'Ready';

  @override
  String get browserUseStatusMissingBrowser =>
      'No Chrome / Chromium / Edge installation was found. Install Google Chrome, or set a browser executable below.';

  @override
  String get browserUseStatusMissingNode =>
      'Node.js 20+ (npx) was not found on PATH. Install Node.js first.';

  @override
  String get browserUseStatusMissingBoth =>
      'Neither a browser (Chrome/Chromium/Edge) nor Node.js (npx) was found. Install both first.';

  @override
  String get browserUseStatusUnsupported =>
      'Browser Use is only available on Windows, macOS and Linux.';

  @override
  String get browserUseExecutablePathLabel =>
      'Custom browser executable (optional)';

  @override
  String get browserUseExecutablePathHint => 'Auto-detect when empty';

  @override
  String get browserUseRecheck => 'Recheck';

  @override
  String get browserUseIsolatedNote =>
      'Runs headless with --isolated: a clean browser profile with no everyday cookies or logins. Best for public pages or a local dev server.';

  @override
  String get browserUseScopedToolsBadge =>
      'On-demand built-in tools: Chrome DevTools MCP';

  @override
  String get mcpTransportOptionStdio => 'STDIO';

  @override
  String get mcpServerEditSheetStdioCommandLabel => 'Command';

  @override
  String get mcpServerEditSheetStdioArgumentsLabel => 'Arguments';

  @override
  String get mcpServerEditSheetStdioWorkingDirectoryLabel =>
      'Working Directory';

  @override
  String get mcpServerEditSheetStdioEnvironmentTitle => 'Environment Variables';

  @override
  String get mcpServerEditSheetStdioEnvNameLabel => 'Name';

  @override
  String get mcpServerEditSheetStdioEnvValueLabel => 'Value';

  @override
  String get mcpServerEditSheetStdioAddEnv => 'Add Environment Variable';

  @override
  String get mcpServerEditSheetCancel => 'Cancel';

  @override
  String get sideDrawerDeleteConfirmTitle => 'Delete Topic';

  @override
  String sideDrawerDeleteConfirmContent(String title) {
    return 'Are you sure you want to delete \"$title\"? This cannot be undone.';
  }

  @override
  String get chatMessageWidgetDeleteConfirmDelete => 'Delete';

  @override
  String get helloWorld => '你好，世界！';

  @override
  String get settingsPageDisplaySubtitle => '界面主题与字号等外观设置';

  @override
  String get settingsPageAssistantSubtitle => '默认项目与对话风格';

  @override
  String get settingsPageHotkeys => 'Keyboard Shortcuts';

  @override
  String get languageSelectSheetTitle => '选择翻译语言';

  @override
  String get assistantEditDeleteTooltip => '删除';

  @override
  String get assistantEditUseAssistantAvatarSubtitle =>
      '在聊天中使用项目头像和名字而不是模型头像和名字';

  @override
  String get assistantEditConfigureButton => '配置';

  @override
  String get desktopNavChatTooltip => '聊天';

  @override
  String get desktopNavStorageTooltip => '存储';

  @override
  String get desktopNavThemeToggleTooltip => '主题切换';

  @override
  String get desktopNavSettingsTooltip => '设置';

  @override
  String get assistantEditAvatarImportQQ => 'QQ头像';

  @override
  String get notificationChatCompletedTitle => '生成完成';

  @override
  String get notificationChatCompletedBody => '项目回复已生成';

  @override
  String get multiKeyPageAccuracy => '正确率';

  @override
  String get multiKeyPageEditAlias => '编辑别名';

  @override
  String get assistantSettingsEditButton => '编辑';

  @override
  String get hotkeyToggleAppVisibility => 'Show/Hide App';

  @override
  String get hotkeyCloseWindow => 'Close Window';

  @override
  String get hotkeyOpenSettings => 'Open Settings';

  @override
  String get hotkeyNewTopic => 'New Topic';

  @override
  String get hotkeySwitchModel => 'Switch Model';

  @override
  String get hotkeyToggleAssistantPanel => 'Toggle Assistants Panel';

  @override
  String get hotkeyToggleTopicPanel => 'Toggle Topics Panel';

  @override
  String get hotkeysPressShortcut => 'Press a shortcut';

  @override
  String get hotkeysResetDefault => 'Reset to default';

  @override
  String get hotkeysClearShortcut => 'Clear shortcut';

  @override
  String get hotkeysResetAll => 'Reset all shortcuts to defaults';

  @override
  String get displaySettingsPageLanguageSubtitle => '选择界面语言';

  @override
  String get backupPageWebDavTab => 'WebDAV 备份';

  @override
  String get backupPageImportExportTab => '导入和导出';

  @override
  String get backupPageSelectImportModeDescription => '请选择如何导入备份数据：';

  @override
  String get backupPageBackup => '立即备份';

  @override
  String get backupPageExportToFileSubtitle => '导出APP数据为文件';

  @override
  String get backupPageImportBackupFileSubtitle => '导入本地备份文件';

  @override
  String get backupPageImportFromOtherApps => '从其他APP导入';

  @override
  String get backupPageImportFromRikkaHub => '从 RikkaHub 导入';

  @override
  String get backupPageNotSupportedYet => '暂不支持';

  @override
  String get backupPageRestoreTooltip => '恢复';

  @override
  String get backupPageDeleteTooltip => '删除';

  @override
  String get mermaidExportPng => '导出 PNG';

  @override
  String get bottomToolsSheetConfigurePrompt => '设置提示词';

  @override
  String get bottomToolsSheetResetDefault => '重置为默认';

  @override
  String get messageMoreSheetTitle => '更多操作';

  @override
  String get messageMoreSheetNotImplemented => '暂未实现';

  @override
  String get reasoningBudgetSheetTitle => '思维链强度';

  @override
  String reasoningBudgetSheetCurrentLevel(Object level) {
    return '当前档位：$level';
  }

  @override
  String get reasoningBudgetSheetOffSubtitle => '关闭推理功能，直接回答';

  @override
  String get reasoningBudgetSheetAutoSubtitle => '由模型自动决定推理级别';

  @override
  String get reasoningBudgetSheetLightSubtitle => '使用少量推理来回答问题';

  @override
  String get reasoningBudgetSheetMediumSubtitle => '使用较多推理来回答问题';

  @override
  String get reasoningBudgetSheetHeavySubtitle => '使用大量推理来回答问题，适合复杂问题';

  @override
  String get reasoningBudgetSheetCustomLabel => '自定义推理预算 (tokens)';

  @override
  String get reasoningBudgetSheetCustomHint => '例如：2048 (-1 自动，0 关闭)';

  @override
  String get chatMessageWidgetResendTooltip => '重新发送';

  @override
  String get chatMessageWidgetMoreTooltip => '更多';

  @override
  String get chatMessageWidgetRegenerateTooltip => '重新生成';

  @override
  String get chatMessageWidgetSpeakTooltip => '朗读';

  @override
  String get chatMessageWidgetBuiltinSearchHideNote => '隐藏内置搜索工具卡片';

  @override
  String get sideDrawerHistory => '聊天历史';

  @override
  String get sideDrawerSettings => '设置';

  @override
  String get sideDrawerImportFromQQ => 'QQ头像';

  @override
  String get sideDrawerQQAvatarDialogTitle => '使用QQ头像';

  @override
  String get sideDrawerQQAvatarInputHint => '输入QQ号码（5-12位）';

  @override
  String get sideDrawerQQAvatarFetchFailed => '获取随机QQ头像失败，请重试';

  @override
  String get sideDrawerRandomQQ => '随机QQ';

  @override
  String get sideDrawerRename => '重命名';

  @override
  String get mcpConversationSheetTitle => 'MCP服务器';

  @override
  String get mcpConversationSheetSubtitle => '选择在此项目中启用的服务';

  @override
  String get mcpConversationSheetSelectAll => '全选';

  @override
  String get mcpConversationSheetClearAll => '全不选';

  @override
  String get mcpConversationSheetNoRunning => '暂无已启动的 MCP 服务器';

  @override
  String get mcpConversationSheetConnected => '已连接';

  @override
  String mcpConversationSheetToolsCount(Object enabled, Object total) {
    return '工具: $enabled/$total';
  }

  @override
  String modelDetailSheetModelIdDisabledHint(Object modelId) {
    return '$modelId';
  }

  @override
  String get modelDetailSheetSearchTool => '搜索';

  @override
  String get modelDetailSheetSearchToolDescription => '启用 Google 搜索集成';

  @override
  String get modelDetailSheetModelIdExistsError => '模型 ID 已存在';

  @override
  String get providerDetailPageSaveButton => '保存';

  @override
  String get providerDetailPageSavedSnackbar => '已保存';

  @override
  String get providersPageModelsCountSuffix => ' models';

  @override
  String get providersPageModelsCountSingleSuffix => '个模型';

  @override
  String get addProviderSheetCancelButton => '取消';

  @override
  String get importProviderSheetInputHint => 'ai-provider:v1:...';

  @override
  String get desktopProviderContextMenuShare => '分享';

  @override
  String get desktopProviderShareCopyText => '复制文字';

  @override
  String get desktopProviderShareCopyQr => '复制二维码';

  @override
  String get providerModelsGetButton => '获取';

  @override
  String get providerDetailPageCapsVision => '视觉';

  @override
  String get providerDetailPageCapsImage => '生图';

  @override
  String get providerDetailPageCapsTool => '工具';

  @override
  String get providerDetailPageCapsReasoning => '推理';

  @override
  String get searchServicesPageEdit => '编辑';

  @override
  String get searchServicesPageEditServiceTooltip => '编辑服务';

  @override
  String get searchServicesPageDeleteServiceTooltip => '删除服务';

  @override
  String get searchServicesAddDialogServiceType => '服务类型';

  @override
  String get searchServicesAddDialogBingLocal => '本地';

  @override
  String get searchServicesAddDialogCancel => '取消';

  @override
  String get searchServicesEditDialogEdit => '编辑';

  @override
  String get searchServicesEditDialogCancel => '取消';

  @override
  String get searchSettingsSheetBuiltinSearchDescription => '是否启用模型内置的搜索功能';

  @override
  String get searchSettingsSheetClaudeDynamicSearchTitle =>
      'Built-in Search (New)';

  @override
  String get searchSettingsSheetClaudeDynamicSearchDescription =>
      'Use `web_search_20260209` with dynamic filtering on supported official Claude models.';

  @override
  String get searchSettingsSheetWebSearchDescription => '是否启用网页搜索';

  @override
  String get aboutPageEasterEggMessage => '\n（好吧现在还没彩蛋）';

  @override
  String get displaySettingsPageShowUserAvatarSubtitle => '是否在聊天消息中显示用户头像';

  @override
  String get displaySettingsPageShowUserNameTimestampSubtitle =>
      '是否在聊天消息中显示用户名称和时间戳';

  @override
  String get displaySettingsPageShowUserMessageActionsSubtitle =>
      '在用户消息下方显示复制、重发与更多按钮';

  @override
  String get displaySettingsPageShowModelNameTimestampSubtitle =>
      '是否在聊天消息中显示模型名称和时间戳';

  @override
  String get displaySettingsPageChatModelIconSubtitle => '是否在聊天消息中显示模型图标';

  @override
  String get displaySettingsPageShowTokenStatsSubtitle => '显示 token 用量与消息数量';

  @override
  String get displaySettingsPageAutoCollapseThinkingSubtitle =>
      '思考完成后自动折叠，保持界面简洁';

  @override
  String get displaySettingsPageReplayToolResultsSubtitle =>
      '将上一轮的工具调用与结果随历史一并发送给模型，让模型记住工具执行结果';

  @override
  String get displaySettingsPageShowChatListDateSubtitle => '在左侧对话列表中显示日期分组标签';

  @override
  String get displaySettingsPageShowUpdatesSubtitle =>
      'Show app update notifications';

  @override
  String get displaySettingsPageMessageNavButtonsSubtitle => '滚动时显示快速跳转按钮';

  @override
  String get displaySettingsPageHapticsOnSidebarSubtitle => '打开/关闭侧边栏时启用触觉反馈';

  @override
  String get displaySettingsPageHapticsOnGenerateSubtitle => '生成消息时启用触觉反馈';

  @override
  String get displaySettingsPageAutoSwitchTopicsTitle => '自动切换话题';

  @override
  String get desktopDisplaySettingsTopicPositionTitle =>
      'Topics Panel Position';

  @override
  String get desktopDisplaySettingsTopicPositionLeft => 'Left';

  @override
  String get desktopDisplaySettingsTopicPositionRight => 'Right';

  @override
  String get displaySettingsPageNewChatOnLaunchSubtitle => '应用启动时自动创建新对话';

  @override
  String get displaySettingsPageThemeColorTitle => '主题颜色';

  @override
  String get desktopSettingsFontsTitle => '字体设置';

  @override
  String get displaySettingsPageTrayTitle => 'Tray';

  @override
  String get displaySettingsPageTrayShowTrayTitle => 'Show tray icon';

  @override
  String get displaySettingsPageTrayMinimizeOnCloseTitle =>
      'Minimize to tray on close';

  @override
  String get desktopFontAppLabel => '应用字体';

  @override
  String get desktopFontCodeLabel => '代码字体';

  @override
  String get desktopFontFilterHint => '输入以过滤字体…';

  @override
  String get desktopFontLoading => '正在加载字体…';

  @override
  String get displaySettingsPageOtherSettingsTitle => '其他设置';

  @override
  String get themeSettingsPageColorPalettesSection => '配色方案';

  @override
  String get ttsServicesPageAddNotImplemented => '新增 TTS 服务暂未实现';

  @override
  String get ttsServicesPageConfigureTooltip => '配置';

  @override
  String get ttsServicesPageTestVoiceTooltip => '测试语音';

  @override
  String get ttsServicesPageStopTooltip => '停止';

  @override
  String get ttsServicesPageDeleteTooltip => '删除';

  @override
  String get ttsServicesPageNetworkSectionTitle => '网络 TTS';

  @override
  String get ttsServicesPageNoNetworkServices => '暂无语音服务';

  @override
  String get ttsServicesDialogCancelButton => '取消';

  @override
  String get ttsServicesDialogAddButton => '添加';

  @override
  String get ttsServicesDialogSaveButton => '保存';

  @override
  String get imageViewerPageShareButton => '分享图片';

  @override
  String get displaySettingsPageEnableDollarLatexSubtitle =>
      '将 \$...\$ 之间的内容按行内数学公式渲染';

  @override
  String get displaySettingsPageEnableMathSubtitle => '渲染 LaTeX 数学公式（行内与块级）';

  @override
  String get quickPhraseEditButton => '编辑';

  @override
  String get quickPhraseMenuTitle => '快捷短语';

  @override
  String get assistantEditManageQuickPhraseButton => '管理快捷短语';

  @override
  String get assistantEditMemorySwitchDescription => '允许项目主动存储并在对话间引用用户相关信息';

  @override
  String get assistantEditRecentChatsSwitchDescription =>
      '在新对话中引用最近的对话标题以增强上下文';

  @override
  String get assistantEditPresetRoleUser => '用户';

  @override
  String get assistantEditPresetRoleAssistant => '项目';

  @override
  String get assistantTagsCreateButton => '创建';

  @override
  String get assistantTagsRenameButton => '重命名';

  @override
  String get assistantTagsDeleteButton => '删除';

  @override
  String get mcpTransportTagStdio => 'STDIO';

  @override
  String get networkProxySettingsHeader => '代理设置';

  @override
  String get desktopShowProviderInModelCapsule => '模型胶囊显示供应商';

  @override
  String get logViewerOpenFolder => '打开日志目录';

  @override
  String get settingsPageStatistics => 'Statistics';

  @override
  String get statsPageTitle => 'Statistics';

  @override
  String get statsPageRangeAllTime => 'All Time';

  @override
  String get statsPageRangeLast30Days => 'Last 30 Days';

  @override
  String get statsPageRangePreviousMonth => 'Last Month';

  @override
  String get statsPageRangePreviousQuarter => 'Last Quarter';

  @override
  String get statsPageRangeCustom => 'Custom';

  @override
  String get statsPageHeatmapTitle => 'Chat Heatmap';

  @override
  String get statsPageHeatmapLess => 'Less';

  @override
  String get statsPageHeatmapMore => 'More';

  @override
  String get statsPageSummaryTitle => 'Overview';

  @override
  String get statsPageTotalConversations => 'Total Conversations';

  @override
  String get statsPageTotalMessages => 'Total Messages';

  @override
  String get statsPageInputTokens => 'Input Tokens';

  @override
  String get statsPageOutputTokens => 'Output Tokens';

  @override
  String get statsPageCachedTokens => 'Cached Tokens';

  @override
  String get statsPageLaunchCount => 'App Launches';

  @override
  String get statsPageUsageTrendTitle => 'Usage Trend';

  @override
  String get statsPageModelUsageTitle => 'Model Usage';

  @override
  String get statsPageAssistantUsageTitle => 'Project Usage';

  @override
  String get statsPageModelColumn => 'Model';

  @override
  String get statsPageAssistantColumn => 'Project';

  @override
  String get statsPageMessagesColumn => 'Messages';

  @override
  String get statsPageTopicsColumn => 'Conversations';

  @override
  String get statsPageEmptyTitle => 'No statistics yet';

  @override
  String get statsPageShowAllTooltip => 'Show all';

  @override
  String get statsPageClose => 'Close';

  @override
  String get statsPageUnknownProvider => 'Unknown Provider';

  @override
  String get statsPageUnknownAssistant => 'Default Project';

  @override
  String get statsPageUnknownModel => 'Unknown Model';

  @override
  String get statsPageCustomRangeTitle => 'Custom Range';

  @override
  String get statsPageCustomRangeStart => 'Start';

  @override
  String get statsPageCustomRangeEnd => 'End';

  @override
  String get statsPageCustomRangeCancel => 'Cancel';

  @override
  String get statsPageCustomRangeApply => 'Apply';

  @override
  String tokenDetailTotalTokens(int count) {
    return '$count tokens';
  }

  @override
  String get workspaceTitle => 'Workspace';

  @override
  String get workspaceNotSet => 'Not set (using the default private directory)';

  @override
  String get workspaceChooseFolder => 'Choose folder';

  @override
  String get workspaceUseDefaultDirectory => 'Use default directory';

  @override
  String get workspaceClear => 'Clear workspace';

  @override
  String get workspaceDoNotUse => 'Do not use workspace';

  @override
  String get workspaceUseProjectDirectory => 'Use project default directory';

  @override
  String get workspaceDefaultDirectorySettings => 'Default working directory';

  @override
  String get workspaceEnableToggle => 'Enable workspace';

  @override
  String get workspaceDisabledHint => 'Workspace disabled';

  @override
  String get workspaceDirectoryMenu => 'Workspace directory';

  @override
  String get workspaceToolsMenu => 'Tools';

  @override
  String get workspaceToolsTitle => 'Tools';

  @override
  String get workspaceToolsDescription =>
      'Disabled tools are not offered to the model. File tools are off while the workspace is disabled.';

  @override
  String get workspacePermissionsTitle => 'Permissions';

  @override
  String get workspaceFilesOutsideAllowAllTitle => 'Files outside workspace';

  @override
  String get workspaceFilesOutsideAllowAllSubtitle =>
      'Ask before reading or writing outside the workspace. Turn on to allow all.';

  @override
  String get workspaceShellAllowAllTitle => 'Shell commands';

  @override
  String get workspaceShellAllowAllSubtitle =>
      'Ask before running shell commands. Turn on to allow all.';

  @override
  String get addonsWriteTodosSubtitle =>
      'Keep a todo list for multi-step tasks';

  @override
  String get addonsAskUserSubtitle =>
      'Let the assistant ask clarifying questions';

  @override
  String get addonsSubagentSubtitle =>
      'Delegate self-contained subtasks to an isolated helper; only the final result comes back';

  @override
  String get builtInToolWriteTodosName => 'Write Todos';

  @override
  String get builtInToolAskUserName => 'Ask User';

  @override
  String get builtInToolSubagentName => 'Subagents';

  @override
  String get workspaceDefaultDirectoryPrivate => 'App private directory';

  @override
  String get workspaceUseAppPrivateDirectory => 'Use app private directory';

  @override
  String get workspaceDefaultDirectoryDescription =>
      'This applies to projects and conversations that use the default directory.';

  @override
  String get workspaceFiles => 'Files';

  @override
  String get workspaceDiskUsageTitle => 'Disk usage';

  @override
  String workspaceDiskUsageSummary(String size, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$size · $_temp0';
  }

  @override
  String get workspaceDiskUsageHint => 'Workspace files only.';

  @override
  String get workspaceDiskUsageLoading => 'Measuring workspace usage…';

  @override
  String get workspaceDiskUsageError => 'Unable to measure this workspace.';

  @override
  String workspaceDiskUsagePartial(int count) {
    return 'Partial scan: stopped after $count entries.';
  }

  @override
  String get workspaceDiskUsageRefresh => 'Refresh disk usage';

  @override
  String get workspaceToolsDeveloperWriteLimit =>
      'Developer mode raises the per-file write limit to 2 MB (default 512 KB).';

  @override
  String get workspaceSelectFolderDialogTitle => 'Select workspace';

  @override
  String get workspaceFileBrowserEmpty => 'This directory is empty.';

  @override
  String workspaceFileBrowserReadError(Object error) {
    return 'Unable to read this directory: $error';
  }

  @override
  String workspaceFileBrowserOpenError(Object error) {
    return 'Unable to open entry: $error';
  }

  @override
  String get chatMessageWidgetShowInFolder => 'Show in folder';

  @override
  String get workspaceShowInFolderUnavailable =>
      'This folder can\'t be opened with the system file manager.';

  @override
  String get chatMessageWidgetOpenExternally => 'Open externally';

  @override
  String get chatMessageWidgetDownload => 'Download';

  @override
  String get chatMessageWidgetFileActions => 'File actions';

  @override
  String get markdownTableLabel => 'Table';

  @override
  String get markdownTableExportMarkdownButton => 'Export Markdown';

  @override
  String get markdownAlertNoteTitle => 'Note';

  @override
  String get markdownAlertTipTitle => 'Tip';

  @override
  String get markdownAlertImportantTitle => 'Important';

  @override
  String get markdownAlertWarningTitle => 'Warning';

  @override
  String get markdownAlertCautionTitle => 'Caution';

  @override
  String get mermaidImageTab => 'Image';

  @override
  String get mermaidCodeTab => 'Code';

  @override
  String get webView2NotAvailableTitle => 'WebView2 unavailable';

  @override
  String get webView2NotAvailableMessage =>
      'Microsoft Edge WebView2 Runtime is missing, so this content cannot be displayed here. Install the WebView2 Runtime and try again, or open it in your external browser.';

  @override
  String get webView2InstallAction => 'Install WebView2 Runtime';

  @override
  String get aboutPageAiContentPolicy => 'AI Content Policy';

  @override
  String get aiContentPolicyDisclaimer =>
      'Responses are generated by AI and may be inaccurate, outdated, biased, or inappropriate. Always verify important information before relying on it.';

  @override
  String get aiContentPolicyReportAction => 'Open GitHub Issues';

  @override
  String get aiContentPolicyReportHint =>
      'To report harmful or inappropriate content, please open an issue on GitHub.';

  @override
  String get softStopMaxStepsNote =>
      'The run reached its step limit and stopped; send a message to continue.';

  @override
  String get softStopTokenBudgetNote =>
      'The run reached its token budget and stopped; send a message to continue.';

  @override
  String get modelDetailReasoningSectionTitle => 'Reasoning effort override';

  @override
  String get modelDetailReasoningModeInherited => 'Follow built-in rules';

  @override
  String get modelDetailReasoningModeCustom => 'Custom';

  @override
  String get modelDetailReasoningDescription =>
      'Override which reasoning effort levels are offered for this model. Leave on \"Follow built-in rules\" unless the model is missing levels or rejects a level.';

  @override
  String get modelDetailReasoningEffortsLabel => 'Supported effort levels';

  @override
  String get modelDetailReasoningOffFallbackLabel =>
      'When reasoning is Off, send';

  @override
  String get modelDetailReasoningOffFallbackOmit => 'Omit the parameter';

  @override
  String get modelDetailReasoningAlwaysThinking =>
      'Model always reasons (hide Off)';

  @override
  String get modelDetailReasoningStripSampling =>
      'Strip temperature / top_p while reasoning';

  @override
  String get modelDetailReasoningAdaptive => 'Adaptive thinking (Claude)';

  @override
  String get modelDetailReasoningResetToBuiltin => 'Reset to built-in';

  @override
  String get modelDetailReasoningProbeButton => 'Auto-detect levels';

  @override
  String get modelDetailReasoningProbeUnsupportedTransport =>
      'Auto-detect supports OpenAI-compatible providers only';

  @override
  String get modelDetailReasoningProbeRunning => 'Probing effort levels…';

  @override
  String get modelDetailReasoningProbeFailed =>
      'Probe failed: model unreachable or unauthorized';

  @override
  String get modelDetailReasoningProbeResultTitle => 'Detection result';

  @override
  String get modelDetailReasoningProbeApply => 'Apply detected levels';

  @override
  String get modelDetailReasoningProbeKeepCurrent => 'Keep current settings';

  @override
  String get modelDetailReasoningProbeCancelled => 'Detection cancelled';

  @override
  String get modelDetailReasoningWireLabel => 'Reasoning parameter format';

  @override
  String get modelDetailReasoningWireDescription =>
      'Choose how reasoning parameters are written for this model. A wrong format can be rejected by the provider (400). A custom body overrides this setting.';

  @override
  String get modelDetailReasoningWireAuto => 'Auto (detect from provider)';

  @override
  String get modelDetailReasoningWireChatEffort => 'reasoning_effort';

  @override
  String get modelDetailReasoningWireChatReasoningEffortObj =>
      'reasoning.effort';

  @override
  String get modelDetailReasoningWireChatReasoningBudgetObj =>
      'reasoning.enabled + max_tokens';

  @override
  String get modelDetailReasoningWireChatThinkingBudget =>
      'thinking.type + budget_tokens';

  @override
  String get modelDetailReasoningWireChatEnableThinking =>
      'enable_thinking + thinking_budget';

  @override
  String get modelDetailReasoningWireChatThinkingMode => 'thinking_mode';

  @override
  String get modelDetailReasoningWireChatTemplateKwargs =>
      'chat_template_kwargs.thinking';

  @override
  String get modelDetailReasoningWireNone => 'Don\'t send';

  @override
  String get modelDetailReasoningWireResponsesEffort => 'reasoning.effort';

  @override
  String get modelDetailReasoningWireClaudeBudget => 'thinking.budget_tokens';

  @override
  String get modelDetailReasoningWireClaudeAdaptive =>
      'adaptive + output_config.effort';

  @override
  String get modelDetailReasoningWireClaudeAdaptiveBetweenTools =>
      'adaptive / between_tools';

  @override
  String get modelDetailReasoningWireGeminiBudget => 'thinkingBudget';

  @override
  String get modelDetailReasoningWireGeminiLevel => 'thinkingLevel';

  @override
  String get modelDetailReasoningWireToggleOnlyNote =>
      'This format only maps on/off; it does not support budget tiers.';

  @override
  String get settingsPageSkills => 'Skills';

  @override
  String get skillsTitle => 'Skills';

  @override
  String get skillsPreloadTitle => 'Preload skills';

  @override
  String get skillsPreloadDescription =>
      'Load skill descriptions into the LLM context so it can invoke skills on its own. When off, you can still invoke a skill with the /skill command.';

  @override
  String skillsInstalledSection(int count) {
    return 'Installed ($count)';
  }

  @override
  String get skillsEmptyMessage =>
      'No skills installed yet. Add, import, or download from GitHub.';

  @override
  String get skillsLoading => 'Loading skills…';

  @override
  String get skillsLoadError => 'Failed to load skills';

  @override
  String get skillsAddTooltip => 'Add skill';

  @override
  String get skillsAddTitle => 'New Skill';

  @override
  String get skillsImportTooltip => 'Import skill files';

  @override
  String skillsImportSuccess(int count) {
    return 'Imported $count';
  }

  @override
  String get skillsImportFailed => 'Import failed';

  @override
  String get skillsGithubTooltip => 'Download from GitHub';

  @override
  String get skillsDeleteTooltip => 'Delete skill';

  @override
  String skillsDeleteConfirm(String name) {
    return 'Delete skill \"$name\"? The whole folder will be removed.';
  }

  @override
  String skillsDeleteSuccess(String name) {
    return 'Removed skill \"$name\"';
  }

  @override
  String skillsDeleteShadowedProject(String name) {
    return 'Removed the global skill \"$name\", but a same-named read-only project skill remains in the workspace — the input-bar skills menu still lists it.';
  }

  @override
  String get skillsDeleteFailed => 'Delete failed';

  @override
  String skillsOverwriteConfirm(String name) {
    return 'A skill named \"$name\" already exists. Overwrite it?';
  }

  @override
  String get skillsConfirmButton => 'Confirm';

  @override
  String get skillNameLabel => 'Name';

  @override
  String get skillNameInvalid =>
      'Lowercase letters, digits and single hyphens only (e.g. my-skill).';

  @override
  String get skillDescriptionLabel => 'Description';

  @override
  String get skillBodyLabel => 'Instructions (Markdown)';

  @override
  String get skillScopeGlobal => 'Global';

  @override
  String get skillScopeProject => 'Project';

  @override
  String get skillSourceManual => 'Manual';

  @override
  String get skillSourceFile => 'Imported';

  @override
  String get skillSourceGithub => 'GitHub';

  @override
  String get skillSourceExternal => 'External';

  @override
  String skillFilesCount(int count) {
    return '$count files';
  }

  @override
  String get skillsFolderConfirmTitle => 'Install skill folder';

  @override
  String skillsFolderConfirmFiles(int count) {
    return 'This SKILL.md sits next to $count file(s). Install the whole folder?';
  }

  @override
  String get skillsFolderConfirmHint =>
      'Cancel imports the SKILL.md alone (without the other files).';

  @override
  String get skillsImportFolderTooltip => 'Import a skill folder';

  @override
  String get skillsImportFolderDialogTitle => 'Select a skill folder';

  @override
  String get skillsImportFolderConfirmTitle => 'Install skill folder';

  @override
  String skillsImportFolderConfirmFiles(int count) {
    return 'This folder holds $count file(s). Install it as one skill?';
  }

  @override
  String get skillsImportFolderConfirmHint => 'Cancel installs nothing.';

  @override
  String get skillsImportFolderNoSkillMd =>
      'No SKILL.md in the selected folder — nothing was imported.';

  @override
  String get skillsImportFolderMultipleSkills =>
      'That folder contains several skills — pick a single skill folder.';

  @override
  String get skillsImportFolderUnreadable =>
      'The selected folder could not be read — nothing was imported.';

  @override
  String get skillsMobileFileImportNote =>
      'On iOS, importing a file installs the SKILL.md alone — a skill\'s attachments come in through GitHub download.';

  @override
  String get skillsMobilePickUnresolvedNote =>
      'That file\'s folder could not be read, so the SKILL.md was installed alone — pick the same SKILL.md through Internal storage instead, or use GitHub download, to bring a skill\'s attachments along.';

  @override
  String get skillsGithubDialogTitle => 'Download skills from GitHub';

  @override
  String get skillsGithubRepoHint => 'owner/repo or GitHub URL';

  @override
  String get skillsGithubListButton => 'List skills';

  @override
  String get skillsGithubListing => 'Loading repository…';

  @override
  String get skillsGithubDownloadButton => 'Download';

  @override
  String skillsGithubDownloadSuccess(String name) {
    return 'Installed skill \"$name\"';
  }

  @override
  String get skillsGithubError404 =>
      'Repository not found. It may be private — only public repositories are supported.';

  @override
  String get skillsGithubRateLimit =>
      'GitHub API rate limit reached (60 unauthenticated requests/hour). Try again later.';

  @override
  String get skillsGithubInvalidRepo =>
      'Invalid repository. Use owner/repo or a github.com URL.';

  @override
  String get skillsGithubNoSkills =>
      'No folders containing SKILL.md found in this repository.';

  @override
  String get skillsGithubTruncated =>
      'The repository listing was truncated by GitHub; some skills may be missing.';

  @override
  String get skillsGithubListFailed => 'Failed to list skills';

  @override
  String get skillsFormatHelp =>
      'A skill is a folder under .agents/skills/ containing a SKILL.md with YAML frontmatter (name must equal the folder name). Skills are compatible with Claude Code and other tools. In chat, type /skill <name> or use the skills button to load one.';

  @override
  String get skillsInvocationEmptyPlaceholder =>
      'Follow the instructions in the skill loaded above.';

  @override
  String skillsDesktopDeleteHint(String path) {
    return 'Global skills live in $path. That directory is shared with Claude Code and other tools, so in-app deletion is disabled — remove a skill by deleting its folder.';
  }

  @override
  String get skillsProjectHint =>
      'Project skills are auto-discovered from .agents/skills/ in the conversation workspace and are read-only.';

  @override
  String get skillsNoBackupNote =>
      'Skills are plain files on disk and are not included in backups.';

  @override
  String get skillsOpenFolderTooltip => 'Open skills folder';

  @override
  String get chatInputBarSkillsTooltip => 'Skills';

  @override
  String skillInvocationFailed(String name) {
    return 'Skill \"$name\" is not installed';
  }

  @override
  String chatMessageWidgetSkillLoad(String name) {
    return 'Load skill: $name';
  }

  @override
  String chatMessageWidgetSkillToken(String name) {
    return 'Skill: $name';
  }

  @override
  String chatMessageWidgetWebFetch(String url) {
    return 'Read: $url';
  }

  @override
  String get searchWebFetchSectionTitle => 'Web Fetch';

  @override
  String get searchWebFetchEnabledTitle => 'Enable Web Fetch';

  @override
  String get searchWebFetchEnabledDescription =>
      'Let the model read web pages with the built-in web_fetch tool.';

  @override
  String get searchWebFetchSourceTitle => 'Fetch source';

  @override
  String get searchWebFetchSourceLocal => 'Local';

  @override
  String get searchWebFetchSourceFollow => 'Follow search';

  @override
  String get searchWebFetchSourceProvider => 'Specific provider';

  @override
  String get searchWebFetchAllowPostTitle => 'Allow POST';

  @override
  String get searchWebFetchAllowPostDescription =>
      'POST requests may change server state. Only enable this when you need to call an API endpoint.';

  @override
  String get searchWebFetchAllowPrivateHostsTitle => 'Allow private addresses';

  @override
  String get searchWebFetchAllowPrivateHostsDescription =>
      'Only enable this on a network you trust. It allows requests to localhost and LAN services.';

  @override
  String get searchWebFetchTier2Note =>
      'With a provider source, the URL is sent to that provider and billed by its plan.';

  @override
  String get addProviderSheetAccountTab => 'Account';

  @override
  String get oauthSignInButton => 'Sign in';

  @override
  String get oauthAddAnotherAccount => 'Add account';

  @override
  String get oauthWaitingBrowser =>
      'Waiting for the browser. Finish signing in there and return to OmniChat.';

  @override
  String get oauthOpenBrowserAgain => 'Open sign-in page';

  @override
  String get oauthCancel => 'Cancel';

  @override
  String get oauthManualHint =>
      'Paste the authorization code, code#state, or the full callback URL';

  @override
  String get oauthManualSubmit => 'Submit code';

  @override
  String get oauthManualWaiting =>
      'Automatic callback did not complete. Paste the code from the browser instead.';

  @override
  String get oauthDeviceRequesting => 'Requesting a device code...';

  @override
  String get oauthDeviceWaiting =>
      'Waiting for confirmation on the device page...';

  @override
  String get oauthExchanging => 'Exchanging the authorization code...';

  @override
  String get oauthDeviceCodeHint => 'Enter this code on the provider page:';

  @override
  String get oauthOpenDevicePage => 'Open device page';

  @override
  String get oauthSignInFailed => 'Sign-in failed';

  @override
  String get oauthRiskNotice =>
      'This signs in with a subscription account through an unofficial client. Provider terms may change and the account risk is yours.';

  @override
  String get oauthDisabledNotice =>
      'Provider account sign-in is turned off. Enable it on the account page to sign in.';

  @override
  String get oauthClaudeAccount => 'Claude subscription account';

  @override
  String get oauthGrokAccount => 'Grok subscription account';

  @override
  String get oauthKimiAccount => 'Kimi Code subscription account';

  @override
  String get oauthChatGptAccount => 'ChatGPT subscription account';

  @override
  String get oauthConnected => 'Connected';

  @override
  String get oauthNotSignedIn => 'Not signed in';

  @override
  String get oauthLoginRequired => 'Sign-in required';

  @override
  String get oauthChatRecoveryReadyTitle => 'Ready to retry';

  @override
  String oauthChatRecoveryBody(String provider) {
    return 'The subscription account for $provider needs to sign in again. Sign in, then press Retry. This turn is not re-sent automatically.';
  }

  @override
  String get oauthChatRecoveryNotice =>
      'This turn stopped because the account needed to sign in again.';

  @override
  String get oauthChatRecoverySignIn => 'Sign in again';

  @override
  String get oauthChatRecoveryRetry => 'Retry';

  @override
  String get oauthChatRecoveryDone =>
      'Signed in. Press Retry to continue this turn.';

  @override
  String get oauthSignedIn => 'Signed in';

  @override
  String get oauthPlanLabel => 'Plan';

  @override
  String get oauthUsageSession => '5-hour window';

  @override
  String get oauthUsageMonthly => '30-day window';

  @override
  String get oauthUsageWindow => 'Usage window';

  @override
  String get oauthCopyCode => 'Copy code';

  @override
  String get oauthAuthorizationCode => 'Authorization code';

  @override
  String get oauthUsageWeekly => 'Weekly window';

  @override
  String get oauthUsageScoped => 'Model window';

  @override
  String get oauthUsageCredits => 'Credit meter';

  @override
  String get oauthUsageOnDemand => 'On-demand';

  @override
  String get oauthUsageAdvisory => 'Estimated';

  @override
  String get oauthUsageExtra => 'Extra usage';

  @override
  String oauthUsageResets(String time) {
    return 'Resets $time';
  }

  @override
  String get oauthStageRequestDeviceCode => 'Requesting the device code';

  @override
  String get oauthStageWaitDeviceAuthorization => 'Waiting for authorization';

  @override
  String get oauthStagePrepareBrowser => 'Opening the sign-in page';

  @override
  String get oauthStageBrowserAuthorization => 'Waiting for the sign-in page';

  @override
  String get oauthStageExchangeToken => 'Exchanging the code';

  @override
  String get oauthStageRefreshToken => 'Refreshing the token';

  @override
  String get oauthTransportDns => 'DNS lookup failed';

  @override
  String get oauthTransportTls => 'TLS handshake failed';

  @override
  String get oauthTransportProxy => 'Proxy connection failed';

  @override
  String get oauthTransportConnection => 'Connection failed';

  @override
  String get oauthTransportConnectionTimeout => 'Connection timed out';

  @override
  String get oauthTransportSendTimeout => 'Request send timed out';

  @override
  String get oauthTransportReceiveTimeout => 'Response timed out';

  @override
  String get oauthTransportRequestTimeout => 'Request timed out';

  @override
  String get oauthRefreshUsage => 'Refresh usage';

  @override
  String get oauthSyncModels => 'Sync models';

  @override
  String oauthSyncSuccess(int count) {
    return 'Models updated ($count)';
  }

  @override
  String get oauthSyncFailed => 'Model sync failed';

  @override
  String oauthModelsTitle(int count) {
    return 'Models ($count)';
  }

  @override
  String get oauthModelsEmpty => 'No models synced yet. Use Sync models.';

  @override
  String get oauthPromptCaching => 'Prompt caching';

  @override
  String get oauthPromptCacheTtl5m => '5 minutes';

  @override
  String get oauthPromptCacheTtl1h => '1 hour';

  @override
  String get oauthEndpointLabel => 'Endpoint';

  @override
  String get oauthSignedInAccountId => 'Account ID';

  @override
  String get oauthLogout => 'Sign out';

  @override
  String get oauthLogoutConfirm =>
      'Sign out of this account? The synced model list is kept.';

  @override
  String get searchServiceNameAnySearch => 'AnySearch';

  @override
  String get searchServiceNameDeepSeekSearch => 'DeepSeek Search';

  @override
  String get searchServiceNameParallel => 'Parallel';

  @override
  String get searchServiceNameYou => 'You.com';

  @override
  String get searchServiceNameExaMcp => 'Exa MCP';

  @override
  String get searchProviderAnySearchDescription =>
      'AnySearch unified search API. Works without a key on the free per-IP quota.';

  @override
  String get searchProviderDeepSeekSearchDescription =>
      'DeepSeek Search API with optional page fetch. Billed per successful call.';

  @override
  String get searchProviderParallelDescription =>
      'Parallel AI search with fast and advanced modes, plus page extraction.';

  @override
  String get searchProviderYouDescription =>
      'You.com Search API with highlights or snippets, plus page contents.';

  @override
  String get searchProviderExaMcpDescription =>
      'Exa\'s hosted MCP server. API key optional; page fetch and search share one endpoint.';

  @override
  String get searchServicesDialogMode => 'Mode';

  @override
  String get searchServicesDialogContentMode => 'Content mode';

  @override
  String get searchServicesDialogZone => 'Zone';

  @override
  String get searchSettingsSheetBuiltinFetchTitle => 'Built-in web fetch';

  @override
  String get searchSettingsSheetBuiltinFetchDescription =>
      'Let this provider read URLs. While on, the client web_fetch tool is hidden to avoid duplicate tools.';

  @override
  String get searchSettingsSheetBuiltinFetchCostNote =>
      'URLs are sent to the provider and billed by it.';

  @override
  String get searchSettingsSheetBuiltinFetchAdvanced => 'Advanced settings';

  @override
  String get searchSettingsSheetBuiltinFetchSave => 'Save';

  @override
  String get searchSettingsSheetWebFetchMaxContentTokens =>
      'Max content tokens';

  @override
  String get searchSettingsSheetWebFetchMaxUses => 'Max uses';

  @override
  String get searchSettingsSheetWebFetchAllowedDomains =>
      'Allowed domains (comma separated)';

  @override
  String get searchSettingsSheetWebFetchBlockedDomains =>
      'Blocked domains (comma separated)';

  @override
  String get searchSettingsSheetWebFetchEngine =>
      'Engine (OpenRouter, optional)';

  @override
  String get openCodeErrorMissingSession =>
      'OpenCode rejected the request because the session header was missing. Please update OmniChat.';

  @override
  String get openCodeErrorFreeTier =>
      'OpenCode free models only work in the official OpenCode client. Use a paid or Go model.';

  @override
  String get openCodeErrorInsufficientBalance =>
      'Your OpenCode balance is insufficient.';

  @override
  String get openCodeErrorProtocolUnsupported =>
      'This model does not support the current API protocol. Try enabling the Responses API.';

  @override
  String get messageUsageTitle => 'Usage & cost';

  @override
  String get messageUsageTokens => 'Tokens';

  @override
  String get messageUsageCostSection => 'Cost';

  @override
  String get messageUsageFree => 'Free';

  @override
  String get messageUsageAllowance => 'Go allowance';

  @override
  String get messageUsageListCost => 'List price';

  @override
  String get messageUsageCost => 'Charged';

  @override
  String get messageUsageEstimated => 'Estimated';

  @override
  String get messageUsageBillingSource => 'Billing';

  @override
  String get messageUsageInputTokens => 'Input';

  @override
  String get messageUsageOutputTokens => 'Output';

  @override
  String get messageUsageReasoningTokens => 'Reasoning';

  @override
  String get messageUsageCacheReadTokens => 'Cache read';

  @override
  String get messageUsageCacheWrite5mTokens => 'Cache write 5m';

  @override
  String get messageUsageCacheWrite1hTokens => 'Cache write 1h';

  @override
  String get messageUsageProviderEstimate => 'Provider price estimate';

  @override
  String get messageUsageReferenceEstimate => 'models.dev reference estimate';

  @override
  String get messageUsageByokFee => 'Service fee';

  @override
  String get messageUsageByokUpstreamNote =>
      'Upstream model usage is billed separately by your provider.';

  @override
  String get messageUsageUnknown => 'Not available';

  @override
  String get messageUsageUnknownMissingPrice => 'Price data unavailable';

  @override
  String get messageUsageUnknownIncompleteUsage => 'Usage details incomplete';

  @override
  String get messageUsageUnknownUnsupportedPricing => 'Pricing not supported';

  @override
  String get messageUsageUnknownUntrustedHost =>
      'No supported price source for this endpoint';

  @override
  String get messageUsageUnknownOAuthSubscription =>
      'OAuth subscription endpoints do not use per-token official pricing';

  @override
  String get messageUsageUnknownVertexAI =>
      'Vertex AI pricing is not supported for automatic estimates';

  @override
  String get messageUsagePriceSource => 'Price source';

  @override
  String get messageUsagePriceUpdated => 'Price data date';

  @override
  String get messageUsagePriceModel => 'Pricing model';

  @override
  String get messageUsageTotalTokens => 'Total';

  @override
  String messageUsageCacheHitRate(int percent) {
    return 'Cache hit $percent%';
  }

  @override
  String get messageUsageStatsTooltipHint => 'Tap to view usage details';

  @override
  String get messageUsageEstimateDisclaimer =>
      'Token estimate only; platform fees, per-request charges, tools, search and media are excluded.';

  @override
  String get messageUsageCacheWriteTokens => 'Cache write';

  @override
  String get messageUsageProviderEstimateShort => 'Estimate';

  @override
  String get messageUsageCustomEstimate => 'Custom price estimate';

  @override
  String get messageUsageCustomSource => 'Custom price';

  @override
  String get messageUsageMixedEstimate => 'Mixed estimate';

  @override
  String get messageUsageMixedSource => 'Mixed (actual + estimated)';

  @override
  String get messageUsageUnknownMixedRounds =>
      'Some rounds could not be priced';

  @override
  String get messageUsageUnknownLegacy =>
      'This message has no usage/cost record';

  @override
  String get modelDetailSheetPricingLabel => 'Unit prices';

  @override
  String get modelDetailSheetPricingUnit => 'USD / 1M';

  @override
  String get modelDetailSheetPricingInputLabel => 'Input';

  @override
  String get modelDetailSheetPricingOutputLabel => 'Output';

  @override
  String get modelDetailSheetPricingCacheReadLabel => 'Cache read';

  @override
  String get modelDetailSheetPricingCacheWriteLabel => 'Cache write';

  @override
  String get modelDetailSheetPricingCacheToggle => 'Cache read / write';

  @override
  String get modelDetailSheetPricingAuto => 'Auto';

  @override
  String get modelDetailSheetPricingUnavailable => 'No automatic price';

  @override
  String get modelDetailSheetPricingOverrideNote =>
      'Custom prices are used for estimates only; provider-reported charges still take precedence.';

  @override
  String get modelDetailSheetPricingInvalid =>
      'Enter a valid non-negative price';

  @override
  String get modelDetailSheetPricingTieredHint => 'Includes long-context tiers';

  @override
  String get modelDetailSheetPricingTieredOverrideNote =>
      'Overridden buckets use your fixed price across all tiers; other buckets follow automatic tiers.';

  @override
  String get modelDetailSheetPricingOAuthNote =>
      'OAuth subscriptions may not have automatic token prices; you can still enter custom estimate prices.';

  @override
  String get modelDetailSheetPricingOpenCodeNote =>
      'Reported OpenCode charges take precedence; custom prices only affect estimates.';

  @override
  String get contextCostTotal => 'Conversation cost';

  @override
  String get contextCostEstimated => 'Estimated conversation cost';

  @override
  String get contextCostPartial => 'Conversation cost (incomplete)';

  @override
  String get contextCostUnknown => 'Cost unavailable';

  @override
  String contextCostPartialKnown(String amount) {
    return 'Priced so far: $amount';
  }

  @override
  String contextCostUnknownCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages could not be priced',
      one: '1 message could not be priced',
    );
    return '$_temp0';
  }

  @override
  String contextCostActualBreakdown(String actual, String estimated) {
    return 'Actual $actual · Estimated ~$estimated';
  }

  @override
  String contextCostByokFee(String amount) {
    return 'OpenRouter BYOK fee $amount (upstream billed separately)';
  }

  @override
  String contextCostGoAllowance(String amount) {
    return 'Go allowance $amount';
  }

  @override
  String get contextCostNoUsage => 'No usage data for this conversation';

  @override
  String get storageSpaceSubCachePricing => 'Pricing cache';

  @override
  String get settingsPageMemory => 'Memory';

  @override
  String get memorySettingsTitle => 'Memory';

  @override
  String get memorySettingsMaxItemsTitle => 'Entries injected per type';

  @override
  String memorySettingsMaxItemsSubtitle(int count) {
    return 'Current cap: $count. Extra entries switch that type to summary mode; the model can page through them with memory_read.';
  }

  @override
  String get memorySettingsFullInjectionTitle => 'Inject all entries';

  @override
  String get memorySettingsFullInjectionSubtitle =>
      'Selected types ignore the per-type cap.';

  @override
  String get memorySettingsOrganizeModelTitle => 'Organize model';

  @override
  String get memorySettingsOrganizeModelSubtitle =>
      'Only used by the manual Organize memory action.';

  @override
  String memorySettingsMigrated(int count) {
    return 'Imported $count legacy memories';
  }

  @override
  String get memorySettingsCustom => 'Custom…';

  @override
  String get memorySettingsGlobalEntriesTitle => 'Global memories';

  @override
  String get memorySettingsNotSet => 'Not set';

  @override
  String get memorySettingsReset => 'Reset';

  @override
  String get memoryWriteScopeTitle => 'Write scope';

  @override
  String get memoryWriteScopeAlwaysGlobal => 'Always global';

  @override
  String get memoryWriteScopeAlwaysAssistant => 'Always this assistant';

  @override
  String get memoryWriteScopeToolDefaultGlobal =>
      'Model chooses (default global)';

  @override
  String get memoryWriteScopeToolDefaultAssistant =>
      'Model chooses (default this assistant)';

  @override
  String get memoryDedupeTitle => 'Dedupe mode';

  @override
  String get memoryDedupeStrict => 'Strict (exact match)';

  @override
  String get memoryDedupeLlm => 'Smart (LLM merge)';

  @override
  String get memoryOrganizeButton => 'Organize memory';

  @override
  String get memoryOrganizeRunning => 'Organizing…';

  @override
  String get memoryOrganizeNoModel =>
      'Select an organize model in Settings → Memory first.';

  @override
  String get memoryOrganizeNoModelShort => 'No model';

  @override
  String get memoryOrganizeNoHistory =>
      'No conversation history for this assistant yet.';

  @override
  String get memoryOrganizeFailed =>
      'Memory organization failed. Try again later.';

  @override
  String get memoryOrganizeGated => 'Nothing new worth remembering.';

  @override
  String memoryOrganizeSummary(int extracted, int merged, int skipped) {
    return 'Extracted $extracted, merged $merged, skipped $skipped';
  }

  @override
  String get memoryArchivedTitle => 'Archived';

  @override
  String get memoryRestore => 'Restore';

  @override
  String get memoryDeleteForever => 'Delete permanently';

  @override
  String get memoryEditType => 'Type';

  @override
  String get memoryEditScope => 'Scope';

  @override
  String get memoryEditContentHint => 'Memory content';

  @override
  String get memoryTypeIdentity => 'Identity';

  @override
  String get memoryTypeWorkflow => 'Workflow';

  @override
  String get memoryTypeVoice => 'Voice';

  @override
  String get memoryTypeInstruction => 'Instruction';

  @override
  String get memoryScopeGlobal => 'Global';

  @override
  String get memoryScopeAssistant => 'Assistant';

  @override
  String get chatMessageWidgetMemoryRead => 'Read memories';

  @override
  String get chatMessageWidgetMemoryUpdate => 'Updated memory';

  @override
  String get chatMessageWidgetMemoryEdit => 'Edited memory';

  @override
  String get chatMessageWidgetMemoryDelete => 'Archived memory';

  @override
  String get devPreviewTitle => 'Site preview';

  @override
  String get devPreviewMenuEntry => 'Preview site';

  @override
  String get devPreviewOpenInPanel => 'Open in preview panel';

  @override
  String get devPreviewEmptyTitle => 'Nothing open yet';

  @override
  String get devPreviewEmptyHint =>
      'Preview a real page, not just a file. CSS, JS, images and fonts load from the workspace root, and the page reloads automatically after edits.';

  @override
  String get devPreviewEntryPoints => 'HTML pages in this workspace';

  @override
  String get devPreviewNoEntryPoints =>
      'No HTML files found yet. Ask the model to create index.html, then rescan.';

  @override
  String get devPreviewRescan => 'Rescan';

  @override
  String get devPreviewOpenFailed =>
      'Could not start the preview server. Check that the workspace folder is accessible, then retry.';

  @override
  String get devPreviewSessionClosed =>
      'Preview server stopped. Reopen the preview to continue.';

  @override
  String get devPreviewWorkspaceMissing =>
      'Enable the workspace for this conversation first.';

  @override
  String get devPreviewNotSupported =>
      'Site preview is not available on Linux. Open the page in your browser instead.';

  @override
  String get devPreviewConsoleTitle => 'Console';

  @override
  String get devPreviewConsoleErrors => 'Errors';

  @override
  String get devPreviewConsoleWarnings => 'Warnings';

  @override
  String get devPreviewConsoleAll => 'All';

  @override
  String get devPreviewConsoleClear => 'Clear console';

  @override
  String get devPreviewConsoleClose => 'Hide console';

  @override
  String get devPreviewViewportDesktop => 'Desktop';

  @override
  String get devPreviewViewportTablet => 'Tablet';

  @override
  String get devPreviewViewportMobile => 'Phone';

  @override
  String get contextUsageEstimatedBadge => '≈ estimated';

  @override
  String get toolNameFileRead => 'Read file';

  @override
  String get toolNameFileWrite => 'Write file';

  @override
  String get toolNameFileAppend => 'Append to file';

  @override
  String get toolNameFileEdit => 'Edit file';

  @override
  String get toolNameFilePatch => 'Apply patch';

  @override
  String get toolNameFileDelete => 'Delete file';

  @override
  String get toolNameFileList => 'List folder';

  @override
  String get toolNameFileMkdir => 'Create folder';

  @override
  String get toolNameFileInfo => 'File info';

  @override
  String get toolNameFileMove => 'Move file';

  @override
  String get toolNameFileCopy => 'Copy file';

  @override
  String get toolNameFileSearch => 'Find files';

  @override
  String get toolNameFileGrep => 'Search contents';

  @override
  String get toolNameFileViewImage => 'View image';

  @override
  String get toolNameFileExtractText => 'Extract text';

  @override
  String get toolNameFileExtractZip => 'Extract archive';

  @override
  String get toolNameFileCreatePdf => 'Create PDF';

  @override
  String get toolNameConsoleErrors => 'Read console errors';

  @override
  String get toolNameShellRun => 'Run shell command';

  @override
  String get toolNameSearchWeb => 'Web search';

  @override
  String get toolNameWebFetch => 'Read page';

  @override
  String get toolNameSkill => 'Load skill';

  @override
  String get toolNameRecentChatsSearch => 'Search past chats';

  @override
  String get toolNameRecentChatsRead => 'Read past chat';

  @override
  String get toolNameBuiltinSearch => 'Built-in search';

  @override
  String get toolNameIllustrate => 'Find images';

  @override
  String get toolGroupRead => 'Read & inspect';

  @override
  String get toolGroupReadDescription =>
      'Open, list, and inspect files in the workspace.';

  @override
  String get toolGroupWrite => 'Write & edit';

  @override
  String get toolGroupWriteDescription =>
      'Create, edit, patch, and organize file content.';

  @override
  String get toolGroupSearch => 'Search';

  @override
  String get toolGroupSearchDescription =>
      'Find files by name or search inside their contents.';

  @override
  String get toolGroupOrganize => 'Organize';

  @override
  String get toolGroupOrganizeDescription =>
      'Delete, move, and copy files or folders.';

  @override
  String get toolGroupDocuments => 'Documents';

  @override
  String get toolGroupDocumentsDescription =>
      'Extract text, unpack archives, and render PDFs.';

  @override
  String get toolGroupSystem => 'System';

  @override
  String get toolGroupSystemDescription =>
      'Shell commands and live-preview console output.';

  @override
  String get toolGroupOther => 'Other';

  @override
  String get toolGroupOtherDescription => 'Tools without a display group yet.';

  @override
  String get toolDescFilePatch =>
      'Applies a unified diff to one file; the path argument wins over the diff header.';

  @override
  String get toolDescFileExtractText =>
      'Extracts text from PDF, DOCX, PPTX, or XLSX, page by page.';

  @override
  String get toolDescFileExtractZip =>
      'Unpacks a .zip inside the workspace; entries are boundary-checked.';

  @override
  String get toolDescFileCreatePdf =>
      'Renders Markdown to a PDF with correct Chinese text.';

  @override
  String get toolDescConsoleErrors =>
      'Reads console errors captured by the live site preview.';

  @override
  String get chatMessageWidgetToolImageNotSent => 'Image not sent to model';

  @override
  String get chatMessageWidgetToolImageNotSentModel =>
      'This model cannot receive images.';

  @override
  String get chatMessageWidgetToolImageNotSentSetting =>
      'Tool image sending is off in settings.';

  @override
  String get chatMessageWidgetToolImageNotSentTransport =>
      'This provider cannot receive images in tool results.';

  @override
  String get chatMessageWidgetToolImageNotSentUnavailable =>
      'The image was missing, changed, or could not be read.';

  @override
  String get chatMessageWidgetToolImageNotSentProvider =>
      'The provider rejected the image; retried without it.';

  @override
  String get chatMessageWidgetToolImageNotSentLimit =>
      'The per-request image limit was reached.';

  @override
  String get chatMessageWidgetGeneratedImage => 'Generated image';

  @override
  String get toolNameShellExec => 'Run shell command';

  @override
  String get androidShellTitle => 'Android Shell';

  @override
  String get androidShellPageTitle => 'Android Shell (PRoot)';

  @override
  String get androidShellStatusNotInstalled => 'Not installed';

  @override
  String get androidShellStatusNeedsRepair => 'Repair needed';

  @override
  String get androidShellStatusReady => 'Ready';

  @override
  String get androidShellStatusInstalling => 'Installing';

  @override
  String get androidShellStatusUnsupported => 'Unsupported on this device';

  @override
  String get androidShellEnvironmentSubtitle =>
      'PRoot Ubuntu environment for workspace shell commands.';

  @override
  String get androidShellInstall => 'Install';

  @override
  String get androidShellRepair => 'Reinstall';

  @override
  String get androidShellCancel => 'Cancel';

  @override
  String get androidShellRemove => 'Remove';

  @override
  String get androidShellRemoveTitle => 'Remove Android Shell?';

  @override
  String get androidShellRemoveMessage =>
      'This deletes the installed Ubuntu rootfs and its runtime files. Workspace files are not affected.';

  @override
  String get androidShellRemoveConfirm => 'Remove';

  @override
  String get androidShellVersion => 'Installed at';

  @override
  String get androidShellDiskUsage => 'Installed size';

  @override
  String get androidShellFreeSpace => 'Free space';

  @override
  String get androidShellInstalling => 'Installing Android Shell…';

  @override
  String get androidShellStageVerify => 'Verifying package…';

  @override
  String get androidShellStageExtract => 'Extracting rootfs…';

  @override
  String get androidShellStagePatch => 'Configuring rootfs…';

  @override
  String get androidShellStageActivate => 'Activating rootfs…';

  @override
  String get androidShellStageReady => 'Ready';

  @override
  String get androidShellForegroundOnly => 'Foreground only';

  @override
  String get androidShellForegroundOnlyBody =>
      'One command runs at a time. Background jobs are not supported, and closing the app may stop a running command.';

  @override
  String get androidShellNotSandbox => 'Not a security sandbox';

  @override
  String get androidShellNotSandboxBody =>
      'Commands run with the app\'s permissions and can access the bound workspace. Approve only commands you trust.';

  @override
  String get androidShellExternal => 'Shared-storage limits';

  @override
  String get androidShellExternalBody =>
      'External workspaces are mounted read/write but do not support executable bits or symlinks (FUSE noexec). Keep scripts and builds in the app-private workspace. If an external workspace cannot be read, grant All files access in Android Settings → Special app access.';

  @override
  String get androidShellLicenses => 'Third-party notices';

  @override
  String get androidShellLicensesBody =>
      'PRoot (GPL-2.0-or-later), libtalloc (LGPL-3.0-or-later), libandroid-shmem (Apache-2.0), and the Ubuntu Base rootfs. Source and license details are in THIRD_PARTY_NOTICES.md.';

  @override
  String get androidShellUnsupportedBody =>
      'This build requires an arm64 Android device with the PRoot native libraries. The tool stays disabled elsewhere.';

  @override
  String androidShellInstallFailed(String error) {
    return 'Android Shell installation failed: $error';
  }

  @override
  String get composerQueueTooltip => 'Queue (Enter)';

  @override
  String get composerSendNowTooltip => 'Send now (Ctrl/Cmd+Enter)';

  @override
  String get composerSendNowAttachmentsHint => 'Attachments can only be queued';

  @override
  String get composerSendNowCommandHint => 'Slash commands can only be queued';

  @override
  String get composerSendNowDelegationHint =>
      'Subagent mentions can only be queued';

  @override
  String get composerSendNowConversationHint =>
      'Conversation references can only be queued';

  @override
  String get composerSendNowTeamHint => 'Unavailable during AI Team';

  @override
  String queueDockTitle(int n) {
    return '$n queued';
  }

  @override
  String get queueDockPausedHint =>
      'Paused — a stopped turn doesn\'t auto-resume; tap Resume or send a message';

  @override
  String get queueDockResume => 'Resume';

  @override
  String get queueDockSendNow => 'Send now';

  @override
  String get queueDockSendNowIdle => 'Only while a turn is running';

  @override
  String get queueDockEdit => 'Edit text';

  @override
  String get queueDockEditSave => 'Save';

  @override
  String get queueDockRemove => 'Remove';

  @override
  String get queueDockPromote => 'Move to front';

  @override
  String get queueDockSendFailed =>
      'Queued message failed to send; moved back to the front';

  @override
  String subagentTraceMore(String count) {
    return '(+$count more)';
  }

  @override
  String get subagentTraceTitle => 'Helper trace';

  @override
  String subagentTraceSteps(String count) {
    return '$count steps';
  }

  @override
  String subagentTraceToolCalls(String count) {
    return '$count calls';
  }

  @override
  String subagentTraceTokens(String tokens) {
    return '$tokens tokens';
  }

  @override
  String get subagentTraceEmpty => 'No tool calls recorded.';

  @override
  String get subagentTraceRunning => 'Running…';

  @override
  String subagentTraceStepMeta(String ms, String chars) {
    return '$ms ms · $chars chars';
  }

  @override
  String subagentTraceRunningTool(String tool) {
    return 'Running $tool…';
  }

  @override
  String subagentDelegatedTo(String name) {
    return 'Delegated to $name';
  }

  @override
  String get subagentDelegatedContinue => 'Continue';

  @override
  String get subagentDelegatedContinueHint => 'Ask a follow-up in this session';

  @override
  String get subagentDelegatedFailed =>
      'The subagent could not complete this task.';

  @override
  String get subagentDelegatedEmpty => 'The subagent returned no result.';

  @override
  String get toolNameDelegateSubagent => 'Delegated subagent';

  @override
  String get subagentProfilesTitle => 'Subagent profiles';

  @override
  String get subagentProfilesDescription =>
      'Named helpers decide the tool set, permissions and model used by spawn_subagent.';

  @override
  String get subagentMaxConcurrencyTitle => 'Maximum parallelism';

  @override
  String get subagentMaxConcurrencySubtitle =>
      'Only pure-read helpers (file and web reads) may run in parallel within one workspace; helpers that write, use an MCP tool or run shell commands always serialize, and a provider that answers HTTP 429 falls back to one helper at a time.';

  @override
  String get subagentMaxConcurrencySerialOption => '1 · serial';

  @override
  String get subagentProfileNew => 'New profile';

  @override
  String get subagentProfileEdit => 'Edit profile';

  @override
  String get subagentProfileName => 'Name';

  @override
  String get subagentProfileNameHint => 'e.g. Test runner';

  @override
  String get subagentProfileDescriptionLabel => 'Description';

  @override
  String get subagentProfileInstructions => 'Instructions';

  @override
  String get subagentProfileInstructionsHint =>
      'Extra guidance injected into the helper\'s system prompt.';

  @override
  String get subagentProfileAllowedTools => 'Allowed tools';

  @override
  String get subagentProfileToolsAll => 'All tools';

  @override
  String get subagentProfileToolsCustom => 'Only selected tools';

  @override
  String get subagentProfileToolsNone => 'No tools';

  @override
  String get subagentProfileToolsNoneShort => 'No tools';

  @override
  String get subagentProfileToolsScopedMcp => 'Chrome DevTools';

  @override
  String get subagentProfileToolsAllHint =>
      'Allows every eligible child tool (including read and web tools when Read-only is enabled).';

  @override
  String get subagentProfileToolsCustomHint =>
      'Only the checked tools and custom tool names below may run. All other tools are blocked.';

  @override
  String get subagentProfileToolsNoneHint =>
      'Disables all tools for this profile (pure reasoning from the prompt and inherited context).';

  @override
  String get subagentProfileToolsScopedOnly => 'Only Chrome DevTools';

  @override
  String get subagentProfileToolsScopedOnlyHint =>
      'Uses the on-demand Chrome DevTools MCP tools only; no parent tools are added. Tick read-only tools below if you also want workspace context.';

  @override
  String get subagentProfileToolsCustomEmptyWarning =>
      'No tools selected yet — saving now will disable all tools for this profile.';

  @override
  String get subagentProfileReadOnly => 'Read-only';

  @override
  String get subagentProfileReadOnlySubtitle =>
      'Always blocks write, shell, and memory-write tools. Read and web tools stay available unless restricted below.';

  @override
  String get subagentProfileModel => 'Model';

  @override
  String get subagentProfileProvider => 'Provider';

  @override
  String get subagentProfileFollowConversation => 'Follow conversation';

  @override
  String get subagentProfileMaxSteps => 'Max steps';

  @override
  String get subagentProfileMaxStepsHint =>
      'Default 50 (leave empty for default)';

  @override
  String get subagentProfileTokenBudget => 'Token budget';

  @override
  String get subagentProfileTokenBudgetHint =>
      'Unlimited (leave empty for no limit)';

  @override
  String get subagentProfileDelete => 'Delete';

  @override
  String get subagentProfileDeleteConfirm => 'Delete this profile?';

  @override
  String get subagentProfileDuplicate => 'Duplicate';

  @override
  String get subagentProfileReset => 'Reset to default';

  @override
  String get subagentProfileSave => 'Save';

  @override
  String get subagentProfileCancel => 'Cancel';

  @override
  String get subagentProfileBuiltIn => 'Built-in';

  @override
  String get subagentProfileCustom => 'Custom';

  @override
  String get subagentProfileNameRequired => 'Enter a name.';

  @override
  String get subagentProfileIdInvalid =>
      'ID must be lowercase letters, numbers, - or _ (max 40).';

  @override
  String get subagentProfileIdInUse =>
      'A profile with this name already exists. Choose another name.';

  @override
  String get subagentProfileModelPair =>
      'Choose both a provider and a model, or follow the conversation.';

  @override
  String get subagentProfileCustomTools => 'Other tool names';

  @override
  String get subagentProfileCustomToolsHint =>
      'Comma-separated; use this for MCP or memory tools.';

  @override
  String get subagentProfileWriteBlocked => 'Blocked by read-only.';

  @override
  String get subagentProfileProviderMissing =>
      'The selected provider is no longer available (deleted or disabled). Choose another one or follow the conversation.';

  @override
  String get subagentProfileNoEnabledModels =>
      'No enabled models for this provider. Add or enable a model in Providers first.';

  @override
  String get subagentProfileModelUnavailable =>
      'This model is no longer enabled. Pick another model.';

  @override
  String get subagentProfileMaxStepsRange =>
      'Max steps must be a positive number.';

  @override
  String get subagentProfileTokenBudgetRange =>
      'Token budget must be a positive number.';

  @override
  String get subagentProfileValueTooLong => 'This value is too long.';

  @override
  String get subagentProfileIdReserved =>
      'This id is reserved by a built-in profile.';

  @override
  String get subagentProfileLimitReached => 'Limit reached (20 profiles).';

  @override
  String subagentProfileToolsCount(String count) {
    return '$count tools';
  }

  @override
  String get addonsSubagentEnable => 'Enable subagents';

  @override
  String addonsSubagentProfileCount(String count) {
    return '$count profiles';
  }

  @override
  String get addonsSubagentPickHint => 'Pick a profile to insert an @mention.';

  @override
  String get subagentProfileContextMode => 'Context inheritance';

  @override
  String get subagentProfileContextNone => 'Isolated (none)';

  @override
  String get subagentProfileContextToolResults => 'Tool results only';

  @override
  String get subagentProfileContextConversationOnly => 'Conversation only';

  @override
  String get subagentProfileContextConversation =>
      'Conversation + tool results';

  @override
  String get subagentProfileContextFull => 'Full fork (prompt cache)';

  @override
  String get subagentProfileContextNoneHint =>
      'Starts fresh with only the task and workspace brief.';

  @override
  String get subagentProfileContextToolResultsHint =>
      'Shares recent parent tool outputs without parent reasoning (best for reviewers).';

  @override
  String get subagentProfileContextConversationOnlyHint =>
      'Shares a bounded snapshot of recent conversation prose without raw tool outputs.';

  @override
  String get subagentProfileContextConversationHint =>
      'Shares a bounded summary of recent conversation and tool outputs (uses more tokens).';

  @override
  String get subagentProfileContextFullHint =>
      'Inherits the parent prompt, tools, and memory verbatim so same-model runs share prompt cache (cross-model falls back to Conversation + tool results).';

  @override
  String get composerAutocompleteNoSkills => 'No matching skills';

  @override
  String get composerAutocompleteNoSubagents => 'No matching subagents';

  @override
  String get composerAutocompleteNoConversations => 'No matching conversations';

  @override
  String get composerAutocompleteConversations => 'Conversations';

  @override
  String get composerAutocompleteConversationsHint =>
      'Reference an earlier conversation';

  @override
  String get toolNameReadConversation => 'Read conversation';

  @override
  String get defaultModelPageImageModelTitle => 'Image generation model';

  @override
  String get defaultModelPageImageModelSubtitle =>
      'Used by the generate_image tool. OpenAI-compatible image models, Gemini Nano Banana (8K and transparent output on Nano Banana 3), xAI Grok Imagine, Seedream (Ark), Qwen-Image and OpenRouter image models.';

  @override
  String get defaultModelPageImageModelNone =>
      'Not set — choose a model when needed';

  @override
  String get defaultModelPageImageModelUnavailable =>
      'Selected model is not available for image generation. Choose another model.';

  @override
  String get defaultModelPageImageModelEmpty =>
      'No compatible image model. Add an image model (OpenAI-compatible, Gemini Nano Banana, xAI Grok Imagine, Seedream, Qwen-Image or OpenRouter) in Provider settings.';

  @override
  String get defaultModelPageImageModelEditUnsupported =>
      'Selected model can generate images but cannot use source images. Choose a model that accepts reference images.';

  @override
  String get builtInToolGenerateImageName => 'Image generation';

  @override
  String get addonsGenerateImageSubtitle =>
      'Generate images, or use source images as references.';

  @override
  String get addonsGenerateImageNoModel => 'No model';

  @override
  String get toolNameGenerateImage => 'Generate image';

  @override
  String get imageToolSelectModelTitle => 'Choose an image model';

  @override
  String get imageToolSelectModelBody =>
      'Select an image model to continue. The model is used only for image generation and image-to-image.';

  @override
  String get imageToolSelectModelButton => 'Select model';

  @override
  String imageToolSelectedModel(String model) {
    return 'Selected: $model';
  }

  @override
  String get imageToolRetryButton => 'Retry';

  @override
  String get imageToolNoCompatibleModels =>
      'No compatible image model. Add one in Provider settings.';

  @override
  String get imageToolOpenProviderSettings => 'Open Provider settings';

  @override
  String imageToolSourceCount(int count) {
    return 'With $count source images';
  }

  @override
  String get imageToolResendHint =>
      'Model selected. Send your request again to continue.';

  @override
  String get subagentProfileImageGeneration => 'Image generation';

  @override
  String get subagentProfileImageGenerationSubtitle =>
      'Allow this profile to call generate_image. Uses the model in Settings > Default Models. Read-only profiles cannot use it.';

  @override
  String get subagentProfileImageGenerationNoModel =>
      'No image model selected. Choose one in Default Models before using this profile.';

  @override
  String get sketchTooltip => 'Sketch';

  @override
  String get sketchTitle => 'Sketch';

  @override
  String get sketchInsert => 'Insert';

  @override
  String get sketchCancel => 'Cancel';

  @override
  String get sketchDiscardTitle => 'Discard sketch?';

  @override
  String get sketchDiscardBody => 'Your drawing will be lost.';

  @override
  String get sketchDiscardConfirm => 'Discard';

  @override
  String get sketchUndo => 'Undo';

  @override
  String get sketchRedo => 'Redo';

  @override
  String get sketchClear => 'Clear';

  @override
  String get sketchClearConfirmTitle => 'Clear canvas?';

  @override
  String get sketchClearConfirmBody =>
      'You can undo this with the undo button.';

  @override
  String get sketchPaper => 'Canvas';

  @override
  String get sketchPaperSquare => 'Square (1:1)';

  @override
  String get sketchPaper4x3 => 'Landscape (4:3)';

  @override
  String get sketchPaper3x4 => 'Portrait (3:4)';

  @override
  String get sketchPaper16x9 => 'Wide (16:9)';

  @override
  String get sketchPaper9x16 => 'Tall (9:16)';

  @override
  String get sketchPaperFit => 'Fit screen';

  @override
  String get sketchBackground => 'Background';

  @override
  String get sketchBackgroundPick => 'Use a photo';

  @override
  String get sketchBackgroundRemove => 'Remove background';

  @override
  String get sketchBackgroundDecodeFailed => 'Couldn\'t load this image.';

  @override
  String get sketchBackgroundTooLarge => 'Image is too large (max 20 MB).';

  @override
  String get sketchToolPen => 'Pen';

  @override
  String get sketchToolMarker => 'Marker';

  @override
  String get sketchToolFlat => 'Flat pen';

  @override
  String get sketchToolCalligraphy => 'Calligraphy brush';

  @override
  String get sketchToolHighlighter => 'Highlighter';

  @override
  String get sketchToolDashed => 'Dashed';

  @override
  String get sketchToolEraser => 'Eraser';

  @override
  String get sketchToolText => 'Text';

  @override
  String get sketchToolSelect => 'Select';

  @override
  String get sketchWidth => 'Width';

  @override
  String get sketchCustomColor => 'Custom color';

  @override
  String get sketchTextHint => 'Enter text';

  @override
  String get sketchTextConfirm => 'Done';

  @override
  String get sketchDeleteSelection => 'Delete selection';

  @override
  String get sketchCanvasLabel => 'Drawing canvas';

  @override
  String get sketchEmptyHint => 'Draw something here';

  @override
  String get sketchAnnotateHint => 'Draw on the image';

  @override
  String get sketchExporting => 'Exporting…';

  @override
  String get sketchCanvasFull => 'Canvas is full.';

  @override
  String get sketchExportFailed => 'Couldn\'t export the sketch.';

  @override
  String get sketchExportTooLarge => 'Sketch is too large.';

  @override
  String sketchSaveFailed(String error) {
    return 'Couldn\'t save the sketch: $error';
  }

  @override
  String get sketchAnnotateTooltip => 'Draw on this image';

  @override
  String get sketchAnnotateUnsupported => 'This image can\'t be annotated.';

  @override
  String get sketchChangePaperConfirmTitle => 'Change canvas?';

  @override
  String get sketchChangePaperConfirmBody =>
      'Changing the canvas or background clears the drawing. This can\'t be undone.';

  @override
  String get sketchChangePaperConfirm => 'Continue';

  @override
  String get sketchToolCrop => 'Crop';

  @override
  String get sketchCropTitle => 'Crop image';

  @override
  String get sketchCropApply => 'Apply';

  @override
  String get sketchCropReset => 'Reset';

  @override
  String get sketchCropRatioFree => 'Free';

  @override
  String get sketchCropRatioOriginal => 'Original';

  @override
  String get sketchWidthThin => 'Thin';

  @override
  String get sketchWidthMedium => 'Medium';

  @override
  String get sketchWidthThick => 'Thick';

  @override
  String get videoModelBadge => 'Video';

  @override
  String get videoComposerHintNoContext =>
      'Describe the video (each generation is independent and does not read chat history).';

  @override
  String get videoOptionAspectRatio => 'Aspect ratio';

  @override
  String get videoOptionDuration => 'Duration';

  @override
  String get videoOptionResolution => 'Resolution';

  @override
  String get videoOptionAuto => 'Auto';

  @override
  String get videoOptionAutoFromFirstFrame => 'Auto (from first frame)';

  @override
  String get videoInputModeTitle => 'Input mode';

  @override
  String get videoInputModeText => 'Text only';

  @override
  String get videoInputModeFrames => 'First/last frames';

  @override
  String get videoInputModeReferences => 'Reference images';

  @override
  String get videoFirstFrame => 'First frame';

  @override
  String get videoLastFrame => 'Last frame';

  @override
  String videoReferenceCount(int count, int max) {
    return '$count/$max';
  }

  @override
  String get videoGenerateButton => 'Generate video';

  @override
  String get videoJobSubmitting => 'Submitting…';

  @override
  String get videoJobGenerating => 'Generating video…';

  @override
  String get videoJobDownloading => 'Downloading video…';

  @override
  String get videoJobSucceeded => 'Video ready';

  @override
  String get videoJobFailed => 'Generation failed';

  @override
  String get videoJobCancelled => 'Generation cancelled';

  @override
  String get videoJobInterrupted => 'Generation interrupted';

  @override
  String get videoJobCancel => 'Cancel';

  @override
  String get videoJobRetryDownload => 'Retry download';

  @override
  String get videoJobRegenerate => 'Generate again';

  @override
  String get videoJobRegenerateCostHint =>
      'Generating again starts a new job and may be billed again.';

  @override
  String get videoJobOpenFailed => 'Could not open the video.';

  @override
  String get videoJobFileMissing =>
      'The local video file is no longer available.';

  @override
  String get videoJobStillGenerating => 'The video is still generating.';

  @override
  String get videoSourceTooLarge =>
      'Source images exceed the size limit (max 10 MB each, 20 MB total).';

  @override
  String get videoFirstFrameRequired => 'Select a first frame to continue.';

  @override
  String get videoModelUnavailable =>
      'This video model is unavailable. Check provider settings.';

  @override
  String get videoErrorAuth =>
      'Video authentication failed. Check the provider API key.';

  @override
  String get videoErrorQuota => 'Video quota or balance is insufficient.';

  @override
  String get videoErrorRateLimit =>
      'Video rate limit reached. Wait a moment and try again.';

  @override
  String get videoErrorFailed => 'Video generation failed.';

  @override
  String get videoJobLocalQueued => 'Queued on this device';

  @override
  String get videoJobRemoteQueued => 'Queued in the cloud';

  @override
  String get videoConversationGenerating => 'Video generating';

  @override
  String get videoConversationDone => 'Video ready';

  @override
  String get videoSaveAs => 'Save as…';

  @override
  String get videoShowInFolder => 'Show in folder';

  @override
  String get videoLoadPrompt => 'Load prompt to edit';

  @override
  String get videoSwapFrames => 'Swap first/last';

  @override
  String get videoSendBlockedTextStreaming =>
      'Stop or wait for the current text reply first.';

  @override
  String get videoDocumentNotSupported =>
      'Video models do not support document attachments. Remove them to send.';

  @override
  String videoBudgetUsage(String used, String max) {
    return '$used / $max MB';
  }

  @override
  String get videoProtocolLabel => 'Video protocol';

  @override
  String get videoProtocolAuto => 'Auto';

  @override
  String get videoProtocolArk => 'Ark Video';

  @override
  String get videoProtocolRelayHint =>
      'This model may be on a self-hosted relay. To use the Ark video protocol, choose Ark Video in Advanced settings.';

  @override
  String get videoImageSourceTitle => 'Choose image source';

  @override
  String get videoErrorRestoredInterrupted =>
      'This generation was interrupted when the app closed. Generate again to retry.';

  @override
  String get videoErrorTaskExpired => 'The remote video task has expired.';

  @override
  String videoDurationSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get videoOptionNotSupported =>
      'This option is not supported by the selected model.';

  @override
  String get videoImageNotSupported =>
      'This model cannot use the attached image. Remove it or change the input mode.';

  @override
  String get videoImageSlotFull => 'The frame slots are already full.';

  @override
  String get videoReferenceLimit =>
      'Reached the reference image limit; extra images were ignored.';

  @override
  String get videoJobPlay => 'Play';

  @override
  String get videoJobShare => 'Share';

  @override
  String get videoJobMore => 'More';

  @override
  String get videoJobCopyPrompt => 'Copy prompt';

  @override
  String get videoJobDelete => 'Delete';

  @override
  String get videoJobPrompt => 'Prompt';

  @override
  String get videoJobOptions => 'Options';

  @override
  String get videoJobModel => 'Model';

  @override
  String videoJobMissingSources(int count) {
    return 'Some source images are missing from disk ($count).';
  }

  @override
  String get videoJobDeleteTitle => 'Delete video?';

  @override
  String get videoJobDeleteBody =>
      'This removes the video, its prompt, and local files.';

  @override
  String get storageSpaceCategoryVideos => 'Videos';
}
