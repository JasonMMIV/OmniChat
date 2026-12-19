// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'OmniChat';

  @override
  String get settingsPageTitle => '设置';

  @override
  String get settingsPageGeneralSection => '通用设置';

  @override
  String get settingsPageColorMode => '颜色模式';

  @override
  String get settingsPageDarkMode => '深色';

  @override
  String get settingsPageLightMode => '浅色';

  @override
  String get settingsPageSystemMode => '跟随系统';

  @override
  String get settingsPageDisplay => '显示设置';

  @override
  String get settingsPageDisplayDescription => 'Customize UI and font';

  @override
  String get settingsPageAssistant => '项目';

  @override
  String get settingsPageAssistantDescription => 'Configure default parameters';

  @override
  String get settingsPageModelsServicesSection => '模型与服务';

  @override
  String get settingsPageDefaultModel => '默认模型';

  @override
  String get settingsPageDefaultModelDescription => 'Select global chat model';

  @override
  String get settingsPageProviders => '供应商';

  @override
  String get settingsPageProvidersDescription => 'Manage API keys and models';

  @override
  String get settingsPageSearch => '搜索服务';

  @override
  String get settingsPageSearchDescription => 'Configure search engines';

  @override
  String get settingsPageTts => '语音朗读';

  @override
  String get settingsPageTtsDescription => 'Text-to-Speech configuration';

  @override
  String get settingsPageVoiceServices => '语音服务';

  @override
  String get settingsPageVoiceServicesDescription =>
      'Speech synthesis and recognition';

  @override
  String get settingsPageVoiceCall => '即时语音通话';

  @override
  String get settingsPageStt => '语音识别';

  @override
  String get settingsPageSttDescription => 'Speech-to-Text configuration';

  @override
  String get settingsPageMcp => 'MCP';

  @override
  String get settingsPageMcpDescription => 'Model Context Protocol';

  @override
  String get settingsPageQuickPhrase => '快捷短语';

  @override
  String get settingsPageQuickPhraseDescription => 'Manage shortcuts';

  @override
  String get settingsPageInstructionInjection => '指令注入';

  @override
  String get settingsPageInstructionInjectionDescription => 'System prompts';

  @override
  String get settingsPageAiTeam => 'AI 团队';

  @override
  String get settingsPageAiTeamDescription => 'Mixture of Agents';

  @override
  String get settingsPageApproval => '审批与安全';

  @override
  String get settingsPageApprovalDescription => '工具审批政策';

  @override
  String get settingsPageNetworkProxy => '网络代理';

  @override
  String get settingsPageNetworkProxyDescription => 'Proxy configuration';

  @override
  String get settingsPageDataSection => '数据设置';

  @override
  String get settingsPageBackup => '数据备份';

  @override
  String get settingsPageBackupDescription => 'Import/Export data';

  @override
  String get settingsPageChatStorage => '聊天记录存储';

  @override
  String get settingsPageChatStorageDescription => 'Manage space usage';

  @override
  String get settingsPageAboutSection => '关于';

  @override
  String get settingsPageAbout => '关于';

  @override
  String get settingsPageAboutDescription => 'Version info and more';

  @override
  String get settingsPageBackButton => '返回';

  @override
  String get settingsPageWarningMessage => '部分服务未配置，某些功能可能不可用';

  @override
  String get settingsPageCalculating => '统计中…';

  @override
  String settingsPageFilesCount(int count, String size) {
    return '共 $count 个文件 · $size';
  }

  @override
  String get homePageNewChat => 'New Chat';

  @override
  String get homePageSettings => 'Settings';

  @override
  String get homePageCancel => '取消';

  @override
  String get homePageConfirm => 'Confirm';

  @override
  String get homePageDelete => '删除';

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
  String get aboutPageVersion => '版本';

  @override
  String get aboutPageSystem => '系统';

  @override
  String get aboutPageAppDescription => '开源AI 项目';

  @override
  String get aboutPageLicense => '许可证';

  @override
  String get aboutPageOpenSourceLicenses => '开源软件许可';

  @override
  String get aboutPagePrivacyPolicy => 'Privacy Policy';

  @override
  String get aboutPageTermsOfService => 'Terms of Service';

  @override
  String get aboutPageEasterEggButton => '好的';

  @override
  String get requestLogSettingTitle => '请求日志打印';

  @override
  String get requestLogSettingSubtitle => '开启后会将请求/响应详情写入 logs/logs.txt';

  @override
  String get flutterLogSettingTitle => '应用日志打印';

  @override
  String get flutterLogSettingSubtitle =>
      '开启后会将 Flutter 错误与 print 输出写入 logs/flutter_logs.txt';

  @override
  String get providersPageSiliconFlowName => '硅基流动';

  @override
  String get providersPageAliyunName => '阿里云千问';

  @override
  String get providersPageZhipuName => '智谱';

  @override
  String get providersPageByteDanceName => '火山引擎';

  @override
  String get providerDetailPageApiBaseUrlLabel => 'API Base URL';

  @override
  String get providerDetailPageRequestUrlLabel => '請求 URL';

  @override
  String get providerDetailPageAutoVersionLabel => '自動補齊版本';

  @override
  String get providerDetailPageAutoVersionAdded => '已補齊 API 版本';

  @override
  String get providerDetailPageTestFailureDetailsLabel => '伺服器回應';

  @override
  String get providerDetailPageLocationLabel => '区域 Location';

  @override
  String get providerDetailPageProjectIdLabel => '项目 ID';

  @override
  String get providerDetailPageServiceAccountJsonLabel => '服务账号 JSON（粘贴或导入）';

  @override
  String get providerDetailPageImportJsonButton => '导入 JSON';

  @override
  String get providerDetailPageApiPathLabel => 'API 路径';

  @override
  String get providerDetailPageBalanceEnabled => 'Enable Balance Check';

  @override
  String get providerDetailPageBalanceApiPath => 'Balance API Path';

  @override
  String get providerDetailPageBalanceResultKey => 'Balance Result Key';

  @override
  String get providerDetailPageModelsTitle => '模型';

  @override
  String get providerDetailPageFilterHint => '输入模型名称筛选';

  @override
  String get providerDetailPageUseStreamingLabel => '使用流式';

  @override
  String get providerDetailPageBatchDetecting => '检测中...';

  @override
  String get providerDetailPageBatchDetectStart => '开始检测';

  @override
  String get providerDetailPageBatchDetectButton => '检测';

  @override
  String get providerDetailPageTestButton => '测试';

  @override
  String get providerDetailPageAddNewModelButton => '添加新模型';

  @override
  String get providerDetailPageApiKeyHint => '留空则使用上层默认';

  @override
  String get providerDetailPageManageKeysButton => '多Key管理';

  @override
  String get providerDetailPageDeleteProviderTitle => '删除供应商';

  @override
  String get providerDetailPageDeleteProviderContent => '确定要删除该供应商吗？此操作不可撤销。';

  @override
  String get providerDetailPageCancelButton => '取消';

  @override
  String get providerDetailPageDeleteButton => '删除';

  @override
  String get multiKeyPageKey => 'API Key';

  @override
  String get addProviderSheetAddButton => '添加';

  @override
  String get desktopSidebarTabAssistants => '项目';

  @override
  String get desktopSidebarTabTopics => '话题';

  @override
  String get desktopAssistantsListTitle => '项目列表';

  @override
  String get desktopAvatarMenuUseEmoji => '使用表情符号';

  @override
  String get desktopAvatarMenuChangeFromImage => '从图片更换…';

  @override
  String get desktopAvatarMenuReset => '重置头像';

  @override
  String get sideDrawerSearchHint => '搜索聊天记录';

  @override
  String get sideDrawerSearchAssistantsHint => '搜索项目';

  @override
  String get sideDrawerRenameHint => '输入新名称';

  @override
  String get sideDrawerCancel => '取消';

  @override
  String get sideDrawerOK => '确定';

  @override
  String get sideDrawerSave => '保存';

  @override
  String get sideDrawerNewProject => '新增项目';

  @override
  String get sideDrawerMenuSelect => '选择';

  @override
  String get sideDrawerMenuRename => '重命名';

  @override
  String get sideDrawerMenuPin => '置顶';

  @override
  String sideDrawerSelectionCount(int count) {
    return '已选 $count 个';
  }

  @override
  String sideDrawerSelectionDeleteConfirmContent(int count) {
    return '确定删除这 $count 个对话？此操作无法撤销。';
  }

  @override
  String sideDrawerSelectionDeleteSnackbar(int count) {
    return '已删除 $count 个对话';
  }

  @override
  String get sideDrawerMenuUnpin => '取消置顶';

  @override
  String get sideDrawerMenuRegenerateTitle => '重新生成标题';

  @override
  String get sideDrawerMenuExport => '导出';

  @override
  String get sideDrawerMenuMoveTo => '移动到';

  @override
  String get sideDrawerMenuDelete => '删除';

  @override
  String sideDrawerDeleteSnackbar(String title) {
    return '已删除“$title”';
  }

  @override
  String get sideDrawerGreetingMorning => '早上好 👋';

  @override
  String get sideDrawerGreetingNoon => '中午好 👋';

  @override
  String get sideDrawerGreetingAfternoon => '下午好 👋';

  @override
  String get sideDrawerGreetingEvening => '晚上好 👋';

  @override
  String get sideDrawerDateToday => '今天';

  @override
  String get sideDrawerDateYesterday => '昨天';

  @override
  String get sideDrawerDateShortPattern => 'M月d日';

  @override
  String get sideDrawerDateFullPattern => 'yyyy年M月d日';

  @override
  String get sideDrawerPinnedLabel => '置顶';

  @override
  String get sideDrawerChooseImage => '选择图片';

  @override
  String get sideDrawerChooseEmoji => '选择表情';

  @override
  String get sideDrawerEnterLink => '输入链接';

  @override
  String get sideDrawerReset => '重置';

  @override
  String get sideDrawerEmojiDialogTitle => '选择表情';

  @override
  String get sideDrawerEmojiDialogHint => '输入或粘贴任意表情';

  @override
  String get sideDrawerImageUrlDialogTitle => '输入图片链接';

  @override
  String get sideDrawerImageUrlDialogHint =>
      '例如: https://example.com/avatar.png';

  @override
  String get sideDrawerSetNicknameTitle => '设置昵称';

  @override
  String get sideDrawerNicknameLabel => '昵称';

  @override
  String get sideDrawerNicknameHint => '输入新的昵称';

  @override
  String get sideDrawerGalleryOpenError => '无法打开相册，试试输入图片链接';

  @override
  String get sideDrawerGeneralImageError => '发生错误，试试输入图片链接';

  @override
  String get sideDrawerLinkCopied => '已复制下载链接';

  @override
  String get sideDrawerUpdateActionDownload => '下载更新';

  @override
  String get sideDrawerUpdateActionInstall => '重启并安装';

  @override
  String get sideDrawerUpdateActionOpenGithub => '前往 GitHub 查看';

  @override
  String sideDrawerUpdateDownloading(int percent) {
    return '下载中… $percent%';
  }

  @override
  String get sideDrawerUpdateDownloadFailed => '下载失败，请重试。';

  @override
  String get sideDrawerUpdateInstallHint => '更新已下载，重启后安装。';

  @override
  String get aboutPageCheckUpdates => '检查更新';

  @override
  String get aboutPageUpToDate => '已是最新版本';

  @override
  String get aboutPageUpdateCheckFailed => '检查更新失败';

  @override
  String sideDrawerUpdateTitle(String version) {
    return '发现新版本：$version';
  }

  @override
  String sideDrawerUpdateTitleWithBuild(String version, int build) {
    return '发现新版本：$version ($build)';
  }

  @override
  String get assistantEditPageTitle => '项目';

  @override
  String get assistantEditPageNotFound => '项目不存在';

  @override
  String get assistantEditPageBasicTab => '基础设置';

  @override
  String get assistantEditPagePromptsTab => '提示词';

  @override
  String get assistantEditPageMemoryTab => '记忆';

  @override
  String get assistantEditPageMcpTab => 'MCP';

  @override
  String get assistantEditPageQuickPhraseTab => '快捷短语';

  @override
  String get assistantEditPageCustomTab => '自定义请求';

  @override
  String get assistantEditPageRegexTab => 'Regex';

  @override
  String get assistantEditMemoryDialogTitle => '记忆';

  @override
  String get assistantEditMemoryDialogHint => '输入记忆内容';

  @override
  String get assistantEditEmojiDialogCancel => '取消';

  @override
  String get assistantEditEmojiDialogSave => '保存';

  @override
  String get assistantEditMemorySwitchTitle => '记忆';

  @override
  String get assistantEditRecentChatsSwitchTitle => '参考历史聊天记录';

  @override
  String get assistantEditManageMemoryTitle => '管理记忆';

  @override
  String get assistantEditAddMemoryButton => '添加记忆';

  @override
  String get assistantEditMemoryEmpty => '暂无记忆';

  @override
  String get assistantEditManageSummariesTitle => '管理摘要';

  @override
  String get assistantEditSummaryEmpty => '暂无摘要';

  @override
  String get assistantEditSummaryClearSnapshots => '清除历史参考快照';

  @override
  String assistantEditSummarySnapshotsCleared(int count) {
    return '已清除 $count 份历史参考快照，下一条消息将重新创建。';
  }

  @override
  String assistantEditSummaryGeneratedAt(String date) {
    return '更新于 $date';
  }

  @override
  String get assistantEditDeleteSummaryTitle => '清除摘要';

  @override
  String get assistantEditDeleteSummaryContent => '确定要清除此摘要吗？';

  @override
  String get assistantEditClearButton => '清除';

  @override
  String get assistantEditSummaryDialogTitle => '编辑摘要';

  @override
  String get assistantEditSummaryDialogHint => '输入摘要内容';

  @override
  String get assistantEditCustomHeadersTitle => '自定义 Header';

  @override
  String get assistantEditCustomHeadersAdd => '添加 Header';

  @override
  String get assistantEditCustomHeadersEmpty => '未添加 Header';

  @override
  String get assistantEditCustomBodyTitle => '自定义 Body';

  @override
  String get assistantEditCustomBodyAdd => '添加 Body';

  @override
  String get assistantEditCustomBodyEmpty => '未添加 Body 项';

  @override
  String get assistantEditHeaderNameLabel => 'Header 名称';

  @override
  String get assistantEditHeaderValueLabel => 'Header 值';

  @override
  String get assistantEditBodyKeyLabel => 'Body Key';

  @override
  String get assistantEditBodyValueLabel => 'Body 值 (JSON)';

  @override
  String get assistantEditAssistantNameLabel => '项目名称';

  @override
  String get assistantEditUseAssistantAvatarTitle => '使用项目头像';

  @override
  String get assistantEditChatModelTitle => '聊天模型';

  @override
  String get assistantEditChatModelSubtitle => '为该项目设置默认聊天模型（未设置时使用全局默认）';

  @override
  String get assistantEditModelUseGlobalDefault => '使用全局默认';

  @override
  String get assistantEditChatBackgroundTitle => '聊天背景';

  @override
  String get assistantEditChatBackgroundDescription => '设置项目聊天页面的背景图片';

  @override
  String get assistantEditChooseImageButton => '选择背景图片';

  @override
  String get assistantEditAvatarChooseImage => '选择图片';

  @override
  String get assistantEditAvatarChooseEmoji => '选择表情';

  @override
  String get assistantEditAvatarEnterLink => '输入链接';

  @override
  String get assistantEditAvatarReset => '重置';

  @override
  String get assistantEditImageUrlDialogTitle => '输入图片链接';

  @override
  String get assistantEditImageUrlDialogHint =>
      '例如: https://example.com/avatar.png';

  @override
  String get assistantTagsContextMenuEditAssistant => '编辑项目';

  @override
  String get assistantTagsClearTag => '清除标签';

  @override
  String get assistantTagsContextMenuManageTags => '管理标签';

  @override
  String get assistantTagsContextMenuDeleteAssistant => '删除项目';

  @override
  String get assistantSettingsDeleteDialogTitle => '删除项目';

  @override
  String get assistantSettingsDeleteDialogContent => '确定要删除该项目吗？此操作不可撤销。';

  @override
  String get assistantSettingsDeleteDialogCancel => '取消';

  @override
  String get assistantSettingsDeleteDialogConfirm => '删除';

  @override
  String get assistantSettingsAtLeastOneAssistantRequired => '至少需要保留一个项目';

  @override
  String get assistantSettingsCopySuccess => '已复制项目';

  @override
  String get assistantSettingsNoPromptPlaceholder => '暂无提示词';

  @override
  String get assistantSettingsAddSheetTitle => '项目名称';

  @override
  String get assistantSettingsAddSheetHint => '输入项目名称';

  @override
  String get assistantSettingsAddSheetCancel => '取消';

  @override
  String get assistantSettingsAddSheetSave => '保存';

  @override
  String get assistantSettingsDefaultTag => '默认';

  @override
  String get backupPageUsername => '用户名';

  @override
  String get androidBackgroundNotificationTitle => 'OmniChat 正在运行';

  @override
  String get androidBackgroundNotificationText => '后台保持聊天生成';

  @override
  String get chatServiceDefaultConversationTitle => '新对话';

  @override
  String get userProviderDefaultUserName => '用户';

  @override
  String get homePageDropToUpload => '将文件拖拽到此处上传';

  @override
  String get homePageDeleteMessage => '删除消息';

  @override
  String get homePageDeleteMessageConfirm => '确定要删除这条消息吗？此操作不可撤销。';

  @override
  String get desktopTrayMenuShowWindow => '显示窗口';

  @override
  String get desktopTrayMenuExit => '退出';

  @override
  String get desktopTrayRunGenerating => '生成中…';

  @override
  String get desktopTrayRunReady => '回复已完成';

  @override
  String get desktopTrayRunFailed => '生成失败';

  @override
  String get desktopTrayRunStopped => '生成已停止';

  @override
  String get backgroundRunNotificationReady => '助理已完成回复。';

  @override
  String get backgroundRunNotificationFailed => '生成失败。';

  @override
  String get assistantProviderDefaultAssistantName => '默认项目';

  @override
  String get assistantProviderSampleAssistantName => '默认项目';

  @override
  String get assistantProviderDeepResearchAssistantName => '深度研究';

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
    return '你是$model_name, 一个人工智能助手，乐意为用户提供准确，有益的帮助。现在时间是$cur_datetime，用户设备语言为$locale，时区为$timezone，用户正在使用$device_info，版本$system_version。如果用户没有明确说明，请使用用户设备语言进行回复。';
  }

  @override
  String get assistantSettingsCopySuffix => '副本';

  @override
  String get assistantProviderNewAssistantName => '新项目';

  @override
  String get searchSettingsSheetBuiltinSearchTitle => '模型内置搜索';

  @override
  String get reasoningBudgetSheetOff => '关闭';

  @override
  String get reasoningBudgetSheetAuto => '自动';

  @override
  String get reasoningBudgetSheetLight => '轻度推理';

  @override
  String get reasoningBudgetSheetMedium => '中度推理';

  @override
  String get reasoningBudgetSheetHeavy => '重度推理';

  @override
  String get reasoningBudgetSheetXhigh => '超高推理';

  @override
  String get reasoningBudgetSheetMax => '最大推理';

  @override
  String get reasoningBudgetSheetUseGlobal => '使用全域設定';

  @override
  String get instructionInjectionDefaultTitle => '深度研究';

  @override
  String get bottomToolsSheetCamera => '拍照';

  @override
  String get bottomToolsSheetPhotos => '照片';

  @override
  String get bottomToolsSheetUpload => '上传文件';

  @override
  String get instructionInjectionTitle => '指令注入';

  @override
  String get bottomToolsSheetOcr => 'OCR 文字识别';

  @override
  String get bottomToolsSheetIsolateContext => '隔离上下文';

  @override
  String get bottomToolsSheetRestoreContext => '解除隔离';

  @override
  String get compressContext => '压缩上下文';

  @override
  String get compressContextDesc => '将早期对话总结为可编辑、可撤销的检查点';

  @override
  String get bottomToolsSheetIsolateContextDesc =>
      '标记上下文分界点：之前的消息仍留在对话中，模型不再参考它们';

  @override
  String get bottomToolsSheetRestoreContextDesc => '解除分界点，让模型重新参考之前的消息';

  @override
  String get contextManagement => '上下文管理';

  @override
  String get contextUsageTitle => '上下文';

  @override
  String get compressingContext => '正在压缩上下文...';

  @override
  String get compressContextFailed => '压缩上下文失败';

  @override
  String get compressContextNoMessages => '没有可压缩的消息';

  @override
  String get compressContextNoConversation => '没有可压缩的会话';

  @override
  String get compressContextNoModel => '未配置压缩模型';

  @override
  String get compressContextEmptySummary => '压缩返回了空摘要';

  @override
  String get compressContextOptionsTitle => '压缩上下文';

  @override
  String get compressContextOptionsDesc => '选择发送给压缩模型的当前聊天范围。';

  @override
  String get compressContextKeepStart => '最开始';

  @override
  String get compressContextKeepRecent => '最近';

  @override
  String get compressContextUnlimited => '无限制';

  @override
  String get compressContextMaxCharsLabel => '字符数';

  @override
  String get compressContextInvalidLimit => '请输入大於 0 的字符数';

  @override
  String get compressContextStartButton => '开始压缩';

  @override
  String get compressContextKeepTurnsTitle => '保留最近轮数';

  @override
  String get compressContextAllTurns => '全部（0 轮）';

  @override
  String compressContextKeepTurnsOption(int turns) {
    return '$turns 轮';
  }

  @override
  String get compressContextCustomTurns => '自定义';

  @override
  String get compressContextCustomTurnsLabel => '轮数';

  @override
  String compressContextPreview(int turns, String tokens, int keep) {
    return '将压缩 $turns 轮（约 $tokens tokens），保留最近 $keep 轮';
  }

  @override
  String compressContextPreviewNoKeep(int turns, String tokens) {
    return '将压缩 $turns 轮（约 $tokens tokens），不保留原文';
  }

  @override
  String compressContextCapAdjusted(int turns) {
    return '保留区超过模型窗口 30%，已自动减少至 $turns 轮';
  }

  @override
  String get compressContextTemplateTitle => '摘要模板';

  @override
  String get compressContextTemplateGeneral => '通用';

  @override
  String get compressContextTemplateCodeAgent => '程序与 Agent';

  @override
  String get compressContextFocusLabel => '本次重点（选填）';

  @override
  String get compressContextFocusHint => '例如：保留 API 决策与失败原因';

  @override
  String get compressContextModelLabel => '摘要模型';

  @override
  String get compressContextModelFollow => '跟随当前对话模型（默认）';

  @override
  String get compressContextModelDifferent =>
      '与对话模型不同，无法命中前缀缓存；系统提示与工具记录将发送至此模型。';

  @override
  String get compressContextAdvanced => '高级选项';

  @override
  String get compressContextApplyToNewChat => '应用到新对话';

  @override
  String get compressContextApplyToNewChatDesc => '克隆摘要与保留轮次；原对话保持不变。';

  @override
  String get compressContextRecompressTitle => '重新压缩此检查点';

  @override
  String get compressContextRecompressDesc => '将重读原始消息，不沿用之前的摘要。';

  @override
  String get compressContextPendingTools => '压缩范围内仍有未完成的工具调用，请先完成或取消。';

  @override
  String get compressContextRangeChanged => '压缩范围内的对话已变更，请重试。';

  @override
  String get compressContextGenerating => '生成中无法压缩上下文。';

  @override
  String get compressContextAiTeam => 'AI 团队运行中无法压缩上下文。';

  @override
  String get compressContextAlreadyRunning => '此对话已有压缩任务进行中。';

  @override
  String get compressContextNoRange => '没有可压缩的轮次。';

  @override
  String get compressJobPreparing => '准备中…';

  @override
  String get compressJobRequesting => '压缩中…';

  @override
  String get compressJobRetrying => '重试中…';

  @override
  String get compressJobValidating => '检查摘要…';

  @override
  String get compressJobApplying => '应用中…';

  @override
  String get compressJobCancelled => '已取消';

  @override
  String get compressJobBanner => '正在压缩上下文';

  @override
  String get compressJobCancel => '取消';

  @override
  String get compressContextSuccess => '上下文已压缩';

  @override
  String get compressContextWarningLarge => '摘要接近原始长度，但仍已应用。';

  @override
  String get compressContextApplyFailed => '无法应用压缩';

  @override
  String get checkpointCardTitle => '上下文检查点';

  @override
  String checkpointCardTokens(String before, String after) {
    return '$before → $after tokens';
  }

  @override
  String get checkpointCardEdited => '已编辑';

  @override
  String get checkpointCardSourceChanged => '来源内容已变更';

  @override
  String get checkpointCardSourceDeleted => '来源消息已删除';

  @override
  String get checkpointCardCoveredByIsolation => '已被隔离覆盖';

  @override
  String get checkpointCardSummarySmall => '压缩幅度偏小';

  @override
  String get checkpointCardEdit => '编辑摘要';

  @override
  String get checkpointCardRestoreOriginal => '还原原始摘要';

  @override
  String get checkpointCardRecompress => '重压';

  @override
  String get checkpointCardRevoke => '撤销';

  @override
  String get checkpointCardRestore => '恢复';

  @override
  String get checkpointCardDelete => '永久删除';

  @override
  String get checkpointCardRevoked => '已撤销的上下文检查点';

  @override
  String get checkpointCardDeleteConfirmTitle => '删除检查点？';

  @override
  String get checkpointCardDeleteConfirmBody => '将永久移除此检查点；原始消息不受影响。';

  @override
  String get contextManagementCheckpointsTitle => '上下文检查点';

  @override
  String get contextManagementNoCheckpoints => '尚无手动压缩检查点';

  @override
  String get contextManagementRefreshRecentChats => '刷新历史参考';

  @override
  String get contextManagementRefreshRecentChatsDesc =>
      '下一条消息将重新创建此对话冻结的历史参考目录';

  @override
  String get contextManagementRefreshRecentChatsDone =>
      '已清除历史参考快照，将在下一条消息重新创建。';

  @override
  String get contextManagementSuggestCompress => '上下文再次接近上限，建议执行压缩。';

  @override
  String get settingsCompressThinkingTitle => '是否开启思考';

  @override
  String get settingsAnswerReviewThinkingTitle => '是否开启思考';

  @override
  String get settingsCompressCustomTemplateTitle => '自定义压缩模板';

  @override
  String get settingsCompressCustomTemplateDesc =>
      '以当前选用的内置模板为起点；若已有自定义模板则显示原内容。保留内置内容保存时仍会使用内置模板。支持 source_material、locale、focus 与 target_tokens 变量。';

  @override
  String get instructionInjectionEditTitle => '编辑指令注入';

  @override
  String get instructionInjectionNameLabel => '名称';

  @override
  String get instructionInjectionPromptLabel => '提示词';

  @override
  String get quickPhraseCancelButton => '取消';

  @override
  String get quickPhraseSaveButton => '保存';

  @override
  String get searchServicesPageConfiguredStatus => '已配置';

  @override
  String get searchServicesPageApiKeyRequiredStatus => '需要 API Key';

  @override
  String get searchServicesPageNoKeyRequiredStatus => '无需 API 密钥';

  @override
  String get searchServicesPageUrlRequiredStatus => '需要 URL';

  @override
  String get searchSettingsSheetTitle => '搜索设置';

  @override
  String get searchSettingsSheetWebSearchTitle => '网络搜索';

  @override
  String get searchSettingsSheetOpenSearchServicesTooltip => '打开搜索服务设置';

  @override
  String get searchSettingsSheetNoServicesMessage => '暂无可用服务，请先在\"搜索服务\"中添加';

  @override
  String get modelSelectSheetSearchHint => '搜索模型或服务商';

  @override
  String get modelSelectSheetFavoritesSection => '收藏';

  @override
  String get modelSelectSheetFavoriteTooltip => '收藏';

  @override
  String get modelSelectSheetChatType => '聊天';

  @override
  String get modelSelectSheetEmbeddingType => '嵌入';

  @override
  String get mcpPageErrorDialogTitle => '连接错误';

  @override
  String get mcpPageErrorNoDetails => '未提供错误详情';

  @override
  String get mcpPageClose => '关闭';

  @override
  String get mcpPageReconnect => '重新连接';

  @override
  String get mcpPageBackTooltip => '返回';

  @override
  String get mcpTimeoutSettingsTooltip => '设置工具调用超时';

  @override
  String get mcpJsonEditButtonTooltip => '编辑 JSON';

  @override
  String get mcpPageAddMcpTooltip => '添加 MCP';

  @override
  String get mcpPageNoServers => '暂无 MCP 服务器';

  @override
  String get mcpPageStatusConnected => '已连接';

  @override
  String get mcpPageStatusConnecting => '连接中…';

  @override
  String get mcpPageStatusDisconnected => '未连接';

  @override
  String get mcpTransportTagInmemory => '内置';

  @override
  String mcpPageToolsCount(int enabled, int total) {
    return '工具: $enabled/$total';
  }

  @override
  String get mcpPageStatusDisabled => '已禁用';

  @override
  String get mcpPageConnectionFailed => '连接失败';

  @override
  String get mcpPageDetails => '详情';

  @override
  String get mcpPageDelete => '删除';

  @override
  String get mcpPageConfirmDeleteTitle => '确认删除';

  @override
  String get mcpPageConfirmDeleteContent => '删除后可通过撤销恢复。是否删除？';

  @override
  String get mcpPageCancel => '取消';

  @override
  String get mcpPageServerDeleted => '已删除服务器';

  @override
  String get mcpPageUndo => '撤销';

  @override
  String get providersPageTitle => '供应商';

  @override
  String get searchServicesPageDone => '完成';

  @override
  String get providersPageMultiSelectTooltip => '多选';

  @override
  String get providersPageImportTooltip => '导入';

  @override
  String get providersPageAddTooltip => '新增';

  @override
  String get providersPageProviderAddedSnackbar => '已添加供应商';

  @override
  String get providersPageDeleteSelectedConfirmContent =>
      '确定要删除选中的供应商吗？该操作不可撤销。';

  @override
  String get providersPageDeleteSelectedSnackbar => '已删除选中的供应商';

  @override
  String get providersPageEnabledStatus => '启用';

  @override
  String get providersPageDisabledStatus => '禁用';

  @override
  String get providersPageDeleteAction => '删除';

  @override
  String get providersPageExportAction => '导出';

  @override
  String providersPageExportSelectedTitle(int count) {
    return '导出 $count 个供应商';
  }

  @override
  String get providersPageExportCopyButton => '复制';

  @override
  String get providersPageExportCopiedSnackbar => '已复制导出代码';

  @override
  String get providersPageExportShareButton => '分享';

  @override
  String get addonsMcpServersTitle => 'MCP 服务器';

  @override
  String get addonsBuiltInToolsTitle => '内置工具';

  @override
  String get addonsAdvancedFeaturesTitle => '高级功能';

  @override
  String get assistantEditMcpNoServersMessage => '暂无已启动的 MCP 服务器';

  @override
  String assistantEditMcpToolsCountTag(String enabled, String total) {
    return '工具: $enabled/$total';
  }

  @override
  String get quickPhraseBackTooltip => '返回';

  @override
  String get quickPhraseGlobalTitle => '快捷短语';

  @override
  String get quickPhraseAssistantTitle => '项目快捷短语';

  @override
  String get quickPhraseAddTooltip => '添加快捷短语';

  @override
  String get quickPhraseEmptyMessage => '暂无快捷短语';

  @override
  String get quickPhraseDeleteButton => '删除';

  @override
  String get quickPhraseAddTitle => '添加快捷短语';

  @override
  String get quickPhraseEditTitle => '编辑快捷短语';

  @override
  String get quickPhraseTitleLabel => '标题';

  @override
  String get quickPhraseContentLabel => '内容';

  @override
  String get chatInputBarHint => '输入消息与AI聊天';

  @override
  String get chatInputBarInsertNewline => '换行';

  @override
  String get chatInputBarSelectModelTooltip => '选择模型';

  @override
  String get chatInputBarOnlineSearchTooltip => '联网搜索';

  @override
  String get chatInputBarReasoningStrengthTooltip => '思维链强度';

  @override
  String get chatInputBarAddonsTooltip => '扩展功能';

  @override
  String get chatInputBarQuickPhraseTooltip => '快捷短语';

  @override
  String get miniMapTooltip => '迷你地图';

  @override
  String get chatInputBarOcrTooltip => 'OCR 文字识别';

  @override
  String get chatInputButtonOrderTitle => '输入栏按钮';

  @override
  String get chatInputButtonOrderHint => '拖拽调整顺序，开关控制显示';

  @override
  String get chatInputButtonOrderReset => '重置默认';

  @override
  String get chatInputButtonOrderCustomize => '自定义';

  @override
  String get chatInputButtonOrderHiddenCount => '个已隐藏';

  @override
  String get chatInputBarMoreTooltip => '更多';

  @override
  String get chatInputBarDictationTooltip => '语音听写';

  @override
  String get chatInputBarStopDictationTooltip => '停止听写';

  @override
  String get chatInputBarPauseDictationTooltip => '暂停听写';

  @override
  String get chatInputBarResumeDictationTooltip => '继续听写';

  @override
  String get miniMapTitle => '迷你地图';

  @override
  String get instructionInjectionSheetSubtitle => '为当前对话选择并应用一条指令提示词';

  @override
  String get instructionInjectionEmptyMessage => '暂无指令注入卡片';

  @override
  String get bottomToolsSheetPrompt => '提示词';

  @override
  String get bottomToolsSheetPromptHint => '输入要注入的提示词内容';

  @override
  String get bottomToolsSheetSave => '保存';

  @override
  String get homePageDone => '完成';

  @override
  String get homePageIsolateContext => '隔离上下文';

  @override
  String get generationInterrupted => '生成已中断';

  @override
  String streamRetryInProgress(Object attempt, Object max) {
    return '网络问题，正在重试 $attempt/$max…';
  }

  @override
  String streamRetrySilentInProgress(Object attempt, Object max) {
    return '连线中断，正在重试 $attempt/$max…';
  }

  @override
  String streamInterruptedNote(Object retries) {
    return '因连线问题中断，已重试 $retries 次仍失败';
  }

  @override
  String get apiRequestTooLarge => '请求内容过大，请移除部分图片或缩短消息。';

  @override
  String get homePagePleaseSelectModel => '请先选择模型';

  @override
  String get homePageTranslating => '翻译中...';

  @override
  String get homePagePleaseSetupTranslateModel => '请先设置翻译模型';

  @override
  String homePageTranslateFailed(String error) {
    return '翻译失败: $error';
  }

  @override
  String get desktopTtsPleaseAddProvider => '请先在设置中添加语音服务商';

  @override
  String get homePageSelectMessagesToShare => '请选择要分享的消息';

  @override
  String get titleForLocale => '新对话';

  @override
  String get homePageDefaultAssistant => '默认项目';

  @override
  String get liveApiConfigTitle => 'Live API 设置';

  @override
  String get liveApiBaseUrl => 'API 服务器地址';

  @override
  String get liveApiKey => 'API 密钥';

  @override
  String get liveApiModel => '模型名称';

  @override
  String get liveApiVoice => '语音音色';

  @override
  String get liveApiNotConfigured => '请先完成 Live API 设置';

  @override
  String get liveApiKeyStorageNote =>
      '密钥仅存储在本机设备上。正式环境建议改用 Ephemeral token 或后端代理。';

  @override
  String get liveApiModelSelectTitle => '选择 Live API 模型';

  @override
  String get liveApiModelRefresh => '刷新';

  @override
  String get liveApiModelFetchRetry => '重试';

  @override
  String get liveApiModelFetchError => '无法获取模型列表。请检查 API Key 与网络后再试。';

  @override
  String get liveApiModelFetchEmpty => '此账号没有可用的 Live API 模型。';

  @override
  String get liveApiModelManualInput => '手动输入模型名称…';

  @override
  String get liveApiCallNotConfiguredHint => '通话前请先到「语音服务」完成 Live API 设置。';

  @override
  String get liveCallTitle => '实时语音通话';

  @override
  String get liveCallConnecting => '连接中…';

  @override
  String get liveCallActive => '通话中';

  @override
  String get liveCallMuted => '已静音';

  @override
  String get liveCallError => '通话错误';

  @override
  String get liveCallRetry => '重试';

  @override
  String get liveCallReconnecting => '重新连接中…';

  @override
  String get liveCallToolRunning => '正在呼叫工具…';

  @override
  String get liveCallBackground => '已进入后台';

  @override
  String get voiceCallModeStandard => '标准语音模式';

  @override
  String get voiceCallModeLiveApi => 'Live API 模式';

  @override
  String get voiceCallSwitchedToStandard => '已切换为标准语音模式';

  @override
  String get voiceCallSwitchedToLiveApi => '已切换为 Live API 模式';

  @override
  String get voiceChatButtonTooltip => '语音聊天';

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
  String get voiceChatTitle => '语音聊天';

  @override
  String get voiceChatPermissionRequired => '需要麦克风权限';

  @override
  String get voiceChatPermissionSubtitle => '此应用需要麦克风权限才能进行语音聊天。请在设置中授予权限。';

  @override
  String get voiceChatPermissionButton => '授予权限';

  @override
  String get voiceChatPermissionOpenSettings => '打开系统设置';

  @override
  String get voiceChatPermissionDeniedSubtitle => '麦克风权限已被永久拒绝。请前往系统设置开启权限。';

  @override
  String get voiceChatListening => '正在聆听';

  @override
  String get voiceChatThinking => '正在思考';

  @override
  String get voiceChatTalking => '正在说话';

  @override
  String get voiceChatPaused => '已暂停';

  @override
  String get defaultModelPagePromptLabel => '提示词';

  @override
  String get defaultModelPageOcrPromptHint => '输入用于 OCR 识别的提示词模板';

  @override
  String get defaultModelPageResetDefault => '重置为默认';

  @override
  String get defaultModelPageSave => '保存';

  @override
  String get searchServicesPageBackTooltip => '返回';

  @override
  String get searchServicesPageTitle => '搜索服务';

  @override
  String get searchServicesPageAddProvider => '添加提供商';

  @override
  String get searchServicesPageSearchProviders => '搜索提供商';

  @override
  String get searchServicesPageDispatchModeTitle => '调度模式';

  @override
  String get searchDispatchModeFallback => '备援';

  @override
  String get searchDispatchModeFallbackSubtitle =>
      '按顺序尝试选中的服务，主要服务失败时自动切换到下一家。';

  @override
  String get searchDispatchModeRoundRobin => '轮询';

  @override
  String get searchDispatchModeRoundRobinSubtitle => '每次搜索轮流从不同的服务开始，分散请求。';

  @override
  String get searchServicesPageGeneralOptions => '通用选项';

  @override
  String get searchServicesPageAutoTestTitle => '启动时自动测试连接';

  @override
  String get searchServicesPageMaxResults => '最大结果数';

  @override
  String get searchServicesPageTimeoutSeconds => '超时时间（秒）';

  @override
  String get searchServicesPageTestingStatus => '测试中…';

  @override
  String get searchServicesPageConnectedStatus => '已连接';

  @override
  String get searchServicesPageFailedStatus => '连接失败';

  @override
  String get searchServicesPageNotTestedStatus => '未测试';

  @override
  String get searchServicesPageTestConnectionTooltip => '测试连接';

  @override
  String get searchServicesAddDialogTitle => '添加搜索服务';

  @override
  String get searchServiceNameBingLocal => 'Bing（Local）';

  @override
  String get searchServiceNameDuckDuckGo => 'DuckDuckGo';

  @override
  String get searchServiceNameTavily => 'Tavily';

  @override
  String get searchServiceNameExa => 'Exa';

  @override
  String get searchServiceNameZhipu => '智谱';

  @override
  String get searchServiceNameSearXNG => 'SearXNG';

  @override
  String get searchServiceNameLinkUp => 'LinkUp';

  @override
  String get searchServiceNameBrave => 'Brave';

  @override
  String get searchServiceNameMetaso => '秘塔';

  @override
  String get searchServiceNameJina => 'Jina';

  @override
  String get searchServiceNameOllama => 'Ollama';

  @override
  String get searchServiceNamePerplexity => 'Perplexity';

  @override
  String get searchServiceNameBocha => '博查';

  @override
  String get searchServiceNameTinyfish => 'Tinyfish';

  @override
  String get searchServiceNameDoubao => '豆包';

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
  String get searchServicesAddDialogAdd => '添加';

  @override
  String get searchServicesAddDialogRegionOptional => '地区（可选，默认 us-en）';

  @override
  String get searchServicesAddDialogApiKeyRequired => 'API Key 必填';

  @override
  String get searchServicesFieldCustomUrlOptional => '自定义 URL（可选）';

  @override
  String get searchServicesDialogApiKey => 'API Key';

  @override
  String get searchServicesDialogModel => '模型';

  @override
  String get searchServicesDialogSystemPrompt => '系统提示词';

  @override
  String get searchServicesAddDialogApiKeyOptional => 'API Key（可选）';

  @override
  String get searchServicesAddDialogApiKeyOptionalHint => '可选 - 提高速率限制';

  @override
  String get searchServicesAddDialogNoKeyRequiredHint => '无需 API 密钥，开箱即用。';

  @override
  String get searchServicesAddDialogToolOptional => 'Tool（可选）';

  @override
  String get searchServicesAddDialogEmailOptional => 'Email（可选）';

  @override
  String get searchServicesAddDialogInstanceUrl => '实例 URL';

  @override
  String get searchServicesAddDialogUrlRequired => 'URL 必填';

  @override
  String get searchServicesAddDialogEnginesOptional => '搜索引擎（可选）';

  @override
  String get searchServicesAddDialogLanguageOptional => '语言（可选）';

  @override
  String get searchServicesAddDialogUsernameOptional => '用户名（可选）';

  @override
  String get searchServicesAddDialogPasswordOptional => '密码（可选）';

  @override
  String get searchServicesEditDialogSave => '保存';

  @override
  String get searchServicesEditDialogBingLocalNoConfig => 'Bing 本地搜索不需要配置。';

  @override
  String get searchServicesEditDialogRegionOptional => '地区（可选，默认 us-en）';

  @override
  String get searchServicesEditDialogApiKeyRequired => 'API Key 必填';

  @override
  String get searchServicesEditDialogApiKeyOptional => 'API Key（可选）';

  @override
  String get searchServicesEditDialogApiKeyOptionalHint => '可选 - 提高速率限制';

  @override
  String get searchServicesEditDialogToolOptional => 'Tool（可选）';

  @override
  String get searchServicesEditDialogEmailOptional => 'Email（可选）';

  @override
  String get searchServicesEditDialogNoConfigRequired => '无需配置。';

  @override
  String get searchServicesEditDialogInstanceUrl => '实例 URL';

  @override
  String get searchServicesEditDialogUrlRequired => 'URL 必填';

  @override
  String get searchServicesEditDialogEnginesOptional => '搜索引擎（可选）';

  @override
  String get searchServicesEditDialogLanguageOptional => '语言（可选）';

  @override
  String get searchServicesEditDialogUsernameOptional => '用户名（可选）';

  @override
  String get searchServicesEditDialogPasswordOptional => '密码（可选）';

  @override
  String get modelDetailSheetCancelButton => '取消';

  @override
  String get modelDetailSheetAddModel => '添加模型';

  @override
  String get modelDetailSheetEditModel => '编辑模型';

  @override
  String get modelDetailSheetBasicTab => '基本设置';

  @override
  String get modelDetailSheetAdvancedTab => '高级设置';

  @override
  String get modelDetailSheetBuiltinToolsTab => '内置工具';

  @override
  String get modelDetailSheetModelIdLabel => '模型 ID';

  @override
  String get modelDetailSheetModelIdHint => '必填，建议小写字母、数字、连字符';

  @override
  String get shareProviderSheetCopyButton => '复制';

  @override
  String get shareProviderSheetCopiedMessage => '已复制';

  @override
  String get modelDetailSheetModelNameLabel => '模型名称';

  @override
  String get modelDetailSheetModelTypeLabel => '模型类型';

  @override
  String get modelDetailSheetInputModesLabel => '输入模式';

  @override
  String get modelDetailSheetTextMode => '文本';

  @override
  String get modelDetailSheetImageMode => '图片';

  @override
  String get modelDetailSheetAudioMode => '音频';

  @override
  String get modelDetailSheetVideoMode => '视频';

  @override
  String get modelDetailSheetPdfMode => 'PDF';

  @override
  String get modelDetailSheetNativeInputLabel => '原生附件';

  @override
  String get modelDetailSheetNativePdfTool => '原生 PDF 覆盖';

  @override
  String get modelDetailSheetNativePdfToolDescription =>
      '覆盖 host gate，强制使用原生 PDF 文档区块。关闭时仍会自动改用文字提取。';

  @override
  String get modelDetailSheetNativeAudioTool => '原生音频覆盖';

  @override
  String get modelDetailSheetNativeAudioToolDescription =>
      '覆盖 host gate，强制使用原生音频区块。需要模型具备音频输入能力，且供应商接受该格式。';

  @override
  String get modelDetailSheetNativeVideoTool => '原生视频覆盖';

  @override
  String get modelDetailSheetNativeVideoToolDescription =>
      '覆盖 host gate，强制使用原生视频区块。需要模型具备视频输入能力，且供应商接受该格式。';

  @override
  String get modelDetailSheetNativeAdvancedDescription =>
      '音频、视频与 PDF 默认跟随供应商 host gate；只有需要强制开启或关闭时才调整。PDF 关闭后仍会自动改用文字提取。';

  @override
  String get modelDetailSheetOutputModesLabel => '输出模式';

  @override
  String get modelDetailSheetAbilitiesLabel => '能力';

  @override
  String get modelDetailSheetTokenLimitsLabel => 'Token 上限';

  @override
  String get modelDetailSheetContextWindowLabel => '上下文窗口';

  @override
  String get modelDetailSheetMaxOutputLabel => '最大输出';

  @override
  String get modelDetailSheetTokenLimitsAuto => '自动';

  @override
  String get modelDetailSheetSourceDefault => '默认';

  @override
  String get modelDetailSheetSourceCustom => '自定义';

  @override
  String get modelDetailSheetToolsAbility => '工具';

  @override
  String get modelDetailSheetReasoningAbility => '推理';

  @override
  String get modelDetailSheetCustomHeadersTitle => '自定义 Headers';

  @override
  String get modelDetailSheetAddHeader => '添加 Header';

  @override
  String get modelDetailSheetCustomBodyTitle => '自定义 Body';

  @override
  String get modelDetailSheetAddBody => '添加 Body';

  @override
  String get modelDetailSheetBuiltinToolsDescription => '内置工具仅支持官方 API。';

  @override
  String get modelDetailSheetGeminiCodeExecutionMutuallyExclusiveHint =>
      '代码执行无法与搜索/URL 上下文/MCP 工具共存。';

  @override
  String get modelDetailSheetUrlContextTool => 'URL 上下文';

  @override
  String get modelDetailSheetUrlContextToolDescription => '启用 URL 内容处理';

  @override
  String get modelDetailSheetCodeExecutionTool => '代码执行';

  @override
  String get modelDetailSheetCodeExecutionToolDescription => '启用代码执行工具';

  @override
  String get modelDetailSheetYoutubeTool => 'YouTube';

  @override
  String get modelDetailSheetYoutubeToolDescription =>
      '启用 YouTube 链接读取（自动识别提示词中的链接）';

  @override
  String get modelDetailSheetOpenaiBuiltinToolsResponsesOnlyHint =>
      '需要启用 OpenAI Responses API。';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterTool => '代码解释器';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterToolDescription =>
      '启用代码解释器工具（容器自动，内存上限 4g）';

  @override
  String get modelDetailSheetOpenaiImageGenerationTool => '图像生成';

  @override
  String get modelDetailSheetOpenaiImageGenerationToolDescription => '启用图像生成工具';

  @override
  String get modelDetailSheetUseImagesApiTool => '使用 Images API';

  @override
  String get modelDetailSheetUseImagesApiToolDescription =>
      '改走 /images/generations 与 /images/edits 端点而非聊天补全（dall-e、gpt-image、FLUX 等）';

  @override
  String get modelDetailSheetUseAspectRatioParamTool => '使用 aspect_ratio 参数';

  @override
  String get modelDetailSheetUseAspectRatioParamToolDescription =>
      '对原生支持 aspect_ratio 的供应商（如 Nano Banana 2）直接传所选比例字符串，而不是转换为 size';

  @override
  String get modelDetailSheetBuiltinToolsUnsupportedHint => '当前供应商不支持这些内置工具。';

  @override
  String get modelDetailSheetAddButton => '添加';

  @override
  String get modelDetailSheetConfirmButton => '确认';

  @override
  String get modelDetailSheetInvalidIdError => '请输入有效的模型 ID（不少于2个字符）';

  @override
  String get modelDetailSheetHeaderKeyHint => 'Header Key';

  @override
  String get modelDetailSheetHeaderValueHint => 'Header Value';

  @override
  String get modelDetailSheetBodyKeyHint => 'Body Key';

  @override
  String get modelDetailSheetBodyJsonHint => 'Body JSON';

  @override
  String get providerDetailPageShareTooltip => '分享';

  @override
  String get providerDetailPageDeleteProviderTooltip => '删除供应商';

  @override
  String get providerDetailPageProviderDeletedSnackbar => '已删除供应商';

  @override
  String get providerDetailPageConfigTab => '配置';

  @override
  String get providerDetailPageModelsTab => '模型';

  @override
  String get providerDetailPageNetworkTab => '网络代理';

  @override
  String get providerDetailPageEnabledTitle => '是否启用';

  @override
  String get providerDetailPageManageSectionTitle => '管理';

  @override
  String get providerDetailPageNameLabel => '名称';

  @override
  String get providerDetailPageHideTooltip => '隐藏';

  @override
  String get providerDetailPageShowTooltip => '显示';

  @override
  String get providerDetailPageProviderRemovedMessage => '供应商已删除';

  @override
  String get providerDetailPageNoModelsTitle => '暂无模型';

  @override
  String get providerDetailPageNoModelsSubtitle => '点击下方按钮添加模型';

  @override
  String get providerDetailPageDeleteModelButton => '删除';

  @override
  String get providerDetailPageConfirmDeleteTitle => '确认删除';

  @override
  String get providerDetailPageConfirmDeleteContent => '删除后可通过撤销恢复。是否删除？';

  @override
  String get providerDetailPageModelDeletedSnackbar => '已删除模型';

  @override
  String get providerDetailPageUndoButton => '撤销';

  @override
  String get providerDetailPageFetchModelsButton => '获取';

  @override
  String get providerDetailPageEnableProxyTitle => '是否启用代理';

  @override
  String get providerDetailPageHostLabel => '主机地址';

  @override
  String get providerDetailPagePortLabel => '端口';

  @override
  String get providerDetailPageUsernameOptionalLabel => '用户名（可选）';

  @override
  String get providerDetailPagePasswordOptionalLabel => '密码（可选）';

  @override
  String get providerDetailPageEmbeddingsGroupTitle => '嵌入';

  @override
  String get providerDetailPageOtherModelsGroupTitle => '其他模型';

  @override
  String get mcpAssistantSheetClearAll => '全不选';

  @override
  String get mcpAssistantSheetSelectAll => '全选';

  @override
  String get modelFetchInvertTooltip => '反选';

  @override
  String get providerDetailPageRemoveGroupTooltip => '移除本组';

  @override
  String get providerDetailPageAddGroupTooltip => '添加本组';

  @override
  String get providerDetailPageDeleteText => '删除';

  @override
  String get providerDetailPageDetectSuccess => '检测成功';

  @override
  String get providerDetailPageDetectFailed => '检测失败';

  @override
  String get providerDetailPageEditTooltip => '编辑';

  @override
  String get providerDetailPageTestConnectionTitle => '测试连接';

  @override
  String get providerDetailPageTestSuccessMessage => '测试成功';

  @override
  String get providerDetailPageSelectModelButton => '选择模型';

  @override
  String get providerDetailPageChangeButton => '更换';

  @override
  String get providerDetailPageTestingMessage => '正在测试…';

  @override
  String get mcpServerEditSheetEnabledLabel => '是否启用';

  @override
  String get mcpServerEditSheetNameLabel => '名称';

  @override
  String get mcpServerEditSheetTransportLabel => '传输类型';

  @override
  String get mcpServerEditSheetSseRetryHint => '如果SSE连接失败，请多试几次';

  @override
  String get mcpServerEditSheetUrlLabel => '服务器地址';

  @override
  String get mcpServerEditSheetCustomHeadersTitle => '自定义请求头';

  @override
  String get mcpServerEditSheetHeaderNameLabel => '请求头名称';

  @override
  String get mcpServerEditSheetHeaderNameHint => '如 Authorization';

  @override
  String get mcpServerEditSheetHeaderValueLabel => '请求头值';

  @override
  String get mcpServerEditSheetHeaderValueHint => '如 Bearer xxxxxx';

  @override
  String get mcpServerEditSheetRemoveHeaderTooltip => '删除';

  @override
  String get mcpServerEditSheetAddHeader => '添加请求头';

  @override
  String get mcpServerEditSheetUrlRequired => '请输入服务器地址';

  @override
  String get mcpServerEditSheetTitleEdit => '编辑 MCP';

  @override
  String get mcpServerEditSheetTitleAdd => '添加 MCP';

  @override
  String get mcpServerEditSheetSyncToolsTooltip => '同步工具';

  @override
  String get mcpServerEditSheetTabBasic => '基础设置';

  @override
  String get mcpServerEditSheetTabTools => '工具';

  @override
  String get mcpServerEditSheetNoToolsHint => '暂无工具，点击上方同步';

  @override
  String get mcpAcademicSettingsTitle => '学术搜索 API 密钥';

  @override
  String get mcpServerEditSheetSave => '保存';

  @override
  String get mcpJsonEditParseFailed => 'JSON 解析失败';

  @override
  String get mcpJsonEditSavedApplied => '已保存并应用';

  @override
  String get mcpJsonEditTitle => '编辑json';

  @override
  String get mcpTimeoutInvalid => '请输入大于 0 的秒数';

  @override
  String get mcpTimeoutDialogTitle => '工具调用超时';

  @override
  String get mcpTimeoutSecondsLabel => '工具调用超时（秒）';

  @override
  String get importProviderSheetTitle => '导入供应商';

  @override
  String get importProviderSheetScanQrTooltip => '扫码导入';

  @override
  String importProviderSheetImportSuccessMessage(int count) {
    return '已导入$count个供应商';
  }

  @override
  String importProviderSheetImportFailedMessage(String error) {
    return '导入失败: $error';
  }

  @override
  String get importProviderSheetFromGalleryTooltip => '从相册导入';

  @override
  String get importProviderSheetDescription =>
      '粘贴分享字符串（可多行，每行一个）或 ChatBox JSON';

  @override
  String get importProviderSheetImportButton => '导入';

  @override
  String get addProviderSheetEnabledLabel => '是否启用';

  @override
  String get addProviderSheetNameLabel => '名称';

  @override
  String get addProviderSheetApiPathLabel => 'API 路径';

  @override
  String get addProviderSheetVertexAiLocationLabel => '位置';

  @override
  String get addProviderSheetVertexAiProjectIdLabel => '项目ID';

  @override
  String get addProviderSheetVertexAiServiceAccountJsonLabel =>
      '服务账号 JSON（粘贴或导入）';

  @override
  String get addProviderSheetImportJsonButton => '导入 JSON';

  @override
  String get addProviderSheetTitle => '添加供应商';

  @override
  String get shareProviderSheetTitle => '分享供应商配置';

  @override
  String get shareProviderSheetDescription => '复制下面的分享字符串，或使用二维码分享。';

  @override
  String get chatMessageWidgetCopiedToClipboard => '已复制到剪贴板';

  @override
  String get messageMoreSheetEdit => '编辑';

  @override
  String get messageMoreSheetDelete => '删除';

  @override
  String unsupportedAttachmentStripped(int count) {
    return '此模型或供应商无法接收音频，$count 个音频附件不会发送。';
  }

  @override
  String attachmentSkippedNotice(String fileName, String reason) {
    return '附件「$fileName」未送出：$reason';
  }

  @override
  String get attachmentErrorTooLarge => '文件超过 10 MB 原生上限';

  @override
  String get attachmentErrorUnavailable => '文件不存在或无法读取';

  @override
  String get attachmentErrorUnsupportedFormat => '不支持的音频格式';

  @override
  String get attachmentErrorUnsupportedProvider => '此服务商不支持原生输入';

  @override
  String get attachmentOmittedPlaceholder => '（附件未送出）';

  @override
  String get attachmentNotSupportedByModel => '目前模型不支援音訊附件。';

  @override
  String get attachmentAudioLabel => '音频';

  @override
  String get attachmentVideoNotSupportedByModel => '当前模型或供应商不支持视频附件。';

  @override
  String get unsupportedVideoInputBlocked =>
      '当前模型或供应商无法接收视频附件。请移除视频，或切换到支持视频输入的模型。';

  @override
  String get attachmentErrorVideoTooLarge => '视频超过 512 MB 托管上限';

  @override
  String get attachmentErrorInlineMediaTooLarge =>
      '视频与同轮附件合计超过 24 MB inline 媒体上限。请缩短或移除视频，或改用 GPT-6.3 Astra 托管视频。';

  @override
  String get attachmentErrorVideoUnsupportedFormat => '视频文件不存在或无法读取';

  @override
  String get attachmentErrorInlineAudioTooLarge =>
      'inline 音频超过 24 MB 上限。请缩短音频或开启新对话。';

  @override
  String get attachmentErrorAudioTooLarge => '音频超过 100 MB 上限';

  @override
  String get attachmentErrorUploadFailed => '无法将附件上传到供应商。请重试。';

  @override
  String get videoRequiresOpenAiKeyNotice =>
      '视频输入需要 OpenAI API key（ChatGPT 登录不支持托管视频）。';

  @override
  String get videoToolsConflictNotice => 'OpenAI 托管视频无法与客户端工具同时使用。请关闭工具或另开对话。';

  @override
  String get responsesMediaCustomOverrideConflict =>
      '发送音频或视频前，请先移除自定义 input 或 model 覆盖。';

  @override
  String get videoAttachmentLabel => '视频';

  @override
  String get attachmentUnavailable => '附件不可用';

  @override
  String get attachmentPlay => '播放';

  @override
  String get attachmentPause => '暂停';

  @override
  String chatMessageWidgetFileNotFound(String fileName) {
    return '文件不存在: $fileName';
  }

  @override
  String chatMessageWidgetCannotOpenFile(String message) {
    return '无法打开文件: $message';
  }

  @override
  String chatMessageWidgetOpenFileError(String error) {
    return '打开文件失败: $error';
  }

  @override
  String get chatMessageWidgetThinking => '正在思考...';

  @override
  String get chatMessageWidgetTranslation => '翻译';

  @override
  String get chatMessageWidgetCitationNotFound => '未找到引用来源';

  @override
  String chatMessageWidgetCannotOpenUrl(String url) {
    return '无法打开链接: $url';
  }

  @override
  String get chatMessageWidgetOpenLinkError => '打开链接失败';

  @override
  String chatMessageWidgetCitationsTitle(int count) {
    return '引用（共$count条）';
  }

  @override
  String get chatMessageWidgetCreateMemory => '创建记忆';

  @override
  String get todoCardTitle => '计划';

  @override
  String todoCardCompleted(Object completed, Object total) {
    return '已完成 $completed/$total';
  }

  @override
  String get todoCardWaiting => '正在写计划…';

  @override
  String get todoCardInterrupted => '计划更新已中断，维持最近一次快照。';

  @override
  String get todoCardError => '计划更新失败，原计划保持不变。';

  @override
  String get todoCardCleared => '计划已清空。';

  @override
  String get todoPlanTitle => '当前计划';

  @override
  String get todoPlanEmptyTitle => '暂无计划';

  @override
  String get todoPlanEmptyBody => '多步骤任务开始时，助手会在这里写下计划，并在执行过程中持续更新。';

  @override
  String get todoPlanClearedTitle => '没有进行中的计划';

  @override
  String get todoPlanClearedBody => '此对话的计划已清除。';

  @override
  String get todoPlanClear => '清除计划';

  @override
  String get todoPlanClearConfirmTitle => '要清除计划吗？';

  @override
  String get todoPlanClearConfirmBody => '这会在对话中留下一条“清除计划”记录，助手将知道当前没有计划。';

  @override
  String get todoPlanClearedSnack => '计划已清除';

  @override
  String get todoPlanClearFailed => '无法清除计划';

  @override
  String get todoPlanLoadFailed => '无法加载计划';

  @override
  String todoPlanUpdatedAt(String time) {
    return '更新于 $time';
  }

  @override
  String get todoPlanRunning => '进行中';

  @override
  String get todoPlanExpand => '展开';

  @override
  String get todoPlanCollapse => '收起';

  @override
  String get askUserCardTitle => '问题';

  @override
  String get askUserOther => '其他…';

  @override
  String get askUserSkip => '跳过';

  @override
  String get askUserSubmit => '提交';

  @override
  String get askUserAnswered => '已回答';

  @override
  String get askUserSkipped => '已跳过';

  @override
  String get askUserNoAnswer => '（未作答）';

  @override
  String get askUserPending => '等待你作答';

  @override
  String approvalPendingTitle(String tool) {
    return '等待审批：$tool';
  }

  @override
  String approvalDeniedTitle(String tool) {
    return '已拒绝：$tool';
  }

  @override
  String approvalTimeoutTitle(String tool) {
    return '审批超时：$tool';
  }

  @override
  String get approvalPendingPill => '待审批';

  @override
  String get approvalExecuting => '已批准，执行中…';

  @override
  String get approvalExecutingPill => '已批准';

  @override
  String approvalExecutingTitle(String tool) {
    return '已批准，执行中：$tool';
  }

  @override
  String get approvalResolveBusy => '正在生成回复，请稍后再试。';

  @override
  String get approvalAlreadyResolved => '这个审批已处理过。如仍需执行，请让模型重新提出。';

  @override
  String get approvalResolveUnavailable => '找不到这个审批请求。请让模型重新提出。';

  @override
  String get approvalTimedOutNotice => '审批已超时，工具未执行。';

  @override
  String approvalOutsideWorkspace(String path) {
    return '工作区之外：$path';
  }

  @override
  String get approvalApprove => '批准';

  @override
  String get approvalAlwaysAllow => '总是允许';

  @override
  String get approvalDeny => '拒绝';

  @override
  String get developerModeTitle => '开发者模式';

  @override
  String get developerModeMasterTitle => '启用命令执行';

  @override
  String get developerModeMasterSubtitle =>
      '在桌面对话中加入 shell_run 工具。命令会以你的用户权限在工作区沙盒之外执行。Android 不支持。';

  @override
  String get developerModeDesktopOnly => '命令执行仅支持 Windows、macOS 与 Linux。';

  @override
  String get developerModeWarning => '仅在你了解模型可以在此电脑上执行命令时启用。允许列表之外的每个命令仍会要求审批。';

  @override
  String get developerModeAllowlistTitle => '命令允许列表';

  @override
  String get developerModeAllowlistSubtitle =>
      '免审批即可执行的程序。其他程序一律先询问。复合命令会逐段检查。';

  @override
  String get developerModeAddProgram => '添加程序';

  @override
  String get developerModeAddProgramHint => '例如 cargo';

  @override
  String get developerModeRemoveProgram => '移除';

  @override
  String get developerModeAllowlistEmpty => '允许列表是空的，每个命令都会要求审批。';

  @override
  String get developerModeDetected => '已在 PATH 中找到';

  @override
  String get developerModeNotDetected => '在 PATH 中找不到';

  @override
  String get approvalShellCommand => '命令';

  @override
  String approvalShellAlwaysAllowHint(String programs) {
    return '总是允许会将这些程序加入允许列表：$programs';
  }

  @override
  String chatMessageWidgetShellRun(String command) {
    return '运行：$command';
  }

  @override
  String chatMessageWidgetFileGrep(String pattern) {
    return '搜索内容：$pattern';
  }

  @override
  String chatMessageWidgetFileViewImage(String path) {
    return '查看图片：$path';
  }

  @override
  String get approvalSettingsTitle => '工具审批政策';

  @override
  String get approvalStrictModeTitle => '严格模式';

  @override
  String get approvalStrictModeSubtitle => '原本会询问审批的工具调用一律拒绝，不显示审批提示。';

  @override
  String get approvalOverridesTitle => '总是允许';

  @override
  String get approvalOverridesSubtitle => '此列表中的工具调用跳过审批提示，可在审批卡上添加。';

  @override
  String get approvalOverridesEmpty => '还没有总是允许的项目。';

  @override
  String get approvalOverrideRemove => '移除';

  @override
  String approvalOverridePath(String path) {
    return '路径：$path';
  }

  @override
  String get chatMessageWidgetEditMemory => '编辑记忆';

  @override
  String get chatMessageWidgetDeleteMemory => '删除记忆';

  @override
  String chatMessageWidgetWebSearch(String query) {
    return '联网检索: $query';
  }

  @override
  String chatMessageWidgetSearchSwitchedFromTo(String from, String to) {
    return '已从 $from 切换至 $to';
  }

  @override
  String get chatMessageWidgetBuiltinSearch => '模型内置搜索';

  @override
  String chatMessageWidgetToolResult(String name) {
    return '调用工具: $name';
  }

  @override
  String chatMessageWidgetToolCall(String name) {
    return '调用工具: $name';
  }

  @override
  String get chatMessageWidgetNoResultYet => '（暂无结果）';

  @override
  String get chatMessageWidgetLoadResultFailed => '无法加载工具结果。';

  @override
  String get chatMessageWidgetArguments => '参数';

  @override
  String get chatMessageWidgetResult => '结果';

  @override
  String get chatMessageWidgetDiff => '变更';

  @override
  String chatMessageWidgetCitationsCount(int count) {
    return '共$count条引用';
  }

  @override
  String get chatMessageWidgetDeepThinking => '深度思考';

  @override
  String get processGroupWorking => '处理中...';

  @override
  String get processGroupWorked => '已完成';

  @override
  String get chatMessageWidgetSelectAll => '全选';

  @override
  String get chatMessageWidgetCopy => '复制';

  @override
  String get messageMoreSheetSelectCopy => '选择复制';

  @override
  String get messageMoreSheetRenderWebView => '网页视图渲染';

  @override
  String get messageMoreSheetShare => '分享';

  @override
  String get messageMoreSheetCreateBranch => '创建分支';

  @override
  String get messageEditPageTitle => '编辑消息';

  @override
  String get messageEditPageHint => '输入消息内容…';

  @override
  String get messageExportSheetDateTimeWithSecondsPattern =>
      'yyyy年M月d日 HH:mm:ss';

  @override
  String get backupPageExportToFile => '导出为文件';

  @override
  String get messageExportSheetMarkdown => 'Markdown';

  @override
  String get messageExportSheetSingleMarkdownSubtitle => '将该消息导出为 Markdown 文件';

  @override
  String get messageExportSheetPlainText => '纯文本';

  @override
  String get messageExportSheetSingleTxtSubtitle => '将该消息导出为 TXT 文件';

  @override
  String get messageExportSheetExportImage => '导出为图片';

  @override
  String get messageExportSheetSingleExportImageSubtitle => '将该消息渲染为 PNG 图片';

  @override
  String get messageExportSheetShowThinkingAndToolCards => '显示思考卡片和工具卡片';

  @override
  String get messageExportSheetShowThinkingContent => '显示思考内容';

  @override
  String get messageExportThinkingContentLabel => '思考内容';

  @override
  String get messageExportSheetBatchMarkdownSubtitle => '将选中的消息导出为 Markdown 文件';

  @override
  String get messageExportSheetBatchTxtSubtitle => '将选中的消息导出为 TXT 文件';

  @override
  String get messageExportSheetBatchExportImageSubtitle => '将选中的消息渲染为 PNG 图片';

  @override
  String messageExportSheetBatchConversationsTitle(int count) {
    return '导出 $count 个对话';
  }

  @override
  String get messageExportSheetBatchConversationMarkdownSubtitle =>
      '将每个对话导出为 Markdown 文件';

  @override
  String get messageExportSheetBatchConversationTxtSubtitle =>
      '将每个对话导出为 TXT 文件';

  @override
  String get messageExportSheetBatchConversationImageSubtitle =>
      '将每个对话渲染为 PNG 图片';

  @override
  String get messageExportSheetChooseExportFolder => '选择导出文件夹';

  @override
  String messageExportSheetExportedCount(int count) {
    return '已导出 $count 个文件';
  }

  @override
  String get messageExportSheetSegmentedImage => '分段图片';

  @override
  String get messageExportSheetSegmentedImageSubtitle => '将长内容拆成多张图片';

  @override
  String messageExportSheetImageDownscaled(String ratio) {
    return '图片已自动降至 $ratio 以符合大小限制。';
  }

  @override
  String get exportDisclaimerAiGenerated => '内容由 AI 生成，请仔细甄别';

  @override
  String get messageExportSheetExporting => '正在导出…';

  @override
  String get messageEditDialogTitle => 'Edit Message';

  @override
  String get cameraPermissionDeniedMessage => '未授予相机权限';

  @override
  String incomingShareFilesFailed(int count) {
    return '有 $count 个分享文件无法导入。';
  }

  @override
  String get openSystemSettings => 'Settings';

  @override
  String get searchProviderBingLocalDescription =>
      '使用网络抓取工具获取必应搜索结果。无需 API 密钥，但可能不够稳定。';

  @override
  String get searchProviderTavilyDescription =>
      '为大型语言模型（LLMs）优化的 AI 搜索 API，提供高质量、相关的搜索结果。';

  @override
  String get searchProviderExaDescription => '具备语义理解的神经搜索引擎。适合研究与查找特定内容。';

  @override
  String get searchProviderZhipuDescription =>
      '智谱 AI 旗下中文 AI 搜索服务，针对中文内容与查询进行了优化。';

  @override
  String get searchProviderSearXNGDescription => '注重隐私的元搜索引擎。需自建实例，无跟踪。';

  @override
  String get searchProviderLinkUpDescription =>
      '提供来源可追溯答案的搜索 API，同时提供搜索结果与 AI 摘要。';

  @override
  String get searchProviderBraveDescription => 'Brave 独立搜索引擎。注重隐私，无跟踪或画像。';

  @override
  String get searchProviderMetasoDescription => '秘塔中文搜索引擎。面向中文内容优化并提供 AI 能力。';

  @override
  String get searchProviderOllamaDescription =>
      'Ollama 网络搜索 API。为模型补充最新信息，减少幻觉并提升准确性。';

  @override
  String get searchProviderJinaDescription => '适合开发者和企业用于 AI 搜索应用。支持多语言与多模态。';

  @override
  String get searchProviderBochaDescription =>
      '博查 AI 全网网页搜索，支持时间范围与摘要，更适合 AI 使用。';

  @override
  String get searchProviderPerplexityDescription =>
      'Perplexity 搜索 API。提供排序的网页结果，支持区域与域名过滤。';

  @override
  String get searchProviderDuckDuckGoDescription =>
      '基于 DDGS 的 DuckDuckGo 隐私搜索，无需 API 密钥，支持设置地区。';

  @override
  String get searchProviderTinyfishDescription =>
      '使用 Tinyfish Search API 搜索即时网页结果。';

  @override
  String get searchProviderDoubaoDescription => '火山引擎豆包网页搜索 API。';

  @override
  String get searchProviderStepFunDescription =>
      '通过 StepFun POST /v1/search 进行网页搜索。';

  @override
  String get searchProviderFirecrawlDescription =>
      'Firecrawl Search API v2。API Key 可选。此处不支持 Scrape。';

  @override
  String get searchServiceNameQuerit => 'Querit';

  @override
  String get searchProviderQueritDescription =>
      '面向 LLM 应用的 Querit 搜索 API。返回实时网页结果，并支持站点、时间、国家和语言过滤。';

  @override
  String get searchServiceNameSerper => 'Serper';

  @override
  String get searchProviderSerperDescription =>
      'Serper Google 搜索 API。响应快速，支持国家/地区、语言、时间和页码过滤。';

  @override
  String get searchServiceNameGrok => 'Grok';

  @override
  String get searchProviderGrokDescription =>
      '通过 xAI Responses API 使用 Grok 搜索。调用网页和 X 搜索工具，并返回带引用的来源。';

  @override
  String get searchServicesDialogCountryOptional => '国家/地区（可选）';

  @override
  String get searchServicesDialogLanguageOptional => '语言（可选）';

  @override
  String get searchServicesDialogTimeFilterOptional => '时间过滤（可选）';

  @override
  String get searchServicesDialogPageOptional => '页码（可选）';

  @override
  String get searchServicesDialogPageInvalid => '页码必须是正整数。';

  @override
  String get searchServicesDialogSitesIncludeOptional => '包含站点（可选）';

  @override
  String get searchServicesDialogSitesExcludeOptional => '排除站点（可选）';

  @override
  String get searchServicesDialogTimeRangeOptional => '时间范围（可选）';

  @override
  String get searchServicesDialogCountriesOptional => '国家（可选）';

  @override
  String get searchServicesDialogLanguagesOptional => '语言（可选）';

  @override
  String get searchServicesDialogSitesHint => 'example.com, docs.example.com';

  @override
  String get searchServicesDialogTimeRangeHint => 'd7';

  @override
  String get searchServicesDialogCountriesHint => 'united states, japan';

  @override
  String get searchServicesDialogLanguagesHint => 'english, japanese';

  @override
  String get searchServicesDialogCategoryOptional => '分类（可选）';

  @override
  String get searchServicesDialogLocationOptional => '位置（可选）';

  @override
  String get searchProviderArxivDescription =>
      'arXiv 预印本库，涵盖物理、数学、计算机科学等领域。无需 API 密钥。';

  @override
  String get searchProviderPubMedDescription =>
      'PubMed 生物医学文献检索，返回摘要。无需 API 密钥（填写密钥可提高速率限制）。';

  @override
  String get searchProviderSemanticScholarDescription =>
      'Semantic Scholar 学术搜索，包含引用数与 AI 摘要。API 密钥可选。';

  @override
  String get selectCopyPageCopiedAll => '已复制全部';

  @override
  String get selectCopyPageCopyAll => '复制全部';

  @override
  String get selectCopyPageTitle => '选择复制';

  @override
  String get messageWebViewRefreshTooltip => '刷新';

  @override
  String get messageWebViewForwardTooltip => '前进';

  @override
  String get messageWebViewOpenInBrowser => '在浏览器中打开';

  @override
  String get messageWebViewConsoleLogs => '控制台日志';

  @override
  String get messageWebViewNoConsoleMessages => '暂无控制台消息';

  @override
  String get assistantEditPreviewTitle => '预览';

  @override
  String get imagePreviewSheetSaveSuccess => '已保存到相册';

  @override
  String imagePreviewSheetSaveFailed(String error) {
    return '保存失败: $error';
  }

  @override
  String get settingsPageShare => '分享';

  @override
  String get imagePreviewSheetSaveImage => '保存图片';

  @override
  String get languageDisplayTraditionalChinese => '繁體中文';

  @override
  String get languageDisplaySimplifiedChinese => 'Simplified Chinese';

  @override
  String get languageDisplayEnglish => 'English';

  @override
  String get languageDisplayJapanese => '日本語';

  @override
  String get languageDisplayKorean => '한국어';

  @override
  String get languageDisplayFrench => 'Français';

  @override
  String get languageDisplayGerman => 'Deutsch';

  @override
  String get languageDisplayItalian => 'Italiano';

  @override
  String get languageDisplaySpanish => 'Español';

  @override
  String get languageSelectSheetClearButton => '清空翻译';

  @override
  String get storageSpaceCategoryImages => '图片';

  @override
  String get storageSpaceCategoryFiles => '文件';

  @override
  String get storageSpaceCategoryChatData => '聊天记录';

  @override
  String get storageSpaceCategoryAssistantData => '项目';

  @override
  String get storageSpaceCategoryCache => '缓存';

  @override
  String get storageSpaceCategoryLogs => '日志';

  @override
  String get storageSpaceCategoryOther => '应用';

  @override
  String get storageSpaceSubChatMessages => '消息';

  @override
  String get storageSpaceSubChatConversations => '会话';

  @override
  String get storageSpaceSubChatToolEvents => '工具事件';

  @override
  String get storageSpaceSubAssistantAvatars => '头像';

  @override
  String get storageSpaceSubAssistantImages => '图片';

  @override
  String get storageSpaceSubCacheAvatars => '头像缓存';

  @override
  String get storageSpaceSubCacheOther => '其他缓存';

  @override
  String get storageSpaceSubCacheSystem => '系统缓存';

  @override
  String get storageSpaceSubLogsFlutter => '运行日志';

  @override
  String get storageSpaceSubLogsRequests => '网络日志';

  @override
  String get storageSpaceSubLogsOther => '其他日志';

  @override
  String get storageSpaceClearConfirmTitle => '确认清理';

  @override
  String storageSpaceClearConfirmMessage(String targetName) {
    return '确定要清理 $targetName 吗？';
  }

  @override
  String get storageSpaceClearButton => '清理';

  @override
  String storageSpaceClearDone(String targetName) {
    return '已清理 $targetName';
  }

  @override
  String storageSpaceClearFailed(String error) {
    return '清理失败：$error';
  }

  @override
  String get storageSpaceLoadFailed => '加载失败';

  @override
  String get storageSpacePageTitle => '存储空间';

  @override
  String get storageSpaceRefreshTooltip => '刷新';

  @override
  String get chatStoragePageTitle => '聊天储存';

  @override
  String get chatStorageSqliteSection => 'SQLite 数据库';

  @override
  String get chatStorageLegacySection => 'Legacy Hive 文件';

  @override
  String get chatStorageDatabaseSize => '数据库';

  @override
  String get chatStorageWalSize => 'WAL';

  @override
  String chatStorageConversationsCount(int count) {
    return '$count 个对话';
  }

  @override
  String chatStorageMessagesCount(int count) {
    return '$count 条消息';
  }

  @override
  String chatStoragePartsCount(int count) {
    return '$count 个工具片段';
  }

  @override
  String get chatStorageLegacyImportDisabled => '已停用 legacy 导入';

  @override
  String get chatStorageImportLegacy => '导入 legacy Hive';

  @override
  String get chatStorageImportLegacyTitle => '导入旧版聊天文件？';

  @override
  String get chatStorageImportLegacyBody =>
      '从 legacy Hive 快照加入缺少的对话、消息、工具结果、签名、文件记录与工作区绑定。现有聊天不会被覆盖。';

  @override
  String get chatStorageImportLegacyWarning =>
      '请先停止正在进行的回复。Hive 快照会保留；只有验证成功后才会移除 legacy 导入锁定。';

  @override
  String get chatStorageImportLegacyConfirm => '导入';

  @override
  String get chatStorageImportStagePreparing => '正在准备旧版数据…';

  @override
  String get chatStorageImportStageReading => '正在读取旧版聊天数据…';

  @override
  String get chatStorageImportStageMerging => '正在合并到 SQLite…';

  @override
  String get chatStorageImportStageVerifying => '正在验证导入的数据…';

  @override
  String chatStorageImportLegacyDone(
    int conversations,
    int messages,
    int conflicts,
  ) {
    return '已导入 $conversations 个对话与 $messages 条消息；$conflicts 项冲突保留现有数据。';
  }

  @override
  String get chatStorageImportLegacyLockRemains =>
      '导入已完成，但无法移除 legacy 导入锁定。请重试导入以清除它。';

  @override
  String get chatStorageNoLegacyFiles => '已无 legacy 聊天文件。';

  @override
  String get chatStorageCleanupInterrupted => 'Legacy 清理已中断；请验证文件后继续清理。';

  @override
  String get chatStorageExportValid => '已有通过验证的 legacy 导出。';

  @override
  String get chatStorageExportLegacy => '导出 legacy 文件';

  @override
  String get chatStorageDeleteLegacy => '删除 legacy 文件';

  @override
  String get chatStorageResumeCleanup => '继续中断的清理';

  @override
  String get chatStorageMaintenanceSection => '维护';

  @override
  String get chatStorageOptimize => '优化数据库';

  @override
  String get chatStorageOptimizeWarning =>
      '请先停止进行中的回复。压实数据库可能需要一些时间，并需要可用磁盘空间。';

  @override
  String chatStorageExportSuccess(String path) {
    return '已导出至 $path';
  }

  @override
  String get chatStorageExportRequired => '请先导出 legacy 文件再删除。';

  @override
  String get chatStorageDeleteWarning =>
      '这会永久删除 legacy Hive 聊天文件，SQLite 数据库不受影响。';

  @override
  String get chatStorageDeleteConfirm => '删除 legacy 文件';

  @override
  String chatStorageCleanupCompleted(String date) {
    return 'Legacy 清理已于 $date 完成。';
  }

  @override
  String chatStorageBlocked(String reason) {
    return '无法清理：$reason';
  }

  @override
  String get chatStorageDiscardNeverMigratedWarning =>
      '这些文件从未导入 SQLite。导出后可明确选择丢弃。';

  @override
  String get chatStorageCleanupDone => '已删除 legacy 文件。';

  @override
  String get chatStorageResetMarker => '清除已完成的清理记录';

  @override
  String get chatStorageResetMarkerWarning =>
      '清理完成后又出现了新的 legacy 文件。要忘记完成记录，以便重新导出并删除吗？此步骤不会删除任何聊天数据。';

  @override
  String get chatStorageOptimizeDone => '数据库已优化。';

  @override
  String get chatStorageStartupBackingUp => '正在备份旧版聊天数据…';

  @override
  String get chatStorageMigrationNotificationTitle => '正在更新聊天存储';

  @override
  String get chatStorageMigrationNotificationText =>
      'OmniChat 正在迁移聊天记录，你可以先切换到其他应用。';

  @override
  String get chatMigrationBackupTitle => '升级前要备份聊天记录吗？';

  @override
  String get chatMigrationBackupBody => 'OmniChat 会把聊天记录迁移到新的本地数据库。这是一次性升级。';

  @override
  String get chatMigrationBackupRecommended =>
      '建议先保存备份。备份包含旧版聊天文件与可读的 chats.json。';

  @override
  String get chatMigrationBackupNow => '立即备份';

  @override
  String get chatMigrationBackupSkip => '不备份并继续';

  @override
  String get chatMigrationBackupFolderTitle => '选择备份文件夹';

  @override
  String get chatStorageStartupTitle => '正在准备聊天存储';

  @override
  String get chatStorageStartupSubtitle => '聊天记录会保留在此设备上。';

  @override
  String get chatStorageRecoveryTitle => '聊天存储需要处理';

  @override
  String get chatStorageRecoveryBody => '先前安装的聊天数据库已丢失。请选择如何恢复聊天记录。';

  @override
  String get chatStorageRecoveryFailedBody => '恢复未完成。你可以重试，或选择下方其他选项。';

  @override
  String get chatStorageRecoveryRestore => '从备份还原';

  @override
  String get chatStorageRecoveryRestoreHint =>
      '选择 OmniChat 备份 zip。只会还原聊天记录与附件；当前的设置与 API 密钥不会被更改，因此不需要输入备份密码。';

  @override
  String get chatStorageRecoveryRebuild => '从旧版 Hive 重建';

  @override
  String get chatStorageRecoveryRebuildHint => '使用未修改的 Hive 文件重建 SQLite。建议先备份。';

  @override
  String get chatStorageRecoveryReset => '重置聊天存储';

  @override
  String get chatStorageRecoveryResetHint => '创建空数据库。Hive 文件会保留，但不会自动导入。';

  @override
  String get chatStorageRecoveryRestoring => '正在还原备份…';

  @override
  String get chatStorageRecoveryRebuilding => '正在从旧版 Hive 重建…';

  @override
  String get chatStorageRecoveryResetting => '正在重置聊天存储…';

  @override
  String get chatStorageRecoveryConfirmRestoreTitle => '要还原此备份吗？';

  @override
  String get chatStorageRecoveryConfirmRestoreBody =>
      '当前 SQLite 聊天记录会被替换。备份文件不会被修改。当前的供应商设置与 API 密钥会保持现状；若需要完整还原，请到「设置 → 备份与还原」操作。';

  @override
  String get chatStorageRecoveryConfirmRebuildTitle => '要从旧版 Hive 重建吗？';

  @override
  String get chatStorageRecoveryConfirmRebuildBody =>
      '将使用旧版 Hive 文件重建 SQLite。Hive 文件不会被修改。若可能，请先备份。';

  @override
  String get chatStorageRecoveryConfirmResetTitle => '要重置聊天存储吗？';

  @override
  String get chatStorageRecoveryConfirmResetBody =>
      'SQLite 聊天数据库将被删除并重建为空。旧版 Hive 文件会保留，但不会自动导入。';

  @override
  String get chatStorageRecoveryCancel => '取消';

  @override
  String get chatStorageRecoveryErrorTitle => '恢复失败';

  @override
  String get chatStorageRecoveryRestoreDone => '聊天记录已还原。设置与 API 密钥未变更。';

  @override
  String get chatStorageRecoveryRebuildDone => '已从旧版 Hive 重建聊天存储。';

  @override
  String get chatStorageRecoveryResetDone => '聊天存储已重置。';

  @override
  String get chatStorageStartupChecking => '正在检查聊天数据库…';

  @override
  String get chatStorageStartupOpeningHive => '正在打开旧版聊天数据…';

  @override
  String get chatStorageStartupImportingMessages => '正在迁移对话与消息…';

  @override
  String get chatStorageStartupImportingToolEvents => '正在迁移工具结果…';

  @override
  String get chatStorageStartupImportingWorkspaces => '正在迁移工作区设置…';

  @override
  String get chatStorageStartupValidating => '正在校验迁移后的数据…';

  @override
  String get chatStorageStartupOpening => '正在打开聊天存储…';

  @override
  String chatStorageStartupCounts(int conversations, int messages) {
    return '$conversations 个对话 · $messages 条消息';
  }

  @override
  String chatStorageStartupQuarantine(int count) {
    return '$count 项需要检查';
  }

  @override
  String get chatStorageStartupInitialHint =>
      '聊天记录较多时可能需要一点时间，请保持 OmniChat 开启直到完成。';

  @override
  String get chatStorageStartupFailedTitle => '聊天存储未能启动';

  @override
  String get chatStorageStartupFailedBody => '没有删除任何数据。请重试，或复制诊断信息以便排查。';

  @override
  String get chatStorageStartupRetry => '重试';

  @override
  String get chatStorageStartupCopyDiagnostics => '复制诊断信息';

  @override
  String get chatStorageStartupDiagnosticsCopied => '诊断信息已复制。';

  @override
  String get storageSpaceTotalLabel => '已用空间';

  @override
  String storageSpaceClearableLabel(String size) {
    return '可清理：$size';
  }

  @override
  String storageSpaceClearableHint(String size) {
    return '共发现可清理空间 $size';
  }

  @override
  String storageSpaceFilesCount(int count) {
    return '$count 个文件';
  }

  @override
  String get storageSpaceSafeToClearHint => '可安全清理，不影响聊天记录。';

  @override
  String get storageSpaceNotSafeToClearHint => '可能影响聊天记录，请谨慎删除。';

  @override
  String get storageSpaceClearAvatarCacheButton => '清理头像缓存';

  @override
  String get storageSpaceClearCacheButton => '清理缓存';

  @override
  String get storageSpaceClearLogsButton => '清理日志';

  @override
  String get storageSpaceBreakdownTitle => '明细';

  @override
  String get storageSpaceDeleteConfirmTitle => '确认删除';

  @override
  String storageSpaceDeleteUploadsConfirmMessage(int count) {
    return '删除 $count 个项目？删除后聊天记录中的附件可能无法打开。';
  }

  @override
  String storageSpaceDeletedUploadsDone(int count) {
    return '已删除 $count 个项目';
  }

  @override
  String get storageSpaceNoUploads => '暂无内容';

  @override
  String get storageSpaceClearSelection => '清空选择';

  @override
  String get storageSpaceSelectAll => '全选';

  @override
  String storageSpaceSelectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String storageSpaceUploadsCount(int count) {
    return '共 $count 项';
  }

  @override
  String get displaySettingsPageThemeSettingsTitle => '主题设置';

  @override
  String get displaySettingsPageLanguageTitle => '应用语言';

  @override
  String get displaySettingsPageLanguageChineseLabel => '简体中文';

  @override
  String get displaySettingsPageLanguageEnglishLabel => 'English';

  @override
  String get displaySettingsPageChatItemDisplayTitle => '聊天项显示';

  @override
  String get displaySettingsPageRenderingSettingsTitle => '渲染设置';

  @override
  String get displaySettingsPageBehaviorStartupTitle => '行为与启动';

  @override
  String get displaySettingsPageHapticsSettingsTitle => '触觉反馈';

  @override
  String get displaySettingsPageAndroidBackgroundChatTitle => '后台聊天生成';

  @override
  String get androidBackgroundStatusOff => '关闭';

  @override
  String get androidBackgroundStatusOn => '开启';

  @override
  String get androidBackgroundStatusOther => '开启并通知';

  @override
  String get displaySettingsPageChatMessageBackgroundTitle => '聊天消息背景';

  @override
  String get displaySettingsPageChatMessageBackgroundFrosted => '模糊';

  @override
  String get displaySettingsPageChatMessageBackgroundSolid => '纯色';

  @override
  String get displaySettingsPageChatMessageBackgroundDefault => '默认';

  @override
  String get displaySettingsPageAppFontTitle => '应用字体';

  @override
  String get displaySettingsPageFontLocalFileLabel => '本地文件';

  @override
  String get desktopFontFamilySystemDefault => '系统默认';

  @override
  String get displaySettingsPageCodeFontTitle => '代码字体';

  @override
  String get desktopFontFamilyMonospaceDefault => '系统默认';

  @override
  String get displaySettingsPageChatFontSizeTitle => '聊天字体大小';

  @override
  String get displaySettingsPageAutoScrollIdleTitle => '自动回到底部延迟';

  @override
  String get displaySettingsPageAutoScrollDisabledLabel => '已关闭';

  @override
  String get displaySettingsPageChatBackgroundMaskTitle => '背景图片遮罩透明度';

  @override
  String get fontPickerChooseLocalFile => '选择本地文件';

  @override
  String get fontPickerGetFromGoogleFonts => '从 Google Fonts 获取';

  @override
  String get displaySettingsPageFontResetLabel => '恢复默认';

  @override
  String get androidBackgroundOptionOn => '开启';

  @override
  String get androidBackgroundOptionOnNotify => '开启并在生成完时发送消息';

  @override
  String get androidBackgroundOptionOff => '关闭';

  @override
  String get displaySettingsPageChatFontSampleText => '这是一个示例的聊天文本';

  @override
  String get displaySettingsPageAutoScrollEnableTitle => '自动回到底部';

  @override
  String get displaySettingsPageAutoScrollIdleSubtitle => '用户停止滚动后等待多久再自动回到底部';

  @override
  String get displaySettingsPageShowUserAvatarTitle => '显示用户头像';

  @override
  String get displaySettingsPageShowUserNameTimestampTitle => '显示用户名称和时间戳';

  @override
  String get displaySettingsPageShowUserMessageActionsTitle => '显示用户消息操作按钮';

  @override
  String get displaySettingsPageChatModelIconTitle => '聊天列表模型图标';

  @override
  String get displaySettingsPageShowModelNameTimestampTitle => '显示模型名称和时间戳';

  @override
  String get displaySettingsPageShowTokenStatsTitle => '显示Token和上下文统计';

  @override
  String get displaySettingsPageEnableDollarLatexTitle => '启用 \$...\$ 渲染';

  @override
  String get displaySettingsPageEnableMathTitle => '启用数学公式渲染';

  @override
  String get displaySettingsPageEnableUserMarkdownTitle => '用户消息 Markdown 渲染';

  @override
  String get displaySettingsPageEnableReasoningMarkdownTitle =>
      '思维链 Markdown 渲染';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockTitle => '自动折叠代码块';

  @override
  String get displaySettingsPageLongImageTilingTitle => '长图分块导出';

  @override
  String get displaySettingsPageMobileCodeBlockWrapTitle => '移动端代码块自动换行';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesTitle => '超过多少行自动折叠';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesUnit => '行';

  @override
  String get displaySettingsPageShowThinkingCardsTitle => '显示思考卡片';

  @override
  String get displaySettingsPageShowThinkingCardsSubtitle =>
      '关闭后，聊天中不再显示思考过程卡片';

  @override
  String get displaySettingsPageShowToolCardsTitle => '显示工具卡片';

  @override
  String get displaySettingsPageShowToolCardsSubtitle => '关闭后，聊天中不再显示工具调用卡片';

  @override
  String get displaySettingsPageAutoCollapseThinkingTitle => '自动折叠思考';

  @override
  String get displaySettingsPageReplayToolResultsTitle => '跨轮重放工具结果';

  @override
  String get displaySettingsPageSendToolImagesTitle => '发送工具结果图片';

  @override
  String get displaySettingsPageAnswerReviewTitle => '自我审查';

  @override
  String get displaySettingsPageAnswerReviewDescription => '在最终回答送出前自我审查并修正';

  @override
  String get displaySettingsPageAnswerReviewOptionOff => '关闭';

  @override
  String get displaySettingsPageAnswerReviewOptionSmart => '智能';

  @override
  String get displaySettingsPageAnswerReviewOptionAlways => '每次';

  @override
  String get displaySettingsPageAnswerReviewSmartHint =>
      '仅在有工具结果、长回答、代码、数字或网址时执行';

  @override
  String get displaySettingsPageAnswerReviewCostHint =>
      '自我审查会多一次模型请求，可能增加延迟与 token 费用';

  @override
  String get chatAnswerReviewInProgress => '自我审查中…';

  @override
  String get chatAnswerReviewRevising => '正在修正回答…';

  @override
  String get chatAnswerReviewFailedOpen => '自我审查未完成，已保留原回答';

  @override
  String get chatAnswerReviewCardTitle => '自我审查';

  @override
  String get chatAnswerReviewStatusReviewing => '自我审查中';

  @override
  String get chatAnswerReviewStatusPassed => '已通过';

  @override
  String get chatAnswerReviewStatusRevising => '修正中';

  @override
  String get chatAnswerReviewStatusRevised => '已修正';

  @override
  String get chatAnswerReviewStatusFailedOpen => '自我审查未完成';

  @override
  String get chatAnswerReviewStatusRevisionFailed => '修正失败';

  @override
  String get chatAnswerReviewStatusCancelled => '已取消';

  @override
  String get chatAnswerReviewStatusInterrupted => '已中断';

  @override
  String chatAnswerReviewIssueCount(int count) {
    return '$count 个问题';
  }

  @override
  String get chatAnswerReviewDraftTitle => '初稿';

  @override
  String chatAnswerReviewDraftChars(int count) {
    return '$count 字';
  }

  @override
  String get chatAnswerReviewDraftTruncated => '初稿过长，已截断。';

  @override
  String get chatAnswerReviewShowDraft => '显示完整初稿';

  @override
  String get chatAnswerReviewHideDraft => '收合初稿';

  @override
  String get chatAnswerReviewIssuesTitle => '自我审查结果';

  @override
  String get chatAnswerReviewNoIssues => '未发现阻挡性问题。';

  @override
  String get chatAnswerReviewSeverityBlocker => '阻挡';

  @override
  String get chatAnswerReviewSeverityMajor => '重要';

  @override
  String get chatAnswerReviewSeverityMinor => '轻微';

  @override
  String get chatAnswerReviewLocation => '位置';

  @override
  String get chatAnswerReviewProblem => '问题';

  @override
  String get chatAnswerReviewFix => '建议修正';

  @override
  String get chatAnswerReviewDiffTitle => '修正差异';

  @override
  String chatAnswerReviewDiffSummary(int added, int removed) {
    return '+$added / −$removed';
  }

  @override
  String get chatAnswerReviewDiffNone => '修正后内容与初稿相同。';

  @override
  String get chatAnswerReviewShowDiff => '显示差异';

  @override
  String get chatAnswerReviewHideDiff => '隐藏差异';

  @override
  String chatAnswerReviewReviewTime(int ms) {
    return '自我审查 $ms ms';
  }

  @override
  String chatAnswerReviewRevisionTime(int ms) {
    return '修正 $ms ms';
  }

  @override
  String chatAnswerReviewTokens(int tokens) {
    return '$tokens tokens';
  }

  @override
  String get chatAnswerReviewFailTimeout => '超时';

  @override
  String get chatAnswerReviewFailError => '请求失败';

  @override
  String get chatAnswerReviewFailEmpty => '响应为空';

  @override
  String get chatAnswerReviewFailMalformed => '无法解析自我审查结果';

  @override
  String get chatAnswerReviewFailRevisionFailed => '修正失败，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionToolCall => '修正输出无法解析的工具调用，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionPaused => '修正需要工具审批，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionPatchFailed => '局部补丁套用失败，已保留原回答';

  @override
  String get chatAnswerReviewFailCancelled => '已由你取消';

  @override
  String get chatAnswerReviewFailInterrupted => '完成前中断';

  @override
  String get chatAnswerReviewReviewingHint => '正在审查初稿内容。';

  @override
  String chatAnswerReviewGroupSummary(String status, int count) {
    return '$status · $count 个问题';
  }

  @override
  String get displaySettingsPageShowUpdatesTitle => '显示更新';

  @override
  String get displaySettingsPageMessageNavButtonsTitle => '消息导航按钮';

  @override
  String get displaySettingsPageShowChatListDateTitle => '显示对话列表日期';

  @override
  String get displaySettingsPageKeepSidebarOpenOnAssistantTapTitle =>
      '点选项目时不自动关闭侧边栏';

  @override
  String get displaySettingsPageKeepSidebarOpenOnTopicTapTitle =>
      '点选话题时不自动关闭侧边栏';

  @override
  String get displaySettingsPageKeepAssistantListExpandedOnSidebarCloseTitle =>
      '关闭侧边栏时不折叠项目列表';

  @override
  String get displaySettingsPageNewChatOnAssistantSwitchTitle => '切换项目时新建对话';

  @override
  String get displaySettingsPageNewChatAfterDeleteTitle => '删除话题后新建对话';

  @override
  String get displaySettingsPageNewChatOnLaunchTitle => '启动时新建对话';

  @override
  String get displaySettingsPageHapticsGlobalTitle => '全局触觉反馈';

  @override
  String get displaySettingsPageHapticsIosSwitchTitle => '开关触觉反馈';

  @override
  String get displaySettingsPageHapticsOnSidebarTitle => '侧边栏触觉反馈';

  @override
  String get displaySettingsPageHapticsOnListItemTapTitle => '列表项触觉反馈';

  @override
  String get displaySettingsPageHapticsOnCardTapTitle => '卡片触觉反馈';

  @override
  String get displaySettingsPageHapticsOnGenerateTitle => '消息生成触觉反馈';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationTitle =>
      '生成时保持屏幕常亮';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationSubtitle =>
      '防止锁屏中断较长的移动端回复生成';

  @override
  String get displaySettingsPageLongPasteAsFileTitle => '超长粘贴转为文件';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdTitle => '转换阈值';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdUnit => '字符';

  @override
  String get assistantSettingsPageTitle => '项目设置';

  @override
  String get assistantSettingsCopyButton => '复制';

  @override
  String get assistantSettingsDeleteButton => '删除';

  @override
  String get ttsServicesPageBackButton => '返回';

  @override
  String get ttsServicesPageTitle => '语音服务';

  @override
  String get ttsServicesPageSettingsTooltip => '设置';

  @override
  String get ttsSettingsPageTitle => '语音设置';

  @override
  String get ttsSettingsPlaybackSection => '播放控制';

  @override
  String get ttsSettingsAutoPlayTitle => '自动播放助理回复';

  @override
  String get ttsSettingsAutoPlayDescription => '当 AI 完成回答时自动朗读内容';

  @override
  String get ttsSettingsTextSelectionSection => '内容筛选';

  @override
  String get ttsSettingsTextSelectionTitle => '朗读内容';

  @override
  String get ttsSettingsTextSelectionFullText => '全文';

  @override
  String get ttsSettingsTextSelectionOutsideParentheses => '括号外文字';

  @override
  String get ttsFloatingPlayerLabel => '语音播放器';

  @override
  String get ttsFloatingPauseTooltip => '暂停';

  @override
  String get ttsFloatingResumeTooltip => '继续播放';

  @override
  String get ttsFloatingReplayTooltip => '重新播放';

  @override
  String get ttsFloatingRewind15Tooltip => '后退 15 秒';

  @override
  String get ttsFloatingForward15Tooltip => '前进 15 秒';

  @override
  String get ttsFloatingSpeedTooltip => '播放倍速';

  @override
  String get ttsFloatingCloseTooltip => '关闭播放器';

  @override
  String get ttsFloatingExpandTooltip => '展开播放控制';

  @override
  String get ttsFloatingCollapseTooltip => '收起播放控制';

  @override
  String get ttsServicesFieldLanguageTypeLabel => '语言类型';

  @override
  String get ttsServicesFieldLanguageLabel => '语言';

  @override
  String get ttsServicesPageAddTooltip => 'Add';

  @override
  String get ttsServicesPageSystemTtsTitle => '系统TTS';

  @override
  String get ttsServicesPageSystemTtsAvailableSubtitle => '使用系统内置语音合成';

  @override
  String ttsServicesPageSystemTtsUnavailableSubtitle(String error) {
    return '不可用：$error';
  }

  @override
  String get ttsServicesPageSystemTtsUnavailableNotInitialized => '未初始化';

  @override
  String get ttsServicesPageTestSpeechText => '你好，这是一次测试语音。';

  @override
  String get ttsServicesPageSystemTtsSettingsTitle => '系统 TTS 设置';

  @override
  String get ttsServicesPageEngineLabel => '引擎';

  @override
  String get ttsServicesPageAutoLabel => '自动';

  @override
  String get ttsServicesPageLanguageLabel => '语言';

  @override
  String get ttsServicesPageSpeechRateLabel => '语速';

  @override
  String get ttsServicesPagePitchLabel => '音调';

  @override
  String get ttsServicesPageDoneButton => '完成';

  @override
  String get ttsServicesPageSettingsSavedMessage => '设置已保存。';

  @override
  String get ttsServicesViewDetailsButton => '查看详情';

  @override
  String get ttsServicesDialogErrorTitle => '错误详情';

  @override
  String get ttsServicesCloseButton => '关闭';

  @override
  String get ttsServicesDialogAddTitle => '添加语音服务';

  @override
  String get ttsServicesDialogEditTitle => '编辑语音服务';

  @override
  String get ttsServicesDialogProviderType => '服务提供方';

  @override
  String get ttsServicesFieldNameLabel => '名称';

  @override
  String get ttsServicesFieldApiKeyLabel => 'API Key';

  @override
  String get ttsServicesFieldBaseUrlLabel => 'API 基址';

  @override
  String get ttsServicesFieldModelLabel => '模型';

  @override
  String get ttsServicesFieldEmotionLabel => '情感';

  @override
  String get ttsServicesFieldSpeedLabel => '语速';

  @override
  String get ttsServicesFieldVoiceLabel => '音色';

  @override
  String get ttsServicesDeepSeekHint =>
      'DeepSeek TTS 使用 /v1/tools/tts，输出 24 kHz PCM。音色可选 stella（女声）或 tide（男声）。';

  @override
  String get ttsServicesVolcengineHint =>
      '豆包 3.0 与 2.0 使用不同域名与音色。只有使用代理时才需要修改 Base URL。';

  @override
  String get ttsServicesInvalidConfig => '请检查 API Key、Base URL 与音色后重试。';

  @override
  String get ttsServicesFieldVoiceIdLabel => '音色 ID';

  @override
  String get sttServicesPageBackButton => '返回';

  @override
  String get sttServicesPageTitle => '语音识别';

  @override
  String get sttServicesDialogAddTitle => '新增语音识别服务';

  @override
  String get sttServicesDialogEditTitle => '编辑语音识别服务';

  @override
  String get sttServicesDialogCancelButton => '取消';

  @override
  String get sttServicesDialogAddButton => '新增';

  @override
  String get sttServicesDialogSaveButton => '保存';

  @override
  String get sttServicesDialogProviderType => '服务类型';

  @override
  String get sttServicesFieldNameLabel => '名称';

  @override
  String get sttServicesFieldApiKeyLabel => 'API 密钥';

  @override
  String get sttServicesFieldBaseUrlLabel => 'Base URL';

  @override
  String get sttServicesFieldModelLabel => '模型';

  @override
  String get sttServicesPageSystemSttTitle => '系统STT';

  @override
  String get sttServicesPageSystemSttConfigureTooltip => '配置';

  @override
  String get sttServicesPageNoNetworkServices => '第三方语音识别尚未开放';

  @override
  String get sttServicesPageNotImplementedBadge => '尚未支持转录';

  @override
  String get sttServicesPageAddServiceTooltip => '添加服务';

  @override
  String get sttServicesFieldLanguageLabel => '语言';

  @override
  String get sttServicesFieldLanguageHint => '例如：zh-TW、en 或 auto';

  @override
  String get sttServicesFieldWorkspaceIdLabel => '业务空间 ID';

  @override
  String get sttServicesFieldRegionLabel => '地域';

  @override
  String get sttServicesFieldEndpointAuto => '自动';

  @override
  String get sttServicesEndpointInvalid => '请输入有效的 http(s) 网址。';

  @override
  String get sttServicesModeLabel => '识别模式';

  @override
  String get sttServicesModeRealtime => '实时';

  @override
  String get sttServicesModeRecorded => '录音转写';

  @override
  String get sttServicesWorkspaceIdHint => '例如：token-plan';

  @override
  String get sttServicesWorkspaceIdInvalid => '请输入业务空间 ID，不要填写网址。';

  @override
  String get sttServicesQwenTokenPlanHint =>
      '使用 Token Plan 时，选择录音转写，业务空间 ID 填 token-plan，并选择与密钥对应的地域。';

  @override
  String get sttServicesDeepSeekHint =>
      'DeepSeek ASR 会上传最长 120 秒的 WAV 到 /v1/tools/asr，模型与语言自动检测。';

  @override
  String get sttServicesRealtimeUnsupported => '尚未支持实时转写。';

  @override
  String get sttServicesTranscribing => '正在转写…';

  @override
  String sttServicesTranscriptionFailed(String error) {
    return '转写失败：$error';
  }

  @override
  String get sttServicesNoSpeechDetected => '未检测到语音。';

  @override
  String get sttServicesMicrophonePermissionDenied => '未授予麦克风权限。';

  @override
  String get sttSystemProviderName => '系统STT';

  @override
  String get sttLanguageSettingsTitle => '语音识别语言';

  @override
  String get sttLanguageAuto => '自动 (跟随 App 语言)';

  @override
  String get sttLanguageNoLocalesMessage => '无法取得系统支持的语言列表，已使用自动';

  @override
  String get backupPageImportFromCherryStudio => '从 Cherry Studio 导入';

  @override
  String get backupPageCancel => '取消';

  @override
  String get backupPageOK => '好的';

  @override
  String get backupPageSelectImportMode => '选择导入模式';

  @override
  String get backupPageOverwriteMode => '完全覆盖';

  @override
  String get backupPageOverwriteModeDescription => '清空本地所有数据后恢复';

  @override
  String get backupPageMergeMode => '智能合并';

  @override
  String get backupPageMergeModeDescription => '仅添加不存在的数据（智能去重）';

  @override
  String get backupPageExporting => '正在导出...';

  @override
  String get backupPageTitle => '备份与恢复';

  @override
  String get backupPageBackupManagement => '备份管理';

  @override
  String get backupPageChatsLabel => '聊天记录';

  @override
  String get backupPageFilesLabel => '文件';

  @override
  String get backupPageEncryptSettingsLabel => '加密备份设置';

  @override
  String get backupPageEncryptSettingsHint =>
      '仅加密备份中的设置文件（API 密钥、凭证）；聊天与附件不加密，每次备份都需输入密码。';

  @override
  String get backupPageWebDavBackup => 'WebDAV 备份';

  @override
  String get backupPageWebDavServerSettings => 'WebDAV 服务器设置';

  @override
  String get backupPageTestConnection => '测试连接';

  @override
  String get backupPageTestDone => '测试完成';

  @override
  String get backupPageRestore => '恢复';

  @override
  String get backupPageRestartRequired => '需要重启应用';

  @override
  String get backupPageRestartContent => '恢复完成，需要重启以完全生效。';

  @override
  String get backupPageBackupNow => '立即备份';

  @override
  String get backupPageEncryptionTitle => '备份加密';

  @override
  String get backupPageEncryptionPassword => '密码';

  @override
  String get backupPageEncryptionPasswordHint => '选填：设置后备份中的设定资料将以 AES-GCM 加密';

  @override
  String get backupPageEncryptionConfirm => '确认密码';

  @override
  String get backupPageEncryptionMismatch => '两次输入的密码不一致';

  @override
  String get backupPageEncryptionTooShort => '密码至少需要 8 个字符';

  @override
  String get backupPageEncryptionWrongPassword => '密码错误或备份已损毁';

  @override
  String get backupPageEncryptionRequiredTitle => '此备份已加密';

  @override
  String get backupPageEncryptionRequiredHint => '请输入备份密码以还原';

  @override
  String get backupPageEncryptionInvalidBackup => '备份中的加密设置已损坏或版本不受支持';

  @override
  String get backupPageBackupUploadedEncrypted => '备份已上传（设置已加密）';

  @override
  String get backupPageBackupUploadedPlain => '备份已上传（设置未加密）';

  @override
  String backupPageBackupUploadedToPathEncrypted(String path) {
    return '备份已上传至 $path（设置已加密）';
  }

  @override
  String backupPageBackupUploadedToPathPlain(String path) {
    return '备份已上传至 $path（设置未加密）';
  }

  @override
  String backupPageBackupFailed(String detail) {
    return '备份失败：$detail';
  }

  @override
  String get backupPageExportSavedEncrypted => '文件已保存（设置已加密）';

  @override
  String get backupPageExportSavedPlain => '文件已保存（设置未加密）';

  @override
  String backupPageExportSaveFailed(String detail) {
    return '保存文件失败：$detail';
  }

  @override
  String get backupPageEncryptionPasswordRequired => '请输入备份密码';

  @override
  String get backupPageSettingsNotApplied => '聊天数据已还原，但设置未应用。';

  @override
  String get backupPageLocalBackup => '本地备份';

  @override
  String get backupPageImportBackupFile => '备份文件导入';

  @override
  String get backupPageImportFromChatbox => '从 Chatbox 导入';

  @override
  String get backupPageRemoteBackups => '远端备份';

  @override
  String get backupPageNoBackups => '暂无备份';

  @override
  String get backupPageSave => '保存';

  @override
  String get backupPageWebDavServerUrl => 'WebDAV 服务器地址';

  @override
  String get backupPagePassword => '密码';

  @override
  String get backupPagePath => '路径';

  @override
  String instructionInjectionImportSuccess(int count) {
    return 'Imported $count';
  }

  @override
  String get instructionInjectionBackTooltip => '返回';

  @override
  String get instructionInjectionImportTooltip => 'Import';

  @override
  String get instructionInjectionAddTooltip => '添加指令注入';

  @override
  String get instructionInjectionAddTitle => '添加指令注入';

  @override
  String get networkProxyEnableLabel => '启动代理';

  @override
  String get networkProxyType => '代理类型';

  @override
  String get networkProxyServerHost => '服务器地址';

  @override
  String get networkProxyPort => '端口';

  @override
  String get networkProxyUsername => '用户名';

  @override
  String get networkProxyOptionalHint => '可选';

  @override
  String get networkProxyPassword => '密码';

  @override
  String get networkProxyPriorityNote => '当同时开启全局代理与供应商代理时，将优先使用供应商代理。';

  @override
  String get networkProxyTestHeader => '连接测试';

  @override
  String get networkProxyTestUrlHint => '测试地址';

  @override
  String get networkProxyTesting => '测试中…';

  @override
  String get networkProxyTestButton => '测试';

  @override
  String get networkProxyTestSuccess => '连接成功';

  @override
  String networkProxyTestFailed(String error) {
    return '测试失败：$error';
  }

  @override
  String get networkProxyNoUrl => '请输入测试地址';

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
  String get themeSettingsPageDynamicColorSection => '动态颜色';

  @override
  String get themeSettingsPageUseDynamicColorTitle => '系统动态配色';

  @override
  String get themeSettingsPageUseDynamicColorSubtitle => '跟随系统取色（Android 12+）';

  @override
  String get themeSettingsPageUsePureBackgroundTitle => '纯色背景';

  @override
  String get themeSettingsPageUsePureBackgroundSubtitle => '仅气泡与强调色随主题变化';

  @override
  String get fontPickerFilterHint => '输入以过滤字体…';

  @override
  String get logViewerTitle => '请求日志';

  @override
  String get logViewerEmpty => '暂无日志';

  @override
  String get logViewerCurrentLog => '当前日志';

  @override
  String get logViewerExport => '导出';

  @override
  String get chatHistoryPageTitle => '聊天历史';

  @override
  String get chatHistoryPageSearchTooltip => '搜索';

  @override
  String get chatHistoryPageDeleteAllTooltip => '删除全部';

  @override
  String get chatHistoryPageDeleteAllDialogTitle => '删除全部对话';

  @override
  String get chatHistoryPageDeleteAllDialogContent => '确定要删除全部对话吗？此操作不可撤销。';

  @override
  String get chatHistoryPageCancel => '取消';

  @override
  String get chatHistoryPageDelete => '删除';

  @override
  String get chatHistoryPageDeletedAllSnackbar => '已删除全部对话';

  @override
  String get chatHistoryPageSearchHint => '搜索对话';

  @override
  String get chatHistoryPageNoConversations => '暂无对话';

  @override
  String get chatHistoryPagePinnedSection => '置顶';

  @override
  String get chatHistoryPagePinned => '已置顶';

  @override
  String get chatHistoryPagePin => '置顶';

  @override
  String get assistantTagsCreateDialogTitle => '创建标签';

  @override
  String get assistantTagsNameHint => '标签名称';

  @override
  String get assistantTagsCreateDialogCancel => '取消';

  @override
  String get assistantTagsCreateDialogOk => '创建';

  @override
  String get assistantTagsRenameDialogTitle => '重命名标签';

  @override
  String get assistantTagsRenameDialogOk => '重命名';

  @override
  String get assistantTagsDeleteConfirmTitle => '删除标签';

  @override
  String get assistantTagsDeleteConfirmContent => '确定要删除该标签吗？';

  @override
  String get assistantTagsDeleteConfirmCancel => '取消';

  @override
  String get assistantTagsDeleteConfirmOk => '删除';

  @override
  String get assistantTagsManageTitle => '管理标签';

  @override
  String get sideDrawerChooseAssistantTitle => '选择项目';

  @override
  String get searchServicesPageAtLeastOneServiceRequired => '至少需要一个搜索服务';

  @override
  String get searchServicesPageAtLeastOneSelectedRequired => '至少需要选中一个搜索服务';

  @override
  String get modelDetailSheetChatType => '聊天';

  @override
  String get modelDetailSheetEmbeddingType => '嵌入';

  @override
  String get providerDetailPageMultiKeyModeTitle => '多Key模式';

  @override
  String get providerDetailPageResponseApiTitle => 'Response API (/responses)';

  @override
  String get providerDetailPageVertexAiTitle => 'Vertex AI';

  @override
  String get providerDetailPageAihubmixAppCodeLabel => '应用 Code（享 10% 优惠）';

  @override
  String get providerDetailPageAihubmixAppCodeHelp =>
      '为请求附加 APP-Code，可享 10% 优惠，仅对 AIhubmix 生效。';

  @override
  String get providerDetailPageClaudePromptCachingTitle =>
      'Claude Prompt Caching';

  @override
  String get providerDetailPageClaudePromptCachingHelp =>
      '通过 Claude 官方或 OpenRouter 调用 Claude 时附加 cache_control。';

  @override
  String get providerDetailPageClaudePromptCachingTtlTitle => '缓存 TTL';

  @override
  String get providerDetailPageClaudePromptCachingTtlHelp =>
      '5 分钟为默认值。1 小时写入成本更高，但长对话中可减少重复重建缓存。';

  @override
  String get providerDetailPageClaudePromptCachingTtl5m => '5 分钟';

  @override
  String get providerDetailPageClaudePromptCachingTtl1h => '1 小时';

  @override
  String get providerDetailPageProviderTypeTitle => '供应商类型';

  @override
  String get providerDetailPageDeleteAllModelsWarning => '此操作不可撤回';

  @override
  String get shareProviderSheetShareButton => '分享';

  @override
  String get assistantEditImageUrlDialogCancel => '取消';

  @override
  String get assistantEditImageUrlDialogSave => '保存';

  @override
  String get assistantEditQQAvatarDialogTitle => '使用QQ头像';

  @override
  String get assistantEditQQAvatarDialogHint => '输入QQ号码（5-12位）';

  @override
  String get assistantEditQQAvatarRandomButton => '随机QQ';

  @override
  String get assistantEditQQAvatarFailedMessage => '获取随机QQ头像失败，请重试';

  @override
  String get assistantEditQQAvatarDialogCancel => '取消';

  @override
  String get assistantEditQQAvatarDialogSave => '保存';

  @override
  String get assistantEditGalleryErrorMessage => '无法打开相册，试试输入图片链接';

  @override
  String get assistantEditGeneralErrorMessage => '发生错误，试试输入图片链接';

  @override
  String get assistantEditSystemPromptImportEmpty => 'Empty';

  @override
  String get assistantEditSystemPromptImportSuccess => 'Success';

  @override
  String assistantEditSystemPromptImportFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get assistantEditSampleUser => '用户';

  @override
  String get assistantEditSampleMessage => '你好啊';

  @override
  String get assistantEditSampleReply => '你好，有什么我可以帮你的吗？';

  @override
  String get assistantEditSystemPromptTitle => '系统提示词';

  @override
  String get assistantEditSystemPromptImportButton => 'Import';

  @override
  String get assistantEditSystemPromptHint => '输入系统提示词…';

  @override
  String get assistantEditAvailableVariables => '可用变量：';

  @override
  String get assistantEditVariableDate => '日期';

  @override
  String get assistantEditVariableTime => '时间';

  @override
  String get assistantEditVariableDatetime => '日期和时间';

  @override
  String get assistantEditVariableModelId => '模型ID';

  @override
  String get assistantEditVariableModelName => '模型名称';

  @override
  String get assistantEditVariableLocale => '语言环境';

  @override
  String get assistantEditVariableTimezone => '时区';

  @override
  String get assistantEditVariableSystemVersion => '系统版本';

  @override
  String get assistantEditVariableDeviceInfo => '设备信息';

  @override
  String get assistantEditVariableBatteryLevel => '电池电量';

  @override
  String get assistantEditVariableNickname => '用户昵称';

  @override
  String get assistantEditVariableAssistantName => '项目名称';

  @override
  String get assistantEditMessageTemplateTitle => '聊天内容模板';

  @override
  String get assistantEditVariableRole => '项目';

  @override
  String get assistantEditVariableMessage => '内容';

  @override
  String get assistantEditPresetAddUser => '添加预设用户信息';

  @override
  String get assistantEditPresetAddAssistant => '添加预设项目信息';

  @override
  String get assistantEditPresetTitle => '预设对话信息';

  @override
  String get assistantEditPresetEmpty => '暂无预设消息';

  @override
  String get assistantEditPresetInputHintAssistant => '输入项目消息…';

  @override
  String get assistantEditPresetInputHintUser => '输入用户消息…';

  @override
  String get assistantEditPresetEditDialogTitle => '编辑预设消息';

  @override
  String get assistantEditMcpConnectedTag => '已连接';

  @override
  String get assistantEditQuickPhraseDescription => '管理该项目的快捷短语。点击下方按钮添加短语。';

  @override
  String get assistantEditAddQuickPhraseButton => '添加快捷短语';

  @override
  String get mermaidPreviewOpenFailed => '无法打开预览';

  @override
  String get qrScanPageTitle => '扫码导入';

  @override
  String get qrScanPageInstruction => '将二维码对准取景框';

  @override
  String get defaultModelPageBackTooltip => '返回';

  @override
  String get defaultModelPageTitle => '默认模型';

  @override
  String defaultModelPageTitleVars(String contentVar, String localeVar) {
    return '变量: 对话内容: $contentVar, 语言: $localeVar';
  }

  @override
  String defaultModelPageTranslateVars(String sourceVar, String targetVar) {
    return '变量：原始文本：$sourceVar，目标语言：$targetVar';
  }

  @override
  String defaultModelPageSummaryVars(
    String previousSummaryVar,
    String userMessagesVar,
  ) {
    return '变量：旧摘要：$previousSummaryVar，新消息：$userMessagesVar';
  }

  @override
  String get messageEditPageSave => '保存';

  @override
  String get chatMessageWidgetTranslating => '翻译中...';

  @override
  String get messageExportSheetAssistant => '项目';

  @override
  String get messageExportSheetDefaultTitle => '新对话';

  @override
  String messageExportSheetExportedAs(String filename) {
    return '已导出为 $filename';
  }

  @override
  String messageExportSheetExportFailed(String error) {
    return '导出失败: $error';
  }

  @override
  String messageExportSheetImageTooLarge(String size) {
    return '图片过大（$size）。请改用 Markdown 或分段导出。';
  }

  @override
  String get messageExportSheetFormatTitle => '导出格式';

  @override
  String get multiKeyPageTitle => '多Key管理';

  @override
  String get multiKeyPageDeleteErrorsTooltip => '删除错误';

  @override
  String get multiKeyPageDetect => '检测';

  @override
  String get multiKeyPageAdd => '添加';

  @override
  String get multiKeyPageTotal => '总数';

  @override
  String get multiKeyPageNormal => '正常';

  @override
  String get multiKeyPageError => '错误';

  @override
  String get multiKeyPageStrategyPriority => '优先级';

  @override
  String get multiKeyPageStrategyLeastUsed => '最少使用';

  @override
  String get multiKeyPageStrategyRandom => '随机';

  @override
  String get multiKeyPageStrategyRoundRobin => '轮询';

  @override
  String get multiKeyPageStrategyTitle => '负载均衡策略';

  @override
  String get multiKeyPageNoKeys => '暂无Key';

  @override
  String get multiKeyPageStatusActive => '正常';

  @override
  String get multiKeyPageStatusDisabled => '已关闭';

  @override
  String get multiKeyPageStatusError => '错误';

  @override
  String get multiKeyPageStatusRateLimited => '限速';

  @override
  String get multiKeyPageEdit => '编辑';

  @override
  String get multiKeyPageDelete => '删除';

  @override
  String get multiKeyPageDeleteSnackbarDeletedOne => '已删除 1 个 Key';

  @override
  String get multiKeyPageUndo => '撤回';

  @override
  String get multiKeyPageUndoRestored => '已撤回删除';

  @override
  String get multiKeyPageDuplicateKeyWarning => '该 Key 已存在';

  @override
  String multiKeyPageImportedSnackbar(int n) {
    return '已导入$n个key';
  }

  @override
  String get multiKeyPagePleaseAddModel => '请先添加模型';

  @override
  String get multiKeyPageDeleteErrorsConfirmTitle => '删除所有错误的 Key？';

  @override
  String get multiKeyPageDeleteErrorsConfirmContent => '这将移除所有状态为错误的 Key。';

  @override
  String multiKeyPageDeletedErrorsSnackbar(int n) {
    return '已删除 $n 个错误 Key';
  }

  @override
  String get multiKeyPageAlias => '别名';

  @override
  String get multiKeyPagePriority => '优先级（1–10）';

  @override
  String get multiKeyPageSave => '保存';

  @override
  String get multiKeyPageCancel => '取消';

  @override
  String get multiKeyPageAddHint => '请输入API Key（多个用逗号或空格分隔）';

  @override
  String get codeBlockPreviewButton => '预览';

  @override
  String get codeBlockDownloadButton => '下载';

  @override
  String get codeBlockDefaultLanguage => '代码';

  @override
  String get htmlPreviewNotSupportedOnLinux => 'Linux 暂不支持 HTML 预览';

  @override
  String get htmlPreviewLoadTimeout => '预览加载超时。';

  @override
  String get htmlPreviewLoadFailed => '预览加载失败。';

  @override
  String get htmlPreviewRetry => '重试';

  @override
  String codeBlockCollapsedLines(int n) {
    return '… 已折叠 $n 行';
  }

  @override
  String get mermaidExportFailed => '导出失败';

  @override
  String get mermaidPreviewOpen => '浏览器预览';

  @override
  String imageViewerPageSaveFailed(String error) {
    return '保存失败: $error';
  }

  @override
  String get imageViewerPageSaveSuccess => '已保存到相册';

  @override
  String get imageViewerPageSaveButton => '保存图片';

  @override
  String imageViewerPageShareFailed(String error) {
    return '分享失败: $error';
  }

  @override
  String imageViewerPageShareFailedOpenFile(String message) {
    return '无法分享，已尝试打开文件: $message';
  }

  @override
  String get desktopNavTranslateTooltip => '翻译';

  @override
  String get translatePagePasteButton => '粘贴';

  @override
  String get translatePageCopyResult => '复制结果';

  @override
  String get translatePageClearAll => '清空全部';

  @override
  String get translatePageInputHint => '输入要翻译的内容…';

  @override
  String get translatePageOutputHint => '翻译结果会显示在这里…';

  @override
  String get chatMessageWidgetStopTooltip => '停止';

  @override
  String get chatMessageWidgetTranslateTooltip => '翻译';

  @override
  String get defaultModelPageUseCurrentModel => '使用当前对话模型';

  @override
  String get defaultModelPageChatModelTitle => '聊天模型';

  @override
  String get defaultModelPageChatModelSubtitle => '全局默认的聊天模型';

  @override
  String get defaultModelPageTitleModelTitle => '标题总结模型';

  @override
  String get defaultModelPageTitleModelSubtitle => '用于总结对话标题的模型，推荐使用快速且便宜的模型';

  @override
  String get defaultModelPageSummaryModelTitle => '摘要模型';

  @override
  String get defaultModelPageSummaryModelSubtitle => '用于生成对话摘要的模型，推荐使用快速且便宜的模型';

  @override
  String get defaultModelPageTranslateModelTitle => '翻译模型';

  @override
  String get defaultModelPageTranslateModelSubtitle =>
      '用于翻译消息内容的模型，推荐使用快速且准确的模型';

  @override
  String get defaultModelPageOcrModelTitle => 'OCR 模型';

  @override
  String get defaultModelPageOcrModelSubtitle => '用于对图片执行文字识别的模型';

  @override
  String get defaultModelPageTitlePromptHint => '输入用于标题总结的提示词模板';

  @override
  String get defaultModelPageTranslatePromptHint => '输入用于翻译的提示词模板';

  @override
  String get defaultModelPageSummaryPromptHint => '输入用于生成摘要的提示词模板';

  @override
  String get defaultModelPageCompressModelTitle => '压缩模型';

  @override
  String get defaultModelPageCompressModelSubtitle => '用于压缩对话上下文的模型，推荐使用快速模型';

  @override
  String get defaultModelPageCompressPromptHint => '输入用于上下文压缩的提示词模板';

  @override
  String get defaultModelPageCompressBaseTemplate => '基础模板';

  @override
  String get defaultModelPageCompressReplaceTemplateTitle => '替换当前模板？';

  @override
  String get defaultModelPageCompressReplaceTemplateBody => '切换基础模板会替换当前的编辑内容。';

  @override
  String get defaultModelPageCompressReplaceTemplateConfirm => '替换';

  @override
  String get defaultModelPageGreetingModelTitle => '问候语模型';

  @override
  String get defaultModelPageGreetingModelSubtitle => '用于在 APP 启动时生成动态开场问候语';

  @override
  String get defaultModelPageGreetingPromptHint => '输入用于生成开场问候语的提示词模板';

  @override
  String get defaultModelPageAnswerReviewModelTitle => '自我审查模型';

  @override
  String get defaultModelPageAnswerReviewModelSubtitle => '启用自我审查时，用于审查初稿的模型';

  @override
  String get defaultModelPageAnswerReviewPromptHint => '输入自定义自我审查提示词';

  @override
  String defaultModelPageAnswerReviewPromptVars(
    String draftVar,
    String toolsVar,
  ) {
    return '可选变量：$draftVar、$toolsVar。请回复 PASS 或 REVISE。';
  }

  @override
  String defaultModelPageCompressVars(String contentVar, String localeVar) {
    return '变量：对话内容：$contentVar，语言：$localeVar';
  }

  @override
  String get assistantEditEmojiDialogTitle => '选择表情';

  @override
  String get assistantEditEmojiDialogHint => '输入或粘贴任意表情';

  @override
  String get importProviderSheetCancelButton => '取消';

  @override
  String get chatInputBarAiTeamTooltip => 'AI 团队';

  @override
  String get chatInputBarImageRatioTooltip => '图片比例';

  @override
  String get imageRatioOption1x1 => '1:1 正方形';

  @override
  String get imageRatioOption3x4 => '3:4 竖幅';

  @override
  String get imageRatioOption4x3 => '4:3 横幅';

  @override
  String get imageRatioOption16x9 => '16:9 宽屏';

  @override
  String get imageRatioOption9x16 => '9:16 竖式';

  @override
  String get imageRatioOption2x3 => '2:3 竖幅';

  @override
  String get imageRatioOption3x2 => '3:2 横幅';

  @override
  String get imageRatioOptionAuto => '自动（依来源）';

  @override
  String get aiTeamTitle => 'AI 团队';

  @override
  String get aiTeamEnable => '启用 AI 团队';

  @override
  String get aiTeamShareToolResults => '共享工具执行结果';

  @override
  String get aiTeamShareToolResultsSubtitle =>
      '将各阶段的工具调用与返回结果作为参考证据传递给后续审计与汇整模型';

  @override
  String get aiTeamProposerCount => '提案模型数量';

  @override
  String get aiTeamProposerModels => '提案模型';

  @override
  String get aiTeamAggregatorModel => '汇整模型';

  @override
  String get aiTeamAggregatorUseCurrent => '使用当前对话选中模型';

  @override
  String get aiTeamProposalPromptLabel => '提案模型提示词';

  @override
  String get aiTeamAggregatorPromptLabel => '汇整模型提示词';

  @override
  String get aiTeamResetPrompts => '重置为默认';

  @override
  String get aiTeamEmptyProposerSlot => '未设定（点击选择模型）';

  @override
  String get aiTeamFinalAnswerLabel => '协作过程';

  @override
  String aiTeamProposalLabel(int index) {
    return '提案 $index';
  }

  @override
  String get aiTeamStopped => 'AI 团队已停止';

  @override
  String aiTeamProposalInProgress(int current, int total) {
    return 'AI 团队执行中… 提案 $current/$total';
  }

  @override
  String get aiTeamThinkingLabel => '思考过程';

  @override
  String get aiTeamToolCallsLabel => '工具调用';

  @override
  String get aiTeamAggregatorLabel => '彙整回答';

  @override
  String get aiTeamRestoreDefaultPrompt => '恢复默认';

  @override
  String get aiTeamAggregatorUserPrompt => '请根据以上提案，整合出一个完整、连贯的最终回答。';

  @override
  String get aiTeamModeLabel => '协作模式';

  @override
  String get aiTeamModeParallel => '并列式 (MoA)';

  @override
  String get aiTeamModeChain => '链式 (CMoA)';

  @override
  String get aiTeamCriticCount => '审计模型数量';

  @override
  String get aiTeamCriticPromptLabel => '审计模型提示词';

  @override
  String aiTeamCriticLabel(int index) {
    return '审计 $index';
  }

  @override
  String get aiTeamProposerPromptLabelShort => '提案模型提示词';

  @override
  String get aiTeamAggregatorPromptLabelShort => '汇整模型提示词';

  @override
  String aiTeamCriticInProgress(int current, int total) {
    return 'AI 团队执行中… 审计 $current/$total';
  }

  @override
  String get displaySettingsPageNewChatPageTitle => '新对话页面';

  @override
  String get newChatPageSettingsTitle => '新对话页面设置';

  @override
  String get newChatLogoSettingsHeader => '图标设置';

  @override
  String get newChatLogoOptionOmnichat => 'OmniChat 图标';

  @override
  String get newChatLogoOptionModel => '模型图标';

  @override
  String get newChatLogoOptionCustom => '自定义图片';

  @override
  String get newChatLogoOptionNone => '不显示图标';

  @override
  String get newChatSelectImage => '选择图片';

  @override
  String get newChatTextSettingsHeader => '下方文本设置';

  @override
  String get newChatTextOptionPreset => '固定问候语';

  @override
  String get newChatTextOptionAiGreeting => 'AI 智慧动态问候语';

  @override
  String get newChatTextOptionModelName => '当前模型名称';

  @override
  String get newChatTextOptionCustom => '自定义文本';

  @override
  String get newChatTextOptionNone => '不显示文本';

  @override
  String get newChatCustomTextDialogTitle => '自定义文本内容';

  @override
  String get newChatCustomTextHint => '输入在新对话页面显示的自定义文本';

  @override
  String get newChatClickToSet => '点击设置';

  @override
  String get chatMessageWidgetRegenerateConfirmTitle => '确认重新生成';

  @override
  String get chatMessageWidgetRegenerateConfirmContent =>
      '重新生成只会更新当前消息，不会删除下面的消息。确定要继续吗？';

  @override
  String get chatMessageWidgetRegenerateConfirmCancel => '取消';

  @override
  String get chatMessageWidgetRegenerateConfirmOk => '重新生成';

  @override
  String get titleModelThinkingTitle => '启用思考';

  @override
  String get greetingModelThinkingTitle => '启用思考';

  @override
  String get mcpServerEditSheetStdioOnlyDesktop => 'STDIO 仅在桌面端可用';

  @override
  String get mcpServerEditSheetStdioCommandRequired => 'STDIO 需要填写命令';

  @override
  String get mcpServerEditSheetPlaywrightPreset => 'Playwright（浏览器 QA）';

  @override
  String get mcpServerEditSheetPlaywrightPresetHint =>
      'STDIO · npx @playwright/mcp@latest — 截图、console 错误与点击验证。需要 Node.js 20+。';

  @override
  String get mcpServerEditSheetChromeDevtoolsPreset => 'Chrome DevTools（无头）';

  @override
  String get mcpServerEditSheetChromeDevtoolsPresetHint =>
      'STDIO · npx chrome-devtools-mcp@1.15.0 — 无头、隔离运行，支持截图与控制台检查。需要 Node.js 20+。';

  @override
  String get browserUseEnvironmentTitle => 'Browser Use 运行环境';

  @override
  String get browserUseStatusChecking => '正在检查 Chrome 与 Node.js…';

  @override
  String get browserUseStatusReady => '就绪';

  @override
  String get browserUseStatusMissingBrowser =>
      '未找到 Chrome / Chromium / Edge。请安装 Google Chrome，或在下方指定浏览器路径。';

  @override
  String get browserUseStatusMissingNode =>
      'PATH 中未找到 Node.js 20+（npx）。请先安装 Node.js。';

  @override
  String get browserUseStatusMissingBoth =>
      '未找到浏览器（Chrome/Chromium/Edge）与 Node.js（npx）。请先安装两者。';

  @override
  String get browserUseStatusUnsupported =>
      'Browser Use 仅支持 Windows、macOS 与 Linux。';

  @override
  String get browserUseExecutablePathLabel => '自定义浏览器可执行文件（可选）';

  @override
  String get browserUseExecutablePathHint => '留空则自动检测';

  @override
  String get browserUseRecheck => '重新检查';

  @override
  String get browserUseIsolatedNote =>
      '以 --isolated 无头运行：使用干净的浏览器配置，不含日常 Cookie 或登录状态。适合验证公开网页或本地开发服务器。';

  @override
  String get browserUseScopedToolsBadge => '按需内置工具：Chrome DevTools MCP';

  @override
  String get mcpTransportOptionStdio => 'STDIO';

  @override
  String get mcpServerEditSheetStdioCommandLabel => '命令';

  @override
  String get mcpServerEditSheetStdioArgumentsLabel => '参数';

  @override
  String get mcpServerEditSheetStdioWorkingDirectoryLabel => '工作目录（可选）';

  @override
  String get mcpServerEditSheetStdioEnvironmentTitle => '环境变量';

  @override
  String get mcpServerEditSheetStdioEnvNameLabel => '名称';

  @override
  String get mcpServerEditSheetStdioEnvValueLabel => '值';

  @override
  String get mcpServerEditSheetStdioAddEnv => '添加环境变量';

  @override
  String get mcpServerEditSheetCancel => '取消';

  @override
  String get sideDrawerDeleteConfirmTitle => '删除话题';

  @override
  String sideDrawerDeleteConfirmContent(String title) {
    return '确定要删除话题“$title”吗？此操作无法撤销。';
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
  String get settingsPageHotkeys => '快捷键';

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
  String get hotkeyToggleAppVisibility => '显示/隐藏应用';

  @override
  String get hotkeyCloseWindow => '关闭窗口';

  @override
  String get hotkeyOpenSettings => '打开设置';

  @override
  String get hotkeyNewTopic => '新建话题';

  @override
  String get hotkeySwitchModel => '切换模型';

  @override
  String get hotkeyToggleAssistantPanel => '切换项目显示';

  @override
  String get hotkeyToggleTopicPanel => '切换话题显示';

  @override
  String get hotkeysPressShortcut => '按下快捷键';

  @override
  String get hotkeysResetDefault => '重置为默认';

  @override
  String get hotkeysClearShortcut => '清除快捷键';

  @override
  String get hotkeysResetAll => '重置所有快捷键为默认';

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
  String get searchSettingsSheetClaudeDynamicSearchTitle => '模型内置搜索(新)';

  @override
  String get searchSettingsSheetClaudeDynamicSearchDescription =>
      '在支持的 Claude 官方模型上使用 `web_search_20260209`，支持动态过滤能力。';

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
  String get displaySettingsPageShowUpdatesSubtitle => '显示应用更新通知';

  @override
  String get displaySettingsPageMessageNavButtonsSubtitle => '滚动时显示快速跳转按钮';

  @override
  String get displaySettingsPageHapticsOnSidebarSubtitle => '打开/关闭侧边栏时启用触觉反馈';

  @override
  String get displaySettingsPageHapticsOnGenerateSubtitle => '生成消息时启用触觉反馈';

  @override
  String get displaySettingsPageAutoSwitchTopicsTitle => '自动切换话题';

  @override
  String get desktopDisplaySettingsTopicPositionTitle => '话题位置';

  @override
  String get desktopDisplaySettingsTopicPositionLeft => '左侧';

  @override
  String get desktopDisplaySettingsTopicPositionRight => '右侧';

  @override
  String get displaySettingsPageNewChatOnLaunchSubtitle => '应用启动时自动创建新对话';

  @override
  String get displaySettingsPageThemeColorTitle => '主题颜色';

  @override
  String get desktopSettingsFontsTitle => '字体设置';

  @override
  String get displaySettingsPageTrayTitle => '托盘';

  @override
  String get displaySettingsPageTrayShowTrayTitle => '显示托盘图标';

  @override
  String get displaySettingsPageTrayMinimizeOnCloseTitle => '关闭时最小化到托盘';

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
  String get settingsPageStatistics => '统计';

  @override
  String get statsPageTitle => '统计';

  @override
  String get statsPageRangeAllTime => '全部';

  @override
  String get statsPageRangeLast30Days => '最近 30 天';

  @override
  String get statsPageRangePreviousMonth => '上个月';

  @override
  String get statsPageRangePreviousQuarter => '上个季度';

  @override
  String get statsPageRangeCustom => '自定义';

  @override
  String get statsPageHeatmapTitle => '聊天热力图';

  @override
  String get statsPageHeatmapLess => '少';

  @override
  String get statsPageHeatmapMore => '多';

  @override
  String get statsPageSummaryTitle => '总览';

  @override
  String get statsPageTotalConversations => '总对话数';

  @override
  String get statsPageTotalMessages => '总消息数';

  @override
  String get statsPageInputTokens => '输入 Tokens';

  @override
  String get statsPageOutputTokens => '输出 Tokens';

  @override
  String get statsPageCachedTokens => '缓存 Tokens';

  @override
  String get statsPageLaunchCount => '应用启动次数';

  @override
  String get statsPageUsageTrendTitle => '用量趋势';

  @override
  String get statsPageModelUsageTitle => '模型使用率';

  @override
  String get statsPageAssistantUsageTitle => '项目使用率';

  @override
  String get statsPageModelColumn => '模型';

  @override
  String get statsPageAssistantColumn => '项目';

  @override
  String get statsPageMessagesColumn => '消息数';

  @override
  String get statsPageTopicsColumn => '对话数';

  @override
  String get statsPageEmptyTitle => '暂无统计数据';

  @override
  String get statsPageShowAllTooltip => '查看全部';

  @override
  String get statsPageClose => '关闭';

  @override
  String get statsPageUnknownProvider => '未知供应商';

  @override
  String get statsPageUnknownAssistant => '默认项目';

  @override
  String get statsPageUnknownModel => '未知模型';

  @override
  String get statsPageCustomRangeTitle => '自定义时间段';

  @override
  String get statsPageCustomRangeStart => '开始';

  @override
  String get statsPageCustomRangeEnd => '结束';

  @override
  String get statsPageCustomRangeCancel => '取消';

  @override
  String get statsPageCustomRangeApply => '应用';

  @override
  String tokenDetailTotalTokens(int count) {
    return '$count Tokens';
  }

  @override
  String get workspaceTitle => '工作区';

  @override
  String get workspaceNotSet => '未设置（使用默认私有目录）';

  @override
  String get workspaceChooseFolder => '选择文件夹';

  @override
  String get workspaceUseDefaultDirectory => '使用默认目录';

  @override
  String get workspaceClear => '清除工作区';

  @override
  String get workspaceDoNotUse => '不使用工作区';

  @override
  String get workspaceUseProjectDirectory => '使用项目默认目录';

  @override
  String get workspaceDefaultDirectorySettings => '默认工作目录';

  @override
  String get workspaceEnableToggle => '启用工作区';

  @override
  String get workspaceDisabledHint => '工作区未启用';

  @override
  String get workspaceDirectoryMenu => '工作区目录';

  @override
  String get workspaceToolsMenu => '工具';

  @override
  String get workspaceToolsTitle => '工具';

  @override
  String get workspaceToolsDescription => '已停用的工具不会提供给模型。工作区未启用时文件工具会关闭。';

  @override
  String get workspacePermissionsTitle => '权限';

  @override
  String get workspaceFilesOutsideAllowAllTitle => '工作区外的文件';

  @override
  String get workspaceFilesOutsideAllowAllSubtitle => '读取或写入工作区外时询问。开启后全部允许。';

  @override
  String get workspaceShellAllowAllTitle => 'Shell 命令';

  @override
  String get workspaceShellAllowAllSubtitle => '运行 Shell 命令前询问。开启后全部允许。';

  @override
  String get addonsWriteTodosSubtitle => '为多步骤任务维护待办清单';

  @override
  String get addonsAskUserSubtitle => '让助手在需要决策时向你提问';

  @override
  String get addonsSubagentSubtitle => '把可独立完成的子任务交给隔离的子代理，只收回结果';

  @override
  String get builtInToolWriteTodosName => '撰写待办';

  @override
  String get builtInToolAskUserName => '询问用户';

  @override
  String get builtInToolSubagentName => '子代理';

  @override
  String get workspaceDefaultDirectoryPrivate => '应用私有目录';

  @override
  String get workspaceUseAppPrivateDirectory => '使用 App 私有目录';

  @override
  String get workspaceDefaultDirectoryDescription => '此设置会套用到使用默认目录的项目与对话。';

  @override
  String get workspaceFiles => '文件';

  @override
  String get workspaceDiskUsageTitle => '磁盘用量';

  @override
  String workspaceDiskUsageSummary(String size, int count) {
    return '$size · $count 个文件';
  }

  @override
  String get workspaceDiskUsageHint => '仅计入工作区文件。';

  @override
  String get workspaceDiskUsageLoading => '正在计算工作区用量…';

  @override
  String get workspaceDiskUsageError => '无法计算此工作区的用量。';

  @override
  String workspaceDiskUsagePartial(int count) {
    return '仅部分扫描：停在 $count 个项目。';
  }

  @override
  String get workspaceDiskUsageRefresh => '刷新磁盘用量';

  @override
  String get workspaceToolsDeveloperWriteLimit =>
      '开发者模式会将单文件写入上限提高到 2 MB（默认 512 KB）。';

  @override
  String get workspaceSelectFolderDialogTitle => '选择工作区';

  @override
  String get workspaceFileBrowserEmpty => '此目录为空。';

  @override
  String workspaceFileBrowserReadError(Object error) {
    return '无法读取此目录：$error';
  }

  @override
  String workspaceFileBrowserOpenError(Object error) {
    return '无法打开项目：$error';
  }

  @override
  String get chatMessageWidgetShowInFolder => '显示所在文件夹';

  @override
  String get workspaceShowInFolderUnavailable => '此文件夹无法在系统文件管理器中打开。';

  @override
  String get chatMessageWidgetOpenExternally => '外部打开';

  @override
  String get chatMessageWidgetDownload => '下载';

  @override
  String get chatMessageWidgetFileActions => '文件操作';

  @override
  String get markdownTableLabel => '表格';

  @override
  String get markdownTableExportMarkdownButton => '导出 Markdown';

  @override
  String get markdownAlertNoteTitle => '注意';

  @override
  String get markdownAlertTipTitle => '提示';

  @override
  String get markdownAlertImportantTitle => '重要';

  @override
  String get markdownAlertWarningTitle => '警告';

  @override
  String get markdownAlertCautionTitle => '小心';

  @override
  String get mermaidImageTab => '图形';

  @override
  String get mermaidCodeTab => '代码';

  @override
  String get webView2NotAvailableTitle => 'WebView2 不可用';

  @override
  String get webView2NotAvailableMessage =>
      '系统缺少 Microsoft Edge WebView2 Runtime，无法在此显示内容。请安装 WebView2 Runtime 后重试，或改用外部浏览器打开。';

  @override
  String get webView2InstallAction => '安装 WebView2 Runtime';

  @override
  String get aboutPageAiContentPolicy => 'AI 内容政策';

  @override
  String get aiContentPolicyDisclaimer =>
      '回复由 AI 生成，可能不准确、过时、有偏见或不适当。在依赖重要信息前请务必自行查证。';

  @override
  String get aiContentPolicyReportAction => '打开 GitHub Issues';

  @override
  String get aiContentPolicyReportHint => '如需回报有害或不当内容，请到 GitHub 创建 Issue。';

  @override
  String get softStopMaxStepsNote => '运行已达步数上限并停止，发送消息即可继续。';

  @override
  String get softStopTokenBudgetNote => '运行已达 Token 预算并停止，发送消息即可继续。';

  @override
  String get modelDetailReasoningSectionTitle => '推理档位覆写';

  @override
  String get modelDetailReasoningModeInherited => '跟随内置规则';

  @override
  String get modelDetailReasoningModeCustom => '自定义';

  @override
  String get modelDetailReasoningDescription =>
      '覆写此模型可选的推理档位。除非模型缺少某些档位或拒收某个档位，否则建议保持\"跟随内置规则\"。';

  @override
  String get modelDetailReasoningEffortsLabel => '支持的档位';

  @override
  String get modelDetailReasoningOffFallbackLabel => '推理关闭时发送';

  @override
  String get modelDetailReasoningOffFallbackOmit => '省略该参数';

  @override
  String get modelDetailReasoningAlwaysThinking => '模型始终推理（隐藏关闭）';

  @override
  String get modelDetailReasoningStripSampling => '推理时剥离 temperature / top_p';

  @override
  String get modelDetailReasoningAdaptive => '自适应思考（Claude）';

  @override
  String get modelDetailReasoningResetToBuiltin => '重置为内置规则';

  @override
  String get modelDetailReasoningProbeButton => '自动检测档位';

  @override
  String get modelDetailReasoningProbeUnsupportedTransport =>
      '自动检测仅支持 OpenAI 兼容服务商';

  @override
  String get modelDetailReasoningProbeRunning => '正在检测档位…';

  @override
  String get modelDetailReasoningProbeFailed => '检测失败：模型不可达或未授权';

  @override
  String get modelDetailReasoningProbeResultTitle => '检测结果';

  @override
  String get modelDetailReasoningProbeApply => '套用检测到的档位';

  @override
  String get modelDetailReasoningProbeKeepCurrent => '保留当前设置';

  @override
  String get modelDetailReasoningProbeCancelled => '检测已取消';

  @override
  String get modelDetailReasoningWireLabel => '推理参数格式';

  @override
  String get modelDetailReasoningWireDescription =>
      '为此模型选择推理参数的写入格式。选错格式可能被供应商拒绝（400）。自定义 body 会覆盖此设置。';

  @override
  String get modelDetailReasoningWireAuto => '自动（依供应商判断）';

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
  String get modelDetailReasoningWireNone => '不送';

  @override
  String get modelDetailReasoningWireResponsesEffort => 'reasoning.effort';

  @override
  String get modelDetailReasoningWireClaudeBudget => 'thinking.budget_tokens';

  @override
  String get modelDetailReasoningWireClaudeAdaptive =>
      'adaptive + output_config.effort';

  @override
  String get modelDetailReasoningWireClaudeAdaptiveBetweenTools =>
      'adaptive／between_tools';

  @override
  String get modelDetailReasoningWireGeminiBudget => 'thinkingBudget';

  @override
  String get modelDetailReasoningWireGeminiLevel => 'thinkingLevel';

  @override
  String get modelDetailReasoningWireToggleOnlyNote => '此格式只对应开／关，不支持预算档位。';

  @override
  String get settingsPageSkills => '技能';

  @override
  String get skillsTitle => '技能';

  @override
  String get skillsPreloadTitle => '预载技能';

  @override
  String get skillsPreloadDescription =>
      '预先将技能描述载入 LLM 上下文，让模型可自行调用。关闭时仍可用 /skill 指令调用。';

  @override
  String skillsInstalledSection(int count) {
    return '已安装（$count）';
  }

  @override
  String get skillsEmptyMessage => '尚未安装技能。可新增、汇入或从 GitHub 下载。';

  @override
  String get skillsLoading => '载入技能中…';

  @override
  String get skillsLoadError => '技能载入失败';

  @override
  String get skillsAddTooltip => '新增技能';

  @override
  String get skillsAddTitle => '新增技能';

  @override
  String get skillsImportTooltip => '汇入技能档案';

  @override
  String skillsImportSuccess(int count) {
    return '已汇入 $count 个技能';
  }

  @override
  String get skillsImportFailed => '汇入失败';

  @override
  String get skillsGithubTooltip => '从 GitHub 下载';

  @override
  String get skillsDeleteTooltip => '删除技能';

  @override
  String skillsDeleteConfirm(String name) {
    return '删除技能「$name」？整个资料夹将被移除。';
  }

  @override
  String skillsDeleteSuccess(String name) {
    return '已删除技能「$name」';
  }

  @override
  String skillsDeleteShadowedProject(String name) {
    return '已删除全域技能「$name」，但工作区仍有同名专案技能（唯读）——输入列里的技能选单仍会显示它。';
  }

  @override
  String get skillsDeleteFailed => '删除失败';

  @override
  String skillsOverwriteConfirm(String name) {
    return '已有同名技能「$name」，要覆写吗？';
  }

  @override
  String get skillsConfirmButton => '确认';

  @override
  String get skillNameLabel => '名称';

  @override
  String get skillNameInvalid => '仅限小写字母、数字与单一连字号（例如 my-skill）。';

  @override
  String get skillDescriptionLabel => '描述';

  @override
  String get skillBodyLabel => '内容（Markdown）';

  @override
  String get skillScopeGlobal => '全域';

  @override
  String get skillScopeProject => '专案';

  @override
  String get skillSourceManual => '手动';

  @override
  String get skillSourceFile => '汇入';

  @override
  String get skillSourceGithub => 'GitHub';

  @override
  String get skillSourceExternal => '外部';

  @override
  String skillFilesCount(int count) {
    return '$count 个档案';
  }

  @override
  String get skillsFolderConfirmTitle => '安装技能资料夹';

  @override
  String skillsFolderConfirmFiles(int count) {
    return '此 SKILL.md 旁有 $count 个档案，要一并安装整个资料夹吗？';
  }

  @override
  String get skillsFolderConfirmHint => '取消则只汇入 SKILL.md（不含其他档案）。';

  @override
  String get skillsImportFolderTooltip => '导入技能资料夹';

  @override
  String get skillsImportFolderDialogTitle => '选择技能资料夹';

  @override
  String get skillsImportFolderConfirmTitle => '安装技能资料夹';

  @override
  String skillsImportFolderConfirmFiles(int count) {
    return '此资料夹有 $count 个档案，要一并安装为一个技能吗？';
  }

  @override
  String get skillsImportFolderConfirmHint => '取消则不汇入任何内容。';

  @override
  String get skillsImportFolderNoSkillMd => '所选资料夹中找不到 SKILL.md，未汇入任何内容。';

  @override
  String get skillsImportFolderMultipleSkills => '此资料夹包含多个技能，请选择单一技能资料夹。';

  @override
  String get skillsImportFolderUnreadable => '无法读取所选资料夹，未汇入任何内容。';

  @override
  String get skillsMobileFileImportNote =>
      'iOS 上汇入档案只会安装 SKILL.md；技能的附属档案请改用 GitHub 下载取得。';

  @override
  String get skillsMobilePickUnresolvedNote =>
      '读不到此档案所属的资料夹，只安装了 SKILL.md；要一并带入附属档案，请改从「内部存储空间」重新挑选同一个 SKILL.md，或改用 GitHub 下载。';

  @override
  String get skillsGithubDialogTitle => '从 GitHub 下载技能';

  @override
  String get skillsGithubRepoHint => 'owner/repo 或 GitHub 网址';

  @override
  String get skillsGithubListButton => '列出技能';

  @override
  String get skillsGithubListing => '读取储存库中…';

  @override
  String get skillsGithubDownloadButton => '下载';

  @override
  String skillsGithubDownloadSuccess(String name) {
    return '已安装技能「$name」';
  }

  @override
  String get skillsGithubError404 => '找不到储存库，可能是私人储存库。仅支援公开储存库。';

  @override
  String get skillsGithubRateLimit => '已达 GitHub API 速率限制（未验证每小时 60 次），请稍后再试。';

  @override
  String get skillsGithubInvalidRepo =>
      '储存库格式错误。请使用 owner/repo 或 github.com 网址。';

  @override
  String get skillsGithubNoSkills => '此储存库中没有含 SKILL.md 的资料夹。';

  @override
  String get skillsGithubTruncated => 'GitHub 回应已截断，部分技能可能未列出。';

  @override
  String get skillsGithubListFailed => '列出技能失败';

  @override
  String get skillsFormatHelp =>
      '技能是 .agents/skills/ 下包含 SKILL.md（YAML frontmatter，name 必须等于资料夹名）的资料夹，与 Claude Code 等其他工具相容。在聊天输入列输入 /skill <名称>，或点技能按钮即可载入。';

  @override
  String get skillsInvocationEmptyPlaceholder => '请按照上方载入的技能内容执行。';

  @override
  String skillsDesktopDeleteHint(String path) {
    return '全域技能位于 $path。该目录与 Claude Code 等其他工具共用，因此本应用不提供删除——请手动删除对应资料夹。';
  }

  @override
  String get skillsProjectHint => '专案技能从对话工作区的 .agents/skills/ 自动发现，为唯读。';

  @override
  String get skillsNoBackupNote => '技能是磁碟上的普通档案，不包含在备份中。';

  @override
  String get skillsOpenFolderTooltip => '开启技能资料夹';

  @override
  String get chatInputBarSkillsTooltip => '技能';

  @override
  String skillInvocationFailed(String name) {
    return '技能「$name」未安装';
  }

  @override
  String chatMessageWidgetSkillLoad(String name) {
    return '载入技能：$name';
  }

  @override
  String chatMessageWidgetSkillToken(String name) {
    return '技能：$name';
  }

  @override
  String chatMessageWidgetWebFetch(String url) {
    return '读取：$url';
  }

  @override
  String get searchWebFetchSectionTitle => '网页读取';

  @override
  String get searchWebFetchEnabledTitle => '启用网页读取';

  @override
  String get searchWebFetchEnabledDescription => '允许模型通过内置 web_fetch 工具读取网页内容。';

  @override
  String get searchWebFetchSourceTitle => '读取来源';

  @override
  String get searchWebFetchSourceLocal => '本机';

  @override
  String get searchWebFetchSourceFollow => '跟随搜索';

  @override
  String get searchWebFetchSourceProvider => '指定供应商';

  @override
  String get searchWebFetchAllowPostTitle => '允许 POST';

  @override
  String get searchWebFetchAllowPostDescription =>
      'POST 请求可能改变服务器状态。仅在需要调用 API 时开启。';

  @override
  String get searchWebFetchAllowPrivateHostsTitle => '允许内网地址';

  @override
  String get searchWebFetchAllowPrivateHostsDescription =>
      '仅在信任的网络环境中开启。开启后可访问本机与局域网服务。';

  @override
  String get searchWebFetchTier2Note => '使用供应商来源时，URL 会发送给该供应商，并按其方案计费。';

  @override
  String get addProviderSheetAccountTab => '账户登录';

  @override
  String get oauthSignInButton => '登录';

  @override
  String get oauthAddAnotherAccount => '添加账号';

  @override
  String get oauthWaitingBrowser => '正在等待浏览器完成登录，完成后请回到 OmniChat。';

  @override
  String get oauthOpenBrowserAgain => '重新打开登录页';

  @override
  String get oauthCancel => '取消';

  @override
  String get oauthManualHint => '粘贴授权码、code#state 或完整回调网址';

  @override
  String get oauthManualSubmit => '提交授权码';

  @override
  String get oauthManualWaiting => '自动回调未完成，请改从浏览器粘贴授权码。';

  @override
  String get oauthDeviceRequesting => '正在申请设备码…';

  @override
  String get oauthDeviceWaiting => '等待在设备页面确认…';

  @override
  String get oauthExchanging => '正在交换授权码…';

  @override
  String get oauthDeviceCodeHint => '请在供应商页面输入此代码：';

  @override
  String get oauthOpenDevicePage => '打开设备页面';

  @override
  String get oauthSignInFailed => '登录失败';

  @override
  String get oauthRiskNotice => '本功能以非官方客户端方式使用订阅账号，供应商条款可能变动，账号风险由您自行承担。';

  @override
  String get oauthDisabledNotice => '账户登录功能已关闭，请到账号页面开启后再登录。';

  @override
  String get oauthClaudeAccount => 'Claude 订阅账号';

  @override
  String get oauthGrokAccount => 'Grok 订阅账号';

  @override
  String get oauthKimiAccount => 'Kimi Code 订阅账号';

  @override
  String get oauthChatGptAccount => 'ChatGPT 订阅账号';

  @override
  String get oauthConnected => '已连接';

  @override
  String get oauthNotSignedIn => '未登录';

  @override
  String get oauthLoginRequired => '需要登录';

  @override
  String get oauthChatRecoveryReadyTitle => '可以重试';

  @override
  String oauthChatRecoveryBody(String provider) {
    return '$provider 的订阅账号登录已失效。请重新登录后按「重试」，本轮不会自动重送。';
  }

  @override
  String get oauthChatRecoveryNotice => '本轮因账号需要重新登录而中止。';

  @override
  String get oauthChatRecoverySignIn => '重新登录';

  @override
  String get oauthChatRecoveryRetry => '重试';

  @override
  String get oauthChatRecoveryDone => '已重新登录，按「重试」继续本轮。';

  @override
  String get oauthSignedIn => '已登录';

  @override
  String get oauthPlanLabel => '方案';

  @override
  String get oauthUsageSession => '5 小时窗口';

  @override
  String get oauthUsageMonthly => '30 天窗口';

  @override
  String get oauthUsageWindow => '用量窗口';

  @override
  String get oauthCopyCode => '复制代码';

  @override
  String get oauthAuthorizationCode => '授权码';

  @override
  String get oauthUsageWeekly => '每周窗口';

  @override
  String get oauthUsageScoped => '模型窗口';

  @override
  String get oauthUsageCredits => '额度用量';

  @override
  String get oauthUsageOnDemand => '按需用量';

  @override
  String get oauthUsageAdvisory => '估算用量';

  @override
  String get oauthUsageExtra => '额外用量';

  @override
  String oauthUsageResets(String time) {
    return '重置于 $time';
  }

  @override
  String get oauthStageRequestDeviceCode => '正在请求设备码';

  @override
  String get oauthStageWaitDeviceAuthorization => '等待授权确认';

  @override
  String get oauthStagePrepareBrowser => '打开登录页';

  @override
  String get oauthStageBrowserAuthorization => '等待登录页确认';

  @override
  String get oauthStageExchangeToken => '交换登录码';

  @override
  String get oauthStageRefreshToken => '刷新凭据';

  @override
  String get oauthTransportDns => '域名解析失败';

  @override
  String get oauthTransportTls => 'TLS 握手失败';

  @override
  String get oauthTransportProxy => '代理连接失败';

  @override
  String get oauthTransportConnection => '连接失败';

  @override
  String get oauthTransportConnectionTimeout => '连接超时';

  @override
  String get oauthTransportSendTimeout => '请求发送超时';

  @override
  String get oauthTransportReceiveTimeout => '响应超时';

  @override
  String get oauthTransportRequestTimeout => '请求超时';

  @override
  String get oauthRefreshUsage => '刷新用量';

  @override
  String get oauthSyncModels => '同步模型';

  @override
  String oauthSyncSuccess(int count) {
    return '模型已更新（$count 个）';
  }

  @override
  String get oauthSyncFailed => '模型同步失败';

  @override
  String oauthModelsTitle(int count) {
    return '模型（$count）';
  }

  @override
  String get oauthModelsEmpty => '尚未同步模型，请使用「同步模型」。';

  @override
  String get oauthPromptCaching => '提示缓存';

  @override
  String get oauthPromptCacheTtl5m => '5 分钟';

  @override
  String get oauthPromptCacheTtl1h => '1 小时';

  @override
  String get oauthEndpointLabel => '端点';

  @override
  String get oauthSignedInAccountId => '账号 ID';

  @override
  String get oauthLogout => '登出';

  @override
  String get oauthLogoutConfirm => '要登出此账号吗？已同步的模型清单会保留。';

  @override
  String get searchServiceNameAnySearch => 'AnySearch';

  @override
  String get searchServiceNameDeepSeekSearch => 'DeepSeek 搜索';

  @override
  String get searchServiceNameParallel => 'Parallel';

  @override
  String get searchServiceNameYou => 'You.com';

  @override
  String get searchServiceNameExaMcp => 'Exa MCP';

  @override
  String get searchProviderAnySearchDescription =>
      'AnySearch 统一搜索 API，无密钥也可使用免费额度。';

  @override
  String get searchProviderDeepSeekSearchDescription =>
      'DeepSeek 搜索 API，可选网页抓取，按成功调用计费。';

  @override
  String get searchProviderParallelDescription =>
      'Parallel AI 搜索，支持 fast／advanced 模式与网页抽取。';

  @override
  String get searchProviderYouDescription =>
      'You.com 搜索 API，支持 highlights／snippets 与网页内容。';

  @override
  String get searchProviderExaMcpDescription =>
      'Exa 托管的 MCP 服务，API 密钥可选，搜索与抓页共用一个端点。';

  @override
  String get searchServicesDialogMode => '模式';

  @override
  String get searchServicesDialogContentMode => '内容模式';

  @override
  String get searchServicesDialogZone => '区域';

  @override
  String get searchSettingsSheetBuiltinFetchTitle => '内置网页读取';

  @override
  String get searchSettingsSheetBuiltinFetchDescription =>
      '允许此供应商读取 URL。开启后会隐藏客户端的 web_fetch 工具，避免重复工具。';

  @override
  String get searchSettingsSheetBuiltinFetchCostNote => 'URL 会送到供应商，并由供应商计费。';

  @override
  String get searchSettingsSheetBuiltinFetchAdvanced => '高级设置';

  @override
  String get searchSettingsSheetBuiltinFetchSave => '保存';

  @override
  String get searchSettingsSheetWebFetchMaxContentTokens => '最大内容 token 数';

  @override
  String get searchSettingsSheetWebFetchMaxUses => '最大使用次数';

  @override
  String get searchSettingsSheetWebFetchAllowedDomains => '允许的域名（逗号分隔）';

  @override
  String get searchSettingsSheetWebFetchBlockedDomains => '封锁的域名（逗号分隔）';

  @override
  String get searchSettingsSheetWebFetchEngine => '引擎（OpenRouter，可选）';

  @override
  String get openCodeErrorMissingSession =>
      'OpenCode 因缺少会话标头而拒绝了请求，请更新 OmniChat。';

  @override
  String get openCodeErrorFreeTier => 'OpenCode 免费模型仅限官方客户端使用，请改用付费或 Go 模型。';

  @override
  String get openCodeErrorInsufficientBalance => 'OpenCode 余额不足。';

  @override
  String get openCodeErrorProtocolUnsupported =>
      '此模型不支持当前的 API 协议，请尝试启用 Responses API。';

  @override
  String get messageUsageTitle => '用量与成本';

  @override
  String get messageUsageTokens => 'Token';

  @override
  String get messageUsageCostSection => '成本';

  @override
  String get messageUsageFree => '免费';

  @override
  String get messageUsageAllowance => 'Go 配额';

  @override
  String get messageUsageListCost => '定价';

  @override
  String get messageUsageCost => '实际扣款';

  @override
  String get messageUsageEstimated => '估算';

  @override
  String get messageUsageBillingSource => '计费方式';

  @override
  String get messageUsageInputTokens => '输入';

  @override
  String get messageUsageOutputTokens => '输出';

  @override
  String get messageUsageReasoningTokens => '推理';

  @override
  String get messageUsageCacheReadTokens => '缓存读取';

  @override
  String get messageUsageCacheWrite5mTokens => '缓存写入 5m';

  @override
  String get messageUsageCacheWrite1hTokens => '缓存写入 1h';

  @override
  String get messageUsageProviderEstimate => '供应商定价估算';

  @override
  String get messageUsageReferenceEstimate => 'models.dev 参考估算';

  @override
  String get messageUsageByokFee => '服务费';

  @override
  String get messageUsageByokUpstreamNote => '上游模型费用由你的供应商另行收取。';

  @override
  String get messageUsageUnknown => '无法估算';

  @override
  String get messageUsageUnknownMissingPrice => '缺少价格数据';

  @override
  String get messageUsageUnknownIncompleteUsage => '用量或缓存明细不完整';

  @override
  String get messageUsageUnknownUnsupportedPricing => '不支持此计费方式';

  @override
  String get messageUsageUnknownUntrustedHost => '此端点没有可用的价格来源';

  @override
  String get messageUsageUnknownOAuthSubscription =>
      'OAuth 订阅端点不使用官方按 token 定价';

  @override
  String get messageUsageUnknownVertexAI => 'Vertex AI 暂不支持自动估算';

  @override
  String get messageUsagePriceSource => '价格来源';

  @override
  String get messageUsagePriceUpdated => '价格数据日期';

  @override
  String get messageUsagePriceModel => '计价模型';

  @override
  String get messageUsageTotalTokens => '总计';

  @override
  String messageUsageCacheHitRate(int percent) {
    return '缓存命中 $percent%';
  }

  @override
  String get messageUsageStatsTooltipHint => '点击查看用量明细';

  @override
  String get messageUsageEstimateDisclaimer =>
      '仅估算模型 token 费用，不含平台手续费、按次费、工具、搜索与媒体等费用。';

  @override
  String get messageUsageCacheWriteTokens => '缓存写入';

  @override
  String get messageUsageProviderEstimateShort => '估算';

  @override
  String get messageUsageCustomEstimate => '自定义单价估算';

  @override
  String get messageUsageCustomSource => '自定义单价';

  @override
  String get messageUsageMixedEstimate => '混合估算';

  @override
  String get messageUsageMixedSource => '混合（含实际扣款与估算）';

  @override
  String get messageUsageUnknownMixedRounds => '部分回合无法估算';

  @override
  String get messageUsageUnknownLegacy => '此消息没有完整用量／费用记录';

  @override
  String get modelDetailSheetPricingLabel => '模型单价';

  @override
  String get modelDetailSheetPricingUnit => 'USD / 1M';

  @override
  String get modelDetailSheetPricingInputLabel => '输入';

  @override
  String get modelDetailSheetPricingOutputLabel => '输出';

  @override
  String get modelDetailSheetPricingCacheReadLabel => '缓存读取';

  @override
  String get modelDetailSheetPricingCacheWriteLabel => '缓存写入';

  @override
  String get modelDetailSheetPricingCacheToggle => '缓存读取／写入单价';

  @override
  String get modelDetailSheetPricingAuto => '自动';

  @override
  String get modelDetailSheetPricingUnavailable => '尚无自动单价';

  @override
  String get modelDetailSheetPricingOverrideNote => '自定义单价仅用于估算；供应商回报的实际扣款仍优先。';

  @override
  String get modelDetailSheetPricingInvalid => '请输入有效的非负数单价';

  @override
  String get modelDetailSheetPricingTieredHint => '含长上下文分级';

  @override
  String get modelDetailSheetPricingTieredOverrideNote =>
      '已自定义的桶在所有分级皆使用固定单价；其余桶依自动分级计价。';

  @override
  String get modelDetailSheetPricingOAuthNote =>
      'OAuth 订阅端点可能没有自动单价；仍可手动输入自定义估算单价。';

  @override
  String get modelDetailSheetPricingOpenCodeNote =>
      'OpenCode 回报的实际扣款优先；自定义单价仅用于估算。';

  @override
  String get contextCostTotal => '对话费用';

  @override
  String get contextCostEstimated => '对话费用估算';

  @override
  String get contextCostPartial => '对话费用（不完整）';

  @override
  String get contextCostUnknown => '无法估算';

  @override
  String contextCostPartialKnown(String amount) {
    return '已计 $amount';
  }

  @override
  String contextCostUnknownCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条消息无法估算',
    );
    return '$_temp0';
  }

  @override
  String contextCostActualBreakdown(String actual, String estimated) {
    return '实际 $actual・估算 ~$estimated';
  }

  @override
  String contextCostByokFee(String amount) {
    return 'OpenRouter BYOK 服务费 $amount（上游另计）';
  }

  @override
  String contextCostGoAllowance(String amount) {
    return 'Go 额度 $amount';
  }

  @override
  String get contextCostNoUsage => '此对话尚无用量数据';

  @override
  String get storageSpaceSubCachePricing => '价格缓存';

  @override
  String get settingsPageMemory => '记忆';

  @override
  String get memorySettingsTitle => '记忆';

  @override
  String get memorySettingsMaxItemsTitle => '每类型注入条数';

  @override
  String memorySettingsMaxItemsSubtitle(int count) {
    return '当前上限：$count。超出的条目会让该类型改为摘要模式，模型可用 memory_read 分页查看。';
  }

  @override
  String get memorySettingsFullInjectionTitle => '全量注入';

  @override
  String get memorySettingsFullInjectionSubtitle => '勾选的类型不受每类型条数上限限制。';

  @override
  String get memorySettingsOrganizeModelTitle => '整理模型';

  @override
  String get memorySettingsOrganizeModelSubtitle => '仅供手动「整理记忆」使用。';

  @override
  String memorySettingsMigrated(int count) {
    return '已导入 $count 条旧版记忆';
  }

  @override
  String get memorySettingsCustom => '自定义…';

  @override
  String get memorySettingsGlobalEntriesTitle => '全局记忆';

  @override
  String get memorySettingsNotSet => '未设置';

  @override
  String get memorySettingsReset => '重置';

  @override
  String get memoryWriteScopeTitle => '写入范围';

  @override
  String get memoryWriteScopeAlwaysGlobal => '一律全局';

  @override
  String get memoryWriteScopeAlwaysAssistant => '一律本助手';

  @override
  String get memoryWriteScopeToolDefaultGlobal => '模型可选（默认全局）';

  @override
  String get memoryWriteScopeToolDefaultAssistant => '模型可选（默认本助手）';

  @override
  String get memoryDedupeTitle => '去重模式';

  @override
  String get memoryDedupeStrict => '严格（完全匹配）';

  @override
  String get memoryDedupeLlm => '智能（LLM 合并）';

  @override
  String get memoryOrganizeButton => '整理记忆';

  @override
  String get memoryOrganizeRunning => '整理中…';

  @override
  String get memoryOrganizeNoModel => '请先在设置 → 记忆选择整理模型。';

  @override
  String get memoryOrganizeNoModelShort => '未选模型';

  @override
  String get memoryOrganizeNoHistory => '此助手尚无对话记录。';

  @override
  String get memoryOrganizeFailed => '整理记忆失败，请稍后再试。';

  @override
  String get memoryOrganizeGated => '没有值得长期记录的新内容。';

  @override
  String memoryOrganizeSummary(int extracted, int merged, int skipped) {
    return '抽取 $extracted、合并 $merged、跳过 $skipped';
  }

  @override
  String get memoryArchivedTitle => '已归档';

  @override
  String get memoryRestore => '恢复';

  @override
  String get memoryDeleteForever => '永久删除';

  @override
  String get memoryEditType => '类型';

  @override
  String get memoryEditScope => '范围';

  @override
  String get memoryEditContentHint => '记忆内容';

  @override
  String get memoryTypeIdentity => '身份';

  @override
  String get memoryTypeWorkflow => '工作流程';

  @override
  String get memoryTypeVoice => '语气';

  @override
  String get memoryTypeInstruction => '指令';

  @override
  String get memoryScopeGlobal => '全局';

  @override
  String get memoryScopeAssistant => '助手';

  @override
  String get chatMessageWidgetMemoryRead => '读取记忆';

  @override
  String get chatMessageWidgetMemoryUpdate => '更新记忆';

  @override
  String get chatMessageWidgetMemoryEdit => '编辑记忆';

  @override
  String get chatMessageWidgetMemoryDelete => '归档记忆';

  @override
  String get devPreviewTitle => '网站预览';

  @override
  String get devPreviewMenuEntry => '预览网站';

  @override
  String get devPreviewOpenInPanel => '在预览面板打开';

  @override
  String get devPreviewEmptyTitle => '还没有打开任何页面';

  @override
  String get devPreviewEmptyHint =>
      '预览真正的页面，而不只是单个文件。CSS、JS、图片与字体都从工作区根目录加载，编辑后会自动重新整理。';

  @override
  String get devPreviewEntryPoints => '此工作区中的 HTML 页面';

  @override
  String get devPreviewNoEntryPoints =>
      '尚未找到 HTML 文件。请让模型先建立 index.html，然后重新扫描。';

  @override
  String get devPreviewRescan => '重新扫描';

  @override
  String get devPreviewOpenFailed => '无法启动预览服务器。请确认工作区文件夹可访问后重试。';

  @override
  String get devPreviewSessionClosed => '预览服务器已停止，请重新打开预览。';

  @override
  String get devPreviewWorkspaceMissing => '请先为此对话启用工作区。';

  @override
  String get devPreviewNotSupported => 'Linux 不支持网站预览，请改用浏览器打开页面。';

  @override
  String get devPreviewConsoleTitle => '控制台';

  @override
  String get devPreviewConsoleErrors => '错误';

  @override
  String get devPreviewConsoleWarnings => '警告';

  @override
  String get devPreviewConsoleAll => '全部';

  @override
  String get devPreviewConsoleClear => '清除控制台';

  @override
  String get devPreviewConsoleClose => '隐藏控制台';

  @override
  String get devPreviewViewportDesktop => '桌面';

  @override
  String get devPreviewViewportTablet => '平板';

  @override
  String get devPreviewViewportMobile => '手机';

  @override
  String get contextUsageEstimatedBadge => '≈ 估算';

  @override
  String get toolNameFileRead => '读取文件';

  @override
  String get toolNameFileWrite => '写入文件';

  @override
  String get toolNameFileAppend => '追加内容';

  @override
  String get toolNameFileEdit => '编辑文件';

  @override
  String get toolNameFilePatch => '应用修补';

  @override
  String get toolNameFileDelete => '删除文件';

  @override
  String get toolNameFileList => '列出文件夹';

  @override
  String get toolNameFileMkdir => '创建文件夹';

  @override
  String get toolNameFileInfo => '文件信息';

  @override
  String get toolNameFileMove => '移动文件';

  @override
  String get toolNameFileCopy => '复制文件';

  @override
  String get toolNameFileSearch => '搜索文件';

  @override
  String get toolNameFileGrep => '搜索内容';

  @override
  String get toolNameFileViewImage => '查看图片';

  @override
  String get toolNameFileExtractText => '提取文档文字';

  @override
  String get toolNameFileExtractZip => '解压';

  @override
  String get toolNameFileCreatePdf => '创建 PDF';

  @override
  String get toolNameConsoleErrors => '读取控制台错误';

  @override
  String get toolNameShellRun => '执行 Shell 命令';

  @override
  String get toolNameSearchWeb => '联网搜索';

  @override
  String get toolNameWebFetch => '读取网页';

  @override
  String get toolNameSkill => '加载技能';

  @override
  String get toolNameRecentChatsSearch => '搜索历史对话';

  @override
  String get toolNameRecentChatsRead => '读取历史对话';

  @override
  String get toolNameBuiltinSearch => '模型内置搜索';

  @override
  String get toolNameIllustrate => '搜索图片';

  @override
  String get toolGroupRead => '读取与查看';

  @override
  String get toolGroupReadDescription => '打开、列出并查看工作区中的文件。';

  @override
  String get toolGroupWrite => '写入与编辑';

  @override
  String get toolGroupWriteDescription => '创建、编辑、修补与整理文件内容。';

  @override
  String get toolGroupSearch => '搜索';

  @override
  String get toolGroupSearchDescription => '按文件名查找文件，或搜索文件内容。';

  @override
  String get toolGroupOrganize => '整理';

  @override
  String get toolGroupOrganizeDescription => '删除、移动与复制文件或文件夹。';

  @override
  String get toolGroupDocuments => '文档';

  @override
  String get toolGroupDocumentsDescription => '提取文字、解压与输出 PDF。';

  @override
  String get toolGroupSystem => '系统';

  @override
  String get toolGroupSystemDescription => 'Shell 命令与实时预览的控制台输出。';

  @override
  String get toolGroupOther => '其他';

  @override
  String get toolGroupOtherDescription => '尚未归类的工具。';

  @override
  String get toolDescFilePatch => '以 Unified Diff 修补单个文件；「path」参数优先于 diff 头。';

  @override
  String get toolDescFileExtractText => '从 PDF、DOCX、PPTX、XLSX 逐页提取文字。';

  @override
  String get toolDescFileExtractZip => '在工作区内解压 .zip；逐条目校验边界。';

  @override
  String get toolDescFileCreatePdf => '将 Markdown 输出为 PDF，中文可正确显示。';

  @override
  String get toolDescConsoleErrors => '读取实时网站预览捕获的控制台错误。';

  @override
  String get chatMessageWidgetToolImageNotSent => '图片未传给模型';

  @override
  String get chatMessageWidgetToolImageNotSentModel => '当前模型不接受图片。';

  @override
  String get chatMessageWidgetToolImageNotSentSetting => '设置中的「发送工具结果图片」已关闭。';

  @override
  String get chatMessageWidgetToolImageNotSentTransport => '此提供商无法在工具结果中接收图片。';

  @override
  String get chatMessageWidgetToolImageNotSentUnavailable => '图片不存在、已更改或无法读取。';

  @override
  String get chatMessageWidgetToolImageNotSentProvider =>
      '提供商拒绝了图片内容，已改用纯文本重试。';

  @override
  String get chatMessageWidgetToolImageNotSentLimit => '已达到单次请求的图片上限。';

  @override
  String get chatMessageWidgetGeneratedImage => '生成的图片';

  @override
  String get toolNameShellExec => '执行 Shell 命令';

  @override
  String get androidShellTitle => 'Android Shell';

  @override
  String get androidShellPageTitle => 'Android Shell（PRoot）';

  @override
  String get androidShellStatusNotInstalled => '尚未安装';

  @override
  String get androidShellStatusNeedsRepair => '需要修复';

  @override
  String get androidShellStatusReady => '就绪';

  @override
  String get androidShellStatusInstalling => '安装中';

  @override
  String get androidShellStatusUnsupported => '此设备不支持';

  @override
  String get androidShellEnvironmentSubtitle =>
      '工作区 Shell 命令的 PRoot Ubuntu 环境。';

  @override
  String get androidShellInstall => '安装';

  @override
  String get androidShellRepair => '重新安装';

  @override
  String get androidShellCancel => '取消';

  @override
  String get androidShellRemove => '移除';

  @override
  String get androidShellRemoveTitle => '移除 Android Shell？';

  @override
  String get androidShellRemoveMessage =>
      '这会删除已安装的 Ubuntu rootfs 与运行时文件。工作区文件不受影响。';

  @override
  String get androidShellRemoveConfirm => '移除';

  @override
  String get androidShellVersion => '安装于';

  @override
  String get androidShellDiskUsage => '已安装大小';

  @override
  String get androidShellFreeSpace => '可用空间';

  @override
  String get androidShellInstalling => '正在安装 Android Shell…';

  @override
  String get androidShellStageVerify => '验证安装包…';

  @override
  String get androidShellStageExtract => '解压 rootfs…';

  @override
  String get androidShellStagePatch => '配置 rootfs…';

  @override
  String get androidShellStageActivate => '启用 rootfs…';

  @override
  String get androidShellStageReady => '就绪';

  @override
  String get androidShellForegroundOnly => '仅限前台';

  @override
  String get androidShellForegroundOnlyBody =>
      '一次只能运行一个命令。不支持后台任务；关闭 App 可能会停止正在运行的命令。';

  @override
  String get androidShellNotSandbox => '这不是安全沙盒';

  @override
  String get androidShellNotSandboxBody =>
      '命令以 App 权限运行，可访问已挂载的工作区。请只批准你信任的命令。';

  @override
  String get androidShellExternal => '共享存储限制';

  @override
  String get androidShellExternalBody =>
      '外部工作区可读写，但不支持执行权限与符号链接（FUSE noexec）。请把脚本与构建放在 App 私有工作区。若外部工作区无法读取，请到 Android 设置 → 特殊应用权限 → 所有文件访问权限开启。';

  @override
  String get androidShellLicenses => '第三方声明';

  @override
  String get androidShellLicensesBody =>
      'PRoot（GPL-2.0-or-later）、libtalloc（LGPL-3.0-or-later）、libandroid-shmem（Apache-2.0）与 Ubuntu Base rootfs。来源与许可详见 THIRD_PARTY_NOTICES.md。';

  @override
  String get androidShellUnsupportedBody =>
      '此版本需要 arm64 Android 设备与 PRoot 原生库；其他设备不会启用此工具。';

  @override
  String androidShellInstallFailed(String error) {
    return 'Android Shell 安装失败：$error';
  }

  @override
  String get composerQueueTooltip => '排入队列 (Enter)';

  @override
  String get composerSendNowTooltip => '立即插入 (Ctrl/Cmd+Enter)';

  @override
  String get composerSendNowAttachmentsHint => '含附件，只能排入队列';

  @override
  String get composerSendNowCommandHint => '斜线指令只能排入队列';

  @override
  String get composerSendNowDelegationHint => '子代理 @提及 只能排入队列';

  @override
  String get composerSendNowConversationHint => '对话引用只能排入队列';

  @override
  String get composerSendNowTeamHint => 'AI Team 进行中无法插入';

  @override
  String queueDockTitle(int n) {
    return '$n 则排队中';
  }

  @override
  String get queueDockPausedHint => '已暂停——停止后不自动续送，按「继续」或另行送出解除';

  @override
  String get queueDockResume => '继续';

  @override
  String get queueDockSendNow => '立即插入';

  @override
  String get queueDockSendNowIdle => '生成中才能插入';

  @override
  String get queueDockEdit => '编辑文字';

  @override
  String get queueDockEditSave => '保存';

  @override
  String get queueDockRemove => '移除';

  @override
  String get queueDockPromote => '移到最前';

  @override
  String get queueDockSendFailed => '队列消息送出失败，已放回队首';

  @override
  String subagentTraceMore(String count) {
    return '（另有 $count 条）';
  }

  @override
  String get subagentTraceTitle => '辅助代理轨迹';

  @override
  String subagentTraceSteps(String count) {
    return '$count 步';
  }

  @override
  String subagentTraceToolCalls(String count) {
    return '$count 次调用';
  }

  @override
  String subagentTraceTokens(String tokens) {
    return '$tokens tokens';
  }

  @override
  String get subagentTraceEmpty => '没有记录到工具调用。';

  @override
  String get subagentTraceRunning => '执行中…';

  @override
  String subagentTraceStepMeta(String ms, String chars) {
    return '$ms 毫秒 · $chars 字符';
  }

  @override
  String subagentTraceRunningTool(String tool) {
    return '正在执行 $tool…';
  }

  @override
  String subagentDelegatedTo(String name) {
    return '已委派给 $name';
  }

  @override
  String get subagentDelegatedContinue => '继续';

  @override
  String get subagentDelegatedContinueHint => '在这个 session 继续追问';

  @override
  String get subagentDelegatedFailed => '子代理未能完成此任务。';

  @override
  String get subagentDelegatedEmpty => '子代理没有回传结果。';

  @override
  String get toolNameDelegateSubagent => '子代理委派';

  @override
  String get subagentProfilesTitle => '子代理设定档';

  @override
  String get subagentProfilesDescription =>
      '具名辅助代理决定 spawn_subagent 可用的工具、权限与模型。';

  @override
  String get subagentMaxConcurrencyTitle => '最大并行数';

  @override
  String get subagentMaxConcurrencySubtitle =>
      '仅纯读取辅助代理（文件与网页读取）可在同一工作区并行；写入、MCP 工具与终端任务一律串行，供应商回传 HTTP 429 时自动降回一次一个。';

  @override
  String get subagentMaxConcurrencySerialOption => '1 · 串行';

  @override
  String get subagentProfileNew => '新增设定档';

  @override
  String get subagentProfileEdit => '编辑设定档';

  @override
  String get subagentProfileName => '名称';

  @override
  String get subagentProfileNameHint => '例如：测试运行器';

  @override
  String get subagentProfileDescriptionLabel => '说明';

  @override
  String get subagentProfileInstructions => '指示';

  @override
  String get subagentProfileInstructionsHint => '附加到辅助代理系统提示词的指引。';

  @override
  String get subagentProfileAllowedTools => '允许的工具';

  @override
  String get subagentProfileToolsAll => '所有工具';

  @override
  String get subagentProfileToolsCustom => '仅允许勾选的工具';

  @override
  String get subagentProfileToolsNone => '不使用任何工具';

  @override
  String get subagentProfileToolsNoneShort => '无工具';

  @override
  String get subagentProfileToolsScopedMcp => 'Chrome DevTools';

  @override
  String get subagentProfileToolsAllHint =>
      '允许所有符合条件的子工具（即使开启「只读」，读取与 search_web／web_fetch 等联网工具仍可使用）。';

  @override
  String get subagentProfileToolsCustomHint => '仅允许下方勾选或手动填入的工具，其余工具一律封锁。';

  @override
  String get subagentProfileToolsNoneHint => '停用此设定档的所有工具（仅依提示词与继承的上下文进行纯推理）。';

  @override
  String get subagentProfileToolsScopedOnly => '仅使用 Chrome DevTools';

  @override
  String get subagentProfileToolsScopedOnlyHint =>
      '只使用按需的 Chrome DevTools MCP 工具，不附加任何父工具。若还需要工作区上下文，可在下方勾选只读工具。';

  @override
  String get subagentProfileToolsCustomEmptyWarning =>
      '尚未勾选或填入任何工具——现在保存将会停用此设定档的所有工具。';

  @override
  String get subagentProfileReadOnly => '只读';

  @override
  String get subagentProfileReadOnlySubtitle =>
      '一律封锁写入、shell 与记忆写入工具；读取与联网工具除非下方限制，否则仍可使用。';

  @override
  String get subagentProfileModel => '模型';

  @override
  String get subagentProfileProvider => '供应商';

  @override
  String get subagentProfileFollowConversation => '跟随对话';

  @override
  String get subagentProfileMaxSteps => '最大步数';

  @override
  String get subagentProfileMaxStepsHint => '默认 50（留空使用默认值）';

  @override
  String get subagentProfileTokenBudget => 'Token 预算';

  @override
  String get subagentProfileTokenBudgetHint => '不限制（留空为不限）';

  @override
  String get subagentProfileDelete => '删除';

  @override
  String get subagentProfileDeleteConfirm => '删除这个设定档？';

  @override
  String get subagentProfileDuplicate => '复制';

  @override
  String get subagentProfileReset => '恢复预设';

  @override
  String get subagentProfileSave => '保存';

  @override
  String get subagentProfileCancel => '取消';

  @override
  String get subagentProfileBuiltIn => '内建';

  @override
  String get subagentProfileCustom => '自订';

  @override
  String get subagentProfileNameRequired => '请输入名称。';

  @override
  String get subagentProfileIdInvalid => 'ID 只能是小写字母、数字、- 或 _（最多 40 字）。';

  @override
  String get subagentProfileIdInUse => '已有同名 profile，请换一个名称。';

  @override
  String get subagentProfileModelPair => '请同时选择供应商与模型，或选择跟随对话。';

  @override
  String get subagentProfileCustomTools => '其他工具名称';

  @override
  String get subagentProfileCustomToolsHint => '以逗号分隔；可加入 MCP 或记忆工具。';

  @override
  String get subagentProfileWriteBlocked => '只读模式会封锁此工具。';

  @override
  String get subagentProfileProviderMissing => '所选供应商已停用或不存在，请改选其他供应商或跟随对话。';

  @override
  String get subagentProfileNoEnabledModels => '此供应商没有已启用的模型。请先到「供应商」新增或启用模型。';

  @override
  String get subagentProfileModelUnavailable => '此模型已停用，请选择其他模型。';

  @override
  String get subagentProfileMaxStepsRange => '最大步数必须是正整数。';

  @override
  String get subagentProfileTokenBudgetRange => 'Token 预算必须是正整数。';

  @override
  String get subagentProfileValueTooLong => '此字段内容过长。';

  @override
  String get subagentProfileIdReserved => '此 ID 为内置 profile 保留。';

  @override
  String get subagentProfileLimitReached => '已达上限（20 个设定档）。';

  @override
  String subagentProfileToolsCount(String count) {
    return '$count 个工具';
  }

  @override
  String get addonsSubagentEnable => '启用子代理';

  @override
  String addonsSubagentProfileCount(String count) {
    return '$count 个子代理';
  }

  @override
  String get addonsSubagentPickHint => '选择子代理以插入 @提及。';

  @override
  String get subagentProfileContextMode => '上下文继承';

  @override
  String get subagentProfileContextNone => '隔离（不继承）';

  @override
  String get subagentProfileContextToolResults => '仅工具执行结果';

  @override
  String get subagentProfileContextConversationOnly => '仅对话脉络';

  @override
  String get subagentProfileContextConversation => '对话脉络与工具结果';

  @override
  String get subagentProfileContextFull => '完整继承（Prompt Cache）';

  @override
  String get subagentProfileContextNoneHint => '完全隔离，仅接收任务说明与工作区简报。';

  @override
  String get subagentProfileContextToolResultsHint =>
      '共享父代理的工具执行结果但不含推理文字（最适合审查角色）。';

  @override
  String get subagentProfileContextConversationOnlyHint =>
      '仅共享近期对话脉络的预算快照，不含原始工具输出。';

  @override
  String get subagentProfileContextConversationHint =>
      '共享近期对话脉络与工具结果的预算快照（会消耗更多 token）。';

  @override
  String get subagentProfileContextFullHint =>
      '原样继承父对话提示词、工具与记忆以共享同模型 Prompt Cache（跨模型时自动降级为对话脉络与工具结果）。';

  @override
  String get composerAutocompleteNoSkills => '没有匹配的技能';

  @override
  String get composerAutocompleteNoSubagents => '没有匹配的子代理';

  @override
  String get composerAutocompleteNoConversations => '没有匹配的对话';

  @override
  String get composerAutocompleteConversations => '对话';

  @override
  String get composerAutocompleteConversationsHint => '引用先前的对话';

  @override
  String get toolNameReadConversation => '读取对话';

  @override
  String get defaultModelPageImageModelTitle => '图片生成模型';

  @override
  String get defaultModelPageImageModelSubtitle =>
      '供 generate_image 工具使用。支持 OpenAI 兼容图片模型、Gemini Nano Banana（Nano Banana 3 支持 8K 与透明背景）、xAI Grok Imagine、Seedream（方舟）、Qwen-Image 与 OpenRouter 图片模型。';

  @override
  String get defaultModelPageImageModelNone => '未设置 — 需要时再选择模型';

  @override
  String get defaultModelPageImageModelUnavailable => '所选模型无法用于图片生成，请选择其他模型。';

  @override
  String get defaultModelPageImageModelEmpty =>
      '没有兼容的图片模型。请先在供应商设置中加入图片模型（OpenAI 兼容、Gemini Nano Banana、xAI Grok Imagine、Seedream、Qwen-Image 或 OpenRouter）。';

  @override
  String get defaultModelPageImageModelEditUnsupported =>
      '所选模型可以生成图片，但不能使用来源图片。请选择支持参考图的模型。';

  @override
  String get builtInToolGenerateImageName => '图片生成';

  @override
  String get addonsGenerateImageSubtitle => '生成图片，或以来源图片作为参考。';

  @override
  String get addonsGenerateImageNoModel => '未选模型';

  @override
  String get toolNameGenerateImage => '生成图片';

  @override
  String get imageToolSelectModelTitle => '选择图片模型';

  @override
  String get imageToolSelectModelBody => '请选择一个图片模型以继续。该模型只用于图片生成与以图生图。';

  @override
  String get imageToolSelectModelButton => '选择模型';

  @override
  String imageToolSelectedModel(String model) {
    return '已选择：$model';
  }

  @override
  String get imageToolRetryButton => '重试';

  @override
  String get imageToolNoCompatibleModels => '没有兼容的图片模型。请在供应商设置中加入。';

  @override
  String get imageToolOpenProviderSettings => '打开供应商设置';

  @override
  String imageToolSourceCount(int count) {
    return '附带 $count 张来源图片';
  }

  @override
  String get imageToolResendHint => '已选择模型。请重新发送请求以继续。';

  @override
  String get subagentProfileImageGeneration => '图片生成';

  @override
  String get subagentProfileImageGenerationSubtitle =>
      '允许此设定档调用 generate_image。使用「设定 > 默认模型」中的模型。只读设定档无法使用。';

  @override
  String get subagentProfileImageGenerationNoModel =>
      '尚未选择图片模型。请先在默认模型中选择，再使用此设定档。';

  @override
  String get sketchTooltip => '草图';

  @override
  String get sketchTitle => '草图';

  @override
  String get sketchInsert => '插入';

  @override
  String get sketchCancel => '取消';

  @override
  String get sketchDiscardTitle => '舍弃草图？';

  @override
  String get sketchDiscardBody => '你的绘画内容将会遗失。';

  @override
  String get sketchDiscardConfirm => '舍弃';

  @override
  String get sketchUndo => '撤销';

  @override
  String get sketchRedo => '重做';

  @override
  String get sketchClear => '清空';

  @override
  String get sketchClearConfirmTitle => '清空画布？';

  @override
  String get sketchClearConfirmBody => '你可以用撤销按钮还原。';

  @override
  String get sketchPaper => '画布';

  @override
  String get sketchPaperSquare => '正方形 (1:1)';

  @override
  String get sketchPaper4x3 => '横式 (4:3)';

  @override
  String get sketchPaper3x4 => '直式 (3:4)';

  @override
  String get sketchPaper16x9 => '宽屏 (16:9)';

  @override
  String get sketchPaper9x16 => '竖屏 (9:16)';

  @override
  String get sketchPaperFit => '符合画面';

  @override
  String get sketchBackground => '底图';

  @override
  String get sketchBackgroundPick => '使用照片';

  @override
  String get sketchBackgroundRemove => '移除底图';

  @override
  String get sketchBackgroundDecodeFailed => '无法加载这张图片。';

  @override
  String get sketchBackgroundTooLarge => '图片过大（上限 20 MB）。';

  @override
  String get sketchToolPen => '钢笔';

  @override
  String get sketchToolMarker => '马克笔';

  @override
  String get sketchToolFlat => '平头笔';

  @override
  String get sketchToolCalligraphy => '毛笔';

  @override
  String get sketchToolHighlighter => '荧光笔';

  @override
  String get sketchToolDashed => '虚线';

  @override
  String get sketchToolEraser => '橡皮擦';

  @override
  String get sketchToolText => '文字';

  @override
  String get sketchToolSelect => '选取';

  @override
  String get sketchWidth => '粗细';

  @override
  String get sketchCustomColor => '自定义颜色';

  @override
  String get sketchTextHint => '输入文字';

  @override
  String get sketchTextConfirm => '完成';

  @override
  String get sketchDeleteSelection => '删除所选';

  @override
  String get sketchCanvasLabel => '绘图区';

  @override
  String get sketchEmptyHint => '在这里画点什么';

  @override
  String get sketchAnnotateHint => '在原图上圈画';

  @override
  String get sketchExporting => '导出中…';

  @override
  String get sketchCanvasFull => '画布已满。';

  @override
  String get sketchExportFailed => '草图导出失败。';

  @override
  String get sketchExportTooLarge => '草图太大。';

  @override
  String sketchSaveFailed(String error) {
    return '无法保存草图：$error';
  }

  @override
  String get sketchAnnotateTooltip => '在这张图片上绘图';

  @override
  String get sketchAnnotateUnsupported => '这张图片无法标注。';

  @override
  String get sketchChangePaperConfirmTitle => '变更画布？';

  @override
  String get sketchChangePaperConfirmBody => '变更画布或底图会清空内容，且无法撤销。';

  @override
  String get sketchChangePaperConfirm => '继续';

  @override
  String get sketchToolCrop => '裁剪';

  @override
  String get sketchCropTitle => '裁剪图片';

  @override
  String get sketchCropApply => '应用';

  @override
  String get sketchCropReset => '重置';

  @override
  String get sketchCropRatioFree => '自由';

  @override
  String get sketchCropRatioOriginal => '原始';

  @override
  String get sketchWidthThin => '细';

  @override
  String get sketchWidthMedium => '中';

  @override
  String get sketchWidthThick => '粗';

  @override
  String get videoModelBadge => '视频';

  @override
  String get videoComposerHintNoContext => '描述视频内容（每次生成独立，不读取对话历史）';

  @override
  String get videoOptionAspectRatio => '画面比例';

  @override
  String get videoOptionDuration => '时长';

  @override
  String get videoOptionResolution => '分辨率';

  @override
  String get videoOptionAuto => '自动';

  @override
  String get videoOptionAutoFromFirstFrame => '自动（依首帧）';

  @override
  String get videoInputModeTitle => '素材用途';

  @override
  String get videoInputModeText => '纯文字';

  @override
  String get videoInputModeFrames => '首尾帧';

  @override
  String get videoInputModeReferences => '参考图';

  @override
  String get videoFirstFrame => '首帧';

  @override
  String get videoLastFrame => '尾帧';

  @override
  String videoReferenceCount(int count, int max) {
    return '$count/$max';
  }

  @override
  String get videoGenerateButton => '生成视频';

  @override
  String get videoJobSubmitting => '提交中…';

  @override
  String get videoJobGenerating => '视频生成中…';

  @override
  String get videoJobDownloading => '下载视频中…';

  @override
  String get videoJobSucceeded => '视频已完成';

  @override
  String get videoJobFailed => '生成失败';

  @override
  String get videoJobCancelled => '已取消生成';

  @override
  String get videoJobInterrupted => '生成已中断';

  @override
  String get videoJobCancel => '取消';

  @override
  String get videoJobRetryDownload => '重新下载';

  @override
  String get videoJobRegenerate => '重新生成';

  @override
  String get videoJobRegenerateCostHint => '重新生成会创建新任务，可能再次计费。';

  @override
  String get videoJobOpenFailed => '无法打开视频';

  @override
  String get videoJobFileMissing => '本地视频文件已不存在';

  @override
  String get videoJobStillGenerating => '视频仍在生成中';

  @override
  String get videoSourceTooLarge => '来源图片超过大小限制（单张最多 10 MB，合计最多 20 MB）';

  @override
  String get videoFirstFrameRequired => '请先选择首帧';

  @override
  String get videoModelUnavailable => '此视频模型当前不可用，请检查供应商设置';

  @override
  String get videoErrorAuth => '视频服务认证失败，请检查供应商 API 密钥';

  @override
  String get videoErrorQuota => '视频额度或余额不足';

  @override
  String get videoErrorRateLimit => '视频服务触发速率限制，请稍后重试';

  @override
  String get videoErrorFailed => '视频生成失败';

  @override
  String get videoJobLocalQueued => '本地排队中';

  @override
  String get videoJobRemoteQueued => '云端排队中';

  @override
  String get videoConversationGenerating => '视频生成中';

  @override
  String get videoConversationDone => '视频已完成';

  @override
  String get videoSaveAs => '另存为…';

  @override
  String get videoShowInFolder => '在文件夹中显示';

  @override
  String get videoLoadPrompt => '加载 prompt 修改';

  @override
  String get videoSwapFrames => '对调首尾帧';

  @override
  String get videoSendBlockedTextStreaming => '请先停止或等待当前文字回复';

  @override
  String get videoDocumentNotSupported => '视频模型不支持文件附件，请移除后再提交';

  @override
  String videoBudgetUsage(String used, String max) {
    return '$used / $max MB';
  }

  @override
  String get videoProtocolLabel => '视频协议';

  @override
  String get videoProtocolAuto => '自动';

  @override
  String get videoProtocolArk => 'Ark Video';

  @override
  String get videoProtocolRelayHint =>
      '此模型可能位于自建 relay；若要使用 Ark 视频协议，请在高级设置选择 Ark Video';

  @override
  String get videoImageSourceTitle => '选择图片来源';

  @override
  String get videoErrorRestoredInterrupted => '应用关闭时生成已中断，请重新生成';

  @override
  String get videoErrorTaskExpired => '远程视频任务已过期';

  @override
  String videoDurationSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get videoOptionNotSupported => '所选模型不支持此选项';

  @override
  String get videoImageNotSupported => '此模型无法使用附加的图片，请移除或切换素材用途';

  @override
  String get videoImageSlotFull => '首尾帧槽位已满';

  @override
  String get videoReferenceLimit => '已达参考图上限，多余图片已忽略';

  @override
  String get videoJobPlay => '播放';

  @override
  String get videoJobShare => '分享';

  @override
  String get videoJobMore => '更多';

  @override
  String get videoJobCopyPrompt => '复制 prompt';

  @override
  String get videoJobDelete => '删除';

  @override
  String get videoJobPrompt => '提示词';

  @override
  String get videoJobOptions => '选项';

  @override
  String get videoJobModel => '模型';

  @override
  String videoJobMissingSources(int count) {
    return '部分来源图片已不在磁盘上（$count 张）';
  }

  @override
  String get videoJobDeleteTitle => '删除视频？';

  @override
  String get videoJobDeleteBody => '这会删除视频、prompt 与本地文件';

  @override
  String get storageSpaceCategoryVideos => '视频';
}

/// The translations for Chinese, using the Han script (`zh_Hans`).
class AppLocalizationsZhHans extends AppLocalizationsZh {
  AppLocalizationsZhHans() : super('zh_Hans');

  @override
  String get settingsPageTitle => '设置';

  @override
  String get settingsPageGeneralSection => '通用设置';

  @override
  String get settingsPageColorMode => '颜色模式';

  @override
  String get settingsPageDarkMode => '深色';

  @override
  String get settingsPageLightMode => '浅色';

  @override
  String get settingsPageSystemMode => '跟随系统';

  @override
  String get settingsPageDisplay => '显示设置';

  @override
  String get settingsPageAssistant => '项目';

  @override
  String get settingsPageModelsServicesSection => '模型与服务';

  @override
  String get settingsPageDefaultModel => '默认模型';

  @override
  String get settingsPageProviders => '供应商';

  @override
  String get settingsPageSearch => '搜索服务';

  @override
  String get settingsPageTts => '语音朗读';

  @override
  String get settingsPageVoiceServices => '语音服务';

  @override
  String get settingsPageVoiceCall => '即时语音通话';

  @override
  String get settingsPageStt => '语音识别';

  @override
  String get settingsPageMcp => 'MCP';

  @override
  String get settingsPageQuickPhrase => '快捷短语';

  @override
  String get settingsPageInstructionInjection => '指令注入';

  @override
  String get settingsPageAiTeam => 'AI 团队';

  @override
  String get settingsPageAiTeamDescription => 'Mixture of Agents';

  @override
  String get settingsPageApproval => '审批与安全';

  @override
  String get settingsPageApprovalDescription => '工具审批政策';

  @override
  String get settingsPageNetworkProxy => '网络代理';

  @override
  String get settingsPageDataSection => '数据设置';

  @override
  String get settingsPageBackup => '数据备份';

  @override
  String get settingsPageChatStorage => '聊天记录存储';

  @override
  String get settingsPageAboutSection => '关于';

  @override
  String get settingsPageAbout => '关于';

  @override
  String get settingsPageBackButton => '返回';

  @override
  String get settingsPageWarningMessage => '部分服务未配置，某些功能可能不可用';

  @override
  String get settingsPageCalculating => '统计中…';

  @override
  String settingsPageFilesCount(int count, String size) {
    return '共 $count 个文件 · $size';
  }

  @override
  String get homePageCancel => '取消';

  @override
  String get homePageDelete => '删除';

  @override
  String get aboutPageVersion => '版本';

  @override
  String get aboutPageSystem => '系统';

  @override
  String get aboutPageAppDescription => '开源 AI 项目';

  @override
  String get aboutPageLicense => '许可协议';

  @override
  String get aboutPageOpenSourceLicenses => '开源软件许可';

  @override
  String get aboutPagePrivacyPolicy => '隐私政策';

  @override
  String get aboutPageEasterEggButton => '关闭';

  @override
  String get requestLogSettingTitle => '请求日志打印';

  @override
  String get requestLogSettingSubtitle => '开启后会将请求/响应详情写入 logs/logs.txt';

  @override
  String get flutterLogSettingTitle => '应用日志打印';

  @override
  String get flutterLogSettingSubtitle =>
      '开启后会将 Flutter 错误与 print 输出写入 logs/flutter_logs.txt';

  @override
  String get providersPageSiliconFlowName => '硅基流动';

  @override
  String get providersPageAliyunName => '阿里云千问';

  @override
  String get providersPageZhipuName => '智谱';

  @override
  String get providersPageByteDanceName => '火山引擎';

  @override
  String get providerDetailPageApiBaseUrlLabel => 'API Base URL';

  @override
  String get providerDetailPageRequestUrlLabel => '请求 URL';

  @override
  String get providerDetailPageAutoVersionLabel => '自动补齐版本';

  @override
  String get providerDetailPageAutoVersionAdded => '已补齐 API 版本';

  @override
  String get providerDetailPageTestFailureDetailsLabel => '服务器响应';

  @override
  String get providerDetailPageLocationLabel => '区域 Location';

  @override
  String get providerDetailPageProjectIdLabel => '项目 ID';

  @override
  String get providerDetailPageServiceAccountJsonLabel => '服务账号 JSON（粘贴或导入）';

  @override
  String get providerDetailPageImportJsonButton => '导入 JSON';

  @override
  String get providerDetailPageApiPathLabel => 'API 路径';

  @override
  String get providerDetailPageModelsTitle => '模型';

  @override
  String get providerDetailPageFilterHint => '输入模型名称筛选';

  @override
  String get providerDetailPageUseStreamingLabel => '使用流式';

  @override
  String get providerDetailPageBatchDetecting => '检测中...';

  @override
  String get providerDetailPageBatchDetectStart => '开始检测';

  @override
  String get providerDetailPageBatchDetectButton => '检测';

  @override
  String get providerDetailPageTestButton => '测试';

  @override
  String get providerDetailPageAddNewModelButton => '添加新模型';

  @override
  String get providerDetailPageApiKeyHint => '留空则使用上层默认';

  @override
  String get providerDetailPageManageKeysButton => '多Key管理';

  @override
  String get providerDetailPageDeleteProviderTitle => '删除供应商';

  @override
  String get providerDetailPageDeleteProviderContent => '确定要删除该供应商吗？此操作不可撤销。';

  @override
  String get providerDetailPageCancelButton => '取消';

  @override
  String get providerDetailPageDeleteButton => '删除';

  @override
  String get multiKeyPageKey => 'API Key';

  @override
  String get addProviderSheetAddButton => '添加';

  @override
  String get desktopAvatarMenuUseEmoji => '使用表情符号';

  @override
  String get desktopAvatarMenuChangeFromImage => '从图片更换…';

  @override
  String get desktopAvatarMenuReset => '重置头像';

  @override
  String get sideDrawerSearchHint => '搜索聊天记录';

  @override
  String get sideDrawerSearchAssistantsHint => '搜索项目';

  @override
  String get sideDrawerRenameHint => '输入新名称';

  @override
  String get sideDrawerCancel => '取消';

  @override
  String get sideDrawerOK => '确定';

  @override
  String get sideDrawerSave => '保存';

  @override
  String get sideDrawerNewProject => '新增项目';

  @override
  String get sideDrawerMenuSelect => '选择';

  @override
  String get sideDrawerMenuRename => '重命名';

  @override
  String get sideDrawerMenuPin => '置顶';

  @override
  String sideDrawerSelectionCount(int count) {
    return '已选 $count 个';
  }

  @override
  String sideDrawerSelectionDeleteConfirmContent(int count) {
    return '确定删除这 $count 个对话？此操作无法撤销。';
  }

  @override
  String sideDrawerSelectionDeleteSnackbar(int count) {
    return '已删除 $count 个对话';
  }

  @override
  String get sideDrawerMenuUnpin => '取消置顶';

  @override
  String get sideDrawerMenuRegenerateTitle => '重新生成标题';

  @override
  String get sideDrawerMenuExport => '导出';

  @override
  String get sideDrawerMenuMoveTo => '移动到';

  @override
  String get sideDrawerMenuDelete => '删除';

  @override
  String sideDrawerDeleteSnackbar(String title) {
    return '已删除“$title”';
  }

  @override
  String get sideDrawerGreetingMorning => '早上好 👋';

  @override
  String get sideDrawerGreetingNoon => '中午好 👋';

  @override
  String get sideDrawerGreetingAfternoon => '下午好 👋';

  @override
  String get sideDrawerGreetingEvening => '晚上好 👋';

  @override
  String get sideDrawerDateToday => '今天';

  @override
  String get sideDrawerDateYesterday => '昨天';

  @override
  String get sideDrawerDateShortPattern => 'M月d日';

  @override
  String get sideDrawerDateFullPattern => 'yyyy年M月d日';

  @override
  String get sideDrawerPinnedLabel => '置顶';

  @override
  String get sideDrawerChooseImage => '选择图片';

  @override
  String get sideDrawerChooseEmoji => '选择表情';

  @override
  String get sideDrawerEnterLink => '输入链接';

  @override
  String get sideDrawerReset => '重置';

  @override
  String get sideDrawerEmojiDialogTitle => '选择表情';

  @override
  String get sideDrawerEmojiDialogHint => '输入或粘贴任意表情';

  @override
  String get sideDrawerImageUrlDialogTitle => '输入图片链接';

  @override
  String get sideDrawerImageUrlDialogHint =>
      '例如: https://example.com/avatar.png';

  @override
  String get sideDrawerSetNicknameTitle => '设置昵称';

  @override
  String get sideDrawerNicknameLabel => '昵称';

  @override
  String get sideDrawerNicknameHint => '输入新的昵称';

  @override
  String get sideDrawerGalleryOpenError => '无法打开相册，试试输入图片链接';

  @override
  String get sideDrawerGeneralImageError => '发生错误，试试输入图片链接';

  @override
  String get sideDrawerLinkCopied => '已复制下载链接';

  @override
  String get sideDrawerUpdateActionDownload => '下载更新';

  @override
  String get sideDrawerUpdateActionInstall => '重启并安装';

  @override
  String get sideDrawerUpdateActionOpenGithub => '前往 GitHub 查看';

  @override
  String sideDrawerUpdateDownloading(int percent) {
    return '下载中… $percent%';
  }

  @override
  String get sideDrawerUpdateDownloadFailed => '下载失败，请重试。';

  @override
  String get sideDrawerUpdateInstallHint => '更新已下载，重启后安装。';

  @override
  String get aboutPageCheckUpdates => '检查更新';

  @override
  String get aboutPageUpToDate => '已是最新版本';

  @override
  String get aboutPageUpdateCheckFailed => '检查更新失败';

  @override
  String sideDrawerUpdateTitle(String version) {
    return '发现新版本：$version';
  }

  @override
  String sideDrawerUpdateTitleWithBuild(String version, int build) {
    return '发现新版本：$version ($build)';
  }

  @override
  String get assistantEditPageTitle => '项目';

  @override
  String get assistantEditPageNotFound => '项目不存在';

  @override
  String get assistantEditPageBasicTab => '基础设置';

  @override
  String get assistantEditPagePromptsTab => '提示词';

  @override
  String get assistantEditPageMemoryTab => '记忆';

  @override
  String get assistantEditPageMcpTab => 'MCP';

  @override
  String get assistantEditPageQuickPhraseTab => '快捷短语';

  @override
  String get assistantEditPageCustomTab => '自定义请求';

  @override
  String get assistantEditPageRegexTab => '正则表达式';

  @override
  String get assistantEditMemoryDialogTitle => '记忆';

  @override
  String get assistantEditMemoryDialogHint => '输入记忆内容';

  @override
  String get assistantEditEmojiDialogCancel => '取消';

  @override
  String get assistantEditEmojiDialogSave => '保存';

  @override
  String get assistantEditMemorySwitchTitle => '记忆';

  @override
  String get assistantEditRecentChatsSwitchTitle => '参考历史聊天记录';

  @override
  String get assistantEditManageMemoryTitle => '管理记忆';

  @override
  String get assistantEditAddMemoryButton => '添加记忆';

  @override
  String get assistantEditMemoryEmpty => '暂无记忆';

  @override
  String get assistantEditManageSummariesTitle => '管理摘要';

  @override
  String get assistantEditSummaryEmpty => '暂无摘要';

  @override
  String get assistantEditSummaryClearSnapshots => '清除历史参考快照';

  @override
  String assistantEditSummarySnapshotsCleared(int count) {
    return '已清除 $count 份历史参考快照，下一条消息将重新创建。';
  }

  @override
  String assistantEditSummaryGeneratedAt(String date) {
    return '更新于 $date';
  }

  @override
  String get assistantEditDeleteSummaryTitle => '清除摘要';

  @override
  String get assistantEditDeleteSummaryContent => '确定要清除此摘要吗？';

  @override
  String get assistantEditClearButton => '清除';

  @override
  String get assistantEditSummaryDialogTitle => '编辑摘要';

  @override
  String get assistantEditSummaryDialogHint => '输入摘要内容';

  @override
  String get assistantEditCustomHeadersTitle => '自定义 Header';

  @override
  String get assistantEditCustomHeadersAdd => '添加 Header';

  @override
  String get assistantEditCustomHeadersEmpty => '未添加 Header';

  @override
  String get assistantEditCustomBodyTitle => '自定义 Body';

  @override
  String get assistantEditCustomBodyAdd => '添加 Body';

  @override
  String get assistantEditCustomBodyEmpty => '未添加 Body 项';

  @override
  String get assistantEditHeaderNameLabel => 'Header 名称';

  @override
  String get assistantEditHeaderValueLabel => 'Header 值';

  @override
  String get assistantEditBodyKeyLabel => 'Body Key';

  @override
  String get assistantEditBodyValueLabel => 'Body 值 (JSON)';

  @override
  String get assistantEditAssistantNameLabel => '项目名称';

  @override
  String get assistantEditUseAssistantAvatarTitle => '使用项目头像';

  @override
  String get assistantEditChatModelTitle => '聊天模型';

  @override
  String get assistantEditChatModelSubtitle => '为该项目设置默认聊天模型（未设置时使用全局默认）';

  @override
  String get assistantEditModelUseGlobalDefault => '使用全局默认';

  @override
  String get assistantEditChatBackgroundTitle => '聊天背景';

  @override
  String get assistantEditChatBackgroundDescription => '设置项目聊天页面的背景图片';

  @override
  String get assistantEditChooseImageButton => '选择背景图片';

  @override
  String get assistantEditAvatarChooseImage => '选择图片';

  @override
  String get assistantEditAvatarChooseEmoji => '选择表情';

  @override
  String get assistantEditAvatarEnterLink => '输入链接';

  @override
  String get assistantEditAvatarReset => '重置';

  @override
  String get assistantEditImageUrlDialogTitle => '输入图片链接';

  @override
  String get assistantEditImageUrlDialogHint =>
      '例如: https://example.com/avatar.png';

  @override
  String get assistantTagsContextMenuEditAssistant => '编辑项目';

  @override
  String get assistantTagsClearTag => '清除标签';

  @override
  String get assistantTagsContextMenuManageTags => '管理标签';

  @override
  String get assistantTagsContextMenuDeleteAssistant => '删除项目';

  @override
  String get assistantSettingsDeleteDialogTitle => '删除项目';

  @override
  String get assistantSettingsDeleteDialogContent => '确定要删除该项目吗？此操作不可撤销。';

  @override
  String get assistantSettingsDeleteDialogCancel => '取消';

  @override
  String get assistantSettingsDeleteDialogConfirm => '删除';

  @override
  String get assistantSettingsAtLeastOneAssistantRequired => '至少需要保留一个项目';

  @override
  String get assistantSettingsCopySuccess => '已复制项目';

  @override
  String get assistantSettingsNoPromptPlaceholder => '暂无提示词';

  @override
  String get assistantSettingsAddSheetTitle => '项目名称';

  @override
  String get assistantSettingsAddSheetHint => '输入项目名称';

  @override
  String get assistantSettingsAddSheetCancel => '取消';

  @override
  String get assistantSettingsAddSheetSave => '保存';

  @override
  String get assistantSettingsDefaultTag => '默认';

  @override
  String get backupPageUsername => '用户名';

  @override
  String get androidBackgroundNotificationTitle => 'OmniChat 正在运行';

  @override
  String get androidBackgroundNotificationText => '后台保持聊天生成';

  @override
  String get chatServiceDefaultConversationTitle => '新对话';

  @override
  String get userProviderDefaultUserName => '用户';

  @override
  String get homePageDropToUpload => '将文件拖拽到此处上传';

  @override
  String get homePageDeleteMessage => '删除消息';

  @override
  String get homePageDeleteMessageConfirm => '确定要删除这条消息吗？此操作不可撤销。';

  @override
  String get desktopTrayRunGenerating => '生成中…';

  @override
  String get desktopTrayRunReady => '回复已完成';

  @override
  String get desktopTrayRunFailed => '生成失败';

  @override
  String get desktopTrayRunStopped => '生成已停止';

  @override
  String get backgroundRunNotificationReady => '助理已完成回复。';

  @override
  String get backgroundRunNotificationFailed => '生成失败。';

  @override
  String get assistantProviderDefaultAssistantName => '默认项目';

  @override
  String get assistantProviderSampleAssistantName => '默认项目';

  @override
  String get assistantProviderDeepResearchAssistantName => '深度研究';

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
    return '你是$model_name, 一个人工智能助手，乐意为用户提供准确，有益的帮助。现在时间是$cur_datetime，用户设备语言为$locale，时区为$timezone，用户正在使用$device_info，版本$system_version。如果用户没有明确说明，请使用用户设备语言进行回复。';
  }

  @override
  String get assistantSettingsCopySuffix => '副本';

  @override
  String get assistantProviderNewAssistantName => '新项目';

  @override
  String get searchSettingsSheetBuiltinSearchTitle => '模型内置搜索';

  @override
  String get reasoningBudgetSheetOff => '关闭';

  @override
  String get reasoningBudgetSheetAuto => '自动';

  @override
  String get reasoningBudgetSheetLight => '轻度推理';

  @override
  String get reasoningBudgetSheetMedium => '中度推理';

  @override
  String get reasoningBudgetSheetHeavy => '重度推理';

  @override
  String get reasoningBudgetSheetXhigh => '超高推理';

  @override
  String get reasoningBudgetSheetMax => '最大推理';

  @override
  String get reasoningBudgetSheetUseGlobal => '使用全局设置';

  @override
  String get instructionInjectionDefaultTitle => '深度研究';

  @override
  String get bottomToolsSheetCamera => '拍照';

  @override
  String get bottomToolsSheetPhotos => '照片';

  @override
  String get bottomToolsSheetUpload => '上传文件';

  @override
  String get instructionInjectionTitle => '指令注入';

  @override
  String get bottomToolsSheetOcr => 'OCR 文字识别';

  @override
  String get bottomToolsSheetIsolateContext => '隔离上下文';

  @override
  String get bottomToolsSheetRestoreContext => '解除隔离';

  @override
  String get compressContext => '压缩上下文';

  @override
  String get compressContextDesc => '将早期对话总结为可编辑、可撤销的检查点';

  @override
  String get bottomToolsSheetIsolateContextDesc =>
      '标记上下文分界点：之前的消息仍留在对话中，模型不再参考它们';

  @override
  String get bottomToolsSheetRestoreContextDesc => '解除分界点，让模型重新参考之前的消息';

  @override
  String get contextManagement => '上下文管理';

  @override
  String get contextUsageTitle => '上下文';

  @override
  String get compressingContext => '正在压缩上下文...';

  @override
  String get compressContextFailed => '压缩上下文失败';

  @override
  String get compressContextNoMessages => '没有可压缩的消息';

  @override
  String get compressContextNoConversation => '没有可压缩的会话';

  @override
  String get compressContextNoModel => '未配置压缩模型';

  @override
  String get compressContextEmptySummary => '压缩返回了空摘要';

  @override
  String get compressContextOptionsTitle => '压缩上下文';

  @override
  String get compressContextOptionsDesc => '选择发送给压缩模型的当前聊天范围。';

  @override
  String get compressContextKeepStart => '最开始';

  @override
  String get compressContextKeepRecent => '最近';

  @override
  String get compressContextUnlimited => '无限制';

  @override
  String get compressContextMaxCharsLabel => '字符数';

  @override
  String get compressContextInvalidLimit => '请输入大於 0 的字符数';

  @override
  String get compressContextStartButton => '开始压缩';

  @override
  String get compressContextKeepTurnsTitle => '保留最近轮数';

  @override
  String get compressContextAllTurns => '全部（0 轮）';

  @override
  String compressContextKeepTurnsOption(int turns) {
    return '$turns 轮';
  }

  @override
  String get compressContextCustomTurns => '自定义';

  @override
  String get compressContextCustomTurnsLabel => '轮数';

  @override
  String compressContextPreview(int turns, String tokens, int keep) {
    return '将压缩 $turns 轮（约 $tokens tokens），保留最近 $keep 轮';
  }

  @override
  String compressContextPreviewNoKeep(int turns, String tokens) {
    return '将压缩 $turns 轮（约 $tokens tokens），不保留原文';
  }

  @override
  String compressContextCapAdjusted(int turns) {
    return '保留区超过模型窗口 30%，已自动减少至 $turns 轮';
  }

  @override
  String get compressContextTemplateTitle => '摘要模板';

  @override
  String get compressContextTemplateGeneral => '通用';

  @override
  String get compressContextTemplateCodeAgent => '程序与 Agent';

  @override
  String get compressContextFocusLabel => '本次重点（选填）';

  @override
  String get compressContextFocusHint => '例如：保留 API 决策与失败原因';

  @override
  String get compressContextModelLabel => '摘要模型';

  @override
  String get compressContextModelFollow => '跟随当前对话模型（默认）';

  @override
  String get compressContextModelDifferent =>
      '与对话模型不同，无法命中前缀缓存；系统提示与工具记录将发送至此模型。';

  @override
  String get compressContextAdvanced => '高级选项';

  @override
  String get compressContextApplyToNewChat => '应用到新对话';

  @override
  String get compressContextApplyToNewChatDesc => '克隆摘要与保留轮次；原对话保持不变。';

  @override
  String get compressContextRecompressTitle => '重新压缩此检查点';

  @override
  String get compressContextRecompressDesc => '将重读原始消息，不沿用之前的摘要。';

  @override
  String get compressContextPendingTools => '压缩范围内仍有未完成的工具调用，请先完成或取消。';

  @override
  String get compressContextRangeChanged => '压缩范围内的对话已变更，请重试。';

  @override
  String get compressContextGenerating => '生成中无法压缩上下文。';

  @override
  String get compressContextAiTeam => 'AI 团队运行中无法压缩上下文。';

  @override
  String get compressContextAlreadyRunning => '此对话已有压缩任务进行中。';

  @override
  String get compressContextNoRange => '没有可压缩的轮次。';

  @override
  String get compressJobPreparing => '准备中…';

  @override
  String get compressJobRequesting => '压缩中…';

  @override
  String get compressJobRetrying => '重试中…';

  @override
  String get compressJobValidating => '检查摘要…';

  @override
  String get compressJobApplying => '应用中…';

  @override
  String get compressJobCancelled => '已取消';

  @override
  String get compressJobBanner => '正在压缩上下文';

  @override
  String get compressJobCancel => '取消';

  @override
  String get compressContextSuccess => '上下文已压缩';

  @override
  String get compressContextWarningLarge => '摘要接近原始长度，但仍已应用。';

  @override
  String get compressContextApplyFailed => '无法应用压缩';

  @override
  String get checkpointCardTitle => '上下文检查点';

  @override
  String checkpointCardTokens(String before, String after) {
    return '$before → $after tokens';
  }

  @override
  String get checkpointCardEdited => '已编辑';

  @override
  String get checkpointCardSourceChanged => '来源内容已变更';

  @override
  String get checkpointCardSourceDeleted => '来源消息已删除';

  @override
  String get checkpointCardCoveredByIsolation => '已被隔离覆盖';

  @override
  String get checkpointCardSummarySmall => '压缩幅度偏小';

  @override
  String get checkpointCardEdit => '编辑摘要';

  @override
  String get checkpointCardRestoreOriginal => '还原原始摘要';

  @override
  String get checkpointCardRecompress => '重压';

  @override
  String get checkpointCardRevoke => '撤销';

  @override
  String get checkpointCardRestore => '恢复';

  @override
  String get checkpointCardDelete => '永久删除';

  @override
  String get checkpointCardRevoked => '已撤销的上下文检查点';

  @override
  String get checkpointCardDeleteConfirmTitle => '删除检查点？';

  @override
  String get checkpointCardDeleteConfirmBody => '将永久移除此检查点；原始消息不受影响。';

  @override
  String get contextManagementCheckpointsTitle => '上下文检查点';

  @override
  String get contextManagementNoCheckpoints => '尚无手动压缩检查点';

  @override
  String get contextManagementRefreshRecentChats => '刷新历史参考';

  @override
  String get contextManagementRefreshRecentChatsDesc =>
      '下一条消息将重新创建此对话冻结的历史参考目录';

  @override
  String get contextManagementRefreshRecentChatsDone =>
      '已清除历史参考快照，将在下一条消息重新创建。';

  @override
  String get contextManagementSuggestCompress => '上下文再次接近上限，建议执行压缩。';

  @override
  String get settingsCompressThinkingTitle => '是否开启思考';

  @override
  String get settingsAnswerReviewThinkingTitle => '是否开启思考';

  @override
  String get settingsCompressCustomTemplateTitle => '自定义压缩模板';

  @override
  String get settingsCompressCustomTemplateDesc =>
      '以当前选用的内置模板为起点；若已有自定义模板则显示原内容。保留内置内容保存时仍会使用内置模板。支持 source_material、locale、focus 与 target_tokens 变量。';

  @override
  String get instructionInjectionEditTitle => '编辑指令注入';

  @override
  String get instructionInjectionNameLabel => '名称';

  @override
  String get instructionInjectionPromptLabel => '提示词';

  @override
  String get quickPhraseCancelButton => '取消';

  @override
  String get quickPhraseSaveButton => '保存';

  @override
  String get searchServicesPageConfiguredStatus => '已配置';

  @override
  String get searchServicesPageApiKeyRequiredStatus => '需要 API Key';

  @override
  String get searchServicesPageNoKeyRequiredStatus => '无需 API 密钥';

  @override
  String get searchServicesPageUrlRequiredStatus => '需要 URL';

  @override
  String get searchSettingsSheetTitle => '搜索设置';

  @override
  String get searchSettingsSheetWebSearchTitle => '网络搜索';

  @override
  String get searchSettingsSheetOpenSearchServicesTooltip => '打开搜索服务设置';

  @override
  String get searchSettingsSheetNoServicesMessage => '暂无可用服务，请先在\"搜索服务\"中添加';

  @override
  String get modelSelectSheetSearchHint => '搜索模型或服务商';

  @override
  String get modelSelectSheetFavoritesSection => '收藏';

  @override
  String get modelSelectSheetFavoriteTooltip => '收藏';

  @override
  String get modelSelectSheetChatType => '聊天';

  @override
  String get modelSelectSheetEmbeddingType => '嵌入';

  @override
  String get mcpPageErrorDialogTitle => '连接错误';

  @override
  String get mcpPageErrorNoDetails => '未提供错误详情';

  @override
  String get mcpPageClose => '关闭';

  @override
  String get mcpPageReconnect => '重新连接';

  @override
  String get mcpPageBackTooltip => '返回';

  @override
  String get mcpTimeoutSettingsTooltip => '设置工具调用超时';

  @override
  String get mcpJsonEditButtonTooltip => '编辑 JSON';

  @override
  String get mcpPageAddMcpTooltip => '添加 MCP';

  @override
  String get mcpPageNoServers => '暂无 MCP 服务器';

  @override
  String get mcpPageStatusConnected => '已连接';

  @override
  String get mcpPageStatusConnecting => '连接中…';

  @override
  String get mcpPageStatusDisconnected => '未连接';

  @override
  String get mcpTransportTagInmemory => '内置';

  @override
  String mcpPageToolsCount(int enabled, int total) {
    return '工具: $enabled/$total';
  }

  @override
  String get mcpPageStatusDisabled => '已禁用';

  @override
  String get mcpPageConnectionFailed => '连接失败';

  @override
  String get mcpPageDetails => '详情';

  @override
  String get mcpPageDelete => '删除';

  @override
  String get mcpPageConfirmDeleteTitle => '确认删除';

  @override
  String get mcpPageConfirmDeleteContent => '删除后可通过撤销恢复。是否删除？';

  @override
  String get mcpPageCancel => '取消';

  @override
  String get mcpPageServerDeleted => '已删除服务器';

  @override
  String get mcpPageUndo => '撤销';

  @override
  String get providersPageTitle => '供应商';

  @override
  String get searchServicesPageDone => '完成';

  @override
  String get providersPageMultiSelectTooltip => '多选';

  @override
  String get providersPageImportTooltip => '导入';

  @override
  String get providersPageAddTooltip => '新增';

  @override
  String get providersPageProviderAddedSnackbar => '已添加供应商';

  @override
  String get providersPageDeleteSelectedConfirmContent =>
      '确定要删除选中的供应商吗？该操作不可撤销。';

  @override
  String get providersPageDeleteSelectedSnackbar => '已删除选中的供应商';

  @override
  String get providersPageEnabledStatus => '启用';

  @override
  String get providersPageDisabledStatus => '禁用';

  @override
  String get providersPageDeleteAction => '删除';

  @override
  String get providersPageExportAction => '导出';

  @override
  String providersPageExportSelectedTitle(int count) {
    return '导出 $count 个供应商';
  }

  @override
  String get providersPageExportCopyButton => '复制';

  @override
  String get providersPageExportCopiedSnackbar => '已复制导出代码';

  @override
  String get providersPageExportShareButton => '分享';

  @override
  String get addonsMcpServersTitle => 'MCP 服务器';

  @override
  String get addonsBuiltInToolsTitle => '内置工具';

  @override
  String get addonsAdvancedFeaturesTitle => '高级功能';

  @override
  String get assistantEditMcpNoServersMessage => '暂无已启动的 MCP 服务器';

  @override
  String assistantEditMcpToolsCountTag(String enabled, String total) {
    return '工具: $enabled/$total';
  }

  @override
  String get quickPhraseBackTooltip => '返回';

  @override
  String get quickPhraseGlobalTitle => '快捷短语';

  @override
  String get quickPhraseAssistantTitle => '项目快捷短语';

  @override
  String get quickPhraseAddTooltip => '添加快捷短语';

  @override
  String get quickPhraseEmptyMessage => '暂无快捷短语';

  @override
  String get quickPhraseDeleteButton => '删除';

  @override
  String get quickPhraseAddTitle => '添加快捷短语';

  @override
  String get quickPhraseEditTitle => '编辑快捷短语';

  @override
  String get quickPhraseTitleLabel => '标题';

  @override
  String get quickPhraseContentLabel => '内容';

  @override
  String get chatInputBarHint => '输入消息与AI聊天';

  @override
  String get chatInputBarInsertNewline => '换行';

  @override
  String get chatInputBarSelectModelTooltip => '选择模型';

  @override
  String get chatInputBarOnlineSearchTooltip => '联网搜索';

  @override
  String get chatInputBarReasoningStrengthTooltip => '思维链强度';

  @override
  String get chatInputBarAddonsTooltip => '扩展功能';

  @override
  String get chatInputBarQuickPhraseTooltip => '快捷短语';

  @override
  String get miniMapTooltip => '迷你地图';

  @override
  String get chatInputBarOcrTooltip => 'OCR 文字识别';

  @override
  String get chatInputButtonOrderTitle => '输入栏按钮';

  @override
  String get chatInputButtonOrderHint => '拖拽调整顺序，开关控制显示';

  @override
  String get chatInputButtonOrderReset => '重置默认';

  @override
  String get chatInputButtonOrderCustomize => '自定义';

  @override
  String get chatInputButtonOrderHiddenCount => '个已隐藏';

  @override
  String get chatInputBarMoreTooltip => '更多';

  @override
  String get chatInputBarDictationTooltip => '语音听写';

  @override
  String get chatInputBarStopDictationTooltip => '停止听写';

  @override
  String get chatInputBarPauseDictationTooltip => '暂停听写';

  @override
  String get chatInputBarResumeDictationTooltip => '继续听写';

  @override
  String get miniMapTitle => '迷你地图';

  @override
  String get instructionInjectionSheetSubtitle => '为当前对话选择并应用一条指令提示词';

  @override
  String get instructionInjectionEmptyMessage => '暂无指令注入卡片';

  @override
  String get bottomToolsSheetPrompt => '提示词';

  @override
  String get bottomToolsSheetPromptHint => '输入要注入的提示词内容';

  @override
  String get bottomToolsSheetSave => '保存';

  @override
  String get homePageDone => '完成';

  @override
  String get homePageIsolateContext => '隔离上下文';

  @override
  String get generationInterrupted => '生成已中断';

  @override
  String streamRetryInProgress(Object attempt, Object max) {
    return '网络问题，正在重试 $attempt/$max…';
  }

  @override
  String streamRetrySilentInProgress(Object attempt, Object max) {
    return '连线中断，正在重试 $attempt/$max…';
  }

  @override
  String streamInterruptedNote(Object retries) {
    return '因连线问题中断，已重试 $retries 次仍失败';
  }

  @override
  String get apiRequestTooLarge => '请求内容过大，请移除部分图片或缩短消息。';

  @override
  String get homePagePleaseSelectModel => '请先选择模型';

  @override
  String get homePageTranslating => '翻译中...';

  @override
  String get homePagePleaseSetupTranslateModel => '请先设置翻译模型';

  @override
  String homePageTranslateFailed(String error) {
    return '翻译失败: $error';
  }

  @override
  String get desktopTtsPleaseAddProvider => '请先在设置中添加语音服务商';

  @override
  String get homePageSelectMessagesToShare => '请选择要分享的消息';

  @override
  String get titleForLocale => '新对话';

  @override
  String get homePageDefaultAssistant => '默认项目';

  @override
  String get liveApiConfigTitle => 'Live API 设置';

  @override
  String get liveApiBaseUrl => 'API 服务器地址';

  @override
  String get liveApiKey => 'API 密钥';

  @override
  String get liveApiModel => '模型名称';

  @override
  String get liveApiVoice => '语音音色';

  @override
  String get liveApiNotConfigured => '请先完成 Live API 设置';

  @override
  String get liveApiKeyStorageNote =>
      '密钥仅存储在本机设备上。正式环境建议改用 Ephemeral token 或后端代理。';

  @override
  String get liveApiModelSelectTitle => '选择 Live API 模型';

  @override
  String get liveApiModelRefresh => '刷新';

  @override
  String get liveApiModelFetchRetry => '重试';

  @override
  String get liveApiModelFetchError => '无法获取模型列表。请检查 API Key 与网络后再试。';

  @override
  String get liveApiModelFetchEmpty => '此账号没有可用的 Live API 模型。';

  @override
  String get liveApiModelManualInput => '手动输入模型名称…';

  @override
  String get liveApiCallNotConfiguredHint => '通话前请先到「语音服务」完成 Live API 设置。';

  @override
  String get liveCallTitle => '实时语音通话';

  @override
  String get liveCallConnecting => '连接中…';

  @override
  String get liveCallActive => '通话中';

  @override
  String get liveCallMuted => '已静音';

  @override
  String get liveCallError => '通话错误';

  @override
  String get liveCallRetry => '重试';

  @override
  String get liveCallReconnecting => '重新连接中…';

  @override
  String get liveCallToolRunning => '正在呼叫工具…';

  @override
  String get liveCallBackground => '已进入后台';

  @override
  String get voiceCallModeStandard => '标准语音模式';

  @override
  String get voiceCallModeLiveApi => 'Live API 模式';

  @override
  String get voiceCallSwitchedToStandard => '已切换为标准语音模式';

  @override
  String get voiceCallSwitchedToLiveApi => '已切换为 Live API 模式';

  @override
  String get voiceChatButtonTooltip => '语音聊天';

  @override
  String get voiceChatErrorInitFailed => '语音识别初始化失败';

  @override
  String voiceChatError(String error) {
    return '错误：$error';
  }

  @override
  String get voiceChatProcessing => '处理中...';

  @override
  String voiceChatErrorApi(String error) {
    return 'API错误：$error';
  }

  @override
  String voiceChatErrorProcessingResponse(String error) {
    return '处理响应时出错：$error';
  }

  @override
  String voiceChatErrorTts(String error) {
    return 'TTS错误：$error';
  }

  @override
  String get voiceChatErrorNoModel => '请先选择一个模型';

  @override
  String get voiceChatErrorNoConversation => '未找到对话';

  @override
  String get voiceChatErrorNoActiveConversation => '没有活动的对话';

  @override
  String get voiceChatTitle => '语音聊天';

  @override
  String get voiceChatPermissionRequired => '需要麦克风权限';

  @override
  String get voiceChatPermissionSubtitle => '此应用需要麦克风权限才能进行语音聊天。请在设置中授予权限。';

  @override
  String get voiceChatPermissionButton => '授予权限';

  @override
  String get voiceChatPermissionOpenSettings => '打开系统设置';

  @override
  String get voiceChatPermissionDeniedSubtitle => '麦克风权限已被永久拒绝。请前往系统设置开启权限。';

  @override
  String get voiceChatListening => '正在聆听';

  @override
  String get voiceChatThinking => '正在思考';

  @override
  String get voiceChatTalking => '正在说话';

  @override
  String get voiceChatPaused => '已暂停';

  @override
  String get defaultModelPagePromptLabel => '提示词';

  @override
  String get defaultModelPageOcrPromptHint => '输入用于 OCR 识别的提示词模板';

  @override
  String get defaultModelPageResetDefault => '重置为默认';

  @override
  String get defaultModelPageSave => '保存';

  @override
  String get searchServicesPageBackTooltip => '返回';

  @override
  String get searchServicesPageTitle => '搜索服务';

  @override
  String get searchServicesPageAddProvider => '添加提供商';

  @override
  String get searchServicesPageSearchProviders => '搜索提供商';

  @override
  String get searchServicesPageDispatchModeTitle => '调度模式';

  @override
  String get searchDispatchModeFallback => '备援';

  @override
  String get searchDispatchModeFallbackSubtitle =>
      '按顺序尝试选中的服务，主要服务失败时自动切换到下一家。';

  @override
  String get searchDispatchModeRoundRobin => '轮询';

  @override
  String get searchDispatchModeRoundRobinSubtitle => '每次搜索轮流从不同的服务开始，分散请求。';

  @override
  String get searchServicesPageGeneralOptions => '通用选项';

  @override
  String get searchServicesPageAutoTestTitle => '启动时自动测试连接';

  @override
  String get searchServicesPageMaxResults => '最大结果数';

  @override
  String get searchServicesPageTimeoutSeconds => '超时时间（秒）';

  @override
  String get searchServicesPageTestingStatus => '测试中…';

  @override
  String get searchServicesPageConnectedStatus => '已连接';

  @override
  String get searchServicesPageFailedStatus => '连接失败';

  @override
  String get searchServicesPageNotTestedStatus => '未测试';

  @override
  String get searchServicesPageTestConnectionTooltip => '测试连接';

  @override
  String get searchServicesAddDialogTitle => '添加搜索服务';

  @override
  String get searchServiceNameBingLocal => 'Bing（Local）';

  @override
  String get searchServiceNameDuckDuckGo => 'DuckDuckGo';

  @override
  String get searchServiceNameTavily => 'Tavily';

  @override
  String get searchServiceNameExa => 'Exa';

  @override
  String get searchServiceNameZhipu => '智谱';

  @override
  String get searchServiceNameSearXNG => 'SearXNG';

  @override
  String get searchServiceNameLinkUp => 'LinkUp';

  @override
  String get searchServiceNameBrave => 'Brave';

  @override
  String get searchServiceNameMetaso => '秘塔';

  @override
  String get searchServiceNameJina => 'Jina';

  @override
  String get searchServiceNameOllama => 'Ollama';

  @override
  String get searchServiceNamePerplexity => 'Perplexity';

  @override
  String get searchServiceNameBocha => '博查';

  @override
  String get searchServiceNameTinyfish => 'Tinyfish';

  @override
  String get searchServiceNameDoubao => '豆包';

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
  String get searchServicesAddDialogAdd => '添加';

  @override
  String get searchServicesAddDialogRegionOptional => '地区（可选，默认 us-en）';

  @override
  String get searchServicesAddDialogApiKeyRequired => 'API Key 必填';

  @override
  String get searchServicesFieldCustomUrlOptional => '自定义 URL（可选）';

  @override
  String get searchServicesDialogApiKey => 'API Key';

  @override
  String get searchServicesDialogModel => '模型';

  @override
  String get searchServicesDialogSystemPrompt => '系统提示词';

  @override
  String get searchServicesAddDialogApiKeyOptional => 'API Key（可选）';

  @override
  String get searchServicesAddDialogApiKeyOptionalHint => '可选 - 提高速率限制';

  @override
  String get searchServicesAddDialogNoKeyRequiredHint => '无需 API 密钥，开箱即用。';

  @override
  String get searchServicesAddDialogToolOptional => 'Tool（可选）';

  @override
  String get searchServicesAddDialogEmailOptional => 'Email（可选）';

  @override
  String get searchServicesAddDialogInstanceUrl => '实例 URL';

  @override
  String get searchServicesAddDialogUrlRequired => 'URL 必填';

  @override
  String get searchServicesAddDialogEnginesOptional => '搜索引擎（可选）';

  @override
  String get searchServicesAddDialogLanguageOptional => '语言（可选）';

  @override
  String get searchServicesAddDialogUsernameOptional => '用户名（可选）';

  @override
  String get searchServicesAddDialogPasswordOptional => '密码（可选）';

  @override
  String get searchServicesEditDialogSave => '保存';

  @override
  String get searchServicesEditDialogBingLocalNoConfig => 'Bing 本地搜索不需要配置。';

  @override
  String get searchServicesEditDialogRegionOptional => '地区（可选，默认 us-en）';

  @override
  String get searchServicesEditDialogApiKeyRequired => 'API Key 必填';

  @override
  String get searchServicesEditDialogApiKeyOptional => 'API Key（可选）';

  @override
  String get searchServicesEditDialogApiKeyOptionalHint => '可选 - 提高速率限制';

  @override
  String get searchServicesEditDialogToolOptional => 'Tool（可选）';

  @override
  String get searchServicesEditDialogEmailOptional => 'Email（可选）';

  @override
  String get searchServicesEditDialogNoConfigRequired => '无需配置。';

  @override
  String get searchServicesEditDialogInstanceUrl => '实例 URL';

  @override
  String get searchServicesEditDialogUrlRequired => 'URL 必填';

  @override
  String get searchServicesEditDialogEnginesOptional => '搜索引擎（可选）';

  @override
  String get searchServicesEditDialogLanguageOptional => '语言（可选）';

  @override
  String get searchServicesEditDialogUsernameOptional => '用户名（可选）';

  @override
  String get searchServicesEditDialogPasswordOptional => '密码（可选）';

  @override
  String get modelDetailSheetCancelButton => '取消';

  @override
  String get modelDetailSheetAddModel => '添加模型';

  @override
  String get modelDetailSheetEditModel => '编辑模型';

  @override
  String get modelDetailSheetBasicTab => '基本设置';

  @override
  String get modelDetailSheetAdvancedTab => '高级设置';

  @override
  String get modelDetailSheetBuiltinToolsTab => '内置工具';

  @override
  String get modelDetailSheetModelIdLabel => '模型 ID';

  @override
  String get modelDetailSheetModelIdHint => '必填，建议小写字母、数字、连字符';

  @override
  String get shareProviderSheetCopyButton => '复制';

  @override
  String get shareProviderSheetCopiedMessage => '已复制';

  @override
  String get modelDetailSheetModelNameLabel => '模型名称';

  @override
  String get modelDetailSheetModelTypeLabel => '模型类型';

  @override
  String get modelDetailSheetInputModesLabel => '输入模式';

  @override
  String get modelDetailSheetTextMode => '文本';

  @override
  String get modelDetailSheetImageMode => '图片';

  @override
  String get modelDetailSheetAudioMode => '音频';

  @override
  String get modelDetailSheetVideoMode => '视频';

  @override
  String get modelDetailSheetPdfMode => 'PDF';

  @override
  String get modelDetailSheetNativeInputLabel => '原生附件';

  @override
  String get modelDetailSheetNativePdfTool => '原生 PDF 覆盖';

  @override
  String get modelDetailSheetNativePdfToolDescription =>
      '覆盖 host gate，强制使用原生 PDF 文档区块。关闭时仍会自动改用文字提取。';

  @override
  String get modelDetailSheetNativeAudioTool => '原生音频覆盖';

  @override
  String get modelDetailSheetNativeAudioToolDescription =>
      '覆盖 host gate，强制使用原生音频区块。需要模型具备音频输入能力，且提供商接受该格式。';

  @override
  String get modelDetailSheetNativeVideoTool => '原生视频覆盖';

  @override
  String get modelDetailSheetNativeVideoToolDescription =>
      '覆盖 host gate，强制使用原生视频区块。需要模型具备视频输入能力，且提供商接受该格式。';

  @override
  String get modelDetailSheetNativeAdvancedDescription =>
      '音频、视频与 PDF 默认跟随提供商 host gate；只有需要强制开启或关闭时才调整。PDF 关闭后仍会自动改用文字提取。';

  @override
  String get modelDetailSheetOutputModesLabel => '输出模式';

  @override
  String get modelDetailSheetAbilitiesLabel => '能力';

  @override
  String get modelDetailSheetTokenLimitsLabel => 'Token 上限';

  @override
  String get modelDetailSheetContextWindowLabel => '上下文窗口';

  @override
  String get modelDetailSheetMaxOutputLabel => '最大输出';

  @override
  String get modelDetailSheetTokenLimitsAuto => '自动';

  @override
  String get modelDetailSheetSourceDefault => '默认';

  @override
  String get modelDetailSheetSourceCustom => '自定义';

  @override
  String get modelDetailSheetToolsAbility => '工具';

  @override
  String get modelDetailSheetReasoningAbility => '推理';

  @override
  String get modelDetailSheetCustomHeadersTitle => '自定义 Headers';

  @override
  String get modelDetailSheetAddHeader => '添加 Header';

  @override
  String get modelDetailSheetCustomBodyTitle => '自定义 Body';

  @override
  String get modelDetailSheetAddBody => '添加 Body';

  @override
  String get modelDetailSheetBuiltinToolsDescription => '内置工具仅支持官方 API。';

  @override
  String get modelDetailSheetGeminiCodeExecutionMutuallyExclusiveHint =>
      '代码执行无法与搜索/URL 上下文/MCP 工具共存。';

  @override
  String get modelDetailSheetUrlContextTool => 'URL 上下文';

  @override
  String get modelDetailSheetUrlContextToolDescription => '启用 URL 内容处理';

  @override
  String get modelDetailSheetCodeExecutionTool => '代码执行';

  @override
  String get modelDetailSheetCodeExecutionToolDescription => '启用代码执行工具';

  @override
  String get modelDetailSheetYoutubeTool => 'YouTube';

  @override
  String get modelDetailSheetYoutubeToolDescription =>
      '启用 YouTube 链接读取（自动识别提示词中的链接）';

  @override
  String get modelDetailSheetOpenaiBuiltinToolsResponsesOnlyHint =>
      '需要启用 OpenAI Responses API。';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterTool => '代码解释器';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterToolDescription =>
      '启用代码解释器工具（容器自动，内存上限 4g）';

  @override
  String get modelDetailSheetOpenaiImageGenerationTool => '图像生成';

  @override
  String get modelDetailSheetOpenaiImageGenerationToolDescription => '启用图像生成工具';

  @override
  String get modelDetailSheetUseImagesApiTool => '使用 Images API';

  @override
  String get modelDetailSheetUseImagesApiToolDescription =>
      '改走 /images/generations 与 /images/edits 端点而非聊天补全（dall-e、gpt-image、FLUX 等）';

  @override
  String get modelDetailSheetUseAspectRatioParamTool => '使用 aspect_ratio 参数';

  @override
  String get modelDetailSheetUseAspectRatioParamToolDescription =>
      '对原生支持 aspect_ratio 的供应商（如 Nano Banana 2）直接传所选比例字符串，而不是转换为 size';

  @override
  String get modelDetailSheetBuiltinToolsUnsupportedHint => '当前供应商不支持这些内置工具。';

  @override
  String get modelDetailSheetAddButton => '添加';

  @override
  String get modelDetailSheetConfirmButton => '确认';

  @override
  String get modelDetailSheetInvalidIdError => '请输入有效的模型 ID（不少于2个字符）';

  @override
  String get modelDetailSheetHeaderKeyHint => 'Header Key';

  @override
  String get modelDetailSheetHeaderValueHint => 'Header Value';

  @override
  String get modelDetailSheetBodyKeyHint => 'Body Key';

  @override
  String get modelDetailSheetBodyJsonHint => 'Body JSON';

  @override
  String get providerDetailPageShareTooltip => '分享';

  @override
  String get providerDetailPageDeleteProviderTooltip => '删除供应商';

  @override
  String get providerDetailPageProviderDeletedSnackbar => '已删除供应商';

  @override
  String get providerDetailPageConfigTab => '配置';

  @override
  String get providerDetailPageModelsTab => '模型';

  @override
  String get providerDetailPageNetworkTab => '网络代理';

  @override
  String get providerDetailPageEnabledTitle => '是否启用';

  @override
  String get providerDetailPageManageSectionTitle => '管理';

  @override
  String get providerDetailPageNameLabel => '名称';

  @override
  String get providerDetailPageHideTooltip => '隐藏';

  @override
  String get providerDetailPageShowTooltip => '显示';

  @override
  String get providerDetailPageProviderRemovedMessage => '供应商已删除';

  @override
  String get providerDetailPageNoModelsTitle => '暂无模型';

  @override
  String get providerDetailPageNoModelsSubtitle => '点击下方按钮添加模型';

  @override
  String get providerDetailPageDeleteModelButton => '删除';

  @override
  String get providerDetailPageConfirmDeleteTitle => '确认删除';

  @override
  String get providerDetailPageConfirmDeleteContent => '删除后可通过撤销恢复。是否删除？';

  @override
  String get providerDetailPageModelDeletedSnackbar => '已删除模型';

  @override
  String get providerDetailPageUndoButton => '撤销';

  @override
  String get providerDetailPageFetchModelsButton => '获取';

  @override
  String get providerDetailPageEnableProxyTitle => '是否启用代理';

  @override
  String get providerDetailPageHostLabel => '主机地址';

  @override
  String get providerDetailPagePortLabel => '端口';

  @override
  String get providerDetailPageUsernameOptionalLabel => '用户名（可选）';

  @override
  String get providerDetailPagePasswordOptionalLabel => '密码（可选）';

  @override
  String get providerDetailPageEmbeddingsGroupTitle => '嵌入';

  @override
  String get providerDetailPageOtherModelsGroupTitle => '其他模型';

  @override
  String get mcpAssistantSheetClearAll => '全不选';

  @override
  String get mcpAssistantSheetSelectAll => '全选';

  @override
  String get modelFetchInvertTooltip => '反选';

  @override
  String get providerDetailPageRemoveGroupTooltip => '移除本组';

  @override
  String get providerDetailPageAddGroupTooltip => '添加本组';

  @override
  String get providerDetailPageDeleteText => '删除';

  @override
  String get providerDetailPageDetectSuccess => '检测成功';

  @override
  String get providerDetailPageDetectFailed => '检测失败';

  @override
  String get providerDetailPageEditTooltip => '编辑';

  @override
  String get providerDetailPageTestConnectionTitle => '测试连接';

  @override
  String get providerDetailPageTestSuccessMessage => '测试成功';

  @override
  String get providerDetailPageSelectModelButton => '选择模型';

  @override
  String get providerDetailPageChangeButton => '更换';

  @override
  String get providerDetailPageTestingMessage => '正在测试…';

  @override
  String get mcpServerEditSheetEnabledLabel => '是否启用';

  @override
  String get mcpServerEditSheetNameLabel => '名称';

  @override
  String get mcpServerEditSheetTransportLabel => '传输类型';

  @override
  String get mcpServerEditSheetSseRetryHint => '如果SSE连接失败，请多试几次';

  @override
  String get mcpServerEditSheetUrlLabel => '服务器地址';

  @override
  String get mcpServerEditSheetCustomHeadersTitle => '自定义请求头';

  @override
  String get mcpServerEditSheetHeaderNameLabel => '请求头名称';

  @override
  String get mcpServerEditSheetHeaderNameHint => '如 Authorization';

  @override
  String get mcpServerEditSheetHeaderValueLabel => '请求头值';

  @override
  String get mcpServerEditSheetHeaderValueHint => '如 Bearer xxxxxx';

  @override
  String get mcpServerEditSheetRemoveHeaderTooltip => '删除';

  @override
  String get mcpServerEditSheetAddHeader => '添加请求头';

  @override
  String get mcpServerEditSheetUrlRequired => '请输入服务器地址';

  @override
  String get mcpServerEditSheetTitleEdit => '编辑 MCP';

  @override
  String get mcpServerEditSheetTitleAdd => '添加 MCP';

  @override
  String get mcpServerEditSheetSyncToolsTooltip => '同步工具';

  @override
  String get mcpServerEditSheetTabBasic => '基础设置';

  @override
  String get mcpServerEditSheetTabTools => '工具';

  @override
  String get mcpServerEditSheetNoToolsHint => '暂无工具，点击上方同步';

  @override
  String get mcpAcademicSettingsTitle => '学术搜索 API 密钥';

  @override
  String get mcpServerEditSheetSave => '保存';

  @override
  String get mcpJsonEditParseFailed => 'JSON 解析失败';

  @override
  String get mcpJsonEditSavedApplied => '已保存并应用';

  @override
  String get mcpJsonEditTitle => '编辑json';

  @override
  String get mcpTimeoutInvalid => '请输入大于 0 的秒数';

  @override
  String get mcpTimeoutDialogTitle => '工具调用超时';

  @override
  String get mcpTimeoutSecondsLabel => '工具调用超时（秒）';

  @override
  String get importProviderSheetTitle => '导入供应商';

  @override
  String get importProviderSheetScanQrTooltip => '扫码导入';

  @override
  String importProviderSheetImportSuccessMessage(int count) {
    return '已导入$count个供应商';
  }

  @override
  String importProviderSheetImportFailedMessage(String error) {
    return '导入失败: $error';
  }

  @override
  String get importProviderSheetFromGalleryTooltip => '从相册导入';

  @override
  String get importProviderSheetDescription =>
      '粘贴分享字符串（可多行，每行一个）或 ChatBox JSON';

  @override
  String get importProviderSheetImportButton => '导入';

  @override
  String get addProviderSheetEnabledLabel => '是否启用';

  @override
  String get addProviderSheetNameLabel => '名称';

  @override
  String get addProviderSheetApiPathLabel => 'API 路径';

  @override
  String get addProviderSheetVertexAiLocationLabel => '位置';

  @override
  String get addProviderSheetVertexAiProjectIdLabel => '项目ID';

  @override
  String get addProviderSheetVertexAiServiceAccountJsonLabel =>
      '服务账号 JSON（粘贴或导入）';

  @override
  String get addProviderSheetImportJsonButton => '导入 JSON';

  @override
  String get addProviderSheetTitle => '添加供应商';

  @override
  String get shareProviderSheetTitle => '分享供应商配置';

  @override
  String get shareProviderSheetDescription => '复制下面的分享字符串，或使用二维码分享。';

  @override
  String get chatMessageWidgetCopiedToClipboard => '已复制到剪贴板';

  @override
  String get messageMoreSheetEdit => '编辑';

  @override
  String get messageMoreSheetDelete => '删除';

  @override
  String unsupportedAttachmentStripped(int count) {
    return '此模型或提供商无法接收音频，$count 个音频附件不会发送。';
  }

  @override
  String attachmentSkippedNotice(String fileName, String reason) {
    return '附件「$fileName」未发送：$reason';
  }

  @override
  String get attachmentErrorTooLarge => '文件超过 10 MB 原生上限';

  @override
  String get attachmentErrorUnavailable => '文件不存在或无法读取';

  @override
  String get attachmentErrorUnsupportedFormat => '不支持的音频格式';

  @override
  String get attachmentErrorUnsupportedProvider => '此提供商不支持原生输入';

  @override
  String get attachmentOmittedPlaceholder => '（附件未发送）';

  @override
  String get attachmentNotSupportedByModel => '当前模型或提供商无法接收音频附件。';

  @override
  String get attachmentAudioLabel => '音频';

  @override
  String get attachmentVideoNotSupportedByModel => '当前模型或提供商不支持视频附件。';

  @override
  String get unsupportedVideoInputBlocked =>
      '当前模型或提供商无法接收视频附件。请移除视频，或切换到支持视频输入的模型。';

  @override
  String get attachmentErrorVideoTooLarge => '视频超过 512 MB 托管上限';

  @override
  String get attachmentErrorInlineMediaTooLarge =>
      '视频与同轮附件合计超过 24 MB inline 媒体上限。请缩短或移除视频，或改用 GPT-6.3 Astra 托管视频。';

  @override
  String get attachmentErrorVideoUnsupportedFormat => '视频文件不存在或无法读取';

  @override
  String get attachmentErrorInlineAudioTooLarge =>
      'inline 音频超过 24 MB 上限。请缩短音频或开启新对话。';

  @override
  String get attachmentErrorAudioTooLarge => '音频超过 100 MB 上限';

  @override
  String get attachmentErrorUploadFailed => '无法将附件上传到提供商。请重试。';

  @override
  String get videoRequiresOpenAiKeyNotice =>
      '视频输入需要 OpenAI API key（ChatGPT 登录不支持托管视频）。';

  @override
  String get videoToolsConflictNotice => 'OpenAI 托管视频无法与客户端工具同时使用。请关闭工具或另开对话。';

  @override
  String get responsesMediaCustomOverrideConflict =>
      '发送音频或视频前，请先移除自定义 input 或 model 覆盖。';

  @override
  String get videoAttachmentLabel => '视频';

  @override
  String get attachmentUnavailable => '附件不可用';

  @override
  String get attachmentPlay => '播放';

  @override
  String get attachmentPause => '暂停';

  @override
  String chatMessageWidgetFileNotFound(String fileName) {
    return '文件不存在: $fileName';
  }

  @override
  String chatMessageWidgetCannotOpenFile(String message) {
    return '无法打开文件: $message';
  }

  @override
  String chatMessageWidgetOpenFileError(String error) {
    return '打开文件失败: $error';
  }

  @override
  String get chatMessageWidgetThinking => '正在思考...';

  @override
  String get chatMessageWidgetTranslation => '翻译';

  @override
  String get chatMessageWidgetCitationNotFound => '未找到引用来源';

  @override
  String chatMessageWidgetCannotOpenUrl(String url) {
    return '无法打开链接: $url';
  }

  @override
  String get chatMessageWidgetOpenLinkError => '打开链接失败';

  @override
  String chatMessageWidgetCitationsTitle(int count) {
    return '引用（共$count条）';
  }

  @override
  String get chatMessageWidgetCreateMemory => '创建记忆';

  @override
  String get todoCardTitle => '计划';

  @override
  String todoCardCompleted(Object completed, Object total) {
    return '已完成 $completed/$total';
  }

  @override
  String get todoCardWaiting => '正在写计划…';

  @override
  String get todoCardInterrupted => '计划更新已中断，维持最近一次快照。';

  @override
  String get todoCardError => '计划更新失败，原计划保持不变。';

  @override
  String get todoCardCleared => '计划已清空。';

  @override
  String get todoPlanTitle => '当前计划';

  @override
  String get todoPlanEmptyTitle => '暂无计划';

  @override
  String get todoPlanEmptyBody => '多步骤任务开始时，助手会在这里写下计划，并在执行过程中持续更新。';

  @override
  String get todoPlanClearedTitle => '没有进行中的计划';

  @override
  String get todoPlanClearedBody => '此对话的计划已清除。';

  @override
  String get todoPlanClear => '清除计划';

  @override
  String get todoPlanClearConfirmTitle => '要清除计划吗？';

  @override
  String get todoPlanClearConfirmBody => '这会在对话中留下一条“清除计划”记录，助手将知道当前没有计划。';

  @override
  String get todoPlanClearedSnack => '计划已清除';

  @override
  String get todoPlanClearFailed => '无法清除计划';

  @override
  String get todoPlanLoadFailed => '无法加载计划';

  @override
  String todoPlanUpdatedAt(String time) {
    return '更新于 $time';
  }

  @override
  String get todoPlanRunning => '进行中';

  @override
  String get todoPlanExpand => '展开';

  @override
  String get todoPlanCollapse => '收起';

  @override
  String get askUserCardTitle => '问题';

  @override
  String get askUserOther => '其他…';

  @override
  String get askUserSkip => '跳过';

  @override
  String get askUserSubmit => '提交';

  @override
  String get askUserAnswered => '已回答';

  @override
  String get askUserSkipped => '已跳过';

  @override
  String get askUserNoAnswer => '（未作答）';

  @override
  String get askUserPending => '等待你作答';

  @override
  String approvalPendingTitle(String tool) {
    return '等待审批：$tool';
  }

  @override
  String approvalDeniedTitle(String tool) {
    return '已拒绝：$tool';
  }

  @override
  String approvalTimeoutTitle(String tool) {
    return '审批超时：$tool';
  }

  @override
  String get approvalPendingPill => '待审批';

  @override
  String get approvalExecuting => '已批准，执行中…';

  @override
  String get approvalExecutingPill => '已批准';

  @override
  String approvalExecutingTitle(String tool) {
    return '已批准，执行中：$tool';
  }

  @override
  String get approvalResolveBusy => '正在生成回复，请稍后再试。';

  @override
  String get approvalAlreadyResolved => '这个审批已处理过。如仍需执行，请让模型重新提出。';

  @override
  String get approvalResolveUnavailable => '找不到这个审批请求。请让模型重新提出。';

  @override
  String get approvalTimedOutNotice => '审批已超时，工具未执行。';

  @override
  String approvalOutsideWorkspace(String path) {
    return '工作区之外：$path';
  }

  @override
  String get approvalApprove => '批准';

  @override
  String get approvalAlwaysAllow => '总是允许';

  @override
  String get approvalDeny => '拒绝';

  @override
  String get developerModeTitle => '开发者模式';

  @override
  String get developerModeMasterTitle => '启用命令执行';

  @override
  String get developerModeMasterSubtitle =>
      '在桌面对话中加入 shell_run 工具。命令会以你的用户权限在工作区沙盒之外执行。Android 不支持。';

  @override
  String get developerModeDesktopOnly => '命令执行仅支持 Windows、macOS 与 Linux。';

  @override
  String get developerModeWarning => '仅在你了解模型可以在此电脑上执行命令时启用。允许列表之外的每个命令仍会要求审批。';

  @override
  String get developerModeAllowlistTitle => '命令允许列表';

  @override
  String get developerModeAllowlistSubtitle =>
      '免审批即可执行的程序。其他程序一律先询问。复合命令会逐段检查。';

  @override
  String get developerModeAddProgram => '添加程序';

  @override
  String get developerModeAddProgramHint => '例如 cargo';

  @override
  String get developerModeRemoveProgram => '移除';

  @override
  String get developerModeAllowlistEmpty => '允许列表是空的，每个命令都会要求审批。';

  @override
  String get developerModeDetected => '已在 PATH 中找到';

  @override
  String get developerModeNotDetected => '在 PATH 中找不到';

  @override
  String get approvalShellCommand => '命令';

  @override
  String approvalShellAlwaysAllowHint(String programs) {
    return '总是允许会将这些程序加入允许列表：$programs';
  }

  @override
  String chatMessageWidgetShellRun(String command) {
    return '运行：$command';
  }

  @override
  String chatMessageWidgetFileGrep(String pattern) {
    return '搜索内容：$pattern';
  }

  @override
  String chatMessageWidgetFileViewImage(String path) {
    return '查看图片：$path';
  }

  @override
  String get approvalSettingsTitle => '工具审批政策';

  @override
  String get approvalStrictModeTitle => '严格模式';

  @override
  String get approvalStrictModeSubtitle => '原本会询问审批的工具调用一律拒绝，不显示审批提示。';

  @override
  String get approvalOverridesTitle => '总是允许';

  @override
  String get approvalOverridesSubtitle => '此列表中的工具调用跳过审批提示，可在审批卡上添加。';

  @override
  String get approvalOverridesEmpty => '还没有总是允许的项目。';

  @override
  String get approvalOverrideRemove => '移除';

  @override
  String approvalOverridePath(String path) {
    return '路径：$path';
  }

  @override
  String get chatMessageWidgetEditMemory => '编辑记忆';

  @override
  String get chatMessageWidgetDeleteMemory => '删除记忆';

  @override
  String chatMessageWidgetWebSearch(String query) {
    return '联网检索: $query';
  }

  @override
  String chatMessageWidgetSearchSwitchedFromTo(String from, String to) {
    return '已从 $from 切换至 $to';
  }

  @override
  String get chatMessageWidgetBuiltinSearch => '模型内置搜索';

  @override
  String chatMessageWidgetToolResult(String name) {
    return '调用工具: $name';
  }

  @override
  String chatMessageWidgetToolCall(String name) {
    return '调用工具: $name';
  }

  @override
  String get chatMessageWidgetNoResultYet => '（暂无结果）';

  @override
  String get chatMessageWidgetLoadResultFailed => '无法加载工具结果。';

  @override
  String get chatMessageWidgetArguments => '参数';

  @override
  String get chatMessageWidgetResult => '结果';

  @override
  String get chatMessageWidgetDiff => '变更';

  @override
  String chatMessageWidgetCitationsCount(int count) {
    return '共$count条引用';
  }

  @override
  String get chatMessageWidgetDeepThinking => '深度思考';

  @override
  String get processGroupWorking => '处理中...';

  @override
  String get processGroupWorked => '已完成';

  @override
  String get chatMessageWidgetSelectAll => '全选';

  @override
  String get chatMessageWidgetCopy => '复制';

  @override
  String get messageMoreSheetSelectCopy => '选择复制';

  @override
  String get messageMoreSheetRenderWebView => '网页视图渲染';

  @override
  String get messageMoreSheetShare => '分享';

  @override
  String get messageMoreSheetCreateBranch => '创建分支';

  @override
  String get messageEditPageTitle => '编辑消息';

  @override
  String get messageEditPageHint => '输入消息内容…';

  @override
  String get messageExportSheetDateTimeWithSecondsPattern =>
      'yyyy年M月d日 HH:mm:ss';

  @override
  String get backupPageExportToFile => '导出为文件';

  @override
  String get messageExportSheetMarkdown => 'Markdown';

  @override
  String get messageExportSheetSingleMarkdownSubtitle => '将该消息导出为 Markdown 文件';

  @override
  String get messageExportSheetPlainText => '纯文本';

  @override
  String get messageExportSheetSingleTxtSubtitle => '将该消息导出为 TXT 文件';

  @override
  String get messageExportSheetExportImage => '导出为图片';

  @override
  String get messageExportSheetSingleExportImageSubtitle => '将该消息渲染为 PNG 图片';

  @override
  String get messageExportSheetShowThinkingAndToolCards => '显示思考卡片和工具卡片';

  @override
  String get messageExportSheetShowThinkingContent => '显示思考内容';

  @override
  String get messageExportThinkingContentLabel => '思考内容';

  @override
  String get messageExportSheetBatchMarkdownSubtitle => '将选中的消息导出为 Markdown 文件';

  @override
  String get messageExportSheetBatchTxtSubtitle => '将选中的消息导出为 TXT 文件';

  @override
  String get messageExportSheetBatchExportImageSubtitle => '将选中的消息渲染为 PNG 图片';

  @override
  String messageExportSheetBatchConversationsTitle(int count) {
    return '导出 $count 个对话';
  }

  @override
  String get messageExportSheetBatchConversationMarkdownSubtitle =>
      '将每个对话导出为 Markdown 文件';

  @override
  String get messageExportSheetBatchConversationTxtSubtitle =>
      '将每个对话导出为 TXT 文件';

  @override
  String get messageExportSheetBatchConversationImageSubtitle =>
      '将每个对话渲染为 PNG 图片';

  @override
  String get messageExportSheetChooseExportFolder => '选择导出文件夹';

  @override
  String messageExportSheetExportedCount(int count) {
    return '已导出 $count 个文件';
  }

  @override
  String get messageExportSheetSegmentedImage => '分段图片';

  @override
  String get messageExportSheetSegmentedImageSubtitle => '将长内容拆成多张图片';

  @override
  String messageExportSheetImageDownscaled(String ratio) {
    return '图片已自动降至 $ratio 以符合大小限制。';
  }

  @override
  String get exportDisclaimerAiGenerated => '内容由 AI 生成，请仔细甄别';

  @override
  String get messageExportSheetExporting => '正在导出…';

  @override
  String get cameraPermissionDeniedMessage => '未授予相机权限';

  @override
  String incomingShareFilesFailed(int count) {
    return '有 $count 个分享文件无法导入。';
  }

  @override
  String get searchProviderBingLocalDescription =>
      '使用网络抓取工具获取必应搜索结果。无需 API 密钥，但可能不够稳定。';

  @override
  String get searchProviderTavilyDescription =>
      '为大型语言模型（LLMs）优化的 AI 搜索 API，提供高质量、相关的搜索结果。';

  @override
  String get searchProviderExaDescription => '具备语义理解的神经搜索引擎。适合研究与查找特定内容。';

  @override
  String get searchProviderZhipuDescription =>
      '智谱 AI 旗下中文 AI 搜索服务，针对中文内容与查询进行了优化。';

  @override
  String get searchProviderSearXNGDescription => '注重隐私的元搜索引擎。需自建实例，无跟踪。';

  @override
  String get searchProviderLinkUpDescription =>
      '提供来源可追溯答案的搜索 API，同时提供搜索结果与 AI 摘要。';

  @override
  String get searchProviderBraveDescription => 'Brave 独立搜索引擎。注重隐私，无跟踪或画像。';

  @override
  String get searchProviderMetasoDescription => '秘塔中文搜索引擎。面向中文内容优化并提供 AI 能力。';

  @override
  String get searchProviderOllamaDescription =>
      'Ollama 网络搜索 API。为模型补充最新信息，减少幻觉并提升准确性。';

  @override
  String get searchProviderJinaDescription => '适合开发者和企业用于 AI 搜索应用。支持多语言与多模态。';

  @override
  String get searchProviderBochaDescription =>
      '博查 AI 全网网页搜索，支持时间范围与摘要，更适合 AI 使用。';

  @override
  String get searchProviderPerplexityDescription =>
      'Perplexity 搜索 API。提供排序的网页结果，支持区域与域名过滤。';

  @override
  String get searchProviderDuckDuckGoDescription =>
      '基于 DDGS 的 DuckDuckGo 隐私搜索，无需 API 密钥，支持设置地区。';

  @override
  String get searchProviderTinyfishDescription =>
      '使用 Tinyfish Search API 搜索即时网页结果。';

  @override
  String get searchProviderDoubaoDescription => '火山引擎豆包网页搜索 API。';

  @override
  String get searchProviderStepFunDescription =>
      '通过 StepFun POST /v1/search 进行网页搜索。';

  @override
  String get searchProviderFirecrawlDescription =>
      'Firecrawl Search API v2。API Key 可选。此处不支持 Scrape。';

  @override
  String get searchServiceNameQuerit => 'Querit';

  @override
  String get searchProviderQueritDescription =>
      '面向 LLM 应用的 Querit 搜索 API。返回实时网页结果，并支持站点、时间、国家和语言过滤。';

  @override
  String get searchServiceNameSerper => 'Serper';

  @override
  String get searchProviderSerperDescription =>
      'Serper Google 搜索 API。响应快速，支持国家/地区、语言、时间和页码过滤。';

  @override
  String get searchServiceNameGrok => 'Grok';

  @override
  String get searchProviderGrokDescription =>
      '通过 xAI Responses API 使用 Grok 搜索。调用网页和 X 搜索工具，并返回带引用的来源。';

  @override
  String get searchServicesDialogCountryOptional => '国家/地区（可选）';

  @override
  String get searchServicesDialogLanguageOptional => '语言（可选）';

  @override
  String get searchServicesDialogTimeFilterOptional => '时间过滤（可选）';

  @override
  String get searchServicesDialogPageOptional => '页码（可选）';

  @override
  String get searchServicesDialogPageInvalid => '页码必须是正整数。';

  @override
  String get searchServicesDialogSitesIncludeOptional => '包含站点（可选）';

  @override
  String get searchServicesDialogSitesExcludeOptional => '排除站点（可选）';

  @override
  String get searchServicesDialogTimeRangeOptional => '时间范围（可选）';

  @override
  String get searchServicesDialogCountriesOptional => '国家（可选）';

  @override
  String get searchServicesDialogLanguagesOptional => '语言（可选）';

  @override
  String get searchServicesDialogSitesHint => 'example.com, docs.example.com';

  @override
  String get searchServicesDialogTimeRangeHint => 'd7';

  @override
  String get searchServicesDialogCountriesHint => 'united states, japan';

  @override
  String get searchServicesDialogLanguagesHint => 'english, japanese';

  @override
  String get searchServicesDialogCategoryOptional => '分类（可选）';

  @override
  String get searchServicesDialogLocationOptional => '位置（可选）';

  @override
  String get searchProviderArxivDescription =>
      'arXiv 预印本库，涵盖物理、数学、计算机科学等领域。无需 API 密钥。';

  @override
  String get searchProviderPubMedDescription =>
      'PubMed 生物医学文献检索，返回摘要。无需 API 密钥（填写密钥可提高速率限制）。';

  @override
  String get searchProviderSemanticScholarDescription =>
      'Semantic Scholar 学术搜索，包含引用数与 AI 摘要。API 密钥可选。';

  @override
  String get selectCopyPageCopiedAll => '已复制全部';

  @override
  String get selectCopyPageCopyAll => '复制全部';

  @override
  String get selectCopyPageTitle => '选择复制';

  @override
  String get messageWebViewRefreshTooltip => '刷新';

  @override
  String get messageWebViewForwardTooltip => '前进';

  @override
  String get messageWebViewOpenInBrowser => '在浏览器中打开';

  @override
  String get messageWebViewConsoleLogs => '控制台日志';

  @override
  String get messageWebViewNoConsoleMessages => '暂无控制台消息';

  @override
  String get assistantEditPreviewTitle => '预览';

  @override
  String get imagePreviewSheetSaveSuccess => '已保存到相册';

  @override
  String imagePreviewSheetSaveFailed(String error) {
    return '保存失败: $error';
  }

  @override
  String get settingsPageShare => '分享';

  @override
  String get imagePreviewSheetSaveImage => '保存图片';

  @override
  String get languageDisplayTraditionalChinese => '繁體中文';

  @override
  String get languageDisplayEnglish => 'English';

  @override
  String get languageDisplayJapanese => '日本語';

  @override
  String get languageDisplayKorean => '한국어';

  @override
  String get languageDisplayFrench => 'Français';

  @override
  String get languageDisplayGerman => 'Deutsch';

  @override
  String get languageDisplayItalian => 'Italiano';

  @override
  String get languageDisplaySpanish => 'Español';

  @override
  String get languageSelectSheetClearButton => '清空翻译';

  @override
  String get storageSpaceCategoryImages => '图片';

  @override
  String get storageSpaceCategoryFiles => '文件';

  @override
  String get storageSpaceCategoryChatData => '聊天记录';

  @override
  String get storageSpaceCategoryAssistantData => '项目';

  @override
  String get storageSpaceCategoryCache => '缓存';

  @override
  String get storageSpaceCategoryLogs => '日志';

  @override
  String get storageSpaceCategoryOther => '应用';

  @override
  String get storageSpaceSubChatMessages => '消息';

  @override
  String get storageSpaceSubChatConversations => '会话';

  @override
  String get storageSpaceSubChatToolEvents => '工具事件';

  @override
  String get storageSpaceSubAssistantAvatars => '头像';

  @override
  String get storageSpaceSubAssistantImages => '图片';

  @override
  String get storageSpaceSubCacheAvatars => '头像缓存';

  @override
  String get storageSpaceSubCacheOther => '其他缓存';

  @override
  String get storageSpaceSubCacheSystem => '系统缓存';

  @override
  String get storageSpaceSubLogsFlutter => '运行日志';

  @override
  String get storageSpaceSubLogsRequests => '网络日志';

  @override
  String get storageSpaceSubLogsOther => '其他日志';

  @override
  String get storageSpaceClearConfirmTitle => '确认清理';

  @override
  String storageSpaceClearConfirmMessage(String targetName) {
    return '确定要清理 $targetName 吗？';
  }

  @override
  String get storageSpaceClearButton => '清理';

  @override
  String storageSpaceClearDone(String targetName) {
    return '已清理 $targetName';
  }

  @override
  String storageSpaceClearFailed(String error) {
    return '清理失败：$error';
  }

  @override
  String get storageSpaceLoadFailed => '加载失败';

  @override
  String get storageSpacePageTitle => '存储空间';

  @override
  String get storageSpaceRefreshTooltip => '刷新';

  @override
  String get chatStoragePageTitle => '聊天储存';

  @override
  String get chatStorageSqliteSection => 'SQLite 数据库';

  @override
  String get chatStorageLegacySection => 'Legacy Hive 文件';

  @override
  String get chatStorageDatabaseSize => '数据库';

  @override
  String get chatStorageWalSize => 'WAL';

  @override
  String chatStorageConversationsCount(int count) {
    return '$count 个对话';
  }

  @override
  String chatStorageMessagesCount(int count) {
    return '$count 条消息';
  }

  @override
  String chatStoragePartsCount(int count) {
    return '$count 个工具片段';
  }

  @override
  String get chatStorageLegacyImportDisabled => '已停用 legacy 导入';

  @override
  String get chatStorageImportLegacy => '导入 legacy Hive';

  @override
  String get chatStorageImportLegacyTitle => '导入旧版聊天文件？';

  @override
  String get chatStorageImportLegacyBody =>
      '从 legacy Hive 快照加入缺少的对话、消息、工具结果、签名、文件记录与工作区绑定。现有聊天不会被覆盖。';

  @override
  String get chatStorageImportLegacyWarning =>
      '请先停止正在进行的回复。Hive 快照会保留；只有验证成功后才会移除 legacy 导入锁定。';

  @override
  String get chatStorageImportLegacyConfirm => '导入';

  @override
  String get chatStorageImportStagePreparing => '正在准备旧版数据…';

  @override
  String get chatStorageImportStageReading => '正在读取旧版聊天数据…';

  @override
  String get chatStorageImportStageMerging => '正在合并到 SQLite…';

  @override
  String get chatStorageImportStageVerifying => '正在验证导入的数据…';

  @override
  String chatStorageImportLegacyDone(
    int conversations,
    int messages,
    int conflicts,
  ) {
    return '已导入 $conversations 个对话与 $messages 条消息；$conflicts 项冲突保留现有数据。';
  }

  @override
  String get chatStorageImportLegacyLockRemains =>
      '导入已完成，但无法移除 legacy 导入锁定。请重试导入以清除它。';

  @override
  String get chatStorageNoLegacyFiles => '已无 legacy 聊天文件。';

  @override
  String get chatStorageCleanupInterrupted => 'Legacy 清理已中断；请验证文件后继续清理。';

  @override
  String get chatStorageExportValid => '已有通过验证的 legacy 导出。';

  @override
  String get chatStorageExportLegacy => '导出 legacy 文件';

  @override
  String get chatStorageDeleteLegacy => '删除 legacy 文件';

  @override
  String get chatStorageResumeCleanup => '继续中断的清理';

  @override
  String get chatStorageMaintenanceSection => '维护';

  @override
  String get chatStorageOptimize => '优化数据库';

  @override
  String get chatStorageOptimizeWarning =>
      '请先停止进行中的回复。压实数据库可能需要一些时间，并需要可用磁盘空间。';

  @override
  String chatStorageExportSuccess(String path) {
    return '已导出至 $path';
  }

  @override
  String get chatStorageExportRequired => '请先导出 legacy 文件再删除。';

  @override
  String get chatStorageDeleteWarning =>
      '这会永久删除 legacy Hive 聊天文件，SQLite 数据库不受影响。';

  @override
  String get chatStorageDeleteConfirm => '删除 legacy 文件';

  @override
  String chatStorageCleanupCompleted(String date) {
    return 'Legacy 清理已于 $date 完成。';
  }

  @override
  String chatStorageBlocked(String reason) {
    return '无法清理：$reason';
  }

  @override
  String get chatStorageDiscardNeverMigratedWarning =>
      '这些文件从未导入 SQLite。导出后可明确选择丢弃。';

  @override
  String get chatStorageCleanupDone => '已删除 legacy 文件。';

  @override
  String get chatStorageResetMarker => '清除已完成的清理记录';

  @override
  String get chatStorageResetMarkerWarning =>
      '清理完成后又出现了新的 legacy 文件。要忘记完成记录，以便重新导出并删除吗？此步骤不会删除任何聊天数据。';

  @override
  String get chatStorageOptimizeDone => '数据库已优化。';

  @override
  String get chatStorageStartupBackingUp => '正在备份旧版聊天数据…';

  @override
  String get chatStorageMigrationNotificationTitle => '正在更新聊天存储';

  @override
  String get chatStorageMigrationNotificationText =>
      'OmniChat 正在迁移聊天记录，你可以先切换到其他应用。';

  @override
  String get chatMigrationBackupTitle => '升级前要备份聊天记录吗？';

  @override
  String get chatMigrationBackupBody => 'OmniChat 会把聊天记录迁移到新的本地数据库。这是一次性升级。';

  @override
  String get chatMigrationBackupRecommended =>
      '建议先保存备份。备份包含旧版聊天文件与可读的 chats.json。';

  @override
  String get chatMigrationBackupNow => '立即备份';

  @override
  String get chatMigrationBackupSkip => '不备份并继续';

  @override
  String get chatMigrationBackupFolderTitle => '选择备份文件夹';

  @override
  String get chatStorageStartupTitle => '正在准备聊天存储';

  @override
  String get chatStorageStartupSubtitle => '聊天记录会保留在此设备上。';

  @override
  String get chatStorageRecoveryTitle => '聊天存储需要处理';

  @override
  String get chatStorageRecoveryBody => '先前安装的聊天数据库已丢失。请选择如何恢复聊天记录。';

  @override
  String get chatStorageRecoveryFailedBody => '恢复未完成。你可以重试，或选择下方其他选项。';

  @override
  String get chatStorageRecoveryRestore => '从备份还原';

  @override
  String get chatStorageRecoveryRestoreHint =>
      '选择 OmniChat 备份 zip。只会还原聊天记录与附件；当前的设置与 API 密钥不会被更改，因此不需要输入备份密码。';

  @override
  String get chatStorageRecoveryRebuild => '从旧版 Hive 重建';

  @override
  String get chatStorageRecoveryRebuildHint => '使用未修改的 Hive 文件重建 SQLite。建议先备份。';

  @override
  String get chatStorageRecoveryReset => '重置聊天存储';

  @override
  String get chatStorageRecoveryResetHint => '创建空数据库。Hive 文件会保留，但不会自动导入。';

  @override
  String get chatStorageRecoveryRestoring => '正在还原备份…';

  @override
  String get chatStorageRecoveryRebuilding => '正在从旧版 Hive 重建…';

  @override
  String get chatStorageRecoveryResetting => '正在重置聊天存储…';

  @override
  String get chatStorageRecoveryConfirmRestoreTitle => '要还原此备份吗？';

  @override
  String get chatStorageRecoveryConfirmRestoreBody =>
      '当前 SQLite 聊天记录会被替换。备份文件不会被修改。当前的供应商设置与 API 密钥会保持现状；若需要完整还原，请到「设置 → 备份与还原」操作。';

  @override
  String get chatStorageRecoveryConfirmRebuildTitle => '要从旧版 Hive 重建吗？';

  @override
  String get chatStorageRecoveryConfirmRebuildBody =>
      '将使用旧版 Hive 文件重建 SQLite。Hive 文件不会被修改。若可能，请先备份。';

  @override
  String get chatStorageRecoveryConfirmResetTitle => '要重置聊天存储吗？';

  @override
  String get chatStorageRecoveryConfirmResetBody =>
      'SQLite 聊天数据库将被删除并重建为空。旧版 Hive 文件会保留，但不会自动导入。';

  @override
  String get chatStorageRecoveryCancel => '取消';

  @override
  String get chatStorageRecoveryErrorTitle => '恢复失败';

  @override
  String get chatStorageRecoveryRestoreDone => '聊天记录已还原。设置与 API 密钥未变更。';

  @override
  String get chatStorageRecoveryRebuildDone => '已从旧版 Hive 重建聊天存储。';

  @override
  String get chatStorageRecoveryResetDone => '聊天存储已重置。';

  @override
  String get chatStorageStartupChecking => '正在检查聊天数据库…';

  @override
  String get chatStorageStartupOpeningHive => '正在打开旧版聊天数据…';

  @override
  String get chatStorageStartupImportingMessages => '正在迁移对话与消息…';

  @override
  String get chatStorageStartupImportingToolEvents => '正在迁移工具结果…';

  @override
  String get chatStorageStartupImportingWorkspaces => '正在迁移工作区设置…';

  @override
  String get chatStorageStartupValidating => '正在校验迁移后的数据…';

  @override
  String get chatStorageStartupOpening => '正在打开聊天存储…';

  @override
  String chatStorageStartupCounts(int conversations, int messages) {
    return '$conversations 个对话 · $messages 条消息';
  }

  @override
  String chatStorageStartupQuarantine(int count) {
    return '$count 项需要检查';
  }

  @override
  String get chatStorageStartupInitialHint =>
      '聊天记录较多时可能需要一点时间，请保持 OmniChat 开启直到完成。';

  @override
  String get chatStorageStartupFailedTitle => '聊天存储未能启动';

  @override
  String get chatStorageStartupFailedBody => '没有删除任何数据。请重试，或复制诊断信息以便排查。';

  @override
  String get chatStorageStartupRetry => '重试';

  @override
  String get chatStorageStartupCopyDiagnostics => '复制诊断信息';

  @override
  String get chatStorageStartupDiagnosticsCopied => '诊断信息已复制。';

  @override
  String get storageSpaceTotalLabel => '已用空间';

  @override
  String storageSpaceClearableLabel(String size) {
    return '可清理：$size';
  }

  @override
  String storageSpaceClearableHint(String size) {
    return '共发现可清理空间 $size';
  }

  @override
  String storageSpaceFilesCount(int count) {
    return '$count 个文件';
  }

  @override
  String get storageSpaceSafeToClearHint => '可安全清理，不影响聊天记录。';

  @override
  String get storageSpaceNotSafeToClearHint => '可能影响聊天记录，请谨慎删除。';

  @override
  String get storageSpaceClearAvatarCacheButton => '清理头像缓存';

  @override
  String get storageSpaceClearCacheButton => '清理缓存';

  @override
  String get storageSpaceClearLogsButton => '清理日志';

  @override
  String get storageSpaceBreakdownTitle => '明细';

  @override
  String get storageSpaceDeleteConfirmTitle => '确认删除';

  @override
  String storageSpaceDeleteUploadsConfirmMessage(int count) {
    return '删除 $count 个项目？删除后聊天记录中的附件可能无法打开。';
  }

  @override
  String storageSpaceDeletedUploadsDone(int count) {
    return '已删除 $count 个项目';
  }

  @override
  String get storageSpaceNoUploads => '暂无内容';

  @override
  String get storageSpaceClearSelection => '清空选择';

  @override
  String get storageSpaceSelectAll => '全选';

  @override
  String storageSpaceSelectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String storageSpaceUploadsCount(int count) {
    return '共 $count 项';
  }

  @override
  String get displaySettingsPageThemeSettingsTitle => '主题设置';

  @override
  String get displaySettingsPageLanguageTitle => '应用语言';

  @override
  String get displaySettingsPageLanguageChineseLabel => '简体中文';

  @override
  String get displaySettingsPageLanguageEnglishLabel => 'English';

  @override
  String get displaySettingsPageChatItemDisplayTitle => '聊天项显示';

  @override
  String get displaySettingsPageRenderingSettingsTitle => '渲染设置';

  @override
  String get displaySettingsPageBehaviorStartupTitle => '行为与启动';

  @override
  String get displaySettingsPageHapticsSettingsTitle => '触觉反馈';

  @override
  String get displaySettingsPageAndroidBackgroundChatTitle => '后台聊天生成';

  @override
  String get androidBackgroundStatusOff => '关闭';

  @override
  String get androidBackgroundStatusOn => '开启';

  @override
  String get androidBackgroundStatusOther => '开启并通知';

  @override
  String get displaySettingsPageChatMessageBackgroundTitle => '聊天消息背景';

  @override
  String get displaySettingsPageChatMessageBackgroundFrosted => '模糊';

  @override
  String get displaySettingsPageChatMessageBackgroundSolid => '纯色';

  @override
  String get displaySettingsPageChatMessageBackgroundDefault => '默认';

  @override
  String get displaySettingsPageAppFontTitle => '应用字体';

  @override
  String get displaySettingsPageFontLocalFileLabel => '本地文件';

  @override
  String get desktopFontFamilySystemDefault => '系统默认';

  @override
  String get displaySettingsPageCodeFontTitle => '代码字体';

  @override
  String get desktopFontFamilyMonospaceDefault => '系统默认';

  @override
  String get displaySettingsPageChatFontSizeTitle => '聊天字体大小';

  @override
  String get displaySettingsPageAutoScrollIdleTitle => '自动回到底部延迟';

  @override
  String get displaySettingsPageAutoScrollDisabledLabel => '已关闭';

  @override
  String get displaySettingsPageChatBackgroundMaskTitle => '背景图片遮罩透明度';

  @override
  String get fontPickerChooseLocalFile => '选择本地文件';

  @override
  String get fontPickerGetFromGoogleFonts => '从 Google Fonts 获取';

  @override
  String get displaySettingsPageFontResetLabel => '恢复默认';

  @override
  String get androidBackgroundOptionOn => '开启';

  @override
  String get androidBackgroundOptionOnNotify => '开启并在生成完时通知';

  @override
  String get androidBackgroundOptionOff => '关闭';

  @override
  String get displaySettingsPageChatFontSampleText => '这是一个示例的聊天文本';

  @override
  String get displaySettingsPageAutoScrollEnableTitle => '自动回到底部';

  @override
  String get displaySettingsPageAutoScrollIdleSubtitle => '用户停止滚动后等待多久再自动回到底部';

  @override
  String get displaySettingsPageShowUserAvatarTitle => '显示用户头像';

  @override
  String get displaySettingsPageShowUserNameTimestampTitle => '显示用户名称和时间戳';

  @override
  String get displaySettingsPageShowUserMessageActionsTitle => '显示用户消息操作按钮';

  @override
  String get displaySettingsPageChatModelIconTitle => '聊天列表模型图标';

  @override
  String get displaySettingsPageShowModelNameTimestampTitle => '显示模型名称和时间戳';

  @override
  String get displaySettingsPageShowTokenStatsTitle => '显示Token和上下文统计';

  @override
  String get displaySettingsPageEnableDollarLatexTitle => '启用 \$...\$ 渲染';

  @override
  String get displaySettingsPageEnableMathTitle => '启用数学公式渲染';

  @override
  String get displaySettingsPageEnableUserMarkdownTitle => '用户消息 Markdown 渲染';

  @override
  String get displaySettingsPageEnableReasoningMarkdownTitle =>
      '思维链 Markdown 渲染';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockTitle => '自动折叠代码块';

  @override
  String get displaySettingsPageLongImageTilingTitle => '长图分块导出';

  @override
  String get displaySettingsPageMobileCodeBlockWrapTitle => '移动端代码块自动换行';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesTitle => '超过多少行自动折叠';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesUnit => '行';

  @override
  String get displaySettingsPageShowThinkingCardsTitle => '显示思考卡片';

  @override
  String get displaySettingsPageShowThinkingCardsSubtitle =>
      '关闭后，聊天中不再显示思考过程卡片';

  @override
  String get displaySettingsPageShowToolCardsTitle => '显示工具卡片';

  @override
  String get displaySettingsPageShowToolCardsSubtitle => '关闭后，聊天中不再显示工具调用卡片';

  @override
  String get displaySettingsPageAutoCollapseThinkingTitle => '自动折叠思考';

  @override
  String get displaySettingsPageReplayToolResultsTitle => '跨轮重放工具结果';

  @override
  String get displaySettingsPageSendToolImagesTitle => '发送工具结果图片';

  @override
  String get displaySettingsPageAnswerReviewTitle => '自我审查';

  @override
  String get displaySettingsPageAnswerReviewDescription => '在最终回答送出前自我审查并修正';

  @override
  String get displaySettingsPageAnswerReviewOptionOff => '关闭';

  @override
  String get displaySettingsPageAnswerReviewOptionSmart => '智能';

  @override
  String get displaySettingsPageAnswerReviewOptionAlways => '每次';

  @override
  String get displaySettingsPageAnswerReviewSmartHint =>
      '仅在有工具结果、长回答、代码、数字或网址时执行';

  @override
  String get displaySettingsPageAnswerReviewCostHint =>
      '自我审查会多一次模型请求，可能增加延迟与 token 费用';

  @override
  String get chatAnswerReviewInProgress => '自我审查中…';

  @override
  String get chatAnswerReviewRevising => '正在修正回答…';

  @override
  String get chatAnswerReviewFailedOpen => '自我审查未完成，已保留原回答';

  @override
  String get chatAnswerReviewCardTitle => '自我审查';

  @override
  String get chatAnswerReviewStatusReviewing => '自我审查中';

  @override
  String get chatAnswerReviewStatusPassed => '已通过';

  @override
  String get chatAnswerReviewStatusRevising => '修正中';

  @override
  String get chatAnswerReviewStatusRevised => '已修正';

  @override
  String get chatAnswerReviewStatusFailedOpen => '自我审查未完成';

  @override
  String get chatAnswerReviewStatusRevisionFailed => '修正失败';

  @override
  String get chatAnswerReviewStatusCancelled => '已取消';

  @override
  String get chatAnswerReviewStatusInterrupted => '已中断';

  @override
  String chatAnswerReviewIssueCount(int count) {
    return '$count 个问题';
  }

  @override
  String get chatAnswerReviewDraftTitle => '初稿';

  @override
  String chatAnswerReviewDraftChars(int count) {
    return '$count 字';
  }

  @override
  String get chatAnswerReviewDraftTruncated => '初稿过长，已截断。';

  @override
  String get chatAnswerReviewShowDraft => '显示完整初稿';

  @override
  String get chatAnswerReviewHideDraft => '收合初稿';

  @override
  String get chatAnswerReviewIssuesTitle => '自我审查结果';

  @override
  String get chatAnswerReviewNoIssues => '未发现阻挡性问题。';

  @override
  String get chatAnswerReviewSeverityBlocker => '阻挡';

  @override
  String get chatAnswerReviewSeverityMajor => '重要';

  @override
  String get chatAnswerReviewSeverityMinor => '轻微';

  @override
  String get chatAnswerReviewLocation => '位置';

  @override
  String get chatAnswerReviewProblem => '问题';

  @override
  String get chatAnswerReviewFix => '建议修正';

  @override
  String get chatAnswerReviewDiffTitle => '修正差异';

  @override
  String chatAnswerReviewDiffSummary(int added, int removed) {
    return '+$added / −$removed';
  }

  @override
  String get chatAnswerReviewDiffNone => '修正后内容与初稿相同。';

  @override
  String get chatAnswerReviewShowDiff => '显示差异';

  @override
  String get chatAnswerReviewHideDiff => '隐藏差异';

  @override
  String chatAnswerReviewReviewTime(int ms) {
    return '自我审查 $ms ms';
  }

  @override
  String chatAnswerReviewRevisionTime(int ms) {
    return '修正 $ms ms';
  }

  @override
  String chatAnswerReviewTokens(int tokens) {
    return '$tokens tokens';
  }

  @override
  String get chatAnswerReviewFailTimeout => '超时';

  @override
  String get chatAnswerReviewFailError => '请求失败';

  @override
  String get chatAnswerReviewFailEmpty => '响应为空';

  @override
  String get chatAnswerReviewFailMalformed => '无法解析自我审查结果';

  @override
  String get chatAnswerReviewFailRevisionFailed => '修正失败，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionToolCall => '修正输出无法解析的工具调用，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionPaused => '修正需要工具审批，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionPatchFailed => '局部补丁套用失败，已保留原回答';

  @override
  String get chatAnswerReviewFailCancelled => '已由你取消';

  @override
  String get chatAnswerReviewFailInterrupted => '完成前中断';

  @override
  String get chatAnswerReviewReviewingHint => '正在审查初稿内容。';

  @override
  String chatAnswerReviewGroupSummary(String status, int count) {
    return '$status · $count 个问题';
  }

  @override
  String get displaySettingsPageShowUpdatesTitle => '显示更新';

  @override
  String get displaySettingsPageMessageNavButtonsTitle => '消息导航按钮';

  @override
  String get displaySettingsPageShowChatListDateTitle => '显示对话列表日期';

  @override
  String get displaySettingsPageKeepSidebarOpenOnAssistantTapTitle =>
      '点选项目时不自动关闭侧边栏';

  @override
  String get displaySettingsPageKeepSidebarOpenOnTopicTapTitle =>
      '点选话题时不自动关闭侧边栏';

  @override
  String get displaySettingsPageKeepAssistantListExpandedOnSidebarCloseTitle =>
      '关闭侧边栏时不折叠项目列表';

  @override
  String get displaySettingsPageNewChatOnAssistantSwitchTitle => '切换项目时新建对话';

  @override
  String get displaySettingsPageNewChatAfterDeleteTitle => '删除话题后新建对话';

  @override
  String get displaySettingsPageNewChatOnLaunchTitle => '启动时新建对话';

  @override
  String get displaySettingsPageHapticsGlobalTitle => '全局触觉反馈';

  @override
  String get displaySettingsPageHapticsIosSwitchTitle => '开关触觉反馈';

  @override
  String get displaySettingsPageHapticsOnSidebarTitle => '侧边栏触觉反馈';

  @override
  String get displaySettingsPageHapticsOnListItemTapTitle => '列表项触觉反馈';

  @override
  String get displaySettingsPageHapticsOnCardTapTitle => '卡片触觉反馈';

  @override
  String get displaySettingsPageHapticsOnGenerateTitle => '消息生成触觉反馈';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationTitle =>
      '生成时保持屏幕常亮';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationSubtitle =>
      '防止锁屏中断较长的移动端回复生成';

  @override
  String get displaySettingsPageLongPasteAsFileTitle => '超长粘贴转为文件';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdTitle => '转换阈值';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdUnit => '字符';

  @override
  String get assistantSettingsPageTitle => '项目设置';

  @override
  String get assistantSettingsCopyButton => '复制';

  @override
  String get assistantSettingsDeleteButton => '删除';

  @override
  String get ttsServicesPageBackButton => '返回';

  @override
  String get ttsServicesPageTitle => '语音服务';

  @override
  String get ttsServicesPageSettingsTooltip => '设置';

  @override
  String get ttsSettingsPageTitle => '语音设置';

  @override
  String get ttsSettingsPlaybackSection => '播放控制';

  @override
  String get ttsSettingsAutoPlayTitle => '自动播放助理回复';

  @override
  String get ttsSettingsAutoPlayDescription => '当 AI 完成回答时自动朗读内容';

  @override
  String get ttsSettingsTextSelectionSection => '内容筛选';

  @override
  String get ttsSettingsTextSelectionTitle => '朗读内容';

  @override
  String get ttsSettingsTextSelectionFullText => '全文';

  @override
  String get ttsSettingsTextSelectionOutsideParentheses => '括号外文字';

  @override
  String get ttsFloatingPlayerLabel => '语音播放器';

  @override
  String get ttsFloatingPauseTooltip => '暂停';

  @override
  String get ttsFloatingResumeTooltip => '继续播放';

  @override
  String get ttsFloatingReplayTooltip => '重新播放';

  @override
  String get ttsFloatingRewind15Tooltip => '后退 15 秒';

  @override
  String get ttsFloatingForward15Tooltip => '前进 15 秒';

  @override
  String get ttsFloatingSpeedTooltip => '播放倍速';

  @override
  String get ttsFloatingCloseTooltip => '关闭播放器';

  @override
  String get ttsFloatingExpandTooltip => '展开播放控制';

  @override
  String get ttsFloatingCollapseTooltip => '收起播放控制';

  @override
  String get ttsServicesFieldLanguageTypeLabel => '语言类型';

  @override
  String get ttsServicesFieldLanguageLabel => '语言';

  @override
  String get ttsServicesPageAddTooltip => '新增';

  @override
  String get ttsServicesPageSystemTtsTitle => '系统TTS';

  @override
  String get ttsServicesPageSystemTtsAvailableSubtitle => '使用系统内置语音合成';

  @override
  String ttsServicesPageSystemTtsUnavailableSubtitle(String error) {
    return '不可用：$error';
  }

  @override
  String get ttsServicesPageSystemTtsUnavailableNotInitialized => '未初始化';

  @override
  String get ttsServicesPageTestSpeechText => '你好，这是一次测试语音。';

  @override
  String get ttsServicesPageSystemTtsSettingsTitle => '系统 TTS 设置';

  @override
  String get ttsServicesPageEngineLabel => '引擎';

  @override
  String get ttsServicesPageAutoLabel => '自动';

  @override
  String get ttsServicesPageLanguageLabel => '语言';

  @override
  String get ttsServicesPageSpeechRateLabel => '语速';

  @override
  String get ttsServicesPagePitchLabel => '音调';

  @override
  String get ttsServicesPageDoneButton => '完成';

  @override
  String get ttsServicesPageSettingsSavedMessage => '设置已保存。';

  @override
  String get ttsServicesViewDetailsButton => '查看详情';

  @override
  String get ttsServicesDialogErrorTitle => '错误详情';

  @override
  String get ttsServicesCloseButton => '关闭';

  @override
  String get ttsServicesDialogAddTitle => '添加语音服务';

  @override
  String get ttsServicesDialogEditTitle => '编辑语音服务';

  @override
  String get ttsServicesDialogProviderType => '服务提供方';

  @override
  String get ttsServicesFieldNameLabel => '名称';

  @override
  String get ttsServicesFieldApiKeyLabel => 'API Key';

  @override
  String get ttsServicesFieldBaseUrlLabel => 'API 基址';

  @override
  String get ttsServicesFieldModelLabel => '模型';

  @override
  String get ttsServicesFieldEmotionLabel => '情感';

  @override
  String get ttsServicesFieldSpeedLabel => '语速';

  @override
  String get ttsServicesFieldVoiceLabel => '音色';

  @override
  String get ttsServicesDeepSeekHint =>
      'DeepSeek TTS 使用 /v1/tools/tts，输出 24 kHz PCM。音色可选 stella（女声）或 tide（男声）。';

  @override
  String get ttsServicesVolcengineHint =>
      '豆包 3.0 与 2.0 使用不同域名与音色。只有使用代理时才需要修改 Base URL。';

  @override
  String get ttsServicesInvalidConfig => '请检查 API Key、Base URL 与音色后重试。';

  @override
  String get ttsServicesFieldVoiceIdLabel => '音色 ID';

  @override
  String get sttServicesPageBackButton => '返回';

  @override
  String get sttServicesPageTitle => '语音识别';

  @override
  String get sttServicesDialogAddTitle => '新增语音识别服务';

  @override
  String get sttServicesDialogEditTitle => '编辑语音识别服务';

  @override
  String get sttServicesDialogCancelButton => '取消';

  @override
  String get sttServicesDialogAddButton => '新增';

  @override
  String get sttServicesDialogSaveButton => '保存';

  @override
  String get sttServicesDialogProviderType => '服务类型';

  @override
  String get sttServicesFieldNameLabel => '名称';

  @override
  String get sttServicesFieldApiKeyLabel => 'API 密钥';

  @override
  String get sttServicesFieldBaseUrlLabel => 'Base URL';

  @override
  String get sttServicesFieldModelLabel => '模型';

  @override
  String get sttServicesPageSystemSttTitle => '系统STT';

  @override
  String get sttServicesPageSystemSttConfigureTooltip => '配置';

  @override
  String get sttServicesPageNoNetworkServices => '第三方语音识别尚未开放';

  @override
  String get sttServicesPageNotImplementedBadge => '尚未支持转录';

  @override
  String get sttServicesPageAddServiceTooltip => '添加服务';

  @override
  String get sttServicesFieldLanguageLabel => '语言';

  @override
  String get sttServicesFieldLanguageHint => '例如：zh-TW、en 或 auto';

  @override
  String get sttServicesFieldWorkspaceIdLabel => '业务空间 ID';

  @override
  String get sttServicesFieldRegionLabel => '地域';

  @override
  String get sttServicesFieldEndpointAuto => '自动';

  @override
  String get sttServicesEndpointInvalid => '请输入有效的 http(s) 网址。';

  @override
  String get sttServicesModeLabel => '识别模式';

  @override
  String get sttServicesModeRealtime => '实时';

  @override
  String get sttServicesModeRecorded => '录音转写';

  @override
  String get sttServicesWorkspaceIdHint => '例如：token-plan';

  @override
  String get sttServicesWorkspaceIdInvalid => '请输入业务空间 ID，不要填写网址。';

  @override
  String get sttServicesQwenTokenPlanHint =>
      '使用 Token Plan 时，选择录音转写，业务空间 ID 填 token-plan，并选择与密钥对应的地域。';

  @override
  String get sttServicesDeepSeekHint =>
      'DeepSeek ASR 会上传最长 120 秒的 WAV 到 /v1/tools/asr，模型与语言自动检测。';

  @override
  String get sttServicesRealtimeUnsupported => '尚未支持实时转写。';

  @override
  String get sttServicesTranscribing => '正在转写…';

  @override
  String sttServicesTranscriptionFailed(String error) {
    return '转写失败：$error';
  }

  @override
  String get sttServicesNoSpeechDetected => '未检测到语音。';

  @override
  String get sttServicesMicrophonePermissionDenied => '未授予麦克风权限。';

  @override
  String get sttSystemProviderName => '系统STT';

  @override
  String get sttLanguageSettingsTitle => '语音识别语言';

  @override
  String get sttLanguageAuto => '自动 (跟随 App 语言)';

  @override
  String get sttLanguageNoLocalesMessage => '无法取得系统支持的语言列表，已使用自动';

  @override
  String get backupPageImportFromCherryStudio => '从 Cherry Studio 导入';

  @override
  String get backupPageCancel => '取消';

  @override
  String get backupPageOK => '好的';

  @override
  String get backupPageSelectImportMode => '选择导入模式';

  @override
  String get backupPageOverwriteMode => '完全覆盖';

  @override
  String get backupPageOverwriteModeDescription => '清空本地所有数据后恢复';

  @override
  String get backupPageMergeMode => '智能合并';

  @override
  String get backupPageMergeModeDescription => '仅添加不存在的数据（智能去重）';

  @override
  String get backupPageExporting => '正在导出...';

  @override
  String get backupPageTitle => '备份与恢复';

  @override
  String get backupPageBackupManagement => '备份管理';

  @override
  String get backupPageChatsLabel => '聊天记录';

  @override
  String get backupPageFilesLabel => '文件';

  @override
  String get backupPageEncryptSettingsLabel => '加密备份设置';

  @override
  String get backupPageEncryptSettingsHint =>
      '仅加密备份中的设置文件（API 密钥、凭证）；聊天与附件不加密，每次备份都需输入密码。';

  @override
  String get backupPageWebDavBackup => 'WebDAV 备份';

  @override
  String get backupPageWebDavServerSettings => 'WebDAV 服务器设置';

  @override
  String get backupPageTestConnection => '测试连接';

  @override
  String get backupPageTestDone => '测试完成';

  @override
  String get backupPageRestore => '恢复';

  @override
  String get backupPageRestartRequired => '需要重启应用';

  @override
  String get backupPageRestartContent => '恢复完成，需要重启以完全生效。';

  @override
  String get backupPageBackupNow => '立即备份';

  @override
  String get backupPageEncryptionTitle => '备份加密';

  @override
  String get backupPageEncryptionPassword => '密码';

  @override
  String get backupPageEncryptionPasswordHint => '选填：设置后备份中的设定资料将以 AES-GCM 加密';

  @override
  String get backupPageEncryptionConfirm => '确认密码';

  @override
  String get backupPageEncryptionMismatch => '两次输入的密码不一致';

  @override
  String get backupPageEncryptionTooShort => '密码至少需要 8 个字符';

  @override
  String get backupPageEncryptionWrongPassword => '密码错误或备份已损毁';

  @override
  String get backupPageEncryptionRequiredTitle => '此备份已加密';

  @override
  String get backupPageEncryptionRequiredHint => '请输入备份密码以还原';

  @override
  String get backupPageEncryptionInvalidBackup => '备份中的加密设置已损坏或版本不受支持';

  @override
  String get backupPageBackupUploadedEncrypted => '备份已上传（设置已加密）';

  @override
  String get backupPageBackupUploadedPlain => '备份已上传（设置未加密）';

  @override
  String backupPageBackupUploadedToPathEncrypted(String path) {
    return '备份已上传至 $path（设置已加密）';
  }

  @override
  String backupPageBackupUploadedToPathPlain(String path) {
    return '备份已上传至 $path（设置未加密）';
  }

  @override
  String backupPageBackupFailed(String detail) {
    return '备份失败：$detail';
  }

  @override
  String get backupPageExportSavedEncrypted => '文件已保存（设置已加密）';

  @override
  String get backupPageExportSavedPlain => '文件已保存（设置未加密）';

  @override
  String backupPageExportSaveFailed(String detail) {
    return '保存文件失败：$detail';
  }

  @override
  String get backupPageEncryptionPasswordRequired => '请输入备份密码';

  @override
  String get backupPageSettingsNotApplied => '聊天数据已还原，但设置未应用。';

  @override
  String get backupPageLocalBackup => '本地备份';

  @override
  String get backupPageImportBackupFile => '备份文件导入';

  @override
  String get backupPageImportFromChatbox => '从 Chatbox 导入';

  @override
  String get backupPageRemoteBackups => '远端备份';

  @override
  String get backupPageNoBackups => '暂无备份';

  @override
  String get backupPageSave => '保存';

  @override
  String get backupPageWebDavServerUrl => 'WebDAV 服务器地址';

  @override
  String get backupPagePassword => '密码';

  @override
  String get backupPagePath => '路径';

  @override
  String instructionInjectionImportSuccess(int count) {
    return '成功导入 $count 项。';
  }

  @override
  String get instructionInjectionBackTooltip => '返回';

  @override
  String get instructionInjectionImportTooltip => '导入';

  @override
  String get instructionInjectionAddTooltip => '添加指令注入';

  @override
  String get instructionInjectionAddTitle => '添加指令注入';

  @override
  String get networkProxyEnableLabel => '启动代理';

  @override
  String get networkProxyType => '代理类型';

  @override
  String get networkProxyServerHost => '服务器地址';

  @override
  String get networkProxyPort => '端口';

  @override
  String get networkProxyUsername => '用户名';

  @override
  String get networkProxyOptionalHint => '可选';

  @override
  String get networkProxyPassword => '密码';

  @override
  String get networkProxyPriorityNote => '当同时开启全局代理与供应商代理时，将优先使用供应商代理。';

  @override
  String get networkProxyTestHeader => '连接测试';

  @override
  String get networkProxyTestUrlHint => '测试地址';

  @override
  String get networkProxyTesting => '测试中…';

  @override
  String get networkProxyTestButton => '测试';

  @override
  String get networkProxyTestSuccess => '连接成功';

  @override
  String networkProxyTestFailed(String error) {
    return '测试失败：$error';
  }

  @override
  String get networkProxyNoUrl => '请输入测试地址';

  @override
  String get networkProxyTypeHttps => 'HTTPS';

  @override
  String get networkProxyTypeSocks5 => 'SOCKS5';

  @override
  String get networkProxyTypeHttp => 'HTTP';

  @override
  String get assistantEditRegexDescription => '使用正则表达式自定义文本替换规则。';

  @override
  String get assistantEditAddRegexButton => '添加正则规则';

  @override
  String get assistantRegexUntitled => '未命名规则';

  @override
  String get assistantRegexDeleteButton => '删除规则';

  @override
  String get assistantRegexScopeUser => '用户消息';

  @override
  String get assistantRegexScopeAssistant => 'AI 回复';

  @override
  String get assistantRegexScopeVisualOnly => '仅视觉替换';

  @override
  String get assistantRegexValidationError => '请填写所有必填字段。';

  @override
  String get assistantRegexInvalidPattern => '无效的正则表达式模式。';

  @override
  String get assistantRegexAddTitle => '添加正则规则';

  @override
  String get assistantRegexEditTitle => '编辑正则规则';

  @override
  String get assistantRegexAddAction => '添加';

  @override
  String get assistantRegexSaveAction => '保存';

  @override
  String get assistantRegexNameLabel => '规则名称';

  @override
  String get assistantRegexPatternLabel => '正则模式';

  @override
  String get assistantRegexReplacementLabel => '替换文本';

  @override
  String get assistantRegexScopeLabel => '适用范围';

  @override
  String get assistantRegexCancelButton => '取消';

  @override
  String get themeSettingsPageDynamicColorSection => '动态颜色';

  @override
  String get themeSettingsPageUseDynamicColorTitle => '系统动态配色';

  @override
  String get themeSettingsPageUseDynamicColorSubtitle => '跟随系统取色（Android 12+）';

  @override
  String get themeSettingsPageUsePureBackgroundTitle => '纯色背景';

  @override
  String get themeSettingsPageUsePureBackgroundSubtitle => '仅气泡与强调色随主题变化';

  @override
  String get fontPickerFilterHint => '输入以过滤字体…';

  @override
  String get logViewerTitle => '请求日志';

  @override
  String get logViewerEmpty => '暂无日志';

  @override
  String get logViewerCurrentLog => '当前日志';

  @override
  String get logViewerExport => '导出';

  @override
  String get chatHistoryPageTitle => '聊天历史';

  @override
  String get chatHistoryPageSearchTooltip => '搜索';

  @override
  String get chatHistoryPageDeleteAllTooltip => '删除全部';

  @override
  String get chatHistoryPageDeleteAllDialogTitle => '删除全部对话';

  @override
  String get chatHistoryPageDeleteAllDialogContent => '确定要删除全部对话吗？此操作不可撤销。';

  @override
  String get chatHistoryPageCancel => '取消';

  @override
  String get chatHistoryPageDelete => '删除';

  @override
  String get chatHistoryPageDeletedAllSnackbar => '已删除全部对话';

  @override
  String get chatHistoryPageSearchHint => '搜索对话';

  @override
  String get chatHistoryPageNoConversations => '暂无对话';

  @override
  String get chatHistoryPagePinnedSection => '置顶';

  @override
  String get chatHistoryPagePinned => '已置顶';

  @override
  String get chatHistoryPagePin => '置顶';

  @override
  String get assistantTagsCreateDialogTitle => '创建标签';

  @override
  String get assistantTagsNameHint => '标签名称';

  @override
  String get assistantTagsCreateDialogCancel => '取消';

  @override
  String get assistantTagsCreateDialogOk => '创建';

  @override
  String get assistantTagsRenameDialogTitle => '重命名标签';

  @override
  String get assistantTagsRenameDialogOk => '重命名';

  @override
  String get assistantTagsDeleteConfirmTitle => '删除标签';

  @override
  String get assistantTagsDeleteConfirmContent => '确定要删除该标签吗？';

  @override
  String get assistantTagsDeleteConfirmCancel => '取消';

  @override
  String get assistantTagsDeleteConfirmOk => '删除';

  @override
  String get assistantTagsManageTitle => '管理标签';

  @override
  String get sideDrawerChooseAssistantTitle => '选择项目';

  @override
  String get searchServicesPageAtLeastOneServiceRequired => '至少需要一个搜索服务';

  @override
  String get searchServicesPageAtLeastOneSelectedRequired => '至少需要选中一个搜索服务';

  @override
  String get modelDetailSheetChatType => '聊天';

  @override
  String get modelDetailSheetEmbeddingType => '嵌入';

  @override
  String get providerDetailPageMultiKeyModeTitle => '多Key模式';

  @override
  String get providerDetailPageResponseApiTitle => 'Response API (/responses)';

  @override
  String get providerDetailPageVertexAiTitle => 'Vertex AI';

  @override
  String get providerDetailPageAihubmixAppCodeLabel => '应用 Code（享 10% 优惠）';

  @override
  String get providerDetailPageAihubmixAppCodeHelp =>
      '为请求附加 APP-Code，可享 10% 优惠，仅对 AIhubmix 生效。';

  @override
  String get providerDetailPageClaudePromptCachingTitle =>
      'Claude Prompt Caching';

  @override
  String get providerDetailPageClaudePromptCachingHelp =>
      '通过 Claude 官方或 OpenRouter 调用 Claude 时附加 cache_control。';

  @override
  String get providerDetailPageClaudePromptCachingTtlTitle => '缓存 TTL';

  @override
  String get providerDetailPageClaudePromptCachingTtlHelp =>
      '5 分钟为默认值。1 小时写入成本更高，但长对话中可减少重复重建缓存。';

  @override
  String get providerDetailPageClaudePromptCachingTtl5m => '5 分钟';

  @override
  String get providerDetailPageClaudePromptCachingTtl1h => '1 小时';

  @override
  String get providerDetailPageProviderTypeTitle => '供应商类型';

  @override
  String get providerDetailPageDeleteAllModelsWarning => '此操作不可撤回';

  @override
  String get shareProviderSheetShareButton => '分享';

  @override
  String get assistantEditImageUrlDialogCancel => '取消';

  @override
  String get assistantEditImageUrlDialogSave => '保存';

  @override
  String get assistantEditQQAvatarDialogTitle => '使用QQ头像';

  @override
  String get assistantEditQQAvatarDialogHint => '输入QQ号码（5-12位）';

  @override
  String get assistantEditQQAvatarRandomButton => '随机QQ';

  @override
  String get assistantEditQQAvatarFailedMessage => '获取随机QQ头像失败，请重试';

  @override
  String get assistantEditQQAvatarDialogCancel => '取消';

  @override
  String get assistantEditQQAvatarDialogSave => '保存';

  @override
  String get assistantEditGalleryErrorMessage => '无法打开相册，试试输入图片链接';

  @override
  String get assistantEditGeneralErrorMessage => '发生错误，试试输入图片链接';

  @override
  String get assistantEditSystemPromptImportEmpty => '文件中未找到提示词。';

  @override
  String get assistantEditSystemPromptImportSuccess => '提示词导入成功。';

  @override
  String assistantEditSystemPromptImportFailed(String error) {
    return '导入提示词失败：$error';
  }

  @override
  String get assistantEditSampleUser => '用户';

  @override
  String get assistantEditSampleMessage => '你好啊';

  @override
  String get assistantEditSampleReply => '你好，有什么我可以帮你的吗？';

  @override
  String get assistantEditSystemPromptTitle => '系统提示词';

  @override
  String get assistantEditSystemPromptImportButton => '导入提示词';

  @override
  String get assistantEditSystemPromptHint => '输入系统提示词…';

  @override
  String get assistantEditAvailableVariables => '可用变量：';

  @override
  String get assistantEditVariableDate => '日期';

  @override
  String get assistantEditVariableTime => '时间';

  @override
  String get assistantEditVariableDatetime => '日期和时间';

  @override
  String get assistantEditVariableModelId => '模型ID';

  @override
  String get assistantEditVariableModelName => '模型名称';

  @override
  String get assistantEditVariableLocale => '语言环境';

  @override
  String get assistantEditVariableTimezone => '时区';

  @override
  String get assistantEditVariableSystemVersion => '系统版本';

  @override
  String get assistantEditVariableDeviceInfo => '设备信息';

  @override
  String get assistantEditVariableBatteryLevel => '电池电量';

  @override
  String get assistantEditVariableNickname => '用户昵称';

  @override
  String get assistantEditVariableAssistantName => '项目名称';

  @override
  String get assistantEditMessageTemplateTitle => '聊天内容模板';

  @override
  String get assistantEditVariableRole => '角色';

  @override
  String get assistantEditVariableMessage => '内容';

  @override
  String get assistantEditPresetAddUser => '添加预设用户信息';

  @override
  String get assistantEditPresetAddAssistant => '添加预设项目信息';

  @override
  String get assistantEditPresetTitle => '预设对话信息';

  @override
  String get assistantEditPresetEmpty => '暂无预设消息';

  @override
  String get assistantEditPresetInputHintAssistant => '输入项目消息…';

  @override
  String get assistantEditPresetInputHintUser => '输入用户消息…';

  @override
  String get assistantEditPresetEditDialogTitle => '编辑预设消息';

  @override
  String get assistantEditMcpConnectedTag => '已连接';

  @override
  String get assistantEditQuickPhraseDescription => '管理该项目的快捷短语。点击下方按钮添加短语。';

  @override
  String get assistantEditAddQuickPhraseButton => '添加快捷短语';

  @override
  String get mermaidPreviewOpenFailed => '无法打开预览';

  @override
  String get qrScanPageTitle => '扫码导入';

  @override
  String get qrScanPageInstruction => '将二维码对准取景框';

  @override
  String get defaultModelPageBackTooltip => '返回';

  @override
  String get defaultModelPageTitle => '默认模型';

  @override
  String defaultModelPageTitleVars(String contentVar, String localeVar) {
    return '变量: 对话内容: $contentVar, 语言: $localeVar';
  }

  @override
  String defaultModelPageTranslateVars(String sourceVar, String targetVar) {
    return '变量：原始文本：$sourceVar，目标语言：$targetVar';
  }

  @override
  String defaultModelPageSummaryVars(
    String previousSummaryVar,
    String userMessagesVar,
  ) {
    return '变量：旧摘要：$previousSummaryVar，新消息：$userMessagesVar';
  }

  @override
  String get messageEditPageSave => '保存';

  @override
  String get chatMessageWidgetTranslating => '翻译中...';

  @override
  String get messageExportSheetAssistant => '项目';

  @override
  String get messageExportSheetDefaultTitle => '新对话';

  @override
  String messageExportSheetExportedAs(String filename) {
    return '已导出为 $filename';
  }

  @override
  String messageExportSheetExportFailed(String error) {
    return '导出失败: $error';
  }

  @override
  String messageExportSheetImageTooLarge(String size) {
    return '图片过大（$size）。请改用 Markdown 或分段导出。';
  }

  @override
  String get messageExportSheetFormatTitle => '导出格式';

  @override
  String get multiKeyPageTitle => '多Key管理';

  @override
  String get multiKeyPageDeleteErrorsTooltip => '删除错误';

  @override
  String get multiKeyPageDetect => '检测';

  @override
  String get multiKeyPageAdd => '添加';

  @override
  String get multiKeyPageTotal => '总数';

  @override
  String get multiKeyPageNormal => '正常';

  @override
  String get multiKeyPageError => '错误';

  @override
  String get multiKeyPageStrategyPriority => '优先级';

  @override
  String get multiKeyPageStrategyLeastUsed => '最少使用';

  @override
  String get multiKeyPageStrategyRandom => '随机';

  @override
  String get multiKeyPageStrategyRoundRobin => '轮询';

  @override
  String get multiKeyPageStrategyTitle => '负载均衡策略';

  @override
  String get multiKeyPageNoKeys => '暂无Key';

  @override
  String get multiKeyPageStatusActive => '正常';

  @override
  String get multiKeyPageStatusDisabled => '已关闭';

  @override
  String get multiKeyPageStatusError => '错误';

  @override
  String get multiKeyPageStatusRateLimited => '限速';

  @override
  String get multiKeyPageEdit => '编辑';

  @override
  String get multiKeyPageDelete => '删除';

  @override
  String get multiKeyPageDeleteSnackbarDeletedOne => '已删除 1 个 Key';

  @override
  String get multiKeyPageUndo => '撤回';

  @override
  String get multiKeyPageUndoRestored => '已撤回删除';

  @override
  String get multiKeyPageDuplicateKeyWarning => '该 Key 已存在';

  @override
  String multiKeyPageImportedSnackbar(int n) {
    return '已导入$n个key';
  }

  @override
  String get multiKeyPagePleaseAddModel => '请先添加模型';

  @override
  String get multiKeyPageDeleteErrorsConfirmTitle => '删除所有错误的 Key？';

  @override
  String get multiKeyPageDeleteErrorsConfirmContent => '这将移除所有状态为错误的 Key。';

  @override
  String multiKeyPageDeletedErrorsSnackbar(int n) {
    return '已删除 $n 个错误 Key';
  }

  @override
  String get multiKeyPageAlias => '别名';

  @override
  String get multiKeyPagePriority => '优先级（1–10）';

  @override
  String get multiKeyPageSave => '保存';

  @override
  String get multiKeyPageCancel => '取消';

  @override
  String get multiKeyPageAddHint => '请输入API Key（多个用逗号或空格分隔）';

  @override
  String get codeBlockPreviewButton => '预览';

  @override
  String get codeBlockDownloadButton => '下载';

  @override
  String get codeBlockDefaultLanguage => '代码';

  @override
  String get htmlPreviewNotSupportedOnLinux => 'Linux 暂不支持 HTML 预览';

  @override
  String get htmlPreviewLoadTimeout => '预览加载超时。';

  @override
  String get htmlPreviewLoadFailed => '预览加载失败。';

  @override
  String get htmlPreviewRetry => '重试';

  @override
  String codeBlockCollapsedLines(int n) {
    return '… 已折叠 $n 行';
  }

  @override
  String get mermaidExportFailed => '导出失败';

  @override
  String get mermaidPreviewOpen => '浏览器预览';

  @override
  String imageViewerPageSaveFailed(String error) {
    return '保存失败: $error';
  }

  @override
  String get imageViewerPageSaveSuccess => '已保存到相册';

  @override
  String get imageViewerPageSaveButton => '保存图片';

  @override
  String imageViewerPageShareFailed(String error) {
    return '分享失败: $error';
  }

  @override
  String imageViewerPageShareFailedOpenFile(String message) {
    return '无法分享，已尝试打开文件: $message';
  }

  @override
  String get desktopNavTranslateTooltip => '翻译';

  @override
  String get translatePagePasteButton => '粘贴';

  @override
  String get translatePageCopyResult => '复制结果';

  @override
  String get translatePageClearAll => '清空全部';

  @override
  String get translatePageInputHint => '输入要翻译的内容…';

  @override
  String get translatePageOutputHint => '翻译结果会显示在这里…';

  @override
  String get chatMessageWidgetStopTooltip => '停止';

  @override
  String get chatMessageWidgetTranslateTooltip => '翻译';

  @override
  String get defaultModelPageUseCurrentModel => '使用当前对话模型';

  @override
  String get defaultModelPageChatModelTitle => '聊天模型';

  @override
  String get defaultModelPageChatModelSubtitle => '全局默认的聊天模型';

  @override
  String get defaultModelPageTitleModelTitle => '标题总结模型';

  @override
  String get defaultModelPageTitleModelSubtitle => '用于总结对话标题的模型，推荐使用快速且便宜的模型';

  @override
  String get defaultModelPageSummaryModelTitle => '摘要模型';

  @override
  String get defaultModelPageSummaryModelSubtitle => '用于生成对话摘要的模型，推荐使用快速且便宜的模型';

  @override
  String get defaultModelPageTranslateModelTitle => '翻译模型';

  @override
  String get defaultModelPageTranslateModelSubtitle =>
      '用于翻译消息内容的模型，推荐使用快速且准确的模型';

  @override
  String get defaultModelPageOcrModelTitle => 'OCR 模型';

  @override
  String get defaultModelPageOcrModelSubtitle => '用于对图片执行文字识别的模型';

  @override
  String get defaultModelPageTitlePromptHint => '输入用于标题总结的提示词模板';

  @override
  String get defaultModelPageTranslatePromptHint => '输入用于翻译的提示词模板';

  @override
  String get defaultModelPageSummaryPromptHint => '输入用于生成摘要的提示词模板';

  @override
  String get defaultModelPageCompressModelTitle => '压缩模型';

  @override
  String get defaultModelPageCompressModelSubtitle => '用于压缩对话上下文的模型，推荐使用快速模型';

  @override
  String get defaultModelPageCompressPromptHint => '输入用于上下文压缩的提示词模板';

  @override
  String get defaultModelPageCompressBaseTemplate => '基础模板';

  @override
  String get defaultModelPageCompressReplaceTemplateTitle => '替换当前模板？';

  @override
  String get defaultModelPageCompressReplaceTemplateBody => '切换基础模板会替换当前的编辑内容。';

  @override
  String get defaultModelPageCompressReplaceTemplateConfirm => '替换';

  @override
  String get defaultModelPageAnswerReviewModelTitle => '自我审查模型';

  @override
  String get defaultModelPageAnswerReviewModelSubtitle => '启用自我审查时，用于审查初稿的模型';

  @override
  String get defaultModelPageAnswerReviewPromptHint => '输入自定义自我审查提示词';

  @override
  String defaultModelPageAnswerReviewPromptVars(
    String draftVar,
    String toolsVar,
  ) {
    return '可选变量：$draftVar、$toolsVar。请回复 PASS 或 REVISE。';
  }

  @override
  String defaultModelPageCompressVars(String contentVar, String localeVar) {
    return '变量：对话内容：$contentVar，语言：$localeVar';
  }

  @override
  String get assistantEditEmojiDialogTitle => '选择表情';

  @override
  String get assistantEditEmojiDialogHint => '输入或粘贴任意表情';

  @override
  String get importProviderSheetCancelButton => '取消';

  @override
  String get chatInputBarAiTeamTooltip => 'AI 团队';

  @override
  String get chatInputBarImageRatioTooltip => '图片比例';

  @override
  String get imageRatioOption1x1 => '1:1 正方形';

  @override
  String get imageRatioOption3x4 => '3:4 竖幅';

  @override
  String get imageRatioOption4x3 => '4:3 横幅';

  @override
  String get imageRatioOption16x9 => '16:9 宽屏';

  @override
  String get imageRatioOption9x16 => '9:16 竖式';

  @override
  String get imageRatioOption2x3 => '2:3 竖幅';

  @override
  String get imageRatioOption3x2 => '3:2 横幅';

  @override
  String get imageRatioOptionAuto => '自动（依来源）';

  @override
  String get aiTeamTitle => 'AI 团队';

  @override
  String get aiTeamEnable => '启用 AI 团队';

  @override
  String get aiTeamShareToolResults => '共享工具执行结果';

  @override
  String get aiTeamShareToolResultsSubtitle =>
      '将各阶段的工具调用与返回结果作为参考证据传递给后续审计与汇整模型';

  @override
  String get aiTeamProposerCount => '提案模型数量';

  @override
  String get aiTeamProposerModels => '提案模型';

  @override
  String get aiTeamAggregatorModel => '汇整模型';

  @override
  String get aiTeamAggregatorUseCurrent => '使用当前对话选中模型';

  @override
  String get aiTeamProposalPromptLabel => '提案模型提示词';

  @override
  String get aiTeamAggregatorPromptLabel => '汇整模型提示词';

  @override
  String get aiTeamResetPrompts => '重置为默认';

  @override
  String get aiTeamEmptyProposerSlot => '未设定（点击选择模型）';

  @override
  String get aiTeamFinalAnswerLabel => '协作过程';

  @override
  String aiTeamProposalLabel(int index) {
    return '提案 $index';
  }

  @override
  String get aiTeamStopped => 'AI 团队已停止';

  @override
  String aiTeamProposalInProgress(int current, int total) {
    return 'AI 团队执行中… 提案 $current/$total';
  }

  @override
  String get aiTeamThinkingLabel => '思考过程';

  @override
  String get aiTeamToolCallsLabel => '工具调用';

  @override
  String get aiTeamAggregatorLabel => '彙整回答';

  @override
  String get aiTeamRestoreDefaultPrompt => '恢复默认';

  @override
  String get aiTeamAggregatorUserPrompt => '请根据以上提案，整合出一个完整、连貫的最终回答。';

  @override
  String get aiTeamModeLabel => '协作模式';

  @override
  String get aiTeamModeParallel => '并列式 (MoA)';

  @override
  String get aiTeamModeChain => '链式 (CMoA)';

  @override
  String get aiTeamCriticCount => '审计模型数量';

  @override
  String get aiTeamCriticPromptLabel => '审计模型提示词';

  @override
  String aiTeamCriticLabel(int index) {
    return '审计 $index';
  }

  @override
  String get aiTeamProposerPromptLabelShort => '提案模型提示词';

  @override
  String get aiTeamAggregatorPromptLabelShort => '汇整模型提示词';

  @override
  String aiTeamCriticInProgress(int current, int total) {
    return 'AI 团队执行中… 审计 $current/$total';
  }

  @override
  String get chatMessageWidgetRegenerateConfirmTitle => '确认重新生成';

  @override
  String get chatMessageWidgetRegenerateConfirmContent =>
      '重新生成只会更新当前消息，不会删除下面的消息。确定要继续吗？';

  @override
  String get chatMessageWidgetRegenerateConfirmCancel => '取消';

  @override
  String get chatMessageWidgetRegenerateConfirmOk => '重新生成';

  @override
  String get titleModelThinkingTitle => '是否开启思考';

  @override
  String get greetingModelThinkingTitle => '是否开启思考';

  @override
  String get mcpServerEditSheetStdioOnlyDesktop => 'STDIO 仅在桌面端可用';

  @override
  String get mcpServerEditSheetStdioCommandRequired => 'STDIO 需要填写命令';

  @override
  String get mcpServerEditSheetPlaywrightPreset => 'Playwright（浏览器 QA）';

  @override
  String get mcpServerEditSheetPlaywrightPresetHint =>
      'STDIO · npx @playwright/mcp@latest — 截图、console 错误与点击验证。需要 Node.js 20+。';

  @override
  String get mcpServerEditSheetChromeDevtoolsPreset => 'Chrome DevTools（无头）';

  @override
  String get mcpServerEditSheetChromeDevtoolsPresetHint =>
      'STDIO · npx chrome-devtools-mcp@1.15.0 — 无头、隔离运行，支持截图与控制台检查。需要 Node.js 20+。';

  @override
  String get browserUseEnvironmentTitle => 'Browser Use 运行环境';

  @override
  String get browserUseStatusChecking => '正在检查 Chrome 与 Node.js…';

  @override
  String get browserUseStatusReady => '就绪';

  @override
  String get browserUseStatusMissingBrowser =>
      '未找到 Chrome / Chromium / Edge。请安装 Google Chrome，或在下方指定浏览器路径。';

  @override
  String get browserUseStatusMissingNode =>
      'PATH 中未找到 Node.js 20+（npx）。请先安装 Node.js。';

  @override
  String get browserUseStatusMissingBoth =>
      '未找到浏览器（Chrome/Chromium/Edge）与 Node.js（npx）。请先安装两者。';

  @override
  String get browserUseStatusUnsupported =>
      'Browser Use 仅支持 Windows、macOS 与 Linux。';

  @override
  String get browserUseExecutablePathLabel => '自定义浏览器可执行文件（可选）';

  @override
  String get browserUseExecutablePathHint => '留空则自动检测';

  @override
  String get browserUseRecheck => '重新检查';

  @override
  String get browserUseIsolatedNote =>
      '以 --isolated 无头运行：使用干净的浏览器配置，不含日常 Cookie 或登录状态。适合验证公开网页或本地开发服务器。';

  @override
  String get browserUseScopedToolsBadge => '按需内置工具：Chrome DevTools MCP';

  @override
  String get mcpTransportOptionStdio => 'STDIO';

  @override
  String get mcpServerEditSheetStdioCommandLabel => '命令';

  @override
  String get mcpServerEditSheetStdioArgumentsLabel => '参数';

  @override
  String get mcpServerEditSheetStdioWorkingDirectoryLabel => '工作目录（可选）';

  @override
  String get mcpServerEditSheetStdioEnvironmentTitle => '环境变量';

  @override
  String get mcpServerEditSheetStdioEnvNameLabel => '名称';

  @override
  String get mcpServerEditSheetStdioEnvValueLabel => '值';

  @override
  String get mcpServerEditSheetStdioAddEnv => '添加环境变量';

  @override
  String get mcpServerEditSheetCancel => '取消';

  @override
  String get sideDrawerDeleteConfirmTitle => '删除话题';

  @override
  String sideDrawerDeleteConfirmContent(String title) {
    return '确定要删除话题“$title”吗？此操作无法撤销。';
  }

  @override
  String get helloWorld => '你好，世界！';

  @override
  String get settingsPageDisplaySubtitle => '界面主题与字号等外观设置';

  @override
  String get settingsPageAssistantSubtitle => '默认项目与对话风格';

  @override
  String get settingsPageHotkeys => '快捷键';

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
  String get searchSettingsSheetClaudeDynamicSearchTitle => '模型内置搜索(新)';

  @override
  String get searchSettingsSheetClaudeDynamicSearchDescription =>
      '在支持的 Claude 官方模型上使用 `web_search_20260209`，支持动态过滤能力。';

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
  String get displaySettingsPageShowUpdatesSubtitle => '显示应用更新通知';

  @override
  String get displaySettingsPageMessageNavButtonsSubtitle => '滚动时显示快速跳转按钮';

  @override
  String get displaySettingsPageHapticsOnSidebarSubtitle => '打开/关闭侧边栏时启用触觉反馈';

  @override
  String get displaySettingsPageHapticsOnGenerateSubtitle => '生成消息时启用触觉反馈';

  @override
  String get displaySettingsPageAutoSwitchTopicsTitle => '自动切换话题';

  @override
  String get desktopDisplaySettingsTopicPositionTitle => '话题位置';

  @override
  String get desktopDisplaySettingsTopicPositionLeft => '左侧';

  @override
  String get desktopDisplaySettingsTopicPositionRight => '右侧';

  @override
  String get displaySettingsPageNewChatOnLaunchSubtitle => '应用启动时自动创建新对话';

  @override
  String get displaySettingsPageThemeColorTitle => '主题颜色';

  @override
  String get desktopSettingsFontsTitle => '字体设置';

  @override
  String get displaySettingsPageTrayTitle => '托盘';

  @override
  String get displaySettingsPageTrayShowTrayTitle => '显示托盘图标';

  @override
  String get displaySettingsPageTrayMinimizeOnCloseTitle => '关闭时最小化到托盘';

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
  String get settingsPageStatistics => '统计';

  @override
  String get statsPageTitle => '统计';

  @override
  String get statsPageRangeAllTime => '全部';

  @override
  String get statsPageRangeLast30Days => '最近 30 天';

  @override
  String get statsPageRangePreviousMonth => '上个月';

  @override
  String get statsPageRangePreviousQuarter => '上个季度';

  @override
  String get statsPageRangeCustom => '自定义';

  @override
  String get statsPageHeatmapTitle => '聊天热力图';

  @override
  String get statsPageHeatmapLess => '少';

  @override
  String get statsPageHeatmapMore => '多';

  @override
  String get statsPageSummaryTitle => '总览';

  @override
  String get statsPageTotalConversations => '总对话数';

  @override
  String get statsPageTotalMessages => '总消息数';

  @override
  String get statsPageInputTokens => '输入 Tokens';

  @override
  String get statsPageOutputTokens => '输出 Tokens';

  @override
  String get statsPageCachedTokens => '缓存 Tokens';

  @override
  String get statsPageLaunchCount => '应用启动次数';

  @override
  String get statsPageUsageTrendTitle => '用量趋势';

  @override
  String get statsPageModelUsageTitle => '模型使用率';

  @override
  String get statsPageAssistantUsageTitle => '项目使用率';

  @override
  String get statsPageModelColumn => '模型';

  @override
  String get statsPageAssistantColumn => '项目';

  @override
  String get statsPageMessagesColumn => '消息数';

  @override
  String get statsPageTopicsColumn => '对话数';

  @override
  String get statsPageEmptyTitle => '暂无统计数据';

  @override
  String get statsPageShowAllTooltip => '查看全部';

  @override
  String get statsPageClose => '关闭';

  @override
  String get statsPageUnknownProvider => '未知供应商';

  @override
  String get statsPageUnknownAssistant => '默认项目';

  @override
  String get statsPageUnknownModel => '未知模型';

  @override
  String get statsPageCustomRangeTitle => '自定义时间段';

  @override
  String get statsPageCustomRangeStart => '开始';

  @override
  String get statsPageCustomRangeEnd => '结束';

  @override
  String get statsPageCustomRangeCancel => '取消';

  @override
  String get statsPageCustomRangeApply => '应用';

  @override
  String tokenDetailTotalTokens(int count) {
    return '$count Tokens';
  }

  @override
  String get workspaceTitle => '工作区';

  @override
  String get workspaceNotSet => '未设置（使用默认私有目录）';

  @override
  String get workspaceChooseFolder => '选择文件夹';

  @override
  String get workspaceUseDefaultDirectory => '使用默认目录';

  @override
  String get workspaceClear => '清除工作区';

  @override
  String get workspaceDoNotUse => '不使用工作区';

  @override
  String get workspaceUseProjectDirectory => '使用项目默认目录';

  @override
  String get workspaceDefaultDirectorySettings => '默认工作目录';

  @override
  String get workspaceEnableToggle => '启用工作区';

  @override
  String get workspaceDisabledHint => '工作区未启用';

  @override
  String get workspaceDirectoryMenu => '工作区目录';

  @override
  String get workspaceToolsMenu => '工具';

  @override
  String get workspaceToolsTitle => '工具';

  @override
  String get workspaceToolsDescription => '已停用的工具不会提供给模型。工作区未启用时文件工具会关闭。';

  @override
  String get workspacePermissionsTitle => '权限';

  @override
  String get workspaceFilesOutsideAllowAllTitle => '工作区外的文件';

  @override
  String get workspaceFilesOutsideAllowAllSubtitle => '读取或写入工作区外时询问。开启后全部允许。';

  @override
  String get workspaceShellAllowAllTitle => 'Shell 命令';

  @override
  String get workspaceShellAllowAllSubtitle => '运行 Shell 命令前询问。开启后全部允许。';

  @override
  String get addonsWriteTodosSubtitle => '为多步骤任务维护待办清单';

  @override
  String get addonsAskUserSubtitle => '让助手在需要决策时向你提问';

  @override
  String get addonsSubagentSubtitle => '把可独立完成的子任务交给隔离的子代理，只收回结果';

  @override
  String get builtInToolWriteTodosName => '撰写待办';

  @override
  String get builtInToolAskUserName => '询问用户';

  @override
  String get builtInToolSubagentName => '子代理';

  @override
  String get workspaceDefaultDirectoryPrivate => '应用私有目录';

  @override
  String get workspaceUseAppPrivateDirectory => '使用 App 私有目录';

  @override
  String get workspaceDefaultDirectoryDescription => '此设置会应用到使用默认目录的项目与对话。';

  @override
  String get workspaceFiles => '文件';

  @override
  String get workspaceDiskUsageTitle => '磁盘用量';

  @override
  String workspaceDiskUsageSummary(String size, int count) {
    return '$size · $count 个文件';
  }

  @override
  String get workspaceDiskUsageHint => '仅计入工作区文件。';

  @override
  String get workspaceDiskUsageLoading => '正在计算工作区用量…';

  @override
  String get workspaceDiskUsageError => '无法计算此工作区的用量。';

  @override
  String workspaceDiskUsagePartial(int count) {
    return '仅部分扫描：停在 $count 个项目。';
  }

  @override
  String get workspaceDiskUsageRefresh => '刷新磁盘用量';

  @override
  String get workspaceToolsDeveloperWriteLimit =>
      '开发者模式会将单文件写入上限提高到 2 MB（默认 512 KB）。';

  @override
  String get workspaceSelectFolderDialogTitle => '选择工作区';

  @override
  String get workspaceFileBrowserEmpty => '此目录为空。';

  @override
  String workspaceFileBrowserReadError(Object error) {
    return '无法读取此目录：$error';
  }

  @override
  String workspaceFileBrowserOpenError(Object error) {
    return '无法打开项目：$error';
  }

  @override
  String get chatMessageWidgetShowInFolder => '显示所在文件夹';

  @override
  String get workspaceShowInFolderUnavailable => '此文件夹无法在系统文件管理器中打开。';

  @override
  String get chatMessageWidgetOpenExternally => '外部打开';

  @override
  String get chatMessageWidgetDownload => '下载';

  @override
  String get chatMessageWidgetFileActions => '文件操作';

  @override
  String get markdownTableLabel => '表格';

  @override
  String get markdownTableExportMarkdownButton => '导出 Markdown';

  @override
  String get markdownAlertNoteTitle => '注意';

  @override
  String get markdownAlertTipTitle => '提示';

  @override
  String get markdownAlertImportantTitle => '重要';

  @override
  String get markdownAlertWarningTitle => '警告';

  @override
  String get markdownAlertCautionTitle => '小心';

  @override
  String get mermaidImageTab => '图形';

  @override
  String get mermaidCodeTab => '代码';

  @override
  String get webView2NotAvailableTitle => 'WebView2 不可用';

  @override
  String get webView2NotAvailableMessage =>
      '系统缺少 Microsoft Edge WebView2 Runtime，无法在此显示内容。请安装 WebView2 Runtime 后重试，或改用外部浏览器打开。';

  @override
  String get webView2InstallAction => '安装 WebView2 Runtime';

  @override
  String get aboutPageAiContentPolicy => 'AI 内容政策';

  @override
  String get aiContentPolicyDisclaimer =>
      '回复由 AI 生成，可能不准确、过时、有偏见或不适当。在依赖重要信息前请务必自行查证。';

  @override
  String get aiContentPolicyReportAction => '打开 GitHub Issues';

  @override
  String get aiContentPolicyReportHint => '如需回报有害或不当内容，请到 GitHub 创建 Issue。';

  @override
  String get softStopMaxStepsNote => '运行已达步数上限并停止，发送消息即可继续。';

  @override
  String get softStopTokenBudgetNote => '运行已达 Token 预算并停止，发送消息即可继续。';

  @override
  String get modelDetailReasoningSectionTitle => '推理档位覆写';

  @override
  String get modelDetailReasoningModeInherited => '跟随内置规则';

  @override
  String get modelDetailReasoningModeCustom => '自定义';

  @override
  String get modelDetailReasoningDescription =>
      '覆写此模型可选的推理档位。除非模型缺少某些档位或拒收某个档位，否则建议保持\"跟随内置规则\"。';

  @override
  String get modelDetailReasoningEffortsLabel => '支持的档位';

  @override
  String get modelDetailReasoningOffFallbackLabel => '推理关闭时发送';

  @override
  String get modelDetailReasoningOffFallbackOmit => '省略该参数';

  @override
  String get modelDetailReasoningAlwaysThinking => '模型始终推理（隐藏关闭）';

  @override
  String get modelDetailReasoningStripSampling => '推理时剥离 temperature / top_p';

  @override
  String get modelDetailReasoningAdaptive => '自适应思考（Claude）';

  @override
  String get modelDetailReasoningResetToBuiltin => '重置为内置规则';

  @override
  String get modelDetailReasoningProbeButton => '自动检测档位';

  @override
  String get modelDetailReasoningProbeUnsupportedTransport =>
      '自动检测仅支持 OpenAI 兼容服务商';

  @override
  String get modelDetailReasoningProbeRunning => '正在检测档位…';

  @override
  String get modelDetailReasoningProbeFailed => '检测失败：模型不可达或未授权';

  @override
  String get modelDetailReasoningProbeResultTitle => '检测结果';

  @override
  String get modelDetailReasoningProbeApply => '套用检测到的档位';

  @override
  String get modelDetailReasoningProbeKeepCurrent => '保留当前设置';

  @override
  String get modelDetailReasoningProbeCancelled => '检测已取消';

  @override
  String get modelDetailReasoningWireLabel => '推理参数格式';

  @override
  String get modelDetailReasoningWireDescription =>
      '为此模型选择推理参数的写入格式。选错格式可能被供应商拒绝（400）。自定义 body 会覆盖此设置。';

  @override
  String get modelDetailReasoningWireAuto => '自动（依供应商判断）';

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
  String get modelDetailReasoningWireNone => '不送';

  @override
  String get modelDetailReasoningWireResponsesEffort => 'reasoning.effort';

  @override
  String get modelDetailReasoningWireClaudeBudget => 'thinking.budget_tokens';

  @override
  String get modelDetailReasoningWireClaudeAdaptive =>
      'adaptive + output_config.effort';

  @override
  String get modelDetailReasoningWireClaudeAdaptiveBetweenTools =>
      'adaptive／between_tools';

  @override
  String get modelDetailReasoningWireGeminiBudget => 'thinkingBudget';

  @override
  String get modelDetailReasoningWireGeminiLevel => 'thinkingLevel';

  @override
  String get modelDetailReasoningWireToggleOnlyNote => '此格式只对应开／关，不支持预算档位。';

  @override
  String get settingsPageSkills => '技能';

  @override
  String get skillsTitle => '技能';

  @override
  String get skillsPreloadTitle => '预载技能';

  @override
  String get skillsPreloadDescription =>
      '预先将技能描述载入 LLM 上下文，让模型可自行调用。关闭时仍可用 /skill 指令调用。';

  @override
  String skillsInstalledSection(int count) {
    return '已安装（$count）';
  }

  @override
  String get skillsEmptyMessage => '尚未安装技能。可新增、汇入或从 GitHub 下载。';

  @override
  String get skillsLoading => '载入技能中…';

  @override
  String get skillsLoadError => '技能载入失败';

  @override
  String get skillsAddTooltip => '新增技能';

  @override
  String get skillsAddTitle => '新增技能';

  @override
  String get skillsImportTooltip => '汇入技能档案';

  @override
  String skillsImportSuccess(int count) {
    return '已汇入 $count 个技能';
  }

  @override
  String get skillsImportFailed => '汇入失败';

  @override
  String get skillsGithubTooltip => '从 GitHub 下载';

  @override
  String get skillsDeleteTooltip => '删除技能';

  @override
  String skillsDeleteConfirm(String name) {
    return '删除技能「$name」？整个资料夹将被移除。';
  }

  @override
  String skillsDeleteSuccess(String name) {
    return '已删除技能「$name」';
  }

  @override
  String skillsDeleteShadowedProject(String name) {
    return '已删除全域技能「$name」，但工作区仍有同名专案技能（唯读）——输入列里的技能选单仍会显示它。';
  }

  @override
  String get skillsDeleteFailed => '删除失败';

  @override
  String skillsOverwriteConfirm(String name) {
    return '已有同名技能「$name」，要覆写吗？';
  }

  @override
  String get skillsConfirmButton => '确认';

  @override
  String get skillNameLabel => '名称';

  @override
  String get skillNameInvalid => '仅限小写字母、数字与单一连字号（例如 my-skill）。';

  @override
  String get skillDescriptionLabel => '描述';

  @override
  String get skillBodyLabel => '内容（Markdown）';

  @override
  String get skillScopeGlobal => '全域';

  @override
  String get skillScopeProject => '专案';

  @override
  String get skillSourceManual => '手动';

  @override
  String get skillSourceFile => '汇入';

  @override
  String get skillSourceGithub => 'GitHub';

  @override
  String get skillSourceExternal => '外部';

  @override
  String skillFilesCount(int count) {
    return '$count 个档案';
  }

  @override
  String get skillsFolderConfirmTitle => '安装技能资料夹';

  @override
  String skillsFolderConfirmFiles(int count) {
    return '此 SKILL.md 旁有 $count 个档案，要一并安装整个资料夹吗？';
  }

  @override
  String get skillsFolderConfirmHint => '取消则只汇入 SKILL.md（不含其他档案）。';

  @override
  String get skillsImportFolderTooltip => '导入技能资料夹';

  @override
  String get skillsImportFolderDialogTitle => '选择技能资料夹';

  @override
  String get skillsImportFolderConfirmTitle => '安装技能资料夹';

  @override
  String skillsImportFolderConfirmFiles(int count) {
    return '此资料夹有 $count 个档案，要一并安装为一个技能吗？';
  }

  @override
  String get skillsImportFolderConfirmHint => '取消则不汇入任何内容。';

  @override
  String get skillsImportFolderNoSkillMd => '所选资料夹中找不到 SKILL.md，未汇入任何内容。';

  @override
  String get skillsImportFolderMultipleSkills => '此资料夹包含多个技能，请选择单一技能资料夹。';

  @override
  String get skillsImportFolderUnreadable => '无法读取所选资料夹，未汇入任何内容。';

  @override
  String get skillsMobileFileImportNote =>
      'iOS 上汇入档案只会安装 SKILL.md；技能的附属档案请改用 GitHub 下载取得。';

  @override
  String get skillsMobilePickUnresolvedNote =>
      '读不到此档案所属的资料夹，只安装了 SKILL.md；要一并带入附属档案，请改从「内部存储空间」重新挑选同一个 SKILL.md，或改用 GitHub 下载。';

  @override
  String get skillsGithubDialogTitle => '从 GitHub 下载技能';

  @override
  String get skillsGithubRepoHint => 'owner/repo 或 GitHub 网址';

  @override
  String get skillsGithubListButton => '列出技能';

  @override
  String get skillsGithubListing => '读取储存库中…';

  @override
  String get skillsGithubDownloadButton => '下载';

  @override
  String skillsGithubDownloadSuccess(String name) {
    return '已安装技能「$name」';
  }

  @override
  String get skillsGithubError404 => '找不到储存库，可能是私人储存库。仅支援公开储存库。';

  @override
  String get skillsGithubRateLimit => '已达 GitHub API 速率限制（未验证每小时 60 次），请稍后再试。';

  @override
  String get skillsGithubInvalidRepo =>
      '储存库格式错误。请使用 owner/repo 或 github.com 网址。';

  @override
  String get skillsGithubNoSkills => '此储存库中没有含 SKILL.md 的资料夹。';

  @override
  String get skillsGithubTruncated => 'GitHub 回应已截断，部分技能可能未列出。';

  @override
  String get skillsGithubListFailed => '列出技能失败';

  @override
  String get skillsFormatHelp =>
      '技能是 .agents/skills/ 下包含 SKILL.md（YAML frontmatter，name 必须等于资料夹名）的资料夹，与 Claude Code 等其他工具相容。在聊天输入列输入 /skill <名称>，或点技能按钮即可载入。';

  @override
  String get skillsInvocationEmptyPlaceholder => '请按照上方载入的技能内容执行。';

  @override
  String skillsDesktopDeleteHint(String path) {
    return '全域技能位于 $path。该目录与 Claude Code 等其他工具共用，因此本应用不提供删除——请手动删除对应资料夹。';
  }

  @override
  String get skillsProjectHint => '专案技能从对话工作区的 .agents/skills/ 自动发现，为唯读。';

  @override
  String get skillsNoBackupNote => '技能是磁碟上的普通档案，不包含在备份中。';

  @override
  String get skillsOpenFolderTooltip => '开启技能资料夹';

  @override
  String get chatInputBarSkillsTooltip => '技能';

  @override
  String skillInvocationFailed(String name) {
    return '技能「$name」未安装';
  }

  @override
  String chatMessageWidgetSkillLoad(String name) {
    return '载入技能：$name';
  }

  @override
  String chatMessageWidgetSkillToken(String name) {
    return '技能：$name';
  }

  @override
  String chatMessageWidgetWebFetch(String url) {
    return '读取：$url';
  }

  @override
  String get searchWebFetchSectionTitle => '网页读取';

  @override
  String get searchWebFetchEnabledTitle => '启用网页读取';

  @override
  String get searchWebFetchEnabledDescription => '允许模型通过内置 web_fetch 工具读取网页内容。';

  @override
  String get searchWebFetchSourceTitle => '读取来源';

  @override
  String get searchWebFetchSourceLocal => '本机';

  @override
  String get searchWebFetchSourceFollow => '跟随搜索';

  @override
  String get searchWebFetchSourceProvider => '指定供应商';

  @override
  String get searchWebFetchAllowPostTitle => '允许 POST';

  @override
  String get searchWebFetchAllowPostDescription =>
      'POST 请求可能改变服务器状态。仅在需要调用 API 时开启。';

  @override
  String get searchWebFetchAllowPrivateHostsTitle => '允许内网地址';

  @override
  String get searchWebFetchAllowPrivateHostsDescription =>
      '仅在信任的网络环境中开启。开启后可访问本机与局域网服务。';

  @override
  String get searchWebFetchTier2Note => '使用供应商来源时，URL 会发送给该供应商，并按其方案计费。';

  @override
  String get addProviderSheetAccountTab => '账户登录';

  @override
  String get oauthSignInButton => '登录';

  @override
  String get oauthAddAnotherAccount => '添加账号';

  @override
  String get oauthWaitingBrowser => '正在等待浏览器完成登录，完成后请回到 OmniChat。';

  @override
  String get oauthOpenBrowserAgain => '重新打开登录页';

  @override
  String get oauthCancel => '取消';

  @override
  String get oauthManualHint => '粘贴授权码、code#state 或完整回调网址';

  @override
  String get oauthManualSubmit => '提交授权码';

  @override
  String get oauthManualWaiting => '自动回调未完成，请改从浏览器粘贴授权码。';

  @override
  String get oauthDeviceRequesting => '正在申请设备码…';

  @override
  String get oauthDeviceWaiting => '等待在设备页面确认…';

  @override
  String get oauthExchanging => '正在交换授权码…';

  @override
  String get oauthDeviceCodeHint => '请在供应商页面输入此代码：';

  @override
  String get oauthOpenDevicePage => '打开设备页面';

  @override
  String get oauthSignInFailed => '登录失败';

  @override
  String get oauthRiskNotice => '本功能以非官方客户端方式使用订阅账号，供应商条款可能变动，账号风险由您自行承担。';

  @override
  String get oauthDisabledNotice => '账户登录功能已关闭，请到账号页面开启后再登录。';

  @override
  String get oauthClaudeAccount => 'Claude 订阅账号';

  @override
  String get oauthGrokAccount => 'Grok 订阅账号';

  @override
  String get oauthKimiAccount => 'Kimi Code 订阅账号';

  @override
  String get oauthChatGptAccount => 'ChatGPT 订阅账号';

  @override
  String get oauthConnected => '已连接';

  @override
  String get oauthNotSignedIn => '未登录';

  @override
  String get oauthLoginRequired => '需要登录';

  @override
  String get oauthChatRecoveryReadyTitle => '可以重试';

  @override
  String oauthChatRecoveryBody(String provider) {
    return '$provider 的订阅账号登录已失效。请重新登录后按「重试」，本轮不会自动重送。';
  }

  @override
  String get oauthChatRecoveryNotice => '本轮因账号需要重新登录而中止。';

  @override
  String get oauthChatRecoverySignIn => '重新登录';

  @override
  String get oauthChatRecoveryRetry => '重试';

  @override
  String get oauthChatRecoveryDone => '已重新登录，按「重试」继续本轮。';

  @override
  String get oauthSignedIn => '已登录';

  @override
  String get oauthPlanLabel => '方案';

  @override
  String get oauthUsageSession => '5 小时窗口';

  @override
  String get oauthUsageMonthly => '30 天窗口';

  @override
  String get oauthUsageWindow => '用量窗口';

  @override
  String get oauthCopyCode => '复制代码';

  @override
  String get oauthAuthorizationCode => '授权码';

  @override
  String get oauthUsageWeekly => '每周窗口';

  @override
  String get oauthUsageScoped => '模型窗口';

  @override
  String get oauthUsageCredits => '额度用量';

  @override
  String get oauthUsageOnDemand => '按需用量';

  @override
  String get oauthUsageAdvisory => '估算用量';

  @override
  String get oauthUsageExtra => '额外用量';

  @override
  String oauthUsageResets(String time) {
    return '重置于 $time';
  }

  @override
  String get oauthStageRequestDeviceCode => '正在请求设备码';

  @override
  String get oauthStageWaitDeviceAuthorization => '等待授权确认';

  @override
  String get oauthStagePrepareBrowser => '打开登录页';

  @override
  String get oauthStageBrowserAuthorization => '等待登录页确认';

  @override
  String get oauthStageExchangeToken => '交换登录码';

  @override
  String get oauthStageRefreshToken => '刷新凭据';

  @override
  String get oauthTransportDns => '域名解析失败';

  @override
  String get oauthTransportTls => 'TLS 握手失败';

  @override
  String get oauthTransportProxy => '代理连接失败';

  @override
  String get oauthTransportConnection => '连接失败';

  @override
  String get oauthTransportConnectionTimeout => '连接超时';

  @override
  String get oauthTransportSendTimeout => '请求发送超时';

  @override
  String get oauthTransportReceiveTimeout => '响应超时';

  @override
  String get oauthTransportRequestTimeout => '请求超时';

  @override
  String get oauthRefreshUsage => '刷新用量';

  @override
  String get oauthSyncModels => '同步模型';

  @override
  String oauthSyncSuccess(int count) {
    return '模型已更新（$count 个）';
  }

  @override
  String get oauthSyncFailed => '模型同步失败';

  @override
  String oauthModelsTitle(int count) {
    return '模型（$count）';
  }

  @override
  String get oauthModelsEmpty => '尚未同步模型，请使用「同步模型」。';

  @override
  String get oauthPromptCaching => '提示缓存';

  @override
  String get oauthPromptCacheTtl5m => '5 分钟';

  @override
  String get oauthPromptCacheTtl1h => '1 小时';

  @override
  String get oauthEndpointLabel => '端点';

  @override
  String get oauthSignedInAccountId => '账号 ID';

  @override
  String get oauthLogout => '登出';

  @override
  String get oauthLogoutConfirm => '要登出此账号吗？已同步的模型清单会保留。';

  @override
  String get searchServiceNameAnySearch => 'AnySearch';

  @override
  String get searchServiceNameDeepSeekSearch => 'DeepSeek 搜索';

  @override
  String get searchServiceNameParallel => 'Parallel';

  @override
  String get searchServiceNameYou => 'You.com';

  @override
  String get searchServiceNameExaMcp => 'Exa MCP';

  @override
  String get searchProviderAnySearchDescription =>
      'AnySearch 统一搜索 API，无密钥也可使用免费额度。';

  @override
  String get searchProviderDeepSeekSearchDescription =>
      'DeepSeek 搜索 API，可选网页抓取，按成功调用计费。';

  @override
  String get searchProviderParallelDescription =>
      'Parallel AI 搜索，支持 fast／advanced 模式与网页抽取。';

  @override
  String get searchProviderYouDescription =>
      'You.com 搜索 API，支持 highlights／snippets 与网页内容。';

  @override
  String get searchProviderExaMcpDescription =>
      'Exa 托管的 MCP 服务，API 密钥可选，搜索与抓页共用一个端点。';

  @override
  String get searchServicesDialogMode => '模式';

  @override
  String get searchServicesDialogContentMode => '内容模式';

  @override
  String get searchServicesDialogZone => '区域';

  @override
  String get searchSettingsSheetBuiltinFetchTitle => '内置网页读取';

  @override
  String get searchSettingsSheetBuiltinFetchDescription =>
      '允许此供应商读取 URL。开启后会隐藏客户端的 web_fetch 工具，避免重复工具。';

  @override
  String get searchSettingsSheetBuiltinFetchCostNote => 'URL 会送到供应商，并由供应商计费。';

  @override
  String get searchSettingsSheetBuiltinFetchAdvanced => '高级设置';

  @override
  String get searchSettingsSheetBuiltinFetchSave => '保存';

  @override
  String get searchSettingsSheetWebFetchMaxContentTokens => '最大内容 token 数';

  @override
  String get searchSettingsSheetWebFetchMaxUses => '最大使用次数';

  @override
  String get searchSettingsSheetWebFetchAllowedDomains => '允许的域名（逗号分隔）';

  @override
  String get searchSettingsSheetWebFetchBlockedDomains => '封锁的域名（逗号分隔）';

  @override
  String get searchSettingsSheetWebFetchEngine => '引擎（OpenRouter，可选）';

  @override
  String get openCodeErrorMissingSession =>
      'OpenCode 因缺少会话标头而拒绝了请求，请更新 OmniChat。';

  @override
  String get openCodeErrorFreeTier => 'OpenCode 免费模型仅限官方客户端使用，请改用付费或 Go 模型。';

  @override
  String get openCodeErrorInsufficientBalance => 'OpenCode 余额不足。';

  @override
  String get openCodeErrorProtocolUnsupported =>
      '此模型不支持当前的 API 协议，请尝试启用 Responses API。';

  @override
  String get messageUsageTitle => '用量与成本';

  @override
  String get messageUsageTokens => 'Token';

  @override
  String get messageUsageCostSection => '成本';

  @override
  String get messageUsageFree => '免费';

  @override
  String get messageUsageAllowance => 'Go 配额';

  @override
  String get messageUsageListCost => '定价';

  @override
  String get messageUsageCost => '实际扣款';

  @override
  String get messageUsageEstimated => '估算';

  @override
  String get messageUsageBillingSource => '计费方式';

  @override
  String get messageUsageInputTokens => '输入';

  @override
  String get messageUsageOutputTokens => '输出';

  @override
  String get messageUsageReasoningTokens => '推理';

  @override
  String get messageUsageCacheReadTokens => '缓存读取';

  @override
  String get messageUsageCacheWrite5mTokens => '缓存写入 5m';

  @override
  String get messageUsageCacheWrite1hTokens => '缓存写入 1h';

  @override
  String get messageUsageProviderEstimate => '供应商定价估算';

  @override
  String get messageUsageReferenceEstimate => 'models.dev 参考估算';

  @override
  String get messageUsageByokFee => '服务费';

  @override
  String get messageUsageByokUpstreamNote => '上游模型费用由你的供应商另行收取。';

  @override
  String get messageUsageUnknown => '无法估算';

  @override
  String get messageUsageUnknownMissingPrice => '缺少价格数据';

  @override
  String get messageUsageUnknownIncompleteUsage => '用量或缓存明细不完整';

  @override
  String get messageUsageUnknownUnsupportedPricing => '不支持此计费方式';

  @override
  String get messageUsageUnknownUntrustedHost => '此端点没有可用的价格来源';

  @override
  String get messageUsageUnknownOAuthSubscription =>
      'OAuth 订阅端点不使用官方按 token 定价';

  @override
  String get messageUsageUnknownVertexAI => 'Vertex AI 暂不支持自动估算';

  @override
  String get messageUsagePriceSource => '价格来源';

  @override
  String get messageUsagePriceUpdated => '价格数据日期';

  @override
  String get messageUsagePriceModel => '计价模型';

  @override
  String get messageUsageTotalTokens => '总计';

  @override
  String messageUsageCacheHitRate(int percent) {
    return '缓存命中 $percent%';
  }

  @override
  String get messageUsageStatsTooltipHint => '点击查看用量明细';

  @override
  String get messageUsageEstimateDisclaimer =>
      '仅估算模型 token 费用，不含平台手续费、按次费、工具、搜索与媒体等费用。';

  @override
  String get messageUsageCacheWriteTokens => '缓存写入';

  @override
  String get messageUsageProviderEstimateShort => '估算';

  @override
  String get messageUsageCustomEstimate => '自定义单价估算';

  @override
  String get messageUsageCustomSource => '自定义单价';

  @override
  String get messageUsageMixedEstimate => '混合估算';

  @override
  String get messageUsageMixedSource => '混合（含实际扣款与估算）';

  @override
  String get messageUsageUnknownMixedRounds => '部分回合无法估算';

  @override
  String get messageUsageUnknownLegacy => '此消息没有完整用量／费用记录';

  @override
  String get modelDetailSheetPricingLabel => '模型单价';

  @override
  String get modelDetailSheetPricingUnit => 'USD / 1M';

  @override
  String get modelDetailSheetPricingInputLabel => '输入';

  @override
  String get modelDetailSheetPricingOutputLabel => '输出';

  @override
  String get modelDetailSheetPricingCacheReadLabel => '缓存读取';

  @override
  String get modelDetailSheetPricingCacheWriteLabel => '缓存写入';

  @override
  String get modelDetailSheetPricingCacheToggle => '缓存读取／写入单价';

  @override
  String get modelDetailSheetPricingAuto => '自动';

  @override
  String get modelDetailSheetPricingUnavailable => '尚无自动单价';

  @override
  String get modelDetailSheetPricingOverrideNote => '自定义单价仅用于估算；供应商回报的实际扣款仍优先。';

  @override
  String get modelDetailSheetPricingInvalid => '请输入有效的非负数单价';

  @override
  String get modelDetailSheetPricingTieredHint => '含长上下文分级';

  @override
  String get modelDetailSheetPricingTieredOverrideNote =>
      '已自定义的桶在所有分级皆使用固定单价；其余桶依自动分级计价。';

  @override
  String get modelDetailSheetPricingOAuthNote =>
      'OAuth 订阅端点可能没有自动单价；仍可手动输入自定义估算单价。';

  @override
  String get modelDetailSheetPricingOpenCodeNote =>
      'OpenCode 回报的实际扣款优先；自定义单价仅用于估算。';

  @override
  String get contextCostTotal => '对话费用';

  @override
  String get contextCostEstimated => '对话费用估算';

  @override
  String get contextCostPartial => '对话费用（不完整）';

  @override
  String get contextCostUnknown => '无法估算';

  @override
  String contextCostPartialKnown(String amount) {
    return '已计 $amount';
  }

  @override
  String contextCostUnknownCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条消息无法估算',
    );
    return '$_temp0';
  }

  @override
  String contextCostActualBreakdown(String actual, String estimated) {
    return '实际 $actual・估算 ~$estimated';
  }

  @override
  String contextCostByokFee(String amount) {
    return 'OpenRouter BYOK 服务费 $amount（上游另计）';
  }

  @override
  String contextCostGoAllowance(String amount) {
    return 'Go 额度 $amount';
  }

  @override
  String get contextCostNoUsage => '此对话尚无用量数据';

  @override
  String get storageSpaceSubCachePricing => '价格缓存';

  @override
  String get settingsPageMemory => '记忆';

  @override
  String get memorySettingsTitle => '记忆';

  @override
  String get memorySettingsMaxItemsTitle => '每类型注入条数';

  @override
  String memorySettingsMaxItemsSubtitle(int count) {
    return '当前上限：$count。超出的条目会让该类型改为摘要模式，模型可用 memory_read 分页查看。';
  }

  @override
  String get memorySettingsFullInjectionTitle => '全量注入';

  @override
  String get memorySettingsFullInjectionSubtitle => '勾选的类型不受每类型条数上限限制。';

  @override
  String get memorySettingsOrganizeModelTitle => '整理模型';

  @override
  String get memorySettingsOrganizeModelSubtitle => '仅供手动「整理记忆」使用。';

  @override
  String memorySettingsMigrated(int count) {
    return '已导入 $count 条旧版记忆';
  }

  @override
  String get memorySettingsCustom => '自定义…';

  @override
  String get memorySettingsGlobalEntriesTitle => '全局记忆';

  @override
  String get memorySettingsNotSet => '未设置';

  @override
  String get memorySettingsReset => '重置';

  @override
  String get memoryWriteScopeTitle => '写入范围';

  @override
  String get memoryWriteScopeAlwaysGlobal => '一律全局';

  @override
  String get memoryWriteScopeAlwaysAssistant => '一律本助手';

  @override
  String get memoryWriteScopeToolDefaultGlobal => '模型可选（默认全局）';

  @override
  String get memoryWriteScopeToolDefaultAssistant => '模型可选（默认本助手）';

  @override
  String get memoryDedupeTitle => '去重模式';

  @override
  String get memoryDedupeStrict => '严格（完全匹配）';

  @override
  String get memoryDedupeLlm => '智能（LLM 合并）';

  @override
  String get memoryOrganizeButton => '整理记忆';

  @override
  String get memoryOrganizeRunning => '整理中…';

  @override
  String get memoryOrganizeNoModel => '请先在设置 → 记忆选择整理模型。';

  @override
  String get memoryOrganizeNoModelShort => '未选模型';

  @override
  String get memoryOrganizeNoHistory => '此助手尚无对话记录。';

  @override
  String get memoryOrganizeFailed => '整理记忆失败，请稍后再试。';

  @override
  String get memoryOrganizeGated => '没有值得长期记录的新内容。';

  @override
  String memoryOrganizeSummary(int extracted, int merged, int skipped) {
    return '抽取 $extracted、合并 $merged、跳过 $skipped';
  }

  @override
  String get memoryArchivedTitle => '已归档';

  @override
  String get memoryRestore => '恢复';

  @override
  String get memoryDeleteForever => '永久删除';

  @override
  String get memoryEditType => '类型';

  @override
  String get memoryEditScope => '范围';

  @override
  String get memoryEditContentHint => '记忆内容';

  @override
  String get memoryTypeIdentity => '身份';

  @override
  String get memoryTypeWorkflow => '工作流程';

  @override
  String get memoryTypeVoice => '语气';

  @override
  String get memoryTypeInstruction => '指令';

  @override
  String get memoryScopeGlobal => '全局';

  @override
  String get memoryScopeAssistant => '助手';

  @override
  String get chatMessageWidgetMemoryRead => '读取记忆';

  @override
  String get chatMessageWidgetMemoryUpdate => '更新记忆';

  @override
  String get chatMessageWidgetMemoryEdit => '编辑记忆';

  @override
  String get chatMessageWidgetMemoryDelete => '归档记忆';

  @override
  String get devPreviewTitle => '网站预览';

  @override
  String get devPreviewMenuEntry => '预览网站';

  @override
  String get devPreviewOpenInPanel => '在预览面板打开';

  @override
  String get devPreviewEmptyTitle => '还没有打开任何页面';

  @override
  String get devPreviewEmptyHint =>
      '预览真正的页面，而不只是单个文件。CSS、JS、图片与字体都从工作区根目录加载，编辑后会自动刷新。';

  @override
  String get devPreviewEntryPoints => '此工作区中的 HTML 页面';

  @override
  String get devPreviewNoEntryPoints =>
      '尚未找到 HTML 文件。请让模型先创建 index.html，然后重新扫描。';

  @override
  String get devPreviewRescan => '重新扫描';

  @override
  String get devPreviewOpenFailed => '无法启动预览服务器。请确认工作区文件夹可访问后重试。';

  @override
  String get devPreviewSessionClosed => '预览服务器已停止，请重新打开预览。';

  @override
  String get devPreviewWorkspaceMissing => '请先为此对话启用工作区。';

  @override
  String get devPreviewNotSupported => 'Linux 不支持网站预览，请改用浏览器打开页面。';

  @override
  String get devPreviewConsoleTitle => '控制台';

  @override
  String get devPreviewConsoleErrors => '错误';

  @override
  String get devPreviewConsoleWarnings => '警告';

  @override
  String get devPreviewConsoleAll => '全部';

  @override
  String get devPreviewConsoleClear => '清除控制台';

  @override
  String get devPreviewConsoleClose => '隐藏控制台';

  @override
  String get devPreviewViewportDesktop => '桌面';

  @override
  String get devPreviewViewportTablet => '平板';

  @override
  String get devPreviewViewportMobile => '手机';

  @override
  String get contextUsageEstimatedBadge => '≈ 估算';

  @override
  String get toolNameFileRead => '读取文件';

  @override
  String get toolNameFileWrite => '写入文件';

  @override
  String get toolNameFileAppend => '追加内容';

  @override
  String get toolNameFileEdit => '编辑文件';

  @override
  String get toolNameFilePatch => '应用修补';

  @override
  String get toolNameFileDelete => '删除文件';

  @override
  String get toolNameFileList => '列出文件夹';

  @override
  String get toolNameFileMkdir => '创建文件夹';

  @override
  String get toolNameFileInfo => '文件信息';

  @override
  String get toolNameFileMove => '移动文件';

  @override
  String get toolNameFileCopy => '复制文件';

  @override
  String get toolNameFileSearch => '搜索文件';

  @override
  String get toolNameFileGrep => '搜索内容';

  @override
  String get toolNameFileViewImage => '查看图片';

  @override
  String get toolNameFileExtractText => '提取文档文字';

  @override
  String get toolNameFileExtractZip => '解压';

  @override
  String get toolNameFileCreatePdf => '创建 PDF';

  @override
  String get toolNameConsoleErrors => '读取控制台错误';

  @override
  String get toolNameShellRun => '执行 Shell 命令';

  @override
  String get toolNameSearchWeb => '联网搜索';

  @override
  String get toolNameWebFetch => '读取网页';

  @override
  String get toolNameSkill => '加载技能';

  @override
  String get toolNameRecentChatsSearch => '搜索历史对话';

  @override
  String get toolNameRecentChatsRead => '读取历史对话';

  @override
  String get toolNameBuiltinSearch => '模型内置搜索';

  @override
  String get toolNameIllustrate => '搜索图片';

  @override
  String get toolGroupRead => '读取与查看';

  @override
  String get toolGroupReadDescription => '打开、列出并查看工作区中的文件。';

  @override
  String get toolGroupWrite => '写入与编辑';

  @override
  String get toolGroupWriteDescription => '创建、编辑、修补与整理文件内容。';

  @override
  String get toolGroupSearch => '搜索';

  @override
  String get toolGroupSearchDescription => '按文件名查找文件，或搜索文件内容。';

  @override
  String get toolGroupOrganize => '整理';

  @override
  String get toolGroupOrganizeDescription => '删除、移动与复制文件或文件夹。';

  @override
  String get toolGroupDocuments => '文档';

  @override
  String get toolGroupDocumentsDescription => '提取文字、解压与输出 PDF。';

  @override
  String get toolGroupSystem => '系统';

  @override
  String get toolGroupSystemDescription => 'Shell 命令与实时预览的控制台输出。';

  @override
  String get toolGroupOther => '其他';

  @override
  String get toolGroupOtherDescription => '尚未归类的工具。';

  @override
  String get toolDescFilePatch => '以 Unified Diff 修补单个文件；「path」参数优先于 diff 头。';

  @override
  String get toolDescFileExtractText => '从 PDF、DOCX、PPTX、XLSX 逐页提取文字。';

  @override
  String get toolDescFileExtractZip => '在工作区内解压 .zip；逐条目校验边界。';

  @override
  String get toolDescFileCreatePdf => '将 Markdown 输出为 PDF，中文可正确显示。';

  @override
  String get toolDescConsoleErrors => '读取实时网站预览捕获的控制台错误。';

  @override
  String get chatMessageWidgetToolImageNotSent => '图片未传给模型';

  @override
  String get chatMessageWidgetToolImageNotSentModel => '当前模型不接受图片。';

  @override
  String get chatMessageWidgetToolImageNotSentSetting => '设置中的「发送工具结果图片」已关闭。';

  @override
  String get chatMessageWidgetToolImageNotSentTransport => '此提供商无法在工具结果中接收图片。';

  @override
  String get chatMessageWidgetToolImageNotSentUnavailable => '图片不存在、已更改或无法读取。';

  @override
  String get chatMessageWidgetToolImageNotSentProvider =>
      '提供商拒绝了图片内容，已改用纯文本重试。';

  @override
  String get chatMessageWidgetToolImageNotSentLimit => '已达到单次请求的图片上限。';

  @override
  String get chatMessageWidgetGeneratedImage => '生成的图片';

  @override
  String get toolNameShellExec => '执行 Shell 命令';

  @override
  String get androidShellTitle => 'Android Shell';

  @override
  String get androidShellPageTitle => 'Android Shell（PRoot）';

  @override
  String get androidShellStatusNotInstalled => '尚未安装';

  @override
  String get androidShellStatusNeedsRepair => '需要修复';

  @override
  String get androidShellStatusReady => '就绪';

  @override
  String get androidShellStatusInstalling => '安装中';

  @override
  String get androidShellStatusUnsupported => '此设备不支持';

  @override
  String get androidShellEnvironmentSubtitle =>
      '工作区 Shell 命令的 PRoot Ubuntu 环境。';

  @override
  String get androidShellInstall => '安装';

  @override
  String get androidShellRepair => '重新安装';

  @override
  String get androidShellCancel => '取消';

  @override
  String get androidShellRemove => '移除';

  @override
  String get androidShellRemoveTitle => '移除 Android Shell？';

  @override
  String get androidShellRemoveMessage =>
      '这会删除已安装的 Ubuntu rootfs 与运行时文件。工作区文件不受影响。';

  @override
  String get androidShellRemoveConfirm => '移除';

  @override
  String get androidShellVersion => '安装于';

  @override
  String get androidShellDiskUsage => '已安装大小';

  @override
  String get androidShellFreeSpace => '可用空间';

  @override
  String get androidShellInstalling => '正在安装 Android Shell…';

  @override
  String get androidShellStageVerify => '验证安装包…';

  @override
  String get androidShellStageExtract => '解压 rootfs…';

  @override
  String get androidShellStagePatch => '配置 rootfs…';

  @override
  String get androidShellStageActivate => '启用 rootfs…';

  @override
  String get androidShellStageReady => '就绪';

  @override
  String get androidShellForegroundOnly => '仅限前台';

  @override
  String get androidShellForegroundOnlyBody =>
      '一次只能运行一个命令。不支持后台任务；关闭 App 可能会停止正在运行的命令。';

  @override
  String get androidShellNotSandbox => '这不是安全沙盒';

  @override
  String get androidShellNotSandboxBody =>
      '命令以 App 权限运行，可访问已挂载的工作区。请只批准你信任的命令。';

  @override
  String get androidShellExternal => '共享存储限制';

  @override
  String get androidShellExternalBody =>
      '外部工作区可读写，但不支持执行权限与符号链接（FUSE noexec）。请把脚本与构建放在 App 私有工作区。若外部工作区无法读取，请到 Android 设置 → 特殊应用权限 → 所有文件访问权限开启。';

  @override
  String get androidShellLicenses => '第三方声明';

  @override
  String get androidShellLicensesBody =>
      'PRoot（GPL-2.0-or-later）、libtalloc（LGPL-3.0-or-later）、libandroid-shmem（Apache-2.0）与 Ubuntu Base rootfs。来源与许可详见 THIRD_PARTY_NOTICES.md。';

  @override
  String get androidShellUnsupportedBody =>
      '此版本需要 arm64 Android 设备与 PRoot 原生库；其他设备不会启用此工具。';

  @override
  String androidShellInstallFailed(String error) {
    return 'Android Shell 安装失败：$error';
  }

  @override
  String get composerQueueTooltip => '排入队列 (Enter)';

  @override
  String get composerSendNowTooltip => '立即插入 (Ctrl/Cmd+Enter)';

  @override
  String get composerSendNowAttachmentsHint => '含附件，只能排入队列';

  @override
  String get composerSendNowCommandHint => '斜线指令只能排入队列';

  @override
  String get composerSendNowDelegationHint => '子代理 @提及 只能排入队列';

  @override
  String get composerSendNowConversationHint => '对话引用只能排入队列';

  @override
  String get composerSendNowTeamHint => 'AI Team 进行中无法插入';

  @override
  String queueDockTitle(int n) {
    return '$n 则排队中';
  }

  @override
  String get queueDockPausedHint => '已暂停——停止后不自动续送，按「继续」或另行送出解除';

  @override
  String get queueDockResume => '继续';

  @override
  String get queueDockSendNow => '立即插入';

  @override
  String get queueDockSendNowIdle => '生成中才能插入';

  @override
  String get queueDockEdit => '编辑文字';

  @override
  String get queueDockEditSave => '保存';

  @override
  String get queueDockRemove => '移除';

  @override
  String get queueDockPromote => '移到最前';

  @override
  String get queueDockSendFailed => '队列消息送出失败，已放回队首';

  @override
  String subagentTraceMore(String count) {
    return '（另有 $count 条）';
  }

  @override
  String get subagentTraceTitle => '辅助代理轨迹';

  @override
  String subagentTraceSteps(String count) {
    return '$count 步';
  }

  @override
  String subagentTraceToolCalls(String count) {
    return '$count 次调用';
  }

  @override
  String subagentTraceTokens(String tokens) {
    return '$tokens tokens';
  }

  @override
  String get subagentTraceEmpty => '没有记录到工具调用。';

  @override
  String get subagentTraceRunning => '执行中…';

  @override
  String subagentTraceStepMeta(String ms, String chars) {
    return '$ms 毫秒 · $chars 字符';
  }

  @override
  String subagentTraceRunningTool(String tool) {
    return '正在执行 $tool…';
  }

  @override
  String subagentDelegatedTo(String name) {
    return '已委派给 $name';
  }

  @override
  String get subagentDelegatedContinue => '继续';

  @override
  String get subagentDelegatedContinueHint => '在这个 session 继续追问';

  @override
  String get subagentDelegatedFailed => '子代理未能完成此任务。';

  @override
  String get subagentDelegatedEmpty => '子代理没有回传结果。';

  @override
  String get toolNameDelegateSubagent => '子代理委派';

  @override
  String get subagentProfilesTitle => '子代理设定档';

  @override
  String get subagentProfilesDescription =>
      '具名辅助代理决定 spawn_subagent 可用的工具、权限与模型。';

  @override
  String get subagentMaxConcurrencyTitle => '最大并行数';

  @override
  String get subagentMaxConcurrencySubtitle =>
      '仅纯读取辅助代理（文件与网页读取）可在同一工作区并行；写入、MCP 工具与终端任务一律串行，供应商回传 HTTP 429 时自动降回一次一个。';

  @override
  String get subagentMaxConcurrencySerialOption => '1 · 串行';

  @override
  String get subagentProfileNew => '新增设定档';

  @override
  String get subagentProfileEdit => '编辑设定档';

  @override
  String get subagentProfileName => '名称';

  @override
  String get subagentProfileNameHint => '例如：测试运行器';

  @override
  String get subagentProfileDescriptionLabel => '说明';

  @override
  String get subagentProfileInstructions => '指示';

  @override
  String get subagentProfileInstructionsHint => '附加到辅助代理系统提示词的指引。';

  @override
  String get subagentProfileAllowedTools => '允许的工具';

  @override
  String get subagentProfileToolsAll => '所有工具';

  @override
  String get subagentProfileToolsCustom => '仅允许勾选的工具';

  @override
  String get subagentProfileToolsNone => '不使用任何工具';

  @override
  String get subagentProfileToolsNoneShort => '无工具';

  @override
  String get subagentProfileToolsScopedMcp => 'Chrome DevTools';

  @override
  String get subagentProfileToolsAllHint =>
      '允许所有符合条件的子工具（即使开启「只读」，读取与 search_web／web_fetch 等联网工具仍可使用）。';

  @override
  String get subagentProfileToolsCustomHint => '仅允许下方勾选或手动填入的工具，其余工具一律封锁。';

  @override
  String get subagentProfileToolsNoneHint => '停用此设定档的所有工具（仅依提示词与继承的上下文进行纯推理）。';

  @override
  String get subagentProfileToolsScopedOnly => '仅使用 Chrome DevTools';

  @override
  String get subagentProfileToolsScopedOnlyHint =>
      '只使用按需的 Chrome DevTools MCP 工具，不附加任何父工具。若还需要工作区上下文，可在下方勾选只读工具。';

  @override
  String get subagentProfileToolsCustomEmptyWarning =>
      '尚未勾选或填入任何工具——现在保存将会停用此设定档的所有工具。';

  @override
  String get subagentProfileReadOnly => '只读';

  @override
  String get subagentProfileReadOnlySubtitle =>
      '一律封锁写入、shell 与记忆写入工具；读取与联网工具除非下方限制，否则仍可使用。';

  @override
  String get subagentProfileModel => '模型';

  @override
  String get subagentProfileProvider => '供应商';

  @override
  String get subagentProfileFollowConversation => '跟随对话';

  @override
  String get subagentProfileMaxSteps => '最大步数';

  @override
  String get subagentProfileMaxStepsHint => '默认 50（留空使用默认值）';

  @override
  String get subagentProfileTokenBudget => 'Token 预算';

  @override
  String get subagentProfileTokenBudgetHint => '不限制（留空为不限）';

  @override
  String get subagentProfileDelete => '删除';

  @override
  String get subagentProfileDeleteConfirm => '删除这个设定档？';

  @override
  String get subagentProfileDuplicate => '复制';

  @override
  String get subagentProfileReset => '恢复预设';

  @override
  String get subagentProfileSave => '保存';

  @override
  String get subagentProfileCancel => '取消';

  @override
  String get subagentProfileBuiltIn => '内建';

  @override
  String get subagentProfileCustom => '自订';

  @override
  String get subagentProfileNameRequired => '请输入名称。';

  @override
  String get subagentProfileIdInvalid => 'ID 只能是小写字母、数字、- 或 _（最多 40 字）。';

  @override
  String get subagentProfileIdInUse => '已有同名 profile，请换一个名称。';

  @override
  String get subagentProfileModelPair => '请同时选择供应商与模型，或选择跟随对话。';

  @override
  String get subagentProfileCustomTools => '其他工具名称';

  @override
  String get subagentProfileCustomToolsHint => '以逗号分隔；可加入 MCP 或记忆工具。';

  @override
  String get subagentProfileWriteBlocked => '只读模式会封锁此工具。';

  @override
  String get subagentProfileProviderMissing => '所选供应商已停用或不存在，请改选其他供应商或跟随对话。';

  @override
  String get subagentProfileNoEnabledModels => '此供应商没有已启用的模型。请先到「供应商」新增或启用模型。';

  @override
  String get subagentProfileModelUnavailable => '此模型已停用，请选择其他模型。';

  @override
  String get subagentProfileMaxStepsRange => '最大步数必须是正整数。';

  @override
  String get subagentProfileTokenBudgetRange => 'Token 预算必须是正整数。';

  @override
  String get subagentProfileValueTooLong => '此字段内容过长。';

  @override
  String get subagentProfileIdReserved => '此 ID 为内置 profile 保留。';

  @override
  String get subagentProfileLimitReached => '已达上限（20 个设定档）。';

  @override
  String subagentProfileToolsCount(String count) {
    return '$count 个工具';
  }

  @override
  String get addonsSubagentEnable => '启用子代理';

  @override
  String addonsSubagentProfileCount(String count) {
    return '$count 个子代理';
  }

  @override
  String get addonsSubagentPickHint => '选择子代理以插入 @提及。';

  @override
  String get subagentProfileContextMode => '上下文继承';

  @override
  String get subagentProfileContextNone => '隔离（不继承）';

  @override
  String get subagentProfileContextToolResults => '仅工具执行结果';

  @override
  String get subagentProfileContextConversationOnly => '仅对话脉络';

  @override
  String get subagentProfileContextConversation => '对话脉络与工具结果';

  @override
  String get subagentProfileContextFull => '完整继承（Prompt Cache）';

  @override
  String get subagentProfileContextNoneHint => '完全隔离，仅接收任务说明与工作区简报。';

  @override
  String get subagentProfileContextToolResultsHint =>
      '共享父代理的工具执行结果但不含推理文字（最适合审查角色）。';

  @override
  String get subagentProfileContextConversationOnlyHint =>
      '仅共享近期对话脉络的预算快照，不含原始工具输出。';

  @override
  String get subagentProfileContextConversationHint =>
      '共享近期对话脉络与工具结果的预算快照（会消耗更多 token）。';

  @override
  String get subagentProfileContextFullHint =>
      '原样继承父对话提示词、工具与记忆以共享同模型 Prompt Cache（跨模型时自动降级为对话脉络与工具结果）。';

  @override
  String get composerAutocompleteNoSkills => '没有匹配的技能';

  @override
  String get composerAutocompleteNoSubagents => '没有匹配的子代理';

  @override
  String get composerAutocompleteNoConversations => '没有匹配的对话';

  @override
  String get composerAutocompleteConversations => '对话';

  @override
  String get composerAutocompleteConversationsHint => '引用先前的对话';

  @override
  String get toolNameReadConversation => '读取对话';

  @override
  String get defaultModelPageImageModelTitle => '图片生成模型';

  @override
  String get defaultModelPageImageModelSubtitle =>
      '供 generate_image 工具使用。支持 OpenAI 兼容图片模型、Gemini Nano Banana（Nano Banana 3 支持 8K 与透明背景）、xAI Grok Imagine、Seedream（方舟）、Qwen-Image 与 OpenRouter 图片模型。';

  @override
  String get defaultModelPageImageModelNone => '未设置 — 需要时再选择模型';

  @override
  String get defaultModelPageImageModelUnavailable => '所选模型无法用于图片生成，请选择其他模型。';

  @override
  String get defaultModelPageImageModelEmpty =>
      '没有兼容的图片模型。请先在供应商设置中加入图片模型（OpenAI 兼容、Gemini Nano Banana、xAI Grok Imagine、Seedream、Qwen-Image 或 OpenRouter）。';

  @override
  String get defaultModelPageImageModelEditUnsupported =>
      '所选模型可以生成图片，但不能使用来源图片。请选择支持参考图的模型。';

  @override
  String get builtInToolGenerateImageName => '图片生成';

  @override
  String get addonsGenerateImageSubtitle => '生成图片，或以来源图片作为参考。';

  @override
  String get addonsGenerateImageNoModel => '未选模型';

  @override
  String get toolNameGenerateImage => '生成图片';

  @override
  String get imageToolSelectModelTitle => '选择图片模型';

  @override
  String get imageToolSelectModelBody => '请选择一个图片模型以继续。该模型只用于图片生成与以图生图。';

  @override
  String get imageToolSelectModelButton => '选择模型';

  @override
  String imageToolSelectedModel(String model) {
    return '已选择：$model';
  }

  @override
  String get imageToolRetryButton => '重试';

  @override
  String get imageToolNoCompatibleModels => '没有兼容的图片模型。请在供应商设置中加入。';

  @override
  String get imageToolOpenProviderSettings => '打开供应商设置';

  @override
  String imageToolSourceCount(int count) {
    return '附带 $count 张来源图片';
  }

  @override
  String get imageToolResendHint => '已选择模型。请重新发送请求以继续。';

  @override
  String get subagentProfileImageGeneration => '图片生成';

  @override
  String get subagentProfileImageGenerationSubtitle =>
      '允许此设定档调用 generate_image。使用「设定 > 默认模型」中的模型。只读设定档无法使用。';

  @override
  String get subagentProfileImageGenerationNoModel =>
      '尚未选择图片模型。请先在默认模型中选择，再使用此设定档。';

  @override
  String get sketchTooltip => '草图';

  @override
  String get sketchTitle => '草图';

  @override
  String get sketchInsert => '插入';

  @override
  String get sketchCancel => '取消';

  @override
  String get sketchDiscardTitle => '舍弃草图？';

  @override
  String get sketchDiscardBody => '你的绘画内容将会遗失。';

  @override
  String get sketchDiscardConfirm => '舍弃';

  @override
  String get sketchUndo => '撤销';

  @override
  String get sketchRedo => '重做';

  @override
  String get sketchClear => '清空';

  @override
  String get sketchClearConfirmTitle => '清空画布？';

  @override
  String get sketchClearConfirmBody => '你可以用撤销按钮还原。';

  @override
  String get sketchPaper => '画布';

  @override
  String get sketchPaperSquare => '正方形 (1:1)';

  @override
  String get sketchPaper4x3 => '横式 (4:3)';

  @override
  String get sketchPaper3x4 => '直式 (3:4)';

  @override
  String get sketchPaper16x9 => '宽屏 (16:9)';

  @override
  String get sketchPaper9x16 => '竖屏 (9:16)';

  @override
  String get sketchPaperFit => '符合画面';

  @override
  String get sketchBackground => '底图';

  @override
  String get sketchBackgroundPick => '使用照片';

  @override
  String get sketchBackgroundRemove => '移除底图';

  @override
  String get sketchBackgroundDecodeFailed => '无法加载这张图片。';

  @override
  String get sketchBackgroundTooLarge => '图片过大（上限 20 MB）。';

  @override
  String get sketchToolPen => '钢笔';

  @override
  String get sketchToolMarker => '马克笔';

  @override
  String get sketchToolFlat => '平头笔';

  @override
  String get sketchToolCalligraphy => '毛笔';

  @override
  String get sketchToolHighlighter => '荧光笔';

  @override
  String get sketchToolDashed => '虚线';

  @override
  String get sketchToolEraser => '橡皮擦';

  @override
  String get sketchToolText => '文字';

  @override
  String get sketchToolSelect => '选取';

  @override
  String get sketchWidth => '粗细';

  @override
  String get sketchCustomColor => '自定义颜色';

  @override
  String get sketchTextHint => '输入文字';

  @override
  String get sketchTextConfirm => '完成';

  @override
  String get sketchDeleteSelection => '删除所选';

  @override
  String get sketchCanvasLabel => '绘图区';

  @override
  String get sketchEmptyHint => '在这里画点什么';

  @override
  String get sketchAnnotateHint => '在原图上圈画';

  @override
  String get sketchExporting => '导出中…';

  @override
  String get sketchCanvasFull => '画布已满。';

  @override
  String get sketchExportFailed => '草图导出失败。';

  @override
  String get sketchExportTooLarge => '草图太大。';

  @override
  String sketchSaveFailed(String error) {
    return '无法保存草图：$error';
  }

  @override
  String get sketchAnnotateTooltip => '在这张图片上绘图';

  @override
  String get sketchAnnotateUnsupported => '这张图片无法标注。';

  @override
  String get sketchChangePaperConfirmTitle => '变更画布？';

  @override
  String get sketchChangePaperConfirmBody => '变更画布或底图会清空内容，且无法撤销。';

  @override
  String get sketchChangePaperConfirm => '继续';

  @override
  String get sketchToolCrop => '裁剪';

  @override
  String get sketchCropTitle => '裁剪图片';

  @override
  String get sketchCropApply => '应用';

  @override
  String get sketchCropReset => '重置';

  @override
  String get sketchCropRatioFree => '自由';

  @override
  String get sketchCropRatioOriginal => '原始';

  @override
  String get sketchWidthThin => '细';

  @override
  String get sketchWidthMedium => '中';

  @override
  String get sketchWidthThick => '粗';

  @override
  String get videoModelBadge => '视频';

  @override
  String get videoComposerHintNoContext => '描述视频内容（每次生成独立，不读取对话历史）';

  @override
  String get videoOptionAspectRatio => '画面比例';

  @override
  String get videoOptionDuration => '时长';

  @override
  String get videoOptionResolution => '分辨率';

  @override
  String get videoOptionAuto => '自动';

  @override
  String get videoOptionAutoFromFirstFrame => '自动（依首帧）';

  @override
  String get videoInputModeTitle => '素材用途';

  @override
  String get videoInputModeText => '纯文字';

  @override
  String get videoInputModeFrames => '首尾帧';

  @override
  String get videoInputModeReferences => '参考图';

  @override
  String get videoFirstFrame => '首帧';

  @override
  String get videoLastFrame => '尾帧';

  @override
  String videoReferenceCount(int count, int max) {
    return '$count/$max';
  }

  @override
  String get videoGenerateButton => '生成视频';

  @override
  String get videoJobSubmitting => '提交中…';

  @override
  String get videoJobGenerating => '视频生成中…';

  @override
  String get videoJobDownloading => '下载视频中…';

  @override
  String get videoJobSucceeded => '视频已完成';

  @override
  String get videoJobFailed => '生成失败';

  @override
  String get videoJobCancelled => '已取消生成';

  @override
  String get videoJobInterrupted => '生成已中断';

  @override
  String get videoJobCancel => '取消';

  @override
  String get videoJobRetryDownload => '重新下载';

  @override
  String get videoJobRegenerate => '重新生成';

  @override
  String get videoJobRegenerateCostHint => '重新生成会创建新任务，可能再次计费。';

  @override
  String get videoJobOpenFailed => '无法打开视频';

  @override
  String get videoJobFileMissing => '本地视频文件已不存在';

  @override
  String get videoJobStillGenerating => '视频仍在生成中';

  @override
  String get videoSourceTooLarge => '来源图片超过大小限制（单张最多 10 MB，合计最多 20 MB）';

  @override
  String get videoFirstFrameRequired => '请先选择首帧';

  @override
  String get videoModelUnavailable => '此视频模型当前不可用，请检查供应商设置';

  @override
  String get videoErrorAuth => '视频服务认证失败，请检查供应商 API 密钥';

  @override
  String get videoErrorQuota => '视频额度或余额不足';

  @override
  String get videoErrorRateLimit => '视频服务触发速率限制，请稍后重试';

  @override
  String get videoErrorFailed => '视频生成失败';

  @override
  String get videoJobLocalQueued => '本地排队中';

  @override
  String get videoJobRemoteQueued => '云端排队中';

  @override
  String get videoConversationGenerating => '视频生成中';

  @override
  String get videoConversationDone => '视频已完成';

  @override
  String get videoSaveAs => '另存为…';

  @override
  String get videoShowInFolder => '在文件夹中显示';

  @override
  String get videoLoadPrompt => '加载 prompt 修改';

  @override
  String get videoSwapFrames => '对调首尾帧';

  @override
  String get videoSendBlockedTextStreaming => '请先停止或等待当前文字回复';

  @override
  String get videoDocumentNotSupported => '视频模型不支持文件附件，请移除后再提交';

  @override
  String videoBudgetUsage(String used, String max) {
    return '$used / $max MB';
  }

  @override
  String get videoProtocolLabel => '视频协议';

  @override
  String get videoProtocolAuto => '自动';

  @override
  String get videoProtocolArk => 'Ark Video';

  @override
  String get videoProtocolRelayHint =>
      '此模型可能位于自建 relay；若要使用 Ark 视频协议，请在高级设置选择 Ark Video';

  @override
  String get videoImageSourceTitle => '选择图片来源';

  @override
  String get videoErrorRestoredInterrupted => '应用关闭时生成已中断，请重新生成';

  @override
  String get videoErrorTaskExpired => '远程视频任务已过期';

  @override
  String videoDurationSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get videoOptionNotSupported => '所选模型不支持此选项';

  @override
  String get videoImageNotSupported => '此模型无法使用附加的图片，请移除或切换素材用途';

  @override
  String get videoImageSlotFull => '首尾帧槽位已满';

  @override
  String get videoReferenceLimit => '已达参考图上限，多余图片已忽略';

  @override
  String get videoJobPlay => '播放';

  @override
  String get videoJobShare => '分享';

  @override
  String get videoJobMore => '更多';

  @override
  String get videoJobCopyPrompt => '复制 prompt';

  @override
  String get videoJobDelete => '删除';

  @override
  String get videoJobPrompt => '提示词';

  @override
  String get videoJobOptions => '选项';

  @override
  String get videoJobModel => '模型';

  @override
  String videoJobMissingSources(int count) {
    return '部分来源图片已不在磁盘上（$count 张）';
  }

  @override
  String get videoJobDeleteTitle => '删除视频？';

  @override
  String get videoJobDeleteBody => '这会删除视频、prompt 与本地文件';

  @override
  String get storageSpaceCategoryVideos => '视频';
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String get settingsPageTitle => '設定';

  @override
  String get settingsPageGeneralSection => '通用設定';

  @override
  String get settingsPageColorMode => '顏色模式';

  @override
  String get settingsPageDarkMode => '深色';

  @override
  String get settingsPageLightMode => '淺色';

  @override
  String get settingsPageSystemMode => '跟隨系統';

  @override
  String get settingsPageDisplay => '顯示設定';

  @override
  String get settingsPageAssistant => '專案';

  @override
  String get settingsPageModelsServicesSection => '模型與服務';

  @override
  String get settingsPageDefaultModel => '預設模型';

  @override
  String get settingsPageProviders => '供應商';

  @override
  String get settingsPageSearch => '搜尋服務';

  @override
  String get settingsPageTts => '語音朗讀';

  @override
  String get settingsPageVoiceServices => '語音服務';

  @override
  String get settingsPageVoiceCall => '即時語音通話';

  @override
  String get settingsPageStt => '語音辨識';

  @override
  String get settingsPageMcp => 'MCP';

  @override
  String get settingsPageQuickPhrase => '快捷短语';

  @override
  String get settingsPageInstructionInjection => '指令注入';

  @override
  String get settingsPageAiTeam => 'AI 團隊';

  @override
  String get settingsPageAiTeamDescription => 'Mixture of Agents';

  @override
  String get settingsPageApproval => '審批與安全';

  @override
  String get settingsPageApprovalDescription => '工具審批政策';

  @override
  String get settingsPageNetworkProxy => '網絡代理';

  @override
  String get settingsPageDataSection => '資料設定';

  @override
  String get settingsPageBackup => '資料備份';

  @override
  String get settingsPageChatStorage => '聊天記錄儲存';

  @override
  String get settingsPageAboutSection => '關於';

  @override
  String get settingsPageAbout => '關於';

  @override
  String get settingsPageBackButton => '返回';

  @override
  String get settingsPageWarningMessage => '部分服務未設定，某些功能可能不可用';

  @override
  String get settingsPageCalculating => '統計中…';

  @override
  String settingsPageFilesCount(int count, String size) {
    return '共 $count 個檔案 · $size';
  }

  @override
  String get homePageCancel => '取消';

  @override
  String get homePageDelete => '刪除';

  @override
  String get aboutPageVersion => '版本';

  @override
  String get aboutPageSystem => '系統';

  @override
  String get aboutPageAppDescription => '開源 AI 專案';

  @override
  String get aboutPageLicense => '授權';

  @override
  String get aboutPageOpenSourceLicenses => '開源授權聲明';

  @override
  String get aboutPageEasterEggButton => '好的';

  @override
  String get requestLogSettingTitle => '請求日誌列印';

  @override
  String get requestLogSettingSubtitle => '開啟後會將請求/回應詳細寫入 logs/logs.txt';

  @override
  String get flutterLogSettingTitle => 'Flutter日誌列印';

  @override
  String get flutterLogSettingSubtitle =>
      '開啟後會將 Flutter 錯誤與 print 輸出寫入 logs/flutter_logs.txt';

  @override
  String get providersPageSiliconFlowName => '矽基流動';

  @override
  String get providersPageAliyunName => '阿里雲千問';

  @override
  String get providersPageZhipuName => '智譜';

  @override
  String get providersPageByteDanceName => '火山引擎';

  @override
  String get providerDetailPageApiBaseUrlLabel => 'API Base URL';

  @override
  String get providerDetailPageRequestUrlLabel => '請求 URL';

  @override
  String get providerDetailPageAutoVersionLabel => '自動補齊版本';

  @override
  String get providerDetailPageAutoVersionAdded => '已補齊 API 版本';

  @override
  String get providerDetailPageTestFailureDetailsLabel => '伺服器回應';

  @override
  String get providerDetailPageLocationLabel => '區域 Location';

  @override
  String get providerDetailPageProjectIdLabel => '專案 ID';

  @override
  String get providerDetailPageServiceAccountJsonLabel => '服務帳號 JSON（貼上或匯入）';

  @override
  String get providerDetailPageImportJsonButton => '匯入 JSON';

  @override
  String get providerDetailPageApiPathLabel => 'API 路徑';

  @override
  String get providerDetailPageModelsTitle => '模型';

  @override
  String get providerDetailPageFilterHint => '輸入模型名稱篩選';

  @override
  String get providerDetailPageUseStreamingLabel => '使用串流';

  @override
  String get providerDetailPageBatchDetecting => '檢測中...';

  @override
  String get providerDetailPageBatchDetectStart => '開始檢測';

  @override
  String get providerDetailPageBatchDetectButton => '檢測';

  @override
  String get providerDetailPageTestButton => '測試';

  @override
  String get providerDetailPageAddNewModelButton => '新增新模型';

  @override
  String get providerDetailPageApiKeyHint => '留空則使用上層預設';

  @override
  String get providerDetailPageManageKeysButton => '多Key管理';

  @override
  String get providerDetailPageDeleteProviderTitle => '刪除供應商';

  @override
  String get providerDetailPageDeleteProviderContent => '確定要刪除該供應商嗎？此操作不可撤銷。';

  @override
  String get providerDetailPageCancelButton => '取消';

  @override
  String get providerDetailPageDeleteButton => '刪除';

  @override
  String get multiKeyPageKey => 'API Key';

  @override
  String get addProviderSheetAddButton => '新增';

  @override
  String get desktopSidebarTabAssistants => '專案';

  @override
  String get desktopSidebarTabTopics => '主題';

  @override
  String get desktopAssistantsListTitle => '專案列表';

  @override
  String get desktopAvatarMenuUseEmoji => '使用表情符號';

  @override
  String get desktopAvatarMenuChangeFromImage => '從圖片更換…';

  @override
  String get desktopAvatarMenuReset => '重置頭像';

  @override
  String get sideDrawerSearchHint => '搜尋聊天記錄';

  @override
  String get sideDrawerSearchAssistantsHint => '搜尋專案';

  @override
  String get sideDrawerRenameHint => '輸入新名稱';

  @override
  String get sideDrawerCancel => '取消';

  @override
  String get sideDrawerOK => '確定';

  @override
  String get sideDrawerSave => '儲存';

  @override
  String get sideDrawerNewProject => '新增專案';

  @override
  String get sideDrawerMenuSelect => '選擇';

  @override
  String get sideDrawerMenuRename => '重新命名';

  @override
  String get sideDrawerMenuPin => '置頂';

  @override
  String sideDrawerSelectionCount(int count) {
    return '已選取 $count 個';
  }

  @override
  String sideDrawerSelectionDeleteConfirmContent(int count) {
    return '確定刪除這 $count 個對話？此操作無法復原。';
  }

  @override
  String sideDrawerSelectionDeleteSnackbar(int count) {
    return '已刪除 $count 個對話';
  }

  @override
  String get sideDrawerMenuUnpin => '取消置頂';

  @override
  String get sideDrawerMenuRegenerateTitle => '重新生成標題';

  @override
  String get sideDrawerMenuExport => '匯出';

  @override
  String get sideDrawerMenuMoveTo => '移動到';

  @override
  String get sideDrawerMenuDelete => '刪除';

  @override
  String sideDrawerDeleteSnackbar(String title) {
    return '已刪除「$title」';
  }

  @override
  String get sideDrawerGreetingMorning => '早安 👋';

  @override
  String get sideDrawerGreetingNoon => '午安 👋';

  @override
  String get sideDrawerGreetingAfternoon => '午安 👋';

  @override
  String get sideDrawerGreetingEvening => '晚安 👋';

  @override
  String get sideDrawerDateToday => '今天';

  @override
  String get sideDrawerDateYesterday => '昨天';

  @override
  String get sideDrawerDateShortPattern => 'M月d日';

  @override
  String get sideDrawerDateFullPattern => 'yyyy年M月d日';

  @override
  String get sideDrawerPinnedLabel => '置頂';

  @override
  String get sideDrawerChooseImage => '選擇圖片';

  @override
  String get sideDrawerChooseEmoji => '選擇表情';

  @override
  String get sideDrawerEnterLink => '輸入連結';

  @override
  String get sideDrawerReset => '重設';

  @override
  String get sideDrawerEmojiDialogTitle => '選擇表情';

  @override
  String get sideDrawerEmojiDialogHint => '輸入或貼上任意表情';

  @override
  String get sideDrawerImageUrlDialogTitle => '輸入圖片連結';

  @override
  String get sideDrawerImageUrlDialogHint =>
      '例如: https://example.com/avatar.png';

  @override
  String get sideDrawerSetNicknameTitle => '設定暱稱';

  @override
  String get sideDrawerNicknameLabel => '暱稱';

  @override
  String get sideDrawerNicknameHint => '輸入新的暱稱';

  @override
  String get sideDrawerGalleryOpenError => '無法開啟相簿，試試輸入圖片連結';

  @override
  String get sideDrawerGeneralImageError => '發生錯誤，試試輸入圖片連結';

  @override
  String get sideDrawerLinkCopied => '已複製下載連結';

  @override
  String get sideDrawerUpdateActionDownload => '下載更新';

  @override
  String get sideDrawerUpdateActionInstall => '重新啟動並安裝';

  @override
  String get sideDrawerUpdateActionOpenGithub => '前往 GitHub 檢視';

  @override
  String sideDrawerUpdateDownloading(int percent) {
    return '下載中… $percent%';
  }

  @override
  String get sideDrawerUpdateDownloadFailed => '下載失敗，請再試一次。';

  @override
  String get sideDrawerUpdateInstallHint => '更新已下載，重新啟動後安裝。';

  @override
  String get aboutPageCheckUpdates => '檢查更新';

  @override
  String get aboutPageUpToDate => '已是最新版本';

  @override
  String get aboutPageUpdateCheckFailed => '檢查更新失敗';

  @override
  String sideDrawerUpdateTitle(String version) {
    return '發現新版本：$version';
  }

  @override
  String sideDrawerUpdateTitleWithBuild(String version, int build) {
    return '發現新版本：$version ($build)';
  }

  @override
  String get assistantEditPageTitle => '專案';

  @override
  String get assistantEditPageNotFound => '專案不存在';

  @override
  String get assistantEditPageBasicTab => '基礎設定';

  @override
  String get assistantEditPagePromptsTab => '提示詞';

  @override
  String get assistantEditPageMemoryTab => '記憶';

  @override
  String get assistantEditPageMcpTab => 'MCP';

  @override
  String get assistantEditPageQuickPhraseTab => '快捷片語';

  @override
  String get assistantEditPageCustomTab => '自訂請求';

  @override
  String get assistantEditPageRegexTab => '正則替換';

  @override
  String get assistantEditMemoryDialogTitle => '記憶';

  @override
  String get assistantEditMemoryDialogHint => '輸入記憶內容';

  @override
  String get assistantEditEmojiDialogCancel => '取消';

  @override
  String get assistantEditEmojiDialogSave => '儲存';

  @override
  String get assistantEditMemorySwitchTitle => '記憶';

  @override
  String get assistantEditRecentChatsSwitchTitle => '參考歷史聊天記錄';

  @override
  String get assistantEditManageMemoryTitle => '管理記憶';

  @override
  String get assistantEditAddMemoryButton => '新增記憶';

  @override
  String get assistantEditMemoryEmpty => '暫無記憶';

  @override
  String get assistantEditManageSummariesTitle => '管理摘要';

  @override
  String get assistantEditSummaryEmpty => '暫無摘要';

  @override
  String get assistantEditSummaryClearSnapshots => '清除歷史參考快照';

  @override
  String assistantEditSummarySnapshotsCleared(int count) {
    return '已清除 $count 份歷史參考快照，下一則訊息將重新建立。';
  }

  @override
  String assistantEditSummaryGeneratedAt(String date) {
    return '更新於 $date';
  }

  @override
  String get assistantEditDeleteSummaryTitle => '清除摘要';

  @override
  String get assistantEditDeleteSummaryContent => '確定要清除此摘要嗎？';

  @override
  String get assistantEditClearButton => '清除';

  @override
  String get assistantEditSummaryDialogTitle => '編輯摘要';

  @override
  String get assistantEditSummaryDialogHint => '輸入摘要內容';

  @override
  String get assistantEditCustomHeadersTitle => '自訂 Header';

  @override
  String get assistantEditCustomHeadersAdd => '新增 Header';

  @override
  String get assistantEditCustomHeadersEmpty => '未新增 Header';

  @override
  String get assistantEditCustomBodyTitle => '自訂 Body';

  @override
  String get assistantEditCustomBodyAdd => '新增 Body';

  @override
  String get assistantEditCustomBodyEmpty => '未新增 Body 項';

  @override
  String get assistantEditHeaderNameLabel => 'Header 名稱';

  @override
  String get assistantEditHeaderValueLabel => 'Header 值';

  @override
  String get assistantEditBodyKeyLabel => 'Body Key';

  @override
  String get assistantEditBodyValueLabel => 'Body 值 (JSON)';

  @override
  String get assistantEditAssistantNameLabel => '專案名稱';

  @override
  String get assistantEditUseAssistantAvatarTitle => '使用專案頭像';

  @override
  String get assistantEditChatModelTitle => '聊天模型';

  @override
  String get assistantEditChatModelSubtitle => '為該專案設定預設聊天模型（未設定時使用全域預設）';

  @override
  String get assistantEditModelUseGlobalDefault => '使用全域預設';

  @override
  String get assistantEditChatBackgroundTitle => '聊天背景';

  @override
  String get assistantEditChatBackgroundDescription => '設定專案聊天頁面的背景圖片';

  @override
  String get assistantEditChooseImageButton => '選擇背景圖片';

  @override
  String get assistantEditAvatarChooseImage => '選擇圖片';

  @override
  String get assistantEditAvatarChooseEmoji => '選擇表情';

  @override
  String get assistantEditAvatarEnterLink => '輸入連結';

  @override
  String get assistantEditAvatarReset => '重設';

  @override
  String get assistantEditImageUrlDialogTitle => '輸入圖片連結';

  @override
  String get assistantEditImageUrlDialogHint =>
      '例如: https://example.com/avatar.png';

  @override
  String get assistantTagsContextMenuEditAssistant => '編輯專案';

  @override
  String get assistantTagsClearTag => '清除標籤';

  @override
  String get assistantTagsContextMenuManageTags => '管理標籤';

  @override
  String get assistantTagsContextMenuDeleteAssistant => '刪除專案';

  @override
  String get assistantSettingsDeleteDialogTitle => '刪除專案';

  @override
  String get assistantSettingsDeleteDialogContent => '確定要刪除該專案嗎？此操作不可撤銷。';

  @override
  String get assistantSettingsDeleteDialogCancel => '取消';

  @override
  String get assistantSettingsDeleteDialogConfirm => '刪除';

  @override
  String get assistantSettingsAtLeastOneAssistantRequired => '至少需要保留一個專案';

  @override
  String get assistantSettingsCopySuccess => '已複製專案';

  @override
  String get assistantSettingsNoPromptPlaceholder => '暫無提示詞';

  @override
  String get assistantSettingsAddSheetTitle => '專案名稱';

  @override
  String get assistantSettingsAddSheetHint => '輸入專案名稱';

  @override
  String get assistantSettingsAddSheetCancel => '取消';

  @override
  String get assistantSettingsAddSheetSave => '儲存';

  @override
  String get assistantSettingsDefaultTag => '預設';

  @override
  String get backupPageUsername => '使用者名稱';

  @override
  String get androidBackgroundNotificationTitle => 'OmniChat 正在運行';

  @override
  String get androidBackgroundNotificationText => '後台保持聊天生成';

  @override
  String get chatServiceDefaultConversationTitle => '新對話';

  @override
  String get userProviderDefaultUserName => '使用者';

  @override
  String get homePageDropToUpload => '將檔案拖曳到此處以上傳';

  @override
  String get homePageDeleteMessage => '刪除訊息';

  @override
  String get homePageDeleteMessageConfirm => '確定要刪除這條訊息嗎？此操作不可撤銷。';

  @override
  String get desktopTrayMenuShowWindow => '顯示視窗';

  @override
  String get desktopTrayMenuExit => '結束';

  @override
  String get desktopTrayRunGenerating => '生成中…';

  @override
  String get desktopTrayRunReady => '回覆已完成';

  @override
  String get desktopTrayRunFailed => '生成失敗';

  @override
  String get desktopTrayRunStopped => '生成已停止';

  @override
  String get backgroundRunNotificationReady => '助理已完成回覆。';

  @override
  String get backgroundRunNotificationFailed => '生成失敗。';

  @override
  String get assistantProviderDefaultAssistantName => '預設專案';

  @override
  String get assistantProviderSampleAssistantName => '預設專案';

  @override
  String get assistantProviderDeepResearchAssistantName => '深度研究';

  @override
  String assistantProviderSampleAssistantSystemPrompt(
    String model_name,
    String cur_datetime,
    String locale,
    String timezone,
    String device_info,
    String system_version,
  ) {
    return '你是$model_name, 一個人工智慧助理，樂意為使用者提供準確，有益的幫助。現在時間是$cur_datetime，使用者裝置語言為$locale，時區為$timezone，使用者正在使用$device_info，版本$system_version。如果使用者沒有明確說明，請使用使用者裝置語言進行回覆。';
  }

  @override
  String get assistantSettingsCopySuffix => '副本';

  @override
  String get assistantProviderNewAssistantName => '新專案';

  @override
  String get searchSettingsSheetBuiltinSearchTitle => '模型內建搜尋';

  @override
  String get reasoningBudgetSheetOff => '關閉';

  @override
  String get reasoningBudgetSheetAuto => '自動';

  @override
  String get reasoningBudgetSheetLight => '輕度推理';

  @override
  String get reasoningBudgetSheetMedium => '中度推理';

  @override
  String get reasoningBudgetSheetHeavy => '重度推理';

  @override
  String get reasoningBudgetSheetXhigh => '超高推理';

  @override
  String get reasoningBudgetSheetMax => '最大推理';

  @override
  String get reasoningBudgetSheetUseGlobal => '使用全域設定';

  @override
  String get instructionInjectionDefaultTitle => '深度研究';

  @override
  String get bottomToolsSheetCamera => '拍照';

  @override
  String get bottomToolsSheetPhotos => '照片';

  @override
  String get bottomToolsSheetUpload => '上傳檔案';

  @override
  String get instructionInjectionTitle => '指令注入';

  @override
  String get bottomToolsSheetOcr => 'OCR 文字辨識';

  @override
  String get bottomToolsSheetIsolateContext => '隔離上下文';

  @override
  String get bottomToolsSheetRestoreContext => '解除隔離';

  @override
  String get compressContext => '壓縮上下文';

  @override
  String get compressContextDesc => '將早期對話總結為可編輯、可撤銷的檢查點';

  @override
  String get bottomToolsSheetIsolateContextDesc =>
      '標記上下文分界點：之前的訊息仍留在對話中，模型不再參考它們';

  @override
  String get bottomToolsSheetRestoreContextDesc => '解除分界點，讓模型重新參考之前的訊息';

  @override
  String get contextManagement => '上下文管理';

  @override
  String get contextUsageTitle => '上下文';

  @override
  String get compressingContext => '正在壓縮上下文...';

  @override
  String get compressContextFailed => '壓縮上下文失敗';

  @override
  String get compressContextNoMessages => '沒有可壓縮的訊息';

  @override
  String get compressContextNoConversation => '沒有可壓縮的對話';

  @override
  String get compressContextNoModel => '未設定壓縮模型';

  @override
  String get compressContextEmptySummary => '壓縮返回了空摘要';

  @override
  String get compressContextOptionsTitle => '壓縮上下文';

  @override
  String get compressContextOptionsDesc => '選擇要傳送給壓縮模型的目前聊天範圍。';

  @override
  String get compressContextKeepStart => '最開始';

  @override
  String get compressContextKeepRecent => '最近';

  @override
  String get compressContextUnlimited => '無限制';

  @override
  String get compressContextMaxCharsLabel => '字元數';

  @override
  String get compressContextInvalidLimit => '請輸入大於 0 的字元數';

  @override
  String get compressContextStartButton => '開始壓縮';

  @override
  String get compressContextKeepTurnsTitle => '保留最近輪數';

  @override
  String get compressContextAllTurns => '全部（0 輪）';

  @override
  String compressContextKeepTurnsOption(int turns) {
    return '$turns 輪';
  }

  @override
  String get compressContextCustomTurns => '自訂';

  @override
  String get compressContextCustomTurnsLabel => '輪數';

  @override
  String compressContextPreview(int turns, String tokens, int keep) {
    return '將壓縮 $turns 輪（約 $tokens tokens），保留最近 $keep 輪';
  }

  @override
  String compressContextPreviewNoKeep(int turns, String tokens) {
    return '將壓縮 $turns 輪（約 $tokens tokens），不保留原文';
  }

  @override
  String compressContextCapAdjusted(int turns) {
    return '保留區超過模型視窗 30%，已自動減少至 $turns 輪';
  }

  @override
  String get compressContextTemplateTitle => '摘要模板';

  @override
  String get compressContextTemplateGeneral => '通用';

  @override
  String get compressContextTemplateCodeAgent => '程式與 Agent';

  @override
  String get compressContextFocusLabel => '本次重點（選填）';

  @override
  String get compressContextFocusHint => '例如：保留 API 決策與失敗原因';

  @override
  String get compressContextModelLabel => '摘要模型';

  @override
  String get compressContextModelFollow => '跟隨目前對話模型（預設）';

  @override
  String get compressContextModelDifferent =>
      '與對話模型不同，無法命中前綴快取；系統提示與工具紀錄將傳送至此模型。';

  @override
  String get compressContextAdvanced => '進階選項';

  @override
  String get compressContextApplyToNewChat => '套用到新對話';

  @override
  String get compressContextApplyToNewChatDesc => '複製摘要與保留輪次；原對話保持不變。';

  @override
  String get compressContextRecompressTitle => '重新壓縮此檢查點';

  @override
  String get compressContextRecompressDesc => '將重讀原始訊息，不沿用先前的摘要。';

  @override
  String get compressContextPendingTools => '壓縮範圍內仍有未完成的工具呼叫，請先完成或取消。';

  @override
  String get compressContextRangeChanged => '壓縮範圍內的對話已變更，請再試一次。';

  @override
  String get compressContextGenerating => '生成中無法壓縮上下文。';

  @override
  String get compressContextAiTeam => 'AI 團隊執行中無法壓縮上下文。';

  @override
  String get compressContextAlreadyRunning => '此對話已有壓縮任務進行中。';

  @override
  String get compressContextNoRange => '沒有可壓縮的輪次。';

  @override
  String get compressJobPreparing => '準備中…';

  @override
  String get compressJobRequesting => '壓縮中…';

  @override
  String get compressJobRetrying => '重試中…';

  @override
  String get compressJobValidating => '檢查摘要…';

  @override
  String get compressJobApplying => '套用中…';

  @override
  String get compressJobCancelled => '已取消';

  @override
  String get compressJobBanner => '正在壓縮上下文';

  @override
  String get compressJobCancel => '取消';

  @override
  String get compressContextSuccess => '上下文已壓縮';

  @override
  String get compressContextWarningLarge => '摘要接近原始長度，但仍已套用。';

  @override
  String get compressContextApplyFailed => '無法套用壓縮';

  @override
  String get checkpointCardTitle => '上下文檢查點';

  @override
  String checkpointCardTokens(String before, String after) {
    return '$before → $after tokens';
  }

  @override
  String get checkpointCardEdited => '已編輯';

  @override
  String get checkpointCardSourceChanged => '來源內容已變動';

  @override
  String get checkpointCardSourceDeleted => '來源訊息已刪除';

  @override
  String get checkpointCardCoveredByIsolation => '已被隔離覆蓋';

  @override
  String get checkpointCardSummarySmall => '壓縮幅度偏小';

  @override
  String get checkpointCardEdit => '編輯摘要';

  @override
  String get checkpointCardRestoreOriginal => '還原原始摘要';

  @override
  String get checkpointCardRecompress => '重壓';

  @override
  String get checkpointCardRevoke => '撤銷';

  @override
  String get checkpointCardRestore => '復原';

  @override
  String get checkpointCardDelete => '永久刪除';

  @override
  String get checkpointCardRevoked => '已撤銷的上下文檢查點';

  @override
  String get checkpointCardDeleteConfirmTitle => '刪除檢查點？';

  @override
  String get checkpointCardDeleteConfirmBody => '將永久移除此檢查點；原始訊息不受影響。';

  @override
  String get contextManagementCheckpointsTitle => '上下文檢查點';

  @override
  String get contextManagementNoCheckpoints => '尚無手動壓縮檢查點';

  @override
  String get contextManagementRefreshRecentChats => '重新整理歷史參考';

  @override
  String get contextManagementRefreshRecentChatsDesc =>
      '下一則訊息將重新建立此對話凍結的歷史參考目錄';

  @override
  String get contextManagementRefreshRecentChatsDone =>
      '已清除歷史參考快照，將於下一則訊息重新建立。';

  @override
  String get contextManagementSuggestCompress => '上下文再次接近上限，建議執行壓縮。';

  @override
  String get settingsCompressThinkingTitle => '是否開啟思考';

  @override
  String get settingsAnswerReviewThinkingTitle => '是否開啟思考';

  @override
  String get settingsCompressCustomTemplateTitle => '自訂壓縮模板';

  @override
  String get settingsCompressCustomTemplateDesc =>
      '以目前選用的內建模板為起點；若已有自訂模板則顯示原內容。保留內建內容儲存時仍會使用內建模板。支援 source_material、locale、focus 與 target_tokens 變數。';

  @override
  String get instructionInjectionEditTitle => '編輯指令注入';

  @override
  String get instructionInjectionNameLabel => '名稱';

  @override
  String get instructionInjectionPromptLabel => '提示詞';

  @override
  String get quickPhraseCancelButton => '取消';

  @override
  String get quickPhraseSaveButton => '儲存';

  @override
  String get searchServicesPageConfiguredStatus => '已設定';

  @override
  String get searchServicesPageApiKeyRequiredStatus => '需要 API Key';

  @override
  String get searchServicesPageNoKeyRequiredStatus => '無需 API 金鑰';

  @override
  String get searchServicesPageUrlRequiredStatus => '需要 URL';

  @override
  String get searchSettingsSheetTitle => '搜尋設定';

  @override
  String get searchSettingsSheetWebSearchTitle => '網路搜尋';

  @override
  String get searchSettingsSheetOpenSearchServicesTooltip => '開啟搜尋服務設定';

  @override
  String get searchSettingsSheetNoServicesMessage => '暫無可用服務，請先在\"搜尋服務\"中新增';

  @override
  String get modelSelectSheetSearchHint => '搜尋模型或供應商';

  @override
  String get modelSelectSheetFavoritesSection => '收藏';

  @override
  String get modelSelectSheetFavoriteTooltip => '收藏';

  @override
  String get modelSelectSheetChatType => '聊天';

  @override
  String get modelSelectSheetEmbeddingType => '嵌入';

  @override
  String get mcpPageErrorDialogTitle => '連線錯誤';

  @override
  String get mcpPageErrorNoDetails => '未提供錯誤詳情';

  @override
  String get mcpPageClose => '關閉';

  @override
  String get mcpPageReconnect => '重新連線';

  @override
  String get mcpPageBackTooltip => '返回';

  @override
  String get mcpTimeoutSettingsTooltip => '設定工具呼叫逾時';

  @override
  String get mcpJsonEditButtonTooltip => '編輯 JSON';

  @override
  String get mcpPageAddMcpTooltip => '新增 MCP';

  @override
  String get mcpPageNoServers => '暫無 MCP 伺服器';

  @override
  String get mcpPageStatusConnected => '已連線';

  @override
  String get mcpPageStatusConnecting => '連線中…';

  @override
  String get mcpPageStatusDisconnected => '未連線';

  @override
  String get mcpTransportTagInmemory => '內建';

  @override
  String mcpPageToolsCount(int enabled, int total) {
    return '工具: $enabled/$total';
  }

  @override
  String get mcpPageStatusDisabled => '已停用';

  @override
  String get mcpPageConnectionFailed => '連線失敗';

  @override
  String get mcpPageDetails => '詳情';

  @override
  String get mcpPageDelete => '刪除';

  @override
  String get mcpPageConfirmDeleteTitle => '確認刪除';

  @override
  String get mcpPageConfirmDeleteContent => '刪除後可透過撤銷還原。是否刪除？';

  @override
  String get mcpPageCancel => '取消';

  @override
  String get mcpPageServerDeleted => '已刪除伺服器';

  @override
  String get mcpPageUndo => '撤銷';

  @override
  String get providersPageTitle => '供應商';

  @override
  String get searchServicesPageDone => '完成';

  @override
  String get providersPageMultiSelectTooltip => '多選';

  @override
  String get providersPageImportTooltip => '匯入';

  @override
  String get providersPageAddTooltip => '新增';

  @override
  String get providersPageProviderAddedSnackbar => '已新增供應商';

  @override
  String get providersPageDeleteSelectedConfirmContent =>
      '確定要刪除選中的供應商嗎？此操作不可撤銷。';

  @override
  String get providersPageDeleteSelectedSnackbar => '已刪除選中的供應商';

  @override
  String get providersPageEnabledStatus => '啟用';

  @override
  String get providersPageDisabledStatus => '停用';

  @override
  String get providersPageDeleteAction => '刪除';

  @override
  String get providersPageExportAction => '匯出';

  @override
  String providersPageExportSelectedTitle(int count) {
    return '匯出 $count 個供應商';
  }

  @override
  String get providersPageExportCopyButton => '複製';

  @override
  String get providersPageExportCopiedSnackbar => '已複製匯出代碼';

  @override
  String get providersPageExportShareButton => '分享';

  @override
  String get addonsMcpServersTitle => 'MCP 伺服器';

  @override
  String get addonsBuiltInToolsTitle => '內建工具';

  @override
  String get addonsAdvancedFeaturesTitle => '進階功能';

  @override
  String get assistantEditMcpNoServersMessage => '暫無已啟動的 MCP 伺服器';

  @override
  String assistantEditMcpToolsCountTag(String enabled, String total) {
    return '工具: $enabled/$total';
  }

  @override
  String get quickPhraseBackTooltip => '返回';

  @override
  String get quickPhraseGlobalTitle => '快捷片語';

  @override
  String get quickPhraseAssistantTitle => '專案快捷片語';

  @override
  String get quickPhraseAddTooltip => '新增快捷片語';

  @override
  String get quickPhraseEmptyMessage => '暫無快捷片語';

  @override
  String get quickPhraseDeleteButton => '刪除';

  @override
  String get quickPhraseAddTitle => '新增快捷片語';

  @override
  String get quickPhraseEditTitle => '編輯快捷片語';

  @override
  String get quickPhraseTitleLabel => '標題';

  @override
  String get quickPhraseContentLabel => '內容';

  @override
  String get chatInputBarHint => '輸入訊息與AI聊天';

  @override
  String get chatInputBarInsertNewline => '換行';

  @override
  String get chatInputBarSelectModelTooltip => '選擇模型';

  @override
  String get chatInputBarOnlineSearchTooltip => '聯網搜尋';

  @override
  String get chatInputBarReasoningStrengthTooltip => '思維鏈強度';

  @override
  String get chatInputBarAddonsTooltip => '擴充功能';

  @override
  String get chatInputBarQuickPhraseTooltip => '快捷片語';

  @override
  String get miniMapTooltip => '迷你地圖';

  @override
  String get chatInputBarOcrTooltip => 'OCR 文字辨識';

  @override
  String get chatInputButtonOrderTitle => '輸入列按鈕';

  @override
  String get chatInputButtonOrderHint => '拖曳調整順序，開關控制顯示';

  @override
  String get chatInputButtonOrderReset => '重置預設';

  @override
  String get chatInputButtonOrderCustomize => '自訂';

  @override
  String get chatInputButtonOrderHiddenCount => '個已隱藏';

  @override
  String get chatInputBarMoreTooltip => '更多';

  @override
  String get chatInputBarDictationTooltip => '語音聽寫';

  @override
  String get chatInputBarStopDictationTooltip => '停止聽寫';

  @override
  String get chatInputBarPauseDictationTooltip => '暫停聽寫';

  @override
  String get chatInputBarResumeDictationTooltip => '繼續聽寫';

  @override
  String get miniMapTitle => '迷你地圖';

  @override
  String get instructionInjectionSheetSubtitle => '為目前對話選擇並套用一條指令提示詞';

  @override
  String get instructionInjectionEmptyMessage => '暫無指令注入卡片';

  @override
  String get bottomToolsSheetPrompt => '提示詞';

  @override
  String get bottomToolsSheetPromptHint => '輸入要注入的提示詞內容';

  @override
  String get bottomToolsSheetSave => '儲存';

  @override
  String get homePageDone => '完成';

  @override
  String get homePageIsolateContext => '隔離上下文';

  @override
  String get generationInterrupted => '生成已中斷';

  @override
  String streamRetryInProgress(Object attempt, Object max) {
    return '網路問題，正在重試 $attempt/$max…';
  }

  @override
  String streamRetrySilentInProgress(Object attempt, Object max) {
    return '連線中斷，正在重試 $attempt/$max…';
  }

  @override
  String streamInterruptedNote(Object retries) {
    return '因連線問題中斷，已重試 $retries 次仍失敗';
  }

  @override
  String get apiRequestTooLarge => '請求內容過大，請移除部分圖片或縮短訊息。';

  @override
  String get homePagePleaseSelectModel => '請先選擇模型';

  @override
  String get homePageTranslating => '翻譯中...';

  @override
  String get homePagePleaseSetupTranslateModel => '請先設定翻譯模型';

  @override
  String homePageTranslateFailed(String error) {
    return '翻譯失敗: $error';
  }

  @override
  String get desktopTtsPleaseAddProvider => '請先在設定中新增語音服務商';

  @override
  String get homePageSelectMessagesToShare => '請選擇要分享的訊息';

  @override
  String get titleForLocale => '新對話';

  @override
  String get homePageDefaultAssistant => '預設專案';

  @override
  String get liveApiConfigTitle => 'Live API 設定';

  @override
  String get liveApiBaseUrl => 'API 伺服器位址';

  @override
  String get liveApiKey => 'API 金鑰';

  @override
  String get liveApiModel => '模型名稱';

  @override
  String get liveApiVoice => '語音音色';

  @override
  String get liveApiNotConfigured => '請先完成 Live API 設定';

  @override
  String get liveApiKeyStorageNote =>
      '金鑰僅存於本機裝置。正式環境建議改用 Ephemeral token 或後端代理。';

  @override
  String get liveApiModelSelectTitle => '選擇 Live API 模型';

  @override
  String get liveApiModelRefresh => '重新整理';

  @override
  String get liveApiModelFetchRetry => '重試';

  @override
  String get liveApiModelFetchError => '無法取得模型清單。請檢查 API Key 與網路後再試。';

  @override
  String get liveApiModelFetchEmpty => '此帳號沒有可用的 Live API 模型。';

  @override
  String get liveApiModelManualInput => '手動輸入模型名稱…';

  @override
  String get liveApiCallNotConfiguredHint => '通話前請先至「語音服務」完成 Live API 設定。';

  @override
  String get liveCallTitle => '即時語音通話';

  @override
  String get liveCallConnecting => '連線中…';

  @override
  String get liveCallActive => '通話中';

  @override
  String get liveCallMuted => '已靜音';

  @override
  String get liveCallError => '通話錯誤';

  @override
  String get liveCallRetry => '重試';

  @override
  String get liveCallReconnecting => '重新連線中…';

  @override
  String get liveCallToolRunning => '正在呼叫工具…';

  @override
  String get liveCallBackground => '已進入背景';

  @override
  String get voiceCallModeStandard => '標準語音模式';

  @override
  String get voiceCallModeLiveApi => 'Live API 模式';

  @override
  String get voiceCallSwitchedToStandard => '已切換為標準語音模式';

  @override
  String get voiceCallSwitchedToLiveApi => '已切換為 Live API 模式';

  @override
  String get voiceChatButtonTooltip => '語音聊天';

  @override
  String get voiceChatErrorInitFailed => '語音辨識初始化失敗';

  @override
  String voiceChatError(String error) {
    return '錯誤：$error';
  }

  @override
  String get voiceChatProcessing => '處理中...';

  @override
  String voiceChatErrorApi(String error) {
    return 'API 錯誤：$error';
  }

  @override
  String voiceChatErrorProcessingResponse(String error) {
    return '處理回應時發生錯誤：$error';
  }

  @override
  String voiceChatErrorTts(String error) {
    return 'TTS 錯誤：$error';
  }

  @override
  String get voiceChatErrorNoModel => '請先選擇一個模型';

  @override
  String get voiceChatErrorNoConversation => '找不到對話';

  @override
  String get voiceChatErrorNoActiveConversation => '沒有進行中的對話';

  @override
  String get voiceChatTitle => '語音聊天';

  @override
  String get voiceChatPermissionRequired => '需要麥克風權限';

  @override
  String get voiceChatPermissionSubtitle => '此應用程式需要麥克風權限才能進行語音聊天。請在設定中授予權限。';

  @override
  String get voiceChatPermissionButton => '授予權限';

  @override
  String get voiceChatPermissionOpenSettings => '開啟系統設定';

  @override
  String get voiceChatPermissionDeniedSubtitle => '麥克風權限已永久拒絕。請前往系統設定開啟權限。';

  @override
  String get voiceChatListening => '正在聆聽';

  @override
  String get voiceChatThinking => '正在思考';

  @override
  String get voiceChatTalking => '正在說話';

  @override
  String get voiceChatPaused => '已暫停';

  @override
  String get defaultModelPagePromptLabel => '提示詞';

  @override
  String get defaultModelPageOcrPromptHint => '輸入用於 OCR 辨識的提示詞範本';

  @override
  String get defaultModelPageResetDefault => '重設為預設';

  @override
  String get defaultModelPageSave => '儲存';

  @override
  String get searchServicesPageBackTooltip => '返回';

  @override
  String get searchServicesPageTitle => '搜尋服務';

  @override
  String get searchServicesPageAddProvider => '新增提供商';

  @override
  String get searchServicesPageSearchProviders => '搜尋提供商';

  @override
  String get searchServicesPageDispatchModeTitle => '調度模式';

  @override
  String get searchDispatchModeFallback => '備援';

  @override
  String get searchDispatchModeFallbackSubtitle => '依序嘗試選中的服務，主要服務失敗時自動切換至下一家。';

  @override
  String get searchDispatchModeRoundRobin => '輪詢';

  @override
  String get searchDispatchModeRoundRobinSubtitle => '每次搜尋輪流從不同服務開始，分散請求。';

  @override
  String get searchServicesPageGeneralOptions => '通用選項';

  @override
  String get searchServicesPageAutoTestTitle => '啟動時自動測試連線';

  @override
  String get searchServicesPageMaxResults => '最大結果數';

  @override
  String get searchServicesPageTimeoutSeconds => '超時時間（秒）';

  @override
  String get searchServicesPageTestingStatus => '測試中…';

  @override
  String get searchServicesPageConnectedStatus => '已連線';

  @override
  String get searchServicesPageFailedStatus => '連線失敗';

  @override
  String get searchServicesPageNotTestedStatus => '未測試';

  @override
  String get searchServicesPageTestConnectionTooltip => '測試連線';

  @override
  String get searchServicesAddDialogTitle => '新增搜尋服務';

  @override
  String get searchServiceNameBingLocal => 'Bing（本機）';

  @override
  String get searchServiceNameDuckDuckGo => 'DuckDuckGo';

  @override
  String get searchServiceNameTavily => 'Tavily';

  @override
  String get searchServiceNameExa => 'Exa';

  @override
  String get searchServiceNameZhipu => 'Zhipu（智譜）';

  @override
  String get searchServiceNameSearXNG => 'SearXNG';

  @override
  String get searchServiceNameLinkUp => 'LinkUp';

  @override
  String get searchServiceNameBrave => 'Brave 搜尋';

  @override
  String get searchServiceNameMetaso => 'Metaso（秘塔）';

  @override
  String get searchServiceNameJina => 'Jina';

  @override
  String get searchServiceNameOllama => 'Ollama';

  @override
  String get searchServiceNamePerplexity => 'Perplexity';

  @override
  String get searchServiceNameBocha => '博查';

  @override
  String get searchServiceNameTinyfish => 'Tinyfish';

  @override
  String get searchServiceNameDoubao => '豆包';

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
  String get searchServicesAddDialogAdd => '新增';

  @override
  String get searchServicesAddDialogRegionOptional => '地區（可選，預設 us-en）';

  @override
  String get searchServicesAddDialogApiKeyRequired => 'API Key 必填';

  @override
  String get searchServicesFieldCustomUrlOptional => '自訂 URL（可選）';

  @override
  String get searchServicesDialogApiKey => 'API Key';

  @override
  String get searchServicesDialogModel => '模型';

  @override
  String get searchServicesDialogSystemPrompt => '系統提示詞';

  @override
  String get searchServicesAddDialogApiKeyOptional => 'API Key（選填）';

  @override
  String get searchServicesAddDialogApiKeyOptionalHint => '選填 - 提高速率限制';

  @override
  String get searchServicesAddDialogNoKeyRequiredHint => '無需 API 金鑰，開箱即用。';

  @override
  String get searchServicesAddDialogToolOptional => 'Tool（選填）';

  @override
  String get searchServicesAddDialogEmailOptional => 'Email（選填）';

  @override
  String get searchServicesAddDialogInstanceUrl => '實例 URL';

  @override
  String get searchServicesAddDialogUrlRequired => 'URL 必填';

  @override
  String get searchServicesAddDialogEnginesOptional => '搜尋引擎（可選）';

  @override
  String get searchServicesAddDialogLanguageOptional => '語言（可選）';

  @override
  String get searchServicesAddDialogUsernameOptional => '使用者名稱（可選）';

  @override
  String get searchServicesAddDialogPasswordOptional => '密碼（可選）';

  @override
  String get searchServicesEditDialogSave => '儲存';

  @override
  String get searchServicesEditDialogBingLocalNoConfig => 'Bing 本機搜尋不需要設定。';

  @override
  String get searchServicesEditDialogRegionOptional => '地區（可選，預設 us-en）';

  @override
  String get searchServicesEditDialogApiKeyRequired => 'API Key 必填';

  @override
  String get searchServicesEditDialogApiKeyOptional => 'API Key（選填）';

  @override
  String get searchServicesEditDialogApiKeyOptionalHint => '選填 - 提高速率限制';

  @override
  String get searchServicesEditDialogToolOptional => 'Tool（選填）';

  @override
  String get searchServicesEditDialogEmailOptional => 'Email（選填）';

  @override
  String get searchServicesEditDialogNoConfigRequired => '無需設定。';

  @override
  String get searchServicesEditDialogInstanceUrl => '實例 URL';

  @override
  String get searchServicesEditDialogUrlRequired => 'URL 必填';

  @override
  String get searchServicesEditDialogEnginesOptional => '搜尋引擎（可選）';

  @override
  String get searchServicesEditDialogLanguageOptional => '語言（可選）';

  @override
  String get searchServicesEditDialogUsernameOptional => '使用者名稱（可選）';

  @override
  String get searchServicesEditDialogPasswordOptional => '密碼（可選）';

  @override
  String get modelDetailSheetCancelButton => '取消';

  @override
  String get modelDetailSheetAddModel => '新增模型';

  @override
  String get modelDetailSheetEditModel => '編輯模型';

  @override
  String get modelDetailSheetBasicTab => '基本設定';

  @override
  String get modelDetailSheetAdvancedTab => '進階設定';

  @override
  String get modelDetailSheetBuiltinToolsTab => '內建工具';

  @override
  String get modelDetailSheetModelIdLabel => '模型 ID';

  @override
  String get modelDetailSheetModelIdHint => '必填，建議小寫字母、數字、連字號';

  @override
  String get shareProviderSheetCopyButton => '複製';

  @override
  String get shareProviderSheetCopiedMessage => '已複製';

  @override
  String get modelDetailSheetModelNameLabel => '模型名稱';

  @override
  String get modelDetailSheetModelTypeLabel => '模型類型';

  @override
  String get modelDetailSheetInputModesLabel => '輸入模式';

  @override
  String get modelDetailSheetTextMode => '文字';

  @override
  String get modelDetailSheetImageMode => '圖片';

  @override
  String get modelDetailSheetAudioMode => '音訊';

  @override
  String get modelDetailSheetVideoMode => '影片';

  @override
  String get modelDetailSheetPdfMode => 'PDF';

  @override
  String get modelDetailSheetNativeInputLabel => '原生附件';

  @override
  String get modelDetailSheetNativePdfTool => '原生 PDF 覆寫';

  @override
  String get modelDetailSheetNativePdfToolDescription =>
      '覆寫 host gate，強制使用原生 PDF 文件區塊。關閉時仍會自動改用文字擷取。';

  @override
  String get modelDetailSheetNativeAudioTool => '原生音訊覆寫';

  @override
  String get modelDetailSheetNativeAudioToolDescription =>
      '覆寫 host gate，強制使用原生音訊區塊。需要模型具備音訊輸入能力，且供應商接受該格式。';

  @override
  String get modelDetailSheetNativeVideoTool => '原生影片覆寫';

  @override
  String get modelDetailSheetNativeVideoToolDescription =>
      '覆寫 host gate，強制使用原生影片區塊。需要模型具備影片輸入能力，且供應商接受該格式。';

  @override
  String get modelDetailSheetNativeAdvancedDescription =>
      '音訊、影片與 PDF 預設跟隨供應商 host gate；只有需要強制開啟或關閉時才調整。PDF 關閉後仍會自動改用文字擷取。';

  @override
  String get modelDetailSheetOutputModesLabel => '輸出模式';

  @override
  String get modelDetailSheetAbilitiesLabel => '能力';

  @override
  String get modelDetailSheetTokenLimitsLabel => 'Token 上限';

  @override
  String get modelDetailSheetContextWindowLabel => '上下文視窗';

  @override
  String get modelDetailSheetMaxOutputLabel => '最大輸出';

  @override
  String get modelDetailSheetTokenLimitsAuto => '自動';

  @override
  String get modelDetailSheetSourceDefault => '預設';

  @override
  String get modelDetailSheetSourceCustom => '自訂';

  @override
  String get modelDetailSheetToolsAbility => '工具';

  @override
  String get modelDetailSheetReasoningAbility => '推理';

  @override
  String get modelDetailSheetCustomHeadersTitle => '自訂 Headers';

  @override
  String get modelDetailSheetAddHeader => '新增 Header';

  @override
  String get modelDetailSheetCustomBodyTitle => '自訂 Body';

  @override
  String get modelDetailSheetAddBody => '新增 Body';

  @override
  String get modelDetailSheetBuiltinToolsDescription => '內建工具僅支援官方 API。';

  @override
  String get modelDetailSheetGeminiCodeExecutionMutuallyExclusiveHint =>
      '程式碼執行無法與搜尋/URL 上下文/MCP 工具共存。';

  @override
  String get modelDetailSheetUrlContextTool => 'URL 上下文';

  @override
  String get modelDetailSheetUrlContextToolDescription => '啟用 URL 內容處理';

  @override
  String get modelDetailSheetCodeExecutionTool => '程式碼執行';

  @override
  String get modelDetailSheetCodeExecutionToolDescription => '啟用程式碼執行工具';

  @override
  String get modelDetailSheetYoutubeTool => 'YouTube';

  @override
  String get modelDetailSheetYoutubeToolDescription =>
      '啟用 YouTube 連結讀取（自動辨識提示詞中的連結）';

  @override
  String get modelDetailSheetOpenaiBuiltinToolsResponsesOnlyHint =>
      '需要啟用 OpenAI Responses API。';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterTool => '程式碼解譯器';

  @override
  String get modelDetailSheetOpenaiCodeInterpreterToolDescription =>
      '啟用程式碼解譯器工具（容器自動，記憶體上限 4g）';

  @override
  String get modelDetailSheetOpenaiImageGenerationTool => '圖像生成';

  @override
  String get modelDetailSheetOpenaiImageGenerationToolDescription => '啟用圖像生成工具';

  @override
  String get modelDetailSheetUseImagesApiTool => '使用 Images API';

  @override
  String get modelDetailSheetUseImagesApiToolDescription =>
      '改走 /images/generations 與 /images/edits 端點而非聊天補全（dall-e、gpt-image、FLUX 等）';

  @override
  String get modelDetailSheetUseAspectRatioParamTool => '使用 aspect_ratio 參數';

  @override
  String get modelDetailSheetUseAspectRatioParamToolDescription =>
      '對原生支援 aspect_ratio 的供應商（如 Nano Banana 2）直接傳所選比例字串，而不是轉換為 size';

  @override
  String get modelDetailSheetBuiltinToolsUnsupportedHint => '目前供應商不支援這些內建工具。';

  @override
  String get modelDetailSheetAddButton => '新增';

  @override
  String get modelDetailSheetConfirmButton => '確認';

  @override
  String get modelDetailSheetInvalidIdError => '請輸入有效的模型 ID（不少於2個字元）';

  @override
  String get modelDetailSheetHeaderKeyHint => 'Header Key';

  @override
  String get modelDetailSheetHeaderValueHint => 'Header Value';

  @override
  String get modelDetailSheetBodyKeyHint => 'Body Key';

  @override
  String get modelDetailSheetBodyJsonHint => 'Body JSON';

  @override
  String get providerDetailPageShareTooltip => '分享';

  @override
  String get providerDetailPageDeleteProviderTooltip => '刪除供應商';

  @override
  String get providerDetailPageProviderDeletedSnackbar => '已刪除供應商';

  @override
  String get providerDetailPageConfigTab => '設定';

  @override
  String get providerDetailPageModelsTab => '模型';

  @override
  String get providerDetailPageNetworkTab => '網路代理';

  @override
  String get providerDetailPageEnabledTitle => '是否啟用';

  @override
  String get providerDetailPageManageSectionTitle => '管理';

  @override
  String get providerDetailPageNameLabel => '名稱';

  @override
  String get providerDetailPageHideTooltip => '隱藏';

  @override
  String get providerDetailPageShowTooltip => '顯示';

  @override
  String get providerDetailPageProviderRemovedMessage => '供應商已刪除';

  @override
  String get providerDetailPageNoModelsTitle => '暫無模型';

  @override
  String get providerDetailPageNoModelsSubtitle => '點擊下方按鈕新增模型';

  @override
  String get providerDetailPageDeleteModelButton => '刪除';

  @override
  String get providerDetailPageConfirmDeleteTitle => '確認刪除';

  @override
  String get providerDetailPageConfirmDeleteContent => '刪除後可透過撤銷還原。是否刪除？';

  @override
  String get providerDetailPageModelDeletedSnackbar => '已刪除模型';

  @override
  String get providerDetailPageUndoButton => '撤銷';

  @override
  String get providerDetailPageFetchModelsButton => '取得';

  @override
  String get providerDetailPageEnableProxyTitle => '是否啟用代理';

  @override
  String get providerDetailPageHostLabel => '主機地址';

  @override
  String get providerDetailPagePortLabel => '連接埠';

  @override
  String get providerDetailPageUsernameOptionalLabel => '使用者名稱（可選）';

  @override
  String get providerDetailPagePasswordOptionalLabel => '密碼（可選）';

  @override
  String get providerDetailPageEmbeddingsGroupTitle => '嵌入';

  @override
  String get providerDetailPageOtherModelsGroupTitle => '其他模型';

  @override
  String get mcpAssistantSheetClearAll => '全不選';

  @override
  String get mcpAssistantSheetSelectAll => '全選';

  @override
  String get modelFetchInvertTooltip => '反選';

  @override
  String get providerDetailPageRemoveGroupTooltip => '移除本組';

  @override
  String get providerDetailPageAddGroupTooltip => '新增本組';

  @override
  String get providerDetailPageDeleteText => '刪除';

  @override
  String get providerDetailPageDetectSuccess => '檢測成功';

  @override
  String get providerDetailPageDetectFailed => '檢測失敗';

  @override
  String get providerDetailPageEditTooltip => '編輯';

  @override
  String get providerDetailPageTestConnectionTitle => '測試連線';

  @override
  String get providerDetailPageTestSuccessMessage => '測試成功';

  @override
  String get providerDetailPageSelectModelButton => '選擇模型';

  @override
  String get providerDetailPageChangeButton => '更換';

  @override
  String get providerDetailPageTestingMessage => '正在測試…';

  @override
  String get mcpServerEditSheetEnabledLabel => '是否啟用';

  @override
  String get mcpServerEditSheetNameLabel => '名稱';

  @override
  String get mcpServerEditSheetTransportLabel => '傳輸類型';

  @override
  String get mcpServerEditSheetSseRetryHint => '如果SSE連線失敗，請多試幾次';

  @override
  String get mcpServerEditSheetUrlLabel => '伺服器地址';

  @override
  String get mcpServerEditSheetCustomHeadersTitle => '自訂請求標頭';

  @override
  String get mcpServerEditSheetHeaderNameLabel => '請求標頭名稱';

  @override
  String get mcpServerEditSheetHeaderNameHint => '如 Authorization';

  @override
  String get mcpServerEditSheetHeaderValueLabel => '請求標頭值';

  @override
  String get mcpServerEditSheetHeaderValueHint => '如 Bearer xxxxxx';

  @override
  String get mcpServerEditSheetRemoveHeaderTooltip => '刪除';

  @override
  String get mcpServerEditSheetAddHeader => '新增請求標頭';

  @override
  String get mcpServerEditSheetUrlRequired => '請輸入伺服器地址';

  @override
  String get mcpServerEditSheetTitleEdit => '編輯 MCP';

  @override
  String get mcpServerEditSheetTitleAdd => '新增 MCP';

  @override
  String get mcpServerEditSheetSyncToolsTooltip => '同步工具';

  @override
  String get mcpServerEditSheetTabBasic => '基礎設定';

  @override
  String get mcpServerEditSheetTabTools => '工具';

  @override
  String get mcpServerEditSheetNoToolsHint => '暫無工具，點擊上方同步';

  @override
  String get mcpAcademicSettingsTitle => '學術搜尋 API 金鑰';

  @override
  String get mcpServerEditSheetSave => '儲存';

  @override
  String get mcpJsonEditParseFailed => 'JSON 解析失敗';

  @override
  String get mcpJsonEditSavedApplied => '已儲存並套用';

  @override
  String get mcpJsonEditTitle => '編輯 JSON';

  @override
  String get mcpTimeoutInvalid => '請輸入大於 0 的秒數';

  @override
  String get mcpTimeoutDialogTitle => '工具呼叫逾時';

  @override
  String get mcpTimeoutSecondsLabel => '工具呼叫逾時（秒）';

  @override
  String get importProviderSheetTitle => '匯入供應商';

  @override
  String get importProviderSheetScanQrTooltip => '掃碼匯入';

  @override
  String importProviderSheetImportSuccessMessage(int count) {
    return '已匯入$count個供應商';
  }

  @override
  String importProviderSheetImportFailedMessage(String error) {
    return '匯入失敗: $error';
  }

  @override
  String get importProviderSheetFromGalleryTooltip => '從相簿匯入';

  @override
  String get importProviderSheetDescription => '貼上分享字串（可多行，每行一個）或 ChatBox JSON';

  @override
  String get importProviderSheetImportButton => '匯入';

  @override
  String get addProviderSheetEnabledLabel => '是否啟用';

  @override
  String get addProviderSheetNameLabel => '名稱';

  @override
  String get addProviderSheetApiPathLabel => 'API 路徑';

  @override
  String get addProviderSheetVertexAiLocationLabel => '位置';

  @override
  String get addProviderSheetVertexAiProjectIdLabel => '專案ID';

  @override
  String get addProviderSheetVertexAiServiceAccountJsonLabel =>
      '服務帳號 JSON（貼上或匯入）';

  @override
  String get addProviderSheetImportJsonButton => '匯入 JSON';

  @override
  String get addProviderSheetTitle => '新增供應商';

  @override
  String get shareProviderSheetTitle => '分享供應商設定';

  @override
  String get shareProviderSheetDescription => '複製下面的分享字串，或使用QR Code分享。';

  @override
  String get chatMessageWidgetCopiedToClipboard => '已複製到剪貼簿';

  @override
  String get messageMoreSheetEdit => '編輯';

  @override
  String get messageMoreSheetDelete => '刪除';

  @override
  String unsupportedAttachmentStripped(int count) {
    return '此模型或供應商無法接收音訊，$count 個音訊附件不會送出。';
  }

  @override
  String attachmentSkippedNotice(String fileName, String reason) {
    return '附件「$fileName」未送出：$reason';
  }

  @override
  String get attachmentErrorTooLarge => '檔案超過 10 MB 原生上限';

  @override
  String get attachmentErrorUnavailable => '檔案不存在或無法讀取';

  @override
  String get attachmentErrorUnsupportedFormat => '不支援的音訊格式';

  @override
  String get attachmentErrorUnsupportedProvider => '此供應商不支援原生輸入';

  @override
  String get attachmentOmittedPlaceholder => '（附件未送出）';

  @override
  String get attachmentNotSupportedByModel => '目前模型或供應商無法接收音訊附件。';

  @override
  String get attachmentAudioLabel => '音訊';

  @override
  String get attachmentVideoNotSupportedByModel => '目前模型或供應商不支援影片附件。';

  @override
  String get unsupportedVideoInputBlocked =>
      '目前模型或供應商無法接收影片附件。請移除影片，或切換至支援影片輸入的模型。';

  @override
  String get attachmentErrorVideoTooLarge => '影片超過 512 MB 託管上限';

  @override
  String get attachmentErrorInlineMediaTooLarge =>
      '影片與同輪附件合計超過 24 MB inline 媒體上限。請縮短或移除影片，或改用 GPT-6.3 Astra 託管影片。';

  @override
  String get attachmentErrorVideoUnsupportedFormat => '影片檔案不存在或無法讀取';

  @override
  String get attachmentErrorInlineAudioTooLarge =>
      'inline 音訊超過 24 MB 上限。請縮短音訊或開啟新對話。';

  @override
  String get attachmentErrorAudioTooLarge => '音訊超過 100 MB 上限';

  @override
  String get attachmentErrorUploadFailed => '無法將附件上傳至供應商。請再試一次。';

  @override
  String get videoRequiresOpenAiKeyNotice =>
      '影片輸入需要 OpenAI API key（ChatGPT 登入不支援託管影片）。';

  @override
  String get videoToolsConflictNotice => 'OpenAI 託管影片無法與用戶端工具同時使用。請關閉工具或另開對話。';

  @override
  String get responsesMediaCustomOverrideConflict =>
      '傳送音訊或影片前，請先移除自訂 input 或 model 覆寫。';

  @override
  String get videoAttachmentLabel => '影片';

  @override
  String get attachmentUnavailable => '附件不可用';

  @override
  String get attachmentPlay => '播放';

  @override
  String get attachmentPause => '暫停';

  @override
  String chatMessageWidgetFileNotFound(String fileName) {
    return '檔案不存在: $fileName';
  }

  @override
  String chatMessageWidgetCannotOpenFile(String message) {
    return '無法開啟檔案: $message';
  }

  @override
  String chatMessageWidgetOpenFileError(String error) {
    return '開啟檔案失敗: $error';
  }

  @override
  String get chatMessageWidgetThinking => '正在思考...';

  @override
  String get chatMessageWidgetTranslation => '翻譯';

  @override
  String get chatMessageWidgetCitationNotFound => '未找到引用來源';

  @override
  String chatMessageWidgetCannotOpenUrl(String url) {
    return '無法開啟連結: $url';
  }

  @override
  String get chatMessageWidgetOpenLinkError => '開啟連結失敗';

  @override
  String chatMessageWidgetCitationsTitle(int count) {
    return '引用（共$count條）';
  }

  @override
  String get chatMessageWidgetCreateMemory => '建立記憶';

  @override
  String get todoCardTitle => '計畫';

  @override
  String todoCardCompleted(Object completed, Object total) {
    return '已完成 $completed/$total';
  }

  @override
  String get todoCardWaiting => '正在寫計畫…';

  @override
  String get todoCardInterrupted => '計畫更新已中斷，維持最近一次快照。';

  @override
  String get todoCardError => '計畫更新失敗，原計畫保持不變。';

  @override
  String get todoCardCleared => '計畫已清空。';

  @override
  String get todoPlanTitle => '目前計畫';

  @override
  String get todoPlanEmptyTitle => '尚無計畫';

  @override
  String get todoPlanEmptyBody => '多步驟任務開始時，助理會在這裡寫下計畫，並在執行過程中持續更新。';

  @override
  String get todoPlanClearedTitle => '沒有進行中的計畫';

  @override
  String get todoPlanClearedBody => '此對話的計畫已清除。';

  @override
  String get todoPlanClear => '清除計畫';

  @override
  String get todoPlanClearConfirmTitle => '要清除計畫嗎？';

  @override
  String get todoPlanClearConfirmBody => '這會在對話中留下一筆「清除計畫」紀錄，助理將知道目前沒有計畫。';

  @override
  String get todoPlanClearedSnack => '計畫已清除';

  @override
  String get todoPlanClearFailed => '無法清除計畫';

  @override
  String get todoPlanLoadFailed => '無法載入計畫';

  @override
  String todoPlanUpdatedAt(String time) {
    return '更新於 $time';
  }

  @override
  String get todoPlanRunning => '進行中';

  @override
  String get todoPlanExpand => '展開';

  @override
  String get todoPlanCollapse => '收起';

  @override
  String get askUserCardTitle => '問題';

  @override
  String get askUserOther => '其他…';

  @override
  String get askUserSkip => '略過';

  @override
  String get askUserSubmit => '送出';

  @override
  String get askUserAnswered => '已回答';

  @override
  String get askUserSkipped => '已略過';

  @override
  String get askUserNoAnswer => '（未作答）';

  @override
  String get askUserPending => '等待你作答';

  @override
  String approvalPendingTitle(String tool) {
    return '等待審批：$tool';
  }

  @override
  String approvalDeniedTitle(String tool) {
    return '已拒絕：$tool';
  }

  @override
  String approvalTimeoutTitle(String tool) {
    return '審批逾時：$tool';
  }

  @override
  String get approvalPendingPill => '待審批';

  @override
  String get approvalExecuting => '已核准，執行中…';

  @override
  String get approvalExecutingPill => '已核准';

  @override
  String approvalExecutingTitle(String tool) {
    return '已核准，執行中：$tool';
  }

  @override
  String get approvalResolveBusy => '正在生成回覆，請稍後再試。';

  @override
  String get approvalAlreadyResolved => '這個審批已處理過。如仍需執行，請讓模型重新提出。';

  @override
  String get approvalResolveUnavailable => '找不到這個審批請求。請讓模型重新提出。';

  @override
  String get approvalTimedOutNotice => '審批已逾時，工具未執行。';

  @override
  String approvalOutsideWorkspace(String path) {
    return '工作區之外：$path';
  }

  @override
  String get approvalApprove => '批准';

  @override
  String get approvalAlwaysAllow => '永遠允許';

  @override
  String get approvalDeny => '拒絕';

  @override
  String get developerModeTitle => '開發者模式';

  @override
  String get developerModeMasterTitle => '啟用命令執行';

  @override
  String get developerModeMasterSubtitle =>
      '在桌面對話中加入 shell_run 工具。命令會以你的使用者權限在工作區沙盒之外執行。Android 不支援。';

  @override
  String get developerModeDesktopOnly => '命令執行僅支援 Windows、macOS 與 Linux。';

  @override
  String get developerModeWarning => '僅在你了解模型可以在此電腦上執行命令時啟用。允許清單之外的每個命令仍會要求審批。';

  @override
  String get developerModeAllowlistTitle => '命令允許清單';

  @override
  String get developerModeAllowlistSubtitle =>
      '免審批即可執行的程式。其他程式一律先詢問。複合命令會逐段檢查。';

  @override
  String get developerModeAddProgram => '新增程式';

  @override
  String get developerModeAddProgramHint => '例如 cargo';

  @override
  String get developerModeRemoveProgram => '移除';

  @override
  String get developerModeAllowlistEmpty => '允許清單是空的，每個命令都會要求審批。';

  @override
  String get developerModeDetected => '已在 PATH 中找到';

  @override
  String get developerModeNotDetected => '在 PATH 中找不到';

  @override
  String get approvalShellCommand => '命令';

  @override
  String approvalShellAlwaysAllowHint(String programs) {
    return '永遠允許會將這些程式加入允許清單：$programs';
  }

  @override
  String chatMessageWidgetShellRun(String command) {
    return '執行：$command';
  }

  @override
  String chatMessageWidgetFileGrep(String pattern) {
    return '搜尋內容：$pattern';
  }

  @override
  String chatMessageWidgetFileViewImage(String path) {
    return '檢視圖片：$path';
  }

  @override
  String get approvalSettingsTitle => '工具審批政策';

  @override
  String get approvalStrictModeTitle => '嚴格模式';

  @override
  String get approvalStrictModeSubtitle => '原本會詢問審批的工具呼叫一律拒絕，不顯示審批提示。';

  @override
  String get approvalOverridesTitle => '永遠允許';

  @override
  String get approvalOverridesSubtitle => '此清單中的工具呼叫跳過審批提示，可在審批卡上新增。';

  @override
  String get approvalOverridesEmpty => '還沒有永遠允許的項目。';

  @override
  String get approvalOverrideRemove => '移除';

  @override
  String approvalOverridePath(String path) {
    return '路徑：$path';
  }

  @override
  String get chatMessageWidgetEditMemory => '編輯記憶';

  @override
  String get chatMessageWidgetDeleteMemory => '刪除記憶';

  @override
  String chatMessageWidgetWebSearch(String query) {
    return '聯網檢索: $query';
  }

  @override
  String chatMessageWidgetSearchSwitchedFromTo(String from, String to) {
    return '已從 $from 切換至 $to';
  }

  @override
  String get chatMessageWidgetBuiltinSearch => '模型內建搜尋';

  @override
  String chatMessageWidgetToolResult(String name) {
    return '呼叫工具: $name';
  }

  @override
  String chatMessageWidgetToolCall(String name) {
    return '呼叫工具: $name';
  }

  @override
  String get chatMessageWidgetNoResultYet => '（暫無結果）';

  @override
  String get chatMessageWidgetLoadResultFailed => '無法載入工具結果。';

  @override
  String get chatMessageWidgetArguments => '參數';

  @override
  String get chatMessageWidgetResult => '結果';

  @override
  String get chatMessageWidgetDiff => '變更';

  @override
  String chatMessageWidgetCitationsCount(int count) {
    return '共$count條引用';
  }

  @override
  String get chatMessageWidgetDeepThinking => '深度思考';

  @override
  String get processGroupWorking => '處理中...';

  @override
  String get processGroupWorked => '已完成';

  @override
  String get chatMessageWidgetSelectAll => '全選';

  @override
  String get chatMessageWidgetCopy => '複製';

  @override
  String get messageMoreSheetSelectCopy => '選擇複製';

  @override
  String get messageMoreSheetRenderWebView => '網頁視圖渲染';

  @override
  String get messageMoreSheetShare => '分享';

  @override
  String get messageMoreSheetCreateBranch => '建立分支';

  @override
  String get messageEditPageTitle => '編輯訊息';

  @override
  String get messageEditPageHint => '輸入訊息內容…';

  @override
  String get messageExportSheetDateTimeWithSecondsPattern =>
      'yyyy年M月d日 HH:mm:ss';

  @override
  String get backupPageExportToFile => '匯出為檔案';

  @override
  String get messageExportSheetMarkdown => 'Markdown';

  @override
  String get messageExportSheetSingleMarkdownSubtitle => '將該訊息匯出為 Markdown 檔案';

  @override
  String get messageExportSheetPlainText => '純文字';

  @override
  String get messageExportSheetSingleTxtSubtitle => '將該訊息匯出為 TXT 檔案';

  @override
  String get messageExportSheetExportImage => '匯出為圖片';

  @override
  String get messageExportSheetSingleExportImageSubtitle => '將該訊息渲染為 PNG 圖片';

  @override
  String get messageExportSheetShowThinkingAndToolCards => '顯示深度思考卡片與工具卡片';

  @override
  String get messageExportSheetShowThinkingContent => '顯示思考內容';

  @override
  String get messageExportThinkingContentLabel => '思考內容';

  @override
  String get messageExportSheetBatchMarkdownSubtitle => '將選中的訊息匯出為 Markdown 檔案';

  @override
  String get messageExportSheetBatchTxtSubtitle => '將選中的訊息匯出為 TXT 檔案';

  @override
  String get messageExportSheetBatchExportImageSubtitle => '將選中的訊息渲染為 PNG 圖片';

  @override
  String messageExportSheetBatchConversationsTitle(int count) {
    return '匯出 $count 個對話';
  }

  @override
  String get messageExportSheetBatchConversationMarkdownSubtitle =>
      '將每個對話匯出為 Markdown 檔案';

  @override
  String get messageExportSheetBatchConversationTxtSubtitle =>
      '將每個對話匯出為 TXT 檔案';

  @override
  String get messageExportSheetBatchConversationImageSubtitle =>
      '將每個對話渲染為 PNG 圖片';

  @override
  String get messageExportSheetChooseExportFolder => '選擇匯出資料夾';

  @override
  String messageExportSheetExportedCount(int count) {
    return '已匯出 $count 個檔案';
  }

  @override
  String get messageExportSheetSegmentedImage => '分段圖片';

  @override
  String get messageExportSheetSegmentedImageSubtitle => '將長內容拆成多張圖片';

  @override
  String messageExportSheetImageDownscaled(String ratio) {
    return '圖片已自動降至 $ratio 以符合大小限制。';
  }

  @override
  String get exportDisclaimerAiGenerated => '內容由 AI 生成，請仔細甄別';

  @override
  String get messageExportSheetExporting => '正在匯出…';

  @override
  String get cameraPermissionDeniedMessage => '未授予相機權限';

  @override
  String incomingShareFilesFailed(int count) {
    return '有 $count 個分享檔案無法匯入。';
  }

  @override
  String get searchProviderBingLocalDescription =>
      '使用網路抓取工具取得 Bing 搜尋結果。無需 API 金鑰，但可能不夠穩定。';

  @override
  String get searchProviderTavilyDescription =>
      '為大型語言模型（LLM）優化的 AI 搜尋 API，提供高品質、相關的搜尋結果。';

  @override
  String get searchProviderExaDescription => '具備語義理解的神經搜尋引擎。適合研究與查找特定內容。';

  @override
  String get searchProviderZhipuDescription =>
      '智譜 AI 旗下中文 AI 搜尋服務，針對中文內容與查詢進行優化。';

  @override
  String get searchProviderSearXNGDescription => '重視隱私的元搜尋引擎。需自建實例，無追蹤。';

  @override
  String get searchProviderLinkUpDescription =>
      '提供來源可追溯答案的搜尋 API，同時提供搜尋結果與 AI 摘要。';

  @override
  String get searchProviderBraveDescription => 'Brave 獨立搜尋引擎。注重隱私，無追蹤或建立個人檔案。';

  @override
  String get searchProviderMetasoDescription => '秘塔中文搜尋引擎。針對中文內容優化並提供 AI 能力。';

  @override
  String get searchProviderOllamaDescription =>
      'Ollama 網路搜尋 API。為模型補充最新資訊，降低幻覺並提升準確性。';

  @override
  String get searchProviderJinaDescription =>
      'AI 搜尋基礎設施：提供 Embeddings、重排序、Web Reader、DeepSearch 與小語言模型。支援多語言與多模態。';

  @override
  String get searchProviderBochaDescription =>
      '博查 AI 全網網頁搜尋，支援時間範圍與摘要，更適合 AI 使用。';

  @override
  String get searchProviderPerplexityDescription =>
      'Perplexity 搜尋 API。提供排序的網頁結果，支援地區與網域過濾。';

  @override
  String get searchProviderDuckDuckGoDescription =>
      '基於 DDGS 的 DuckDuckGo 隱私搜尋，無需 API 金鑰，支援設定地區。';

  @override
  String get searchProviderTinyfishDescription =>
      '使用 Tinyfish Search API 搜尋即時網頁結果。';

  @override
  String get searchProviderDoubaoDescription => '火山引擎豆包網頁搜尋 API。';

  @override
  String get searchProviderStepFunDescription =>
      '透過 StepFun POST /v1/search 進行網頁搜尋。';

  @override
  String get searchProviderFirecrawlDescription =>
      'Firecrawl Search API v2。API Key 可選。此處不支援 Scrape。';

  @override
  String get searchServiceNameQuerit => 'Querit';

  @override
  String get searchProviderQueritDescription =>
      '面向 LLM 應用的 Querit 搜尋 API。返回即時網頁結果，並支援站點、時間、國家和語言過濾。';

  @override
  String get searchServiceNameSerper => 'Serper';

  @override
  String get searchProviderSerperDescription =>
      'Serper Google 搜尋 API。回應快速，支援國家/地區、語言、時間和頁碼過濾。';

  @override
  String get searchServiceNameGrok => 'Grok';

  @override
  String get searchProviderGrokDescription =>
      '透過 xAI Responses API 使用 Grok 搜尋。呼叫網頁和 X 搜尋工具，並返回帶引用的來源。';

  @override
  String get searchServicesDialogCountryOptional => '國家/地區（可選）';

  @override
  String get searchServicesDialogLanguageOptional => '語言（可選）';

  @override
  String get searchServicesDialogTimeFilterOptional => '時間過濾（可選）';

  @override
  String get searchServicesDialogPageOptional => '頁碼（可選）';

  @override
  String get searchServicesDialogPageInvalid => '頁碼必須是正整數。';

  @override
  String get searchServicesDialogSitesIncludeOptional => '包含站點（可選）';

  @override
  String get searchServicesDialogSitesExcludeOptional => '排除站點（可選）';

  @override
  String get searchServicesDialogTimeRangeOptional => '時間範圍（可選）';

  @override
  String get searchServicesDialogCountriesOptional => '國家（可選）';

  @override
  String get searchServicesDialogLanguagesOptional => '語言（可選）';

  @override
  String get searchServicesDialogSitesHint => 'example.com, docs.example.com';

  @override
  String get searchServicesDialogTimeRangeHint => 'd7';

  @override
  String get searchServicesDialogCountriesHint => 'united states, japan';

  @override
  String get searchServicesDialogLanguagesHint => 'english, japanese';

  @override
  String get searchServicesDialogCategoryOptional => '分類（選填）';

  @override
  String get searchServicesDialogLocationOptional => '位置（選填）';

  @override
  String get searchProviderArxivDescription =>
      'arXiv 預印本庫，涵蓋物理、數學、電腦科學等領域。無需 API 金鑰。';

  @override
  String get searchProviderPubMedDescription =>
      'PubMed 生物醫學文獻檢索，回傳摘要。無需 API 金鑰（填寫金鑰可提高速率限制）。';

  @override
  String get searchProviderSemanticScholarDescription =>
      'Semantic Scholar 學術搜尋，包含引用數與 AI 摘要。API 金鑰選填。';

  @override
  String get selectCopyPageCopiedAll => '已複製全部';

  @override
  String get selectCopyPageCopyAll => '複製全部';

  @override
  String get selectCopyPageTitle => '選擇複製';

  @override
  String get messageWebViewRefreshTooltip => '重新整理';

  @override
  String get messageWebViewForwardTooltip => '前進';

  @override
  String get messageWebViewOpenInBrowser => '在瀏覽器中開啟';

  @override
  String get messageWebViewConsoleLogs => '控制台日誌';

  @override
  String get messageWebViewNoConsoleMessages => '暫無控制台訊息';

  @override
  String get assistantEditPreviewTitle => '預覽';

  @override
  String get imagePreviewSheetSaveSuccess => '已儲存到相簿';

  @override
  String imagePreviewSheetSaveFailed(String error) {
    return '保存失敗: $error';
  }

  @override
  String get settingsPageShare => '分享';

  @override
  String get imagePreviewSheetSaveImage => '保存圖片';

  @override
  String get languageDisplayTraditionalChinese => '繁體中文';

  @override
  String get languageDisplayEnglish => 'English';

  @override
  String get languageDisplayJapanese => '日本語';

  @override
  String get languageDisplayKorean => '한국어';

  @override
  String get languageDisplayFrench => 'Français';

  @override
  String get languageDisplayGerman => 'Deutsch';

  @override
  String get languageDisplayItalian => 'Italiano';

  @override
  String get languageDisplaySpanish => 'Español';

  @override
  String get languageSelectSheetClearButton => '清空翻譯';

  @override
  String get storageSpaceCategoryImages => '圖片';

  @override
  String get storageSpaceCategoryFiles => '檔案';

  @override
  String get storageSpaceCategoryChatData => '聊天記錄';

  @override
  String get storageSpaceCategoryAssistantData => '專案';

  @override
  String get storageSpaceCategoryCache => '快取';

  @override
  String get storageSpaceCategoryLogs => '日誌';

  @override
  String get storageSpaceCategoryOther => '應用';

  @override
  String get storageSpaceSubChatMessages => '訊息';

  @override
  String get storageSpaceSubChatConversations => '對話';

  @override
  String get storageSpaceSubChatToolEvents => '工具事件';

  @override
  String get storageSpaceSubAssistantAvatars => '頭像';

  @override
  String get storageSpaceSubAssistantImages => '圖片';

  @override
  String get storageSpaceSubCacheAvatars => '頭像快取';

  @override
  String get storageSpaceSubCacheOther => '其他快取';

  @override
  String get storageSpaceSubCacheSystem => '系統快取';

  @override
  String get storageSpaceSubLogsFlutter => '執行日誌';

  @override
  String get storageSpaceSubLogsRequests => '網路日誌';

  @override
  String get storageSpaceSubLogsOther => '其他日誌';

  @override
  String get storageSpaceClearConfirmTitle => '確認清理';

  @override
  String storageSpaceClearConfirmMessage(String targetName) {
    return '確定要清理 $targetName 嗎？';
  }

  @override
  String get storageSpaceClearButton => '清理';

  @override
  String storageSpaceClearDone(String targetName) {
    return '已清理 $targetName';
  }

  @override
  String storageSpaceClearFailed(String error) {
    return '清理失敗：$error';
  }

  @override
  String get storageSpaceLoadFailed => '載入失敗';

  @override
  String get storageSpacePageTitle => '儲存空間';

  @override
  String get storageSpaceRefreshTooltip => '重新整理';

  @override
  String get chatStoragePageTitle => '聊天儲存';

  @override
  String get chatStorageSqliteSection => 'SQLite 資料庫';

  @override
  String get chatStorageLegacySection => 'Legacy Hive 檔案';

  @override
  String get chatStorageDatabaseSize => '資料庫';

  @override
  String get chatStorageWalSize => 'WAL';

  @override
  String chatStorageConversationsCount(int count) {
    return '$count 個對話';
  }

  @override
  String chatStorageMessagesCount(int count) {
    return '$count 則訊息';
  }

  @override
  String chatStoragePartsCount(int count) {
    return '$count 個工具片段';
  }

  @override
  String get chatStorageLegacyImportDisabled => '已停用 legacy 匯入';

  @override
  String get chatStorageImportLegacy => '匯入 legacy Hive';

  @override
  String get chatStorageImportLegacyTitle => '匯入舊版聊天檔案？';

  @override
  String get chatStorageImportLegacyBody =>
      '從 legacy Hive 快照加入缺少的對話、訊息、工具結果、簽名、檔案記錄與工作區綁定。現有聊天不會被覆寫。';

  @override
  String get chatStorageImportLegacyWarning =>
      '請先停止正在進行的回覆。Hive 快照會保留；只有驗證成功後才會移除 legacy 匯入鎖定。';

  @override
  String get chatStorageImportLegacyConfirm => '匯入';

  @override
  String get chatStorageImportStagePreparing => '正在準備舊版資料…';

  @override
  String get chatStorageImportStageReading => '正在讀取舊版聊天資料…';

  @override
  String get chatStorageImportStageMerging => '正在合併到 SQLite…';

  @override
  String get chatStorageImportStageVerifying => '正在驗證匯入的資料…';

  @override
  String chatStorageImportLegacyDone(
    int conversations,
    int messages,
    int conflicts,
  ) {
    return '已匯入 $conversations 個對話與 $messages 則訊息；$conflicts 項衝突保留現有資料。';
  }

  @override
  String get chatStorageImportLegacyLockRemains =>
      '匯入已完成，但無法移除 legacy 匯入鎖定。請重試匯入以清除它。';

  @override
  String get chatStorageNoLegacyFiles => '已無 legacy 聊天檔案。';

  @override
  String get chatStorageCleanupInterrupted => 'Legacy 清理已中斷；請驗證檔案後繼續清理。';

  @override
  String get chatStorageExportValid => '已有通過驗證的 legacy 匯出。';

  @override
  String get chatStorageExportLegacy => '匯出 legacy 檔案';

  @override
  String get chatStorageDeleteLegacy => '刪除 legacy 檔案';

  @override
  String get chatStorageResumeCleanup => '繼續中斷的清理';

  @override
  String get chatStorageMaintenanceSection => '維護';

  @override
  String get chatStorageOptimize => '最佳化資料庫';

  @override
  String get chatStorageOptimizeWarning =>
      '請先停止進行中的回覆。壓實資料庫可能需要一些時間，並需要可用磁碟空間。';

  @override
  String chatStorageExportSuccess(String path) {
    return '已匯出至 $path';
  }

  @override
  String get chatStorageExportRequired => '請先匯出 legacy 檔案再刪除。';

  @override
  String get chatStorageDeleteWarning =>
      '這會永久刪除 legacy Hive 聊天檔案，SQLite 資料庫不受影響。';

  @override
  String get chatStorageDeleteConfirm => '刪除 legacy 檔案';

  @override
  String chatStorageCleanupCompleted(String date) {
    return 'Legacy 清理已於 $date 完成。';
  }

  @override
  String chatStorageBlocked(String reason) {
    return '無法清理：$reason';
  }

  @override
  String get chatStorageDiscardNeverMigratedWarning =>
      '這些檔案從未匯入 SQLite。匯出後可明確選擇丟棄。';

  @override
  String get chatStorageCleanupDone => '已刪除 legacy 檔案。';

  @override
  String get chatStorageResetMarker => '清除已完成的清理記錄';

  @override
  String get chatStorageResetMarkerWarning =>
      '清理完成後又出現了新的 legacy 檔案。要忘記完成記錄，以便重新匯出並刪除嗎？此步驟不會刪除任何聊天資料。';

  @override
  String get chatStorageOptimizeDone => '資料庫已最佳化。';

  @override
  String get chatStorageStartupBackingUp => '正在備份舊版聊天資料…';

  @override
  String get chatStorageMigrationNotificationTitle => '正在更新聊天儲存空間';

  @override
  String get chatStorageMigrationNotificationText =>
      'OmniChat 正在移轉聊天記錄，你可以先切換到其他應用程式。';

  @override
  String get chatMigrationBackupTitle => '升級前要備份聊天記錄嗎？';

  @override
  String get chatMigrationBackupBody => 'OmniChat 會把聊天記錄移轉到新的本機資料庫。這是一次性升級。';

  @override
  String get chatMigrationBackupRecommended =>
      '建議先儲存備份。備份包含舊版聊天檔案與可讀的 chats.json。';

  @override
  String get chatMigrationBackupNow => '立即備份';

  @override
  String get chatMigrationBackupSkip => '不備份並繼續';

  @override
  String get chatMigrationBackupFolderTitle => '選擇備份資料夾';

  @override
  String get chatStorageStartupTitle => '正在準備聊天儲存空間';

  @override
  String get chatStorageStartupSubtitle => '聊天記錄會保留在此裝置上。';

  @override
  String get chatStorageRecoveryTitle => '聊天儲存空間需要處理';

  @override
  String get chatStorageRecoveryBody => '先前安裝的聊天資料庫已遺失。請選擇如何還原聊天記錄。';

  @override
  String get chatStorageRecoveryFailedBody => '復原未完成。你可以重試，或選擇下方其他選項。';

  @override
  String get chatStorageRecoveryRestore => '從備份還原';

  @override
  String get chatStorageRecoveryRestoreHint =>
      '選擇 OmniChat 備份 zip。只會還原聊天記錄與附件；目前的設定與 API 金鑰不會被變更，因此不需要輸入備份密碼。';

  @override
  String get chatStorageRecoveryRebuild => '從舊版 Hive 重建';

  @override
  String get chatStorageRecoveryRebuildHint => '使用未修改的 Hive 檔案重建 SQLite。建議先備份。';

  @override
  String get chatStorageRecoveryReset => '重置聊天儲存空間';

  @override
  String get chatStorageRecoveryResetHint => '建立空白資料庫。Hive 檔案會保留，但不會自動匯入。';

  @override
  String get chatStorageRecoveryRestoring => '正在還原備份…';

  @override
  String get chatStorageRecoveryRebuilding => '正在從舊版 Hive 重建…';

  @override
  String get chatStorageRecoveryResetting => '正在重置聊天儲存空間…';

  @override
  String get chatStorageRecoveryConfirmRestoreTitle => '要還原此備份嗎？';

  @override
  String get chatStorageRecoveryConfirmRestoreBody =>
      '目前 SQLite 聊天記錄會被取代。備份檔案不會被修改。目前的供應商設定與 API 金鑰會保留現狀；若需要完整還原，請到「設定 → 備份與還原」操作。';

  @override
  String get chatStorageRecoveryConfirmRebuildTitle => '要從舊版 Hive 重建嗎？';

  @override
  String get chatStorageRecoveryConfirmRebuildBody =>
      '將使用舊版 Hive 檔案重建 SQLite。Hive 檔案不會被修改。若可能，請先備份。';

  @override
  String get chatStorageRecoveryConfirmResetTitle => '要重置聊天儲存空間嗎？';

  @override
  String get chatStorageRecoveryConfirmResetBody =>
      'SQLite 聊天資料庫將被刪除並重建為空白。舊版 Hive 檔案會保留，但不會自動匯入。';

  @override
  String get chatStorageRecoveryCancel => '取消';

  @override
  String get chatStorageRecoveryErrorTitle => '復原失敗';

  @override
  String get chatStorageRecoveryRestoreDone => '聊天記錄已還原。設定與 API 金鑰未變更。';

  @override
  String get chatStorageRecoveryRebuildDone => '已從舊版 Hive 重建聊天儲存空間。';

  @override
  String get chatStorageRecoveryResetDone => '聊天儲存空間已重置。';

  @override
  String get chatStorageStartupChecking => '正在檢查聊天資料庫…';

  @override
  String get chatStorageStartupOpeningHive => '正在開啟舊版聊天資料…';

  @override
  String get chatStorageStartupImportingMessages => '正在移轉對話與訊息…';

  @override
  String get chatStorageStartupImportingToolEvents => '正在移轉工具結果…';

  @override
  String get chatStorageStartupImportingWorkspaces => '正在移轉工作區設定…';

  @override
  String get chatStorageStartupValidating => '正在驗證移轉後的資料…';

  @override
  String get chatStorageStartupOpening => '正在開啟聊天儲存空間…';

  @override
  String chatStorageStartupCounts(int conversations, int messages) {
    return '$conversations 個對話 · $messages 則訊息';
  }

  @override
  String chatStorageStartupQuarantine(int count) {
    return '$count 項需要檢查';
  }

  @override
  String get chatStorageStartupInitialHint =>
      '聊天記錄較多時可能需要一點時間，請保持 OmniChat 開啟直到完成。';

  @override
  String get chatStorageStartupFailedTitle => '聊天儲存空間未能啟動';

  @override
  String get chatStorageStartupFailedBody => '沒有刪除任何資料。請重試，或複製診斷資訊以便排查。';

  @override
  String get chatStorageStartupRetry => '重試';

  @override
  String get chatStorageStartupCopyDiagnostics => '複製診斷資訊';

  @override
  String get chatStorageStartupDiagnosticsCopied => '診斷資訊已複製。';

  @override
  String get storageSpaceTotalLabel => '已用空間';

  @override
  String storageSpaceClearableLabel(String size) {
    return '可清理：$size';
  }

  @override
  String storageSpaceClearableHint(String size) {
    return '共發現可清理空間 $size';
  }

  @override
  String storageSpaceFilesCount(int count) {
    return '$count 個檔案';
  }

  @override
  String get storageSpaceSafeToClearHint => '可安全清理，不影響聊天記錄。';

  @override
  String get storageSpaceNotSafeToClearHint => '可能影響聊天記錄，請謹慎刪除。';

  @override
  String get storageSpaceClearAvatarCacheButton => '清理頭像快取';

  @override
  String get storageSpaceClearCacheButton => '清理快取';

  @override
  String get storageSpaceClearLogsButton => '清理日誌';

  @override
  String get storageSpaceBreakdownTitle => '明細';

  @override
  String get storageSpaceDeleteConfirmTitle => '確認刪除';

  @override
  String storageSpaceDeleteUploadsConfirmMessage(int count) {
    return '刪除 $count 個項目？刪除後聊天記錄中的附件可能無法開啟。';
  }

  @override
  String storageSpaceDeletedUploadsDone(int count) {
    return '已刪除 $count 個項目';
  }

  @override
  String get storageSpaceNoUploads => '暫無內容';

  @override
  String get storageSpaceClearSelection => '清除選取';

  @override
  String get storageSpaceSelectAll => '全選';

  @override
  String storageSpaceSelectedCount(int count) {
    return '已選 $count 項';
  }

  @override
  String storageSpaceUploadsCount(int count) {
    return '共 $count 項';
  }

  @override
  String get displaySettingsPageThemeSettingsTitle => '主題設定';

  @override
  String get displaySettingsPageLanguageTitle => '應用程式語言';

  @override
  String get displaySettingsPageLanguageChineseLabel => '简体中文';

  @override
  String get displaySettingsPageLanguageEnglishLabel => 'English';

  @override
  String get displaySettingsPageChatItemDisplayTitle => '聊天項顯示';

  @override
  String get displaySettingsPageRenderingSettingsTitle => '渲染設定';

  @override
  String get displaySettingsPageBehaviorStartupTitle => '行為與啟動';

  @override
  String get displaySettingsPageHapticsSettingsTitle => '觸覺回饋';

  @override
  String get displaySettingsPageAndroidBackgroundChatTitle => '後台聊天生成';

  @override
  String get androidBackgroundStatusOff => '關閉';

  @override
  String get androidBackgroundStatusOn => '開啟';

  @override
  String get androidBackgroundStatusOther => '關閉並發送消息';

  @override
  String get displaySettingsPageChatMessageBackgroundTitle => '聊天訊息背景';

  @override
  String get displaySettingsPageChatMessageBackgroundFrosted => '模糊';

  @override
  String get displaySettingsPageChatMessageBackgroundSolid => '純色';

  @override
  String get displaySettingsPageChatMessageBackgroundDefault => '預設';

  @override
  String get displaySettingsPageAppFontTitle => '應用字體';

  @override
  String get displaySettingsPageFontLocalFileLabel => '本機檔案';

  @override
  String get desktopFontFamilySystemDefault => '系統預設';

  @override
  String get displaySettingsPageCodeFontTitle => '程式碼字體';

  @override
  String get desktopFontFamilyMonospaceDefault => '系統預設';

  @override
  String get displaySettingsPageChatFontSizeTitle => '聊天字體大小';

  @override
  String get displaySettingsPageAutoScrollIdleTitle => '自動回到底部延遲';

  @override
  String get displaySettingsPageAutoScrollDisabledLabel => '已關閉';

  @override
  String get displaySettingsPageChatBackgroundMaskTitle => '聊天背景遮罩透明度';

  @override
  String get fontPickerChooseLocalFile => '選擇本機檔案';

  @override
  String get fontPickerGetFromGoogleFonts => '從 Google Fonts 取得';

  @override
  String get displaySettingsPageFontResetLabel => '回復預設設定';

  @override
  String get androidBackgroundOptionOn => '開啟';

  @override
  String get androidBackgroundOptionOnNotify => '開啟並在生成完時發送消息';

  @override
  String get androidBackgroundOptionOff => '關閉';

  @override
  String get displaySettingsPageChatFontSampleText => '這是一個範例的聊天文本';

  @override
  String get displaySettingsPageAutoScrollEnableTitle => '自動回到底部';

  @override
  String get displaySettingsPageAutoScrollIdleSubtitle => '使用者停止捲動後等待多久再自動回到底部';

  @override
  String get displaySettingsPageShowUserAvatarTitle => '顯示使用者頭像';

  @override
  String get displaySettingsPageShowUserNameTimestampTitle => '顯示使用者名稱與時間戳';

  @override
  String get displaySettingsPageShowUserMessageActionsTitle => '顯示使用者訊息操作按鈕';

  @override
  String get displaySettingsPageChatModelIconTitle => '聊天列表模型圖示';

  @override
  String get displaySettingsPageShowModelNameTimestampTitle => '顯示模型名稱與時間戳';

  @override
  String get displaySettingsPageShowTokenStatsTitle => '顯示Token和上下文統計';

  @override
  String get displaySettingsPageEnableDollarLatexTitle => '啟用 \$...\$ 渲染';

  @override
  String get displaySettingsPageEnableMathTitle => '啟用數學公式渲染';

  @override
  String get displaySettingsPageEnableUserMarkdownTitle => '使用者訊息 Markdown 渲染';

  @override
  String get displaySettingsPageEnableReasoningMarkdownTitle =>
      '思维鏈 Markdown 渲染';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockTitle => '自動摺疊程式碼區塊';

  @override
  String get displaySettingsPageLongImageTilingTitle => '長圖分塊匯出';

  @override
  String get displaySettingsPageMobileCodeBlockWrapTitle => '行動端程式碼區塊自動換行';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesTitle => '超過多少行自動摺疊';

  @override
  String get displaySettingsPageAutoCollapseCodeBlockLinesUnit => '行';

  @override
  String get displaySettingsPageShowThinkingCardsTitle => '顯示思考卡片';

  @override
  String get displaySettingsPageShowThinkingCardsSubtitle =>
      '關閉後，聊天中不再顯示思考過程卡片';

  @override
  String get displaySettingsPageShowToolCardsTitle => '顯示工具卡片';

  @override
  String get displaySettingsPageShowToolCardsSubtitle => '關閉後，聊天中不再顯示工具呼叫卡片';

  @override
  String get displaySettingsPageAutoCollapseThinkingTitle => '自動折疊思考';

  @override
  String get displaySettingsPageReplayToolResultsTitle => '跨輪重放工具結果';

  @override
  String get displaySettingsPageSendToolImagesTitle => '傳送工具結果圖片';

  @override
  String get displaySettingsPageAnswerReviewTitle => '自我審查';

  @override
  String get displaySettingsPageAnswerReviewDescription => '在最終回答送出前自我審查並修正';

  @override
  String get displaySettingsPageAnswerReviewOptionOff => '關閉';

  @override
  String get displaySettingsPageAnswerReviewOptionSmart => '智慧';

  @override
  String get displaySettingsPageAnswerReviewOptionAlways => '每次';

  @override
  String get displaySettingsPageAnswerReviewSmartHint =>
      '只在有工具結果、長回答、程式碼、數字或網址時執行';

  @override
  String get displaySettingsPageAnswerReviewCostHint =>
      '自我審查會多一次模型請求，可能增加延遲與 token 費用';

  @override
  String get chatAnswerReviewInProgress => '自我審查中…';

  @override
  String get chatAnswerReviewRevising => '正在修正回答…';

  @override
  String get chatAnswerReviewFailedOpen => '自我審查未完成，已保留原回答';

  @override
  String get chatAnswerReviewCardTitle => '自我審查';

  @override
  String get chatAnswerReviewStatusReviewing => '自我審查中';

  @override
  String get chatAnswerReviewStatusPassed => '已通過';

  @override
  String get chatAnswerReviewStatusRevising => '修正中';

  @override
  String get chatAnswerReviewStatusRevised => '已修正';

  @override
  String get chatAnswerReviewStatusFailedOpen => '自我審查未完成';

  @override
  String get chatAnswerReviewStatusRevisionFailed => '修正失敗';

  @override
  String get chatAnswerReviewStatusCancelled => '已取消';

  @override
  String get chatAnswerReviewStatusInterrupted => '已中斷';

  @override
  String chatAnswerReviewIssueCount(int count) {
    return '$count 個問題';
  }

  @override
  String get chatAnswerReviewDraftTitle => '初稿';

  @override
  String chatAnswerReviewDraftChars(int count) {
    return '$count 字';
  }

  @override
  String get chatAnswerReviewDraftTruncated => '初稿過長，已截斷。';

  @override
  String get chatAnswerReviewShowDraft => '顯示完整初稿';

  @override
  String get chatAnswerReviewHideDraft => '收合初稿';

  @override
  String get chatAnswerReviewIssuesTitle => '自我審查結果';

  @override
  String get chatAnswerReviewNoIssues => '未發現阻擋性問題。';

  @override
  String get chatAnswerReviewSeverityBlocker => '阻擋';

  @override
  String get chatAnswerReviewSeverityMajor => '重要';

  @override
  String get chatAnswerReviewSeverityMinor => '輕微';

  @override
  String get chatAnswerReviewLocation => '位置';

  @override
  String get chatAnswerReviewProblem => '問題';

  @override
  String get chatAnswerReviewFix => '建議修正';

  @override
  String get chatAnswerReviewDiffTitle => '修正差異';

  @override
  String chatAnswerReviewDiffSummary(int added, int removed) {
    return '+$added / −$removed';
  }

  @override
  String get chatAnswerReviewDiffNone => '修正後內容與初稿相同。';

  @override
  String get chatAnswerReviewShowDiff => '顯示差異';

  @override
  String get chatAnswerReviewHideDiff => '隱藏差異';

  @override
  String chatAnswerReviewReviewTime(int ms) {
    return '自我審查 $ms ms';
  }

  @override
  String chatAnswerReviewRevisionTime(int ms) {
    return '修正 $ms ms';
  }

  @override
  String chatAnswerReviewTokens(int tokens) {
    return '$tokens tokens';
  }

  @override
  String get chatAnswerReviewFailTimeout => '逾時';

  @override
  String get chatAnswerReviewFailError => '請求失敗';

  @override
  String get chatAnswerReviewFailEmpty => '回應為空';

  @override
  String get chatAnswerReviewFailMalformed => '無法解析自我審查結果';

  @override
  String get chatAnswerReviewFailRevisionFailed => '修正失敗，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionToolCall => '修正輸出無法解析的工具呼叫，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionPaused => '修正需要工具審批，已保留原回答';

  @override
  String get chatAnswerReviewFailRevisionPatchFailed => '局部修補套用失敗，已保留原回答';

  @override
  String get chatAnswerReviewFailCancelled => '已由你取消';

  @override
  String get chatAnswerReviewFailInterrupted => '完成前中斷';

  @override
  String get chatAnswerReviewReviewingHint => '正在審查初稿內容。';

  @override
  String chatAnswerReviewGroupSummary(String status, int count) {
    return '$status · $count 個問題';
  }

  @override
  String get displaySettingsPageShowUpdatesTitle => '顯示更新';

  @override
  String get displaySettingsPageMessageNavButtonsTitle => '訊息導航按鈕';

  @override
  String get displaySettingsPageShowChatListDateTitle => '顯示對話列表日期';

  @override
  String get displaySettingsPageKeepSidebarOpenOnAssistantTapTitle =>
      '點選專案時不自動關閉側邊欄';

  @override
  String get displaySettingsPageKeepSidebarOpenOnTopicTapTitle =>
      '點選話題時不自動關閉側邊欄';

  @override
  String get displaySettingsPageKeepAssistantListExpandedOnSidebarCloseTitle =>
      '關閉側邊欄時不折疊專案列表';

  @override
  String get displaySettingsPageNewChatOnAssistantSwitchTitle => '切換專案時新建對話';

  @override
  String get displaySettingsPageNewChatAfterDeleteTitle => '刪除話題後新建對話';

  @override
  String get displaySettingsPageNewChatOnLaunchTitle => '啟動時新建對話';

  @override
  String get displaySettingsPageHapticsGlobalTitle => '全域觸覺回饋';

  @override
  String get displaySettingsPageHapticsIosSwitchTitle => '開關觸覺回饋';

  @override
  String get displaySettingsPageHapticsOnSidebarTitle => '側邊欄觸覺回饋';

  @override
  String get displaySettingsPageHapticsOnListItemTapTitle => '列表項點擊觸覺回饋';

  @override
  String get displaySettingsPageHapticsOnCardTapTitle => '卡片點擊觸覺回饋';

  @override
  String get displaySettingsPageHapticsOnGenerateTitle => '訊息生成觸覺回饋';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationTitle =>
      '生成時保持螢幕常亮';

  @override
  String get displaySettingsPageKeepScreenOnDuringGenerationSubtitle =>
      '防止鎖定畫面中斷較長的回覆生成';

  @override
  String get displaySettingsPageLongPasteAsFileTitle => '超長貼上轉為檔案';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdTitle => '轉換門檻';

  @override
  String get displaySettingsPageLongPasteAsFileThresholdUnit => '字元';

  @override
  String get assistantSettingsPageTitle => '專案設定';

  @override
  String get assistantSettingsCopyButton => '複製';

  @override
  String get assistantSettingsDeleteButton => '刪除';

  @override
  String get ttsServicesPageBackButton => '返回';

  @override
  String get ttsServicesPageTitle => '語音服務';

  @override
  String get ttsServicesPageSettingsTooltip => '設定';

  @override
  String get ttsSettingsPageTitle => '語音設定';

  @override
  String get ttsSettingsPlaybackSection => '播放控制';

  @override
  String get ttsSettingsAutoPlayTitle => '自動播放助理回覆';

  @override
  String get ttsSettingsAutoPlayDescription => '當 AI 完成回答時自動朗讀內容';

  @override
  String get ttsSettingsTextSelectionSection => '內容篩選';

  @override
  String get ttsSettingsTextSelectionTitle => '朗讀內容';

  @override
  String get ttsSettingsTextSelectionFullText => '全文';

  @override
  String get ttsSettingsTextSelectionOutsideParentheses => '括號外文字';

  @override
  String get ttsFloatingPlayerLabel => '語音播放器';

  @override
  String get ttsFloatingPauseTooltip => '暫停';

  @override
  String get ttsFloatingResumeTooltip => '繼續播放';

  @override
  String get ttsFloatingReplayTooltip => '重新播放';

  @override
  String get ttsFloatingRewind15Tooltip => '倒退 15 秒';

  @override
  String get ttsFloatingForward15Tooltip => '前進 15 秒';

  @override
  String get ttsFloatingSpeedTooltip => '播放倍速';

  @override
  String get ttsFloatingCloseTooltip => '關閉播放器';

  @override
  String get ttsFloatingExpandTooltip => '展開播放控制';

  @override
  String get ttsFloatingCollapseTooltip => '收起播放控制';

  @override
  String get ttsServicesFieldLanguageTypeLabel => '語言類型';

  @override
  String get ttsServicesFieldLanguageLabel => '語言';

  @override
  String get ttsServicesPageAddTooltip => '新增';

  @override
  String get ttsServicesPageSystemTtsTitle => '系統TTS';

  @override
  String get ttsServicesPageSystemTtsAvailableSubtitle => '使用系統內建語音合成';

  @override
  String ttsServicesPageSystemTtsUnavailableSubtitle(String error) {
    return '不可用：$error';
  }

  @override
  String get ttsServicesPageSystemTtsUnavailableNotInitialized => '未初始化';

  @override
  String get ttsServicesPageTestSpeechText => '你好，這是一次測試語音。';

  @override
  String get ttsServicesPageSystemTtsSettingsTitle => '系統 TTS 設定';

  @override
  String get ttsServicesPageEngineLabel => '引擎';

  @override
  String get ttsServicesPageAutoLabel => '自動';

  @override
  String get ttsServicesPageLanguageLabel => '語言';

  @override
  String get ttsServicesPageSpeechRateLabel => '語速';

  @override
  String get ttsServicesPagePitchLabel => '音調';

  @override
  String get ttsServicesPageDoneButton => '完成';

  @override
  String get ttsServicesPageSettingsSavedMessage => '設定已儲存。';

  @override
  String get ttsServicesViewDetailsButton => '檢視詳細';

  @override
  String get ttsServicesDialogErrorTitle => '錯誤詳情';

  @override
  String get ttsServicesCloseButton => '關閉';

  @override
  String get ttsServicesDialogAddTitle => '新增語音服務';

  @override
  String get ttsServicesDialogEditTitle => '編輯語音服務';

  @override
  String get ttsServicesDialogProviderType => '服務提供者';

  @override
  String get ttsServicesFieldNameLabel => '名稱';

  @override
  String get ttsServicesFieldApiKeyLabel => 'API Key';

  @override
  String get ttsServicesFieldBaseUrlLabel => 'API 基址';

  @override
  String get ttsServicesFieldModelLabel => '模型';

  @override
  String get ttsServicesFieldEmotionLabel => '情感';

  @override
  String get ttsServicesFieldSpeedLabel => '語速';

  @override
  String get ttsServicesFieldVoiceLabel => '音色';

  @override
  String get ttsServicesDeepSeekHint =>
      'DeepSeek TTS 使用 /v1/tools/tts，輸出 24 kHz PCM。音色可選 stella（女聲）或 tide（男聲）。';

  @override
  String get ttsServicesVolcengineHint =>
      '豆包 3.0 與 2.0 使用不同網域與音色。只有使用代理時才需要修改 Base URL。';

  @override
  String get ttsServicesInvalidConfig => '請檢查 API Key、Base URL 與音色後重試。';

  @override
  String get ttsServicesFieldVoiceIdLabel => '音色 ID';

  @override
  String get sttServicesPageBackButton => '返回';

  @override
  String get sttServicesPageTitle => '語音辨識';

  @override
  String get sttServicesDialogAddTitle => '新增語音辨識服務';

  @override
  String get sttServicesDialogEditTitle => '編輯語音辨識服務';

  @override
  String get sttServicesDialogCancelButton => '取消';

  @override
  String get sttServicesDialogAddButton => '新增';

  @override
  String get sttServicesDialogSaveButton => '儲存';

  @override
  String get sttServicesDialogProviderType => '服務類型';

  @override
  String get sttServicesFieldNameLabel => '名稱';

  @override
  String get sttServicesFieldApiKeyLabel => 'API 金鑰';

  @override
  String get sttServicesFieldBaseUrlLabel => 'Base URL';

  @override
  String get sttServicesFieldModelLabel => '模型';

  @override
  String get sttServicesPageSystemSttTitle => '系統STT';

  @override
  String get sttServicesPageSystemSttConfigureTooltip => '設定';

  @override
  String get sttServicesPageNoNetworkServices => '第三方語音辨識尚未開放';

  @override
  String get sttServicesPageNotImplementedBadge => '尚未支援轉錄';

  @override
  String get sttServicesPageAddServiceTooltip => '新增服務';

  @override
  String get sttServicesFieldLanguageLabel => '語言';

  @override
  String get sttServicesFieldLanguageHint => '例如：zh-TW、en 或 auto';

  @override
  String get sttServicesFieldWorkspaceIdLabel => '業務空間 ID';

  @override
  String get sttServicesFieldRegionLabel => '地域';

  @override
  String get sttServicesFieldEndpointAuto => '自動';

  @override
  String get sttServicesEndpointInvalid => '請輸入有效的 http(s) 網址。';

  @override
  String get sttServicesModeLabel => '辨識模式';

  @override
  String get sttServicesModeRealtime => '即時';

  @override
  String get sttServicesModeRecorded => '錄音轉寫';

  @override
  String get sttServicesWorkspaceIdHint => '例如：token-plan';

  @override
  String get sttServicesWorkspaceIdInvalid => '請輸入業務空間 ID，不要填寫網址。';

  @override
  String get sttServicesQwenTokenPlanHint =>
      '使用 Token Plan 時，選擇錄音轉寫，業務空間 ID 填 token-plan，並選擇與金鑰對應的地域。';

  @override
  String get sttServicesDeepSeekHint =>
      'DeepSeek ASR 會上傳最長 120 秒的 WAV 到 /v1/tools/asr，模型與語言自動偵測。';

  @override
  String get sttServicesRealtimeUnsupported => '尚未支援即時轉寫。';

  @override
  String get sttServicesTranscribing => '正在轉寫…';

  @override
  String sttServicesTranscriptionFailed(String error) {
    return '轉寫失敗：$error';
  }

  @override
  String get sttServicesNoSpeechDetected => '未偵測到語音。';

  @override
  String get sttServicesMicrophonePermissionDenied => '未授予麥克風權限。';

  @override
  String get sttSystemProviderName => '系統STT';

  @override
  String get sttLanguageSettingsTitle => '語音辨識語言';

  @override
  String get sttLanguageAuto => '自動 (跟隨 App 語言)';

  @override
  String get sttLanguageNoLocalesMessage => '無法取得系統支援的語言列表，已使用自動';

  @override
  String get backupPageImportFromCherryStudio => '從 Cherry Studio 匯入';

  @override
  String get backupPageCancel => '取消';

  @override
  String get backupPageOK => '好的';

  @override
  String get backupPageSelectImportMode => '選擇匯入模式';

  @override
  String get backupPageOverwriteMode => '完全覆蓋';

  @override
  String get backupPageOverwriteModeDescription => '清空本地所有資料後恢復';

  @override
  String get backupPageMergeMode => '智能合併';

  @override
  String get backupPageMergeModeDescription => '僅添加不存在的資料（智能去重）';

  @override
  String get backupPageExporting => '正在匯出...';

  @override
  String get backupPageTitle => '備份與還原';

  @override
  String get backupPageBackupManagement => '備份管理';

  @override
  String get backupPageChatsLabel => '聊天記錄';

  @override
  String get backupPageFilesLabel => '檔案';

  @override
  String get backupPageEncryptSettingsLabel => '加密備份設定';

  @override
  String get backupPageEncryptSettingsHint =>
      '僅加密備份中的設定檔（API 金鑰、憑證）；聊天與附件不加密，每次備份皆需輸入密碼。';

  @override
  String get backupPageWebDavBackup => 'WebDAV 備份';

  @override
  String get backupPageWebDavServerSettings => 'WebDAV 伺服器設定';

  @override
  String get backupPageTestConnection => '測試連線';

  @override
  String get backupPageTestDone => '測試完成';

  @override
  String get backupPageRestore => '還原';

  @override
  String get backupPageRestartRequired => '需要重啟應用程式';

  @override
  String get backupPageRestartContent => '還原完成，需要重啟以完全生效。';

  @override
  String get backupPageBackupNow => '立即備份';

  @override
  String get backupPageEncryptionTitle => '備份加密';

  @override
  String get backupPageEncryptionPassword => '密碼';

  @override
  String get backupPageEncryptionPasswordHint => '選填：設定後備份中的設定資料將以 AES-GCM 加密';

  @override
  String get backupPageEncryptionConfirm => '確認密碼';

  @override
  String get backupPageEncryptionMismatch => '兩次輸入的密碼不一致';

  @override
  String get backupPageEncryptionTooShort => '密碼至少需 8 個字元';

  @override
  String get backupPageEncryptionWrongPassword => '密碼錯誤或備份已損毀';

  @override
  String get backupPageEncryptionRequiredTitle => '此備份已加密';

  @override
  String get backupPageEncryptionRequiredHint => '請輸入備份密碼以還原';

  @override
  String get backupPageEncryptionInvalidBackup => '備份中的加密設定已損毀或版本不受支援';

  @override
  String get backupPageBackupUploadedEncrypted => '備份已上傳（設定已加密）';

  @override
  String get backupPageBackupUploadedPlain => '備份已上傳（設定未加密）';

  @override
  String backupPageBackupUploadedToPathEncrypted(String path) {
    return '備份已上傳至 $path（設定已加密）';
  }

  @override
  String backupPageBackupUploadedToPathPlain(String path) {
    return '備份已上傳至 $path（設定未加密）';
  }

  @override
  String backupPageBackupFailed(String detail) {
    return '備份失敗：$detail';
  }

  @override
  String get backupPageExportSavedEncrypted => '檔案已儲存（設定已加密）';

  @override
  String get backupPageExportSavedPlain => '檔案已儲存（設定未加密）';

  @override
  String backupPageExportSaveFailed(String detail) {
    return '儲存檔案失敗：$detail';
  }

  @override
  String get backupPageEncryptionPasswordRequired => '請輸入備份密碼';

  @override
  String get backupPageSettingsNotApplied => '聊天資料已還原，但設定未套用。';

  @override
  String get backupPageLocalBackup => '本機備份';

  @override
  String get backupPageImportBackupFile => '備份檔案匯入';

  @override
  String get backupPageImportFromChatbox => '從 Chatbox 匯入';

  @override
  String get backupPageRemoteBackups => '遠端備份';

  @override
  String get backupPageNoBackups => '暫無備份';

  @override
  String get backupPageSave => '儲存';

  @override
  String get backupPageWebDavServerUrl => 'WebDAV 伺服器地址';

  @override
  String get backupPagePassword => '密碼';

  @override
  String get backupPagePath => '路徑';

  @override
  String instructionInjectionImportSuccess(int count) {
    return '已匯入 $count 個指令注入';
  }

  @override
  String get instructionInjectionBackTooltip => '返回';

  @override
  String get instructionInjectionImportTooltip => '從檔案匯入';

  @override
  String get instructionInjectionAddTooltip => '新增指令注入';

  @override
  String get instructionInjectionAddTitle => '新增指令注入';

  @override
  String get networkProxyEnableLabel => '啟動代理';

  @override
  String get networkProxyType => '代理類型';

  @override
  String get networkProxyServerHost => '伺服器地址';

  @override
  String get networkProxyPort => '連接埠';

  @override
  String get networkProxyUsername => '使用者名稱';

  @override
  String get networkProxyOptionalHint => '可選';

  @override
  String get networkProxyPassword => '密碼';

  @override
  String get networkProxyPriorityNote => '同時啟用全域代理與供應商代理時，將優先使用供應商代理。';

  @override
  String get networkProxyTestHeader => '連線測試';

  @override
  String get networkProxyTestUrlHint => '測試地址';

  @override
  String get networkProxyTesting => '測試中…';

  @override
  String get networkProxyTestButton => '測試';

  @override
  String get networkProxyTestSuccess => '連線成功';

  @override
  String networkProxyTestFailed(String error) {
    return '測試失敗：$error';
  }

  @override
  String get networkProxyNoUrl => '請輸入測試地址';

  @override
  String get networkProxyTypeHttps => 'HTTPS';

  @override
  String get networkProxyTypeSocks5 => 'SOCKS5';

  @override
  String get networkProxyTypeHttp => 'HTTP';

  @override
  String get assistantEditRegexDescription => '為使用者/專案訊息配置正則規則，可修改或僅調整顯示效果。';

  @override
  String get assistantEditAddRegexButton => '新增正則規則';

  @override
  String get assistantRegexUntitled => '未命名規則';

  @override
  String get assistantRegexDeleteButton => '刪除';

  @override
  String get assistantRegexScopeUser => '使用者';

  @override
  String get assistantRegexScopeAssistant => '專案';

  @override
  String get assistantRegexScopeVisualOnly => '僅視覺';

  @override
  String get assistantRegexValidationError => '請填寫名稱、正則表達式，並至少選擇一個範圍。';

  @override
  String get assistantRegexInvalidPattern => '正則表達式無效';

  @override
  String get assistantRegexAddTitle => '新增正則規則';

  @override
  String get assistantRegexEditTitle => '編輯正則規則';

  @override
  String get assistantRegexAddAction => '新增';

  @override
  String get assistantRegexSaveAction => '儲存';

  @override
  String get assistantRegexNameLabel => '規則名稱';

  @override
  String get assistantRegexPatternLabel => '正則表達式';

  @override
  String get assistantRegexReplacementLabel => '替換字串';

  @override
  String get assistantRegexScopeLabel => '影響範圍';

  @override
  String get assistantRegexCancelButton => '取消';

  @override
  String get themeSettingsPageDynamicColorSection => '動態顏色';

  @override
  String get themeSettingsPageUseDynamicColorTitle => '系統動態配色';

  @override
  String get themeSettingsPageUseDynamicColorSubtitle => '基於系統配色（Android 12+）';

  @override
  String get themeSettingsPageUsePureBackgroundTitle => '純色背景';

  @override
  String get themeSettingsPageUsePureBackgroundSubtitle => '僅氣泡與強調色隨主題變化';

  @override
  String get fontPickerFilterHint => '輸入以過濾字體…';

  @override
  String get logViewerTitle => '請求日誌';

  @override
  String get logViewerEmpty => '暫無日誌';

  @override
  String get logViewerCurrentLog => '目前日誌';

  @override
  String get logViewerExport => '匯出';

  @override
  String get chatHistoryPageTitle => '聊天歷史';

  @override
  String get chatHistoryPageSearchTooltip => '搜尋';

  @override
  String get chatHistoryPageDeleteAllTooltip => '刪除未置頂';

  @override
  String get chatHistoryPageDeleteAllDialogTitle => '刪除未置頂對話';

  @override
  String get chatHistoryPageDeleteAllDialogContent => '確認要刪除所有未置頂的對話嗎？已置頂的會保留。';

  @override
  String get chatHistoryPageCancel => '取消';

  @override
  String get chatHistoryPageDelete => '刪除';

  @override
  String get chatHistoryPageDeletedAllSnackbar => '已刪除未置頂的對話';

  @override
  String get chatHistoryPageSearchHint => '搜尋對話';

  @override
  String get chatHistoryPageNoConversations => '暫無對話';

  @override
  String get chatHistoryPagePinnedSection => '置頂';

  @override
  String get chatHistoryPagePinned => '已置頂';

  @override
  String get chatHistoryPagePin => '置頂';

  @override
  String get assistantTagsCreateDialogTitle => '建立標籤';

  @override
  String get assistantTagsNameHint => '標籤名稱';

  @override
  String get assistantTagsCreateDialogCancel => '取消';

  @override
  String get assistantTagsCreateDialogOk => '建立';

  @override
  String get assistantTagsRenameDialogTitle => '重新命名標籤';

  @override
  String get assistantTagsRenameDialogOk => '重新命名';

  @override
  String get assistantTagsDeleteConfirmTitle => '刪除標籤';

  @override
  String get assistantTagsDeleteConfirmContent => '確定要刪除該標籤嗎？';

  @override
  String get assistantTagsDeleteConfirmCancel => '取消';

  @override
  String get assistantTagsDeleteConfirmOk => '刪除';

  @override
  String get assistantTagsManageTitle => '管理標籤';

  @override
  String get sideDrawerChooseAssistantTitle => '選擇專案';

  @override
  String get searchServicesPageAtLeastOneServiceRequired => '至少需要一個搜尋服務';

  @override
  String get searchServicesPageAtLeastOneSelectedRequired => '至少需要選中一個搜尋服務';

  @override
  String get modelDetailSheetChatType => '聊天';

  @override
  String get modelDetailSheetEmbeddingType => '嵌入';

  @override
  String get providerDetailPageMultiKeyModeTitle => '多Key模式';

  @override
  String get providerDetailPageResponseApiTitle => 'Response API (/responses)';

  @override
  String get providerDetailPageVertexAiTitle => 'Vertex AI';

  @override
  String get providerDetailPageAihubmixAppCodeLabel => '應用 Code（享 10% 優惠）';

  @override
  String get providerDetailPageAihubmixAppCodeHelp =>
      '為請求附加 APP-Code，可享 10% 優惠，僅對 AIhubmix 生效。';

  @override
  String get providerDetailPageClaudePromptCachingTitle =>
      'Claude Prompt Caching';

  @override
  String get providerDetailPageClaudePromptCachingHelp =>
      '透過 Claude 官方或 OpenRouter 呼叫 Claude 時附加 cache_control。';

  @override
  String get providerDetailPageClaudePromptCachingTtlTitle => '快取 TTL';

  @override
  String get providerDetailPageClaudePromptCachingTtlHelp =>
      '5 分鐘為預設值。1 小時寫入成本更高，但長對話中可減少重複重建快取。';

  @override
  String get providerDetailPageClaudePromptCachingTtl5m => '5 分鐘';

  @override
  String get providerDetailPageClaudePromptCachingTtl1h => '1 小時';

  @override
  String get providerDetailPageProviderTypeTitle => '供應商類型';

  @override
  String get providerDetailPageDeleteAllModelsWarning => '此操作不可撤回';

  @override
  String get shareProviderSheetShareButton => '分享';

  @override
  String get assistantEditImageUrlDialogCancel => '取消';

  @override
  String get assistantEditImageUrlDialogSave => '儲存';

  @override
  String get assistantEditQQAvatarDialogTitle => '使用QQ頭像';

  @override
  String get assistantEditQQAvatarDialogHint => '輸入QQ號碼（5-12位）';

  @override
  String get assistantEditQQAvatarRandomButton => '隨機QQ';

  @override
  String get assistantEditQQAvatarFailedMessage => '取得隨機QQ頭像失敗，請重試';

  @override
  String get assistantEditQQAvatarDialogCancel => '取消';

  @override
  String get assistantEditQQAvatarDialogSave => '儲存';

  @override
  String get assistantEditGalleryErrorMessage => '無法開啟相簿，試試輸入圖片連結';

  @override
  String get assistantEditGeneralErrorMessage => '發生錯誤，試試輸入圖片連結';

  @override
  String get assistantEditSystemPromptImportEmpty => '檔案內容為空';

  @override
  String get assistantEditSystemPromptImportSuccess => '已從檔案更新系統提示詞';

  @override
  String assistantEditSystemPromptImportFailed(String error) {
    return '匯入失敗';
  }

  @override
  String get assistantEditSampleUser => '使用者';

  @override
  String get assistantEditSampleMessage => '你好啊';

  @override
  String get assistantEditSampleReply => '你好，有什麼我可以幫你的嗎？';

  @override
  String get assistantEditSystemPromptTitle => '系統提示詞';

  @override
  String get assistantEditSystemPromptImportButton => '從檔案匯入';

  @override
  String get assistantEditSystemPromptHint => '輸入系統提示詞…';

  @override
  String get assistantEditAvailableVariables => '可用變數：';

  @override
  String get assistantEditVariableDate => '日期';

  @override
  String get assistantEditVariableTime => '時間';

  @override
  String get assistantEditVariableDatetime => '日期和時間';

  @override
  String get assistantEditVariableModelId => '模型ID';

  @override
  String get assistantEditVariableModelName => '模型名稱';

  @override
  String get assistantEditVariableLocale => '語言環境';

  @override
  String get assistantEditVariableTimezone => '時區';

  @override
  String get assistantEditVariableSystemVersion => '系統版本';

  @override
  String get assistantEditVariableDeviceInfo => '裝置資訊';

  @override
  String get assistantEditVariableBatteryLevel => '電池電量';

  @override
  String get assistantEditVariableNickname => '使用者暱稱';

  @override
  String get assistantEditVariableAssistantName => '專案名稱';

  @override
  String get assistantEditMessageTemplateTitle => '聊天內容範本';

  @override
  String get assistantEditVariableRole => '角色';

  @override
  String get assistantEditVariableMessage => '內容';

  @override
  String get assistantEditPresetAddUser => '新增預設使用者訊息';

  @override
  String get assistantEditPresetAddAssistant => '新增預設專案訊息';

  @override
  String get assistantEditPresetTitle => '預設對話訊息';

  @override
  String get assistantEditPresetEmpty => '暫無預設訊息';

  @override
  String get assistantEditPresetInputHintAssistant => '輸入專案訊息…';

  @override
  String get assistantEditPresetInputHintUser => '輸入使用者訊息…';

  @override
  String get assistantEditPresetEditDialogTitle => '編輯預設訊息';

  @override
  String get assistantEditMcpConnectedTag => '已連線';

  @override
  String get assistantEditQuickPhraseDescription =>
      '管理此專案的快捷片語。點擊下方按鈕以新增或編輯片語。';

  @override
  String get assistantEditAddQuickPhraseButton => '新增快捷片語';

  @override
  String get mermaidPreviewOpenFailed => '無法打開預覽';

  @override
  String get qrScanPageTitle => '掃碼匯入';

  @override
  String get qrScanPageInstruction => '將QR Code對準取景框';

  @override
  String get defaultModelPageBackTooltip => '返回';

  @override
  String get defaultModelPageTitle => '預設模型';

  @override
  String defaultModelPageTitleVars(String contentVar, String localeVar) {
    return '變數: 對話內容: $contentVar, 語言: $localeVar';
  }

  @override
  String defaultModelPageTranslateVars(String sourceVar, String targetVar) {
    return '變數：原始文本：$sourceVar，目標語言：$targetVar';
  }

  @override
  String defaultModelPageSummaryVars(
    String previousSummaryVar,
    String userMessagesVar,
  ) {
    return '變數：舊摘要：$previousSummaryVar，新訊息：$userMessagesVar';
  }

  @override
  String get messageEditPageSave => '儲存';

  @override
  String get chatMessageWidgetTranslating => '翻譯中...';

  @override
  String get messageExportSheetAssistant => '專案';

  @override
  String get messageExportSheetDefaultTitle => '新對話';

  @override
  String messageExportSheetExportedAs(String filename) {
    return '已匯出為 $filename';
  }

  @override
  String messageExportSheetExportFailed(String error) {
    return '匯出失敗: $error';
  }

  @override
  String messageExportSheetImageTooLarge(String size) {
    return '圖片過大（$size）。請改用 Markdown 或分段匯出。';
  }

  @override
  String get messageExportSheetFormatTitle => '匯出格式';

  @override
  String get multiKeyPageTitle => '多Key管理';

  @override
  String get multiKeyPageDeleteErrorsTooltip => '刪除錯誤';

  @override
  String get multiKeyPageDetect => '檢測';

  @override
  String get multiKeyPageAdd => '新增';

  @override
  String get multiKeyPageTotal => '總數';

  @override
  String get multiKeyPageNormal => '正常';

  @override
  String get multiKeyPageError => '錯誤';

  @override
  String get multiKeyPageStrategyPriority => '優先級';

  @override
  String get multiKeyPageStrategyLeastUsed => '最少使用';

  @override
  String get multiKeyPageStrategyRandom => '隨機';

  @override
  String get multiKeyPageStrategyRoundRobin => '輪詢';

  @override
  String get multiKeyPageStrategyTitle => '負載平衡策略';

  @override
  String get multiKeyPageNoKeys => '暫無 Key';

  @override
  String get multiKeyPageStatusActive => '正常';

  @override
  String get multiKeyPageStatusDisabled => '已關閉';

  @override
  String get multiKeyPageStatusError => '錯誤';

  @override
  String get multiKeyPageStatusRateLimited => '限速';

  @override
  String get multiKeyPageEdit => '編輯';

  @override
  String get multiKeyPageDelete => '刪除';

  @override
  String get multiKeyPageDeleteSnackbarDeletedOne => '已刪除 1 個 Key';

  @override
  String get multiKeyPageUndo => '撤銷';

  @override
  String get multiKeyPageUndoRestored => '已撤銷刪除';

  @override
  String get multiKeyPageDuplicateKeyWarning => '該 Key 已存在';

  @override
  String multiKeyPageImportedSnackbar(int n) {
    return '已匯入 $n 個 key';
  }

  @override
  String get multiKeyPagePleaseAddModel => '請先新增模型';

  @override
  String get multiKeyPageDeleteErrorsConfirmTitle => '刪除所有錯誤的 Key？';

  @override
  String get multiKeyPageDeleteErrorsConfirmContent => '這將移除所有狀態為錯誤的 Key。';

  @override
  String multiKeyPageDeletedErrorsSnackbar(int n) {
    return '已刪除 $n 個錯誤 Key';
  }

  @override
  String get multiKeyPageAlias => '別名';

  @override
  String get multiKeyPagePriority => '優先級（1–10）';

  @override
  String get multiKeyPageSave => '儲存';

  @override
  String get multiKeyPageCancel => '取消';

  @override
  String get multiKeyPageAddHint => '請輸入 API Key（多個以逗號或空格分隔）';

  @override
  String get codeBlockPreviewButton => '預覽';

  @override
  String get codeBlockDownloadButton => '下載';

  @override
  String get codeBlockDefaultLanguage => '程式碼';

  @override
  String get htmlPreviewNotSupportedOnLinux => 'Linux 暫不支援 HTML 預覽';

  @override
  String get htmlPreviewLoadTimeout => '預覽載入逾時。';

  @override
  String get htmlPreviewLoadFailed => '預覽載入失敗。';

  @override
  String get htmlPreviewRetry => '重試';

  @override
  String codeBlockCollapsedLines(int n) {
    return '… 已摺疊 $n 行';
  }

  @override
  String get mermaidExportFailed => '匯出失敗';

  @override
  String get mermaidPreviewOpen => '瀏覽器預覽';

  @override
  String imageViewerPageSaveFailed(String error) {
    return '儲存失敗: $error';
  }

  @override
  String get imageViewerPageSaveSuccess => '已儲存到相簿';

  @override
  String get imageViewerPageSaveButton => '儲存圖片';

  @override
  String imageViewerPageShareFailed(String error) {
    return '分享失敗: $error';
  }

  @override
  String imageViewerPageShareFailedOpenFile(String message) {
    return '無法分享，已嘗試開啟檔案: $message';
  }

  @override
  String get desktopNavTranslateTooltip => '翻譯';

  @override
  String get translatePagePasteButton => '貼上';

  @override
  String get translatePageCopyResult => '複製結果';

  @override
  String get translatePageClearAll => '清空全部';

  @override
  String get translatePageInputHint => '輸入要翻譯的內容…';

  @override
  String get translatePageOutputHint => '翻譯結果會顯示在這裡…';

  @override
  String get chatMessageWidgetStopTooltip => '停止';

  @override
  String get chatMessageWidgetTranslateTooltip => '翻譯';

  @override
  String get defaultModelPageUseCurrentModel => '使用目前對話模型';

  @override
  String get defaultModelPageChatModelTitle => '聊天模型';

  @override
  String get defaultModelPageChatModelSubtitle => '全域預設的聊天模型';

  @override
  String get defaultModelPageTitleModelTitle => '標題總結模型';

  @override
  String get defaultModelPageTitleModelSubtitle => '用於總結對話標題的模型，推薦使用快速且便宜的模型';

  @override
  String get defaultModelPageSummaryModelTitle => '摘要模型';

  @override
  String get defaultModelPageSummaryModelSubtitle => '用於生成對話摘要的模型，推薦使用快速且便宜的模型';

  @override
  String get defaultModelPageTranslateModelTitle => '翻譯模型';

  @override
  String get defaultModelPageTranslateModelSubtitle =>
      '用於翻譯訊息內容的模型，推薦使用快速且準確的模型';

  @override
  String get defaultModelPageOcrModelTitle => 'OCR 模型';

  @override
  String get defaultModelPageOcrModelSubtitle => '用於對圖片執行文字辨識的模型';

  @override
  String get defaultModelPageTitlePromptHint => '輸入用於標題總結的提示詞範本';

  @override
  String get defaultModelPageTranslatePromptHint => '輸入用於翻譯的提示詞範本';

  @override
  String get defaultModelPageSummaryPromptHint => '輸入用於生成摘要的提示詞範本';

  @override
  String get defaultModelPageCompressModelTitle => '壓縮模型';

  @override
  String get defaultModelPageCompressModelSubtitle => '用於壓縮對話上下文的模型，建議使用快速模型';

  @override
  String get defaultModelPageCompressPromptHint => '輸入用於上下文壓縮的提示詞範本';

  @override
  String get defaultModelPageCompressBaseTemplate => '基礎模板';

  @override
  String get defaultModelPageCompressReplaceTemplateTitle => '取代目前模板？';

  @override
  String get defaultModelPageCompressReplaceTemplateBody => '切換基礎模板會取代目前的編輯內容。';

  @override
  String get defaultModelPageCompressReplaceTemplateConfirm => '取代';

  @override
  String get defaultModelPageGreetingModelTitle => '問候語模型';

  @override
  String get defaultModelPageGreetingModelSubtitle => '用於在 APP 啟動時生成動態開場問候語';

  @override
  String get defaultModelPageGreetingPromptHint => '輸入用於生成開場問候語的提示詞範本';

  @override
  String get defaultModelPageAnswerReviewModelTitle => '自我審查模型';

  @override
  String get defaultModelPageAnswerReviewModelSubtitle => '啟用自我審查時，用於審查初稿的模型';

  @override
  String get defaultModelPageAnswerReviewPromptHint => '輸入自訂自我審查提示詞';

  @override
  String defaultModelPageAnswerReviewPromptVars(
    String draftVar,
    String toolsVar,
  ) {
    return '可選變數：$draftVar、$toolsVar。請回覆 PASS 或 REVISE。';
  }

  @override
  String defaultModelPageCompressVars(String contentVar, String localeVar) {
    return '變數：對話內容：$contentVar，語言：$localeVar';
  }

  @override
  String get assistantEditEmojiDialogTitle => '選擇表情';

  @override
  String get assistantEditEmojiDialogHint => '輸入或貼上任意表情';

  @override
  String get importProviderSheetCancelButton => '取消';

  @override
  String get chatInputBarAiTeamTooltip => 'AI 團隊';

  @override
  String get chatInputBarImageRatioTooltip => '圖片比例';

  @override
  String get imageRatioOption1x1 => '1:1 正方形';

  @override
  String get imageRatioOption3x4 => '3:4 直幅';

  @override
  String get imageRatioOption4x3 => '4:3 橫幅';

  @override
  String get imageRatioOption16x9 => '16:9 寬螢幕';

  @override
  String get imageRatioOption9x16 => '9:16 直式';

  @override
  String get imageRatioOption2x3 => '2:3 直幅';

  @override
  String get imageRatioOption3x2 => '3:2 橫幅';

  @override
  String get imageRatioOptionAuto => '自動（依來源）';

  @override
  String get aiTeamTitle => 'AI 團隊';

  @override
  String get aiTeamEnable => '啟用 AI 團隊';

  @override
  String get aiTeamShareToolResults => '共享工具執行結果';

  @override
  String get aiTeamShareToolResultsSubtitle =>
      '將各階段的工具呼叫與回傳結果作為參考證據傳遞給後續審計與彙整模型';

  @override
  String get aiTeamProposerCount => '提案模型數量';

  @override
  String get aiTeamProposerModels => '提案模型';

  @override
  String get aiTeamAggregatorModel => '彙整模型';

  @override
  String get aiTeamAggregatorUseCurrent => '使用目前對話選中模型';

  @override
  String get aiTeamProposalPromptLabel => '提案模型提示詞';

  @override
  String get aiTeamAggregatorPromptLabel => '彙整模型提示詞';

  @override
  String get aiTeamResetPrompts => '重置為預設';

  @override
  String get aiTeamEmptyProposerSlot => '未設定（點擊選擇模型）';

  @override
  String get aiTeamFinalAnswerLabel => '協作過程';

  @override
  String aiTeamProposalLabel(int index) {
    return '提案 $index';
  }

  @override
  String get aiTeamStopped => 'AI 團隊已停止';

  @override
  String aiTeamProposalInProgress(int current, int total) {
    return 'AI 團隊執行中… 提案 $current/$total';
  }

  @override
  String get aiTeamThinkingLabel => '思考過程';

  @override
  String get aiTeamToolCallsLabel => '工具調用';

  @override
  String get aiTeamAggregatorLabel => '彙整回答';

  @override
  String get aiTeamRestoreDefaultPrompt => '恢復預設';

  @override
  String get aiTeamAggregatorUserPrompt => '請根據以上提案，整合出一個完整、連貫的最終回答。';

  @override
  String get aiTeamModeLabel => '協作模式';

  @override
  String get aiTeamModeParallel => '並列式 (MoA)';

  @override
  String get aiTeamModeChain => '鍊式 (CMoA)';

  @override
  String get aiTeamCriticCount => '審計模型數量';

  @override
  String get aiTeamCriticPromptLabel => '審計模型提示詞';

  @override
  String aiTeamCriticLabel(int index) {
    return '審計 $index';
  }

  @override
  String get aiTeamProposerPromptLabelShort => '提案模型提示詞';

  @override
  String get aiTeamAggregatorPromptLabelShort => '彙整模型提示詞';

  @override
  String aiTeamCriticInProgress(int current, int total) {
    return 'AI 團隊執行中… 審計 $current/$total';
  }

  @override
  String get displaySettingsPageNewChatPageTitle => '新對話頁面';

  @override
  String get newChatPageSettingsTitle => '新對話頁面設定';

  @override
  String get newChatLogoSettingsHeader => '圖標設定';

  @override
  String get newChatLogoOptionOmnichat => 'OmniChat 圖標';

  @override
  String get newChatLogoOptionModel => '模型圖標';

  @override
  String get newChatLogoOptionCustom => '自訂圖片';

  @override
  String get newChatLogoOptionNone => '不顯示圖標';

  @override
  String get newChatSelectImage => '選擇圖片';

  @override
  String get newChatTextSettingsHeader => '下方文字設定';

  @override
  String get newChatTextOptionPreset => '固定問候語';

  @override
  String get newChatTextOptionAiGreeting => 'AI 智慧動態問候語';

  @override
  String get newChatTextOptionModelName => '目前模型名稱';

  @override
  String get newChatTextOptionCustom => '自訂文字';

  @override
  String get newChatTextOptionNone => '不顯示文字';

  @override
  String get newChatCustomTextDialogTitle => '自訂文字內容';

  @override
  String get newChatCustomTextHint => '輸入在新對話頁面顯示的自訂文字';

  @override
  String get newChatClickToSet => '點擊設定';

  @override
  String get chatMessageWidgetRegenerateConfirmTitle => '確認重新生成';

  @override
  String get chatMessageWidgetRegenerateConfirmContent =>
      '重新生成只會更新目前訊息，不會刪除下面的訊息。確定要繼續嗎？';

  @override
  String get chatMessageWidgetRegenerateConfirmCancel => '取消';

  @override
  String get chatMessageWidgetRegenerateConfirmOk => '重新生成';

  @override
  String get titleModelThinkingTitle => '是否開啟思考';

  @override
  String get greetingModelThinkingTitle => '是否開啟思考';

  @override
  String get mcpServerEditSheetStdioOnlyDesktop => 'STDIO 僅在桌面端可用';

  @override
  String get mcpServerEditSheetStdioCommandRequired => 'STDIO 需要填寫命令';

  @override
  String get mcpServerEditSheetPlaywrightPreset => 'Playwright（瀏覽器 QA）';

  @override
  String get mcpServerEditSheetPlaywrightPresetHint =>
      'STDIO · npx @playwright/mcp@latest — 截圖、console 錯誤與點擊驗證。需要 Node.js 20+。';

  @override
  String get mcpServerEditSheetChromeDevtoolsPreset => 'Chrome DevTools（無頭）';

  @override
  String get mcpServerEditSheetChromeDevtoolsPresetHint =>
      'STDIO · npx chrome-devtools-mcp@1.15.0 — 無頭、隔離執行，支援截圖與主控台檢查。需要 Node.js 20+。';

  @override
  String get browserUseEnvironmentTitle => 'Browser Use 執行環境';

  @override
  String get browserUseStatusChecking => '正在檢查 Chrome 與 Node.js…';

  @override
  String get browserUseStatusReady => '就緒';

  @override
  String get browserUseStatusMissingBrowser =>
      '未找到 Chrome / Chromium / Edge。請安裝 Google Chrome，或在下方指定瀏覽器路徑。';

  @override
  String get browserUseStatusMissingNode =>
      'PATH 中未找到 Node.js 20+（npx）。請先安裝 Node.js。';

  @override
  String get browserUseStatusMissingBoth =>
      '未找到瀏覽器（Chrome/Chromium/Edge）與 Node.js（npx）。請先安裝兩者。';

  @override
  String get browserUseStatusUnsupported =>
      'Browser Use 僅支援 Windows、macOS 與 Linux。';

  @override
  String get browserUseExecutablePathLabel => '自訂瀏覽器執行檔（選填）';

  @override
  String get browserUseExecutablePathHint => '留空則自動偵測';

  @override
  String get browserUseRecheck => '重新檢查';

  @override
  String get browserUseIsolatedNote =>
      '以 --isolated 無頭執行：使用乾淨的瀏覽器設定，不含日常 Cookie 或登入狀態。適合驗證公開網頁或本機開發伺服器。';

  @override
  String get browserUseScopedToolsBadge => '按需內建工具：Chrome DevTools MCP';

  @override
  String get mcpTransportOptionStdio => 'STDIO';

  @override
  String get mcpServerEditSheetStdioCommandLabel => '命令';

  @override
  String get mcpServerEditSheetStdioArgumentsLabel => '參數';

  @override
  String get mcpServerEditSheetStdioWorkingDirectoryLabel => '工作目錄（可選）';

  @override
  String get mcpServerEditSheetStdioEnvironmentTitle => '環境變數';

  @override
  String get mcpServerEditSheetStdioEnvNameLabel => '名稱';

  @override
  String get mcpServerEditSheetStdioEnvValueLabel => '值';

  @override
  String get mcpServerEditSheetStdioAddEnv => '新增環境變數';

  @override
  String get mcpServerEditSheetCancel => '取消';

  @override
  String get sideDrawerDeleteConfirmTitle => '刪除話題';

  @override
  String sideDrawerDeleteConfirmContent(String title) {
    return '確定要刪除話題「$title」嗎？此操作無法撤銷。';
  }

  @override
  String get helloWorld => '你好，世界！';

  @override
  String get settingsPageDisplaySubtitle => '介面主題與字號等外觀設定';

  @override
  String get settingsPageAssistantSubtitle => '預設專案與對話風格';

  @override
  String get settingsPageHotkeys => '快捷鍵';

  @override
  String get languageSelectSheetTitle => '選擇翻譯語言';

  @override
  String get assistantEditDeleteTooltip => '刪除';

  @override
  String get assistantEditUseAssistantAvatarSubtitle =>
      '在聊天中使用專案頭像和名字而不是模型頭像和名字';

  @override
  String get assistantEditConfigureButton => '設定';

  @override
  String get desktopNavChatTooltip => '聊天';

  @override
  String get desktopNavStorageTooltip => '儲存';

  @override
  String get desktopNavThemeToggleTooltip => '主題切換';

  @override
  String get desktopNavSettingsTooltip => '設定';

  @override
  String get assistantEditAvatarImportQQ => 'QQ頭像';

  @override
  String get notificationChatCompletedTitle => '生成完成';

  @override
  String get notificationChatCompletedBody => '專案回覆已生成';

  @override
  String get multiKeyPageAccuracy => '正確率';

  @override
  String get multiKeyPageEditAlias => '編輯別名';

  @override
  String get assistantSettingsEditButton => '編輯';

  @override
  String get hotkeyToggleAppVisibility => '顯示/隱藏應用';

  @override
  String get hotkeyCloseWindow => '關閉視窗';

  @override
  String get hotkeyOpenSettings => '打開設定';

  @override
  String get hotkeyNewTopic => '新建話題';

  @override
  String get hotkeySwitchModel => '切換模型';

  @override
  String get hotkeyToggleAssistantPanel => '切換專案顯示';

  @override
  String get hotkeyToggleTopicPanel => '切換話題顯示';

  @override
  String get hotkeysPressShortcut => '按下快捷鍵';

  @override
  String get hotkeysResetDefault => '重置為預設';

  @override
  String get hotkeysClearShortcut => '清除快捷鍵';

  @override
  String get hotkeysResetAll => '重置所有快捷鍵為預設';

  @override
  String get displaySettingsPageLanguageSubtitle => '選擇介面語言';

  @override
  String get backupPageWebDavTab => 'WebDAV 備份';

  @override
  String get backupPageImportExportTab => '匯入和匯出';

  @override
  String get backupPageSelectImportModeDescription => '請選擇如何匯入備份資料：';

  @override
  String get backupPageBackup => '立即備份';

  @override
  String get backupPageExportToFileSubtitle => '匯出APP資料為檔案';

  @override
  String get backupPageImportBackupFileSubtitle => '匯入本機備份檔案';

  @override
  String get backupPageImportFromOtherApps => '從其他APP匯入';

  @override
  String get backupPageImportFromRikkaHub => '從 RikkaHub 匯入';

  @override
  String get backupPageNotSupportedYet => '暫不支援';

  @override
  String get backupPageRestoreTooltip => '還原';

  @override
  String get backupPageDeleteTooltip => '刪除';

  @override
  String get mermaidExportPng => '匯出 PNG';

  @override
  String get bottomToolsSheetConfigurePrompt => '設定提示詞';

  @override
  String get bottomToolsSheetResetDefault => '重設為預設';

  @override
  String get messageMoreSheetTitle => '更多操作';

  @override
  String get messageMoreSheetNotImplemented => '暫未實現';

  @override
  String get reasoningBudgetSheetTitle => '思維鏈強度';

  @override
  String reasoningBudgetSheetCurrentLevel(Object level) {
    return '目前檔位：$level';
  }

  @override
  String get reasoningBudgetSheetOffSubtitle => '關閉推理功能，直接回答';

  @override
  String get reasoningBudgetSheetAutoSubtitle => '由模型自動決定推理級別';

  @override
  String get reasoningBudgetSheetLightSubtitle => '使用少量推理來回答問題';

  @override
  String get reasoningBudgetSheetMediumSubtitle => '使用較多推理來回答問題';

  @override
  String get reasoningBudgetSheetHeavySubtitle => '使用大量推理來回答問題，適合複雜問題';

  @override
  String get reasoningBudgetSheetCustomLabel => '自訂推理預算 (tokens)';

  @override
  String get reasoningBudgetSheetCustomHint => '例如：2048 (-1 自動，0 關閉)';

  @override
  String get chatMessageWidgetResendTooltip => '重新傳送';

  @override
  String get chatMessageWidgetMoreTooltip => '更多';

  @override
  String get chatMessageWidgetRegenerateTooltip => '重新生成';

  @override
  String get chatMessageWidgetSpeakTooltip => '朗讀';

  @override
  String get chatMessageWidgetBuiltinSearchHideNote => '隱藏內建搜尋工具卡片';

  @override
  String get sideDrawerHistory => '聊天歷史';

  @override
  String get sideDrawerSettings => '設定';

  @override
  String get sideDrawerImportFromQQ => 'QQ頭像';

  @override
  String get sideDrawerQQAvatarDialogTitle => '使用QQ頭像';

  @override
  String get sideDrawerQQAvatarInputHint => '輸入QQ號碼（5-12位）';

  @override
  String get sideDrawerQQAvatarFetchFailed => '取得隨機QQ頭像失敗，請重試';

  @override
  String get sideDrawerRandomQQ => '隨機QQ';

  @override
  String get sideDrawerRename => '重新命名';

  @override
  String get mcpConversationSheetTitle => 'MCP伺服器';

  @override
  String get mcpConversationSheetSubtitle => '選擇在此專案中啟用的服務';

  @override
  String get mcpConversationSheetSelectAll => '全選';

  @override
  String get mcpConversationSheetClearAll => '全不選';

  @override
  String get mcpConversationSheetNoRunning => '暫無已啟動的 MCP 伺服器';

  @override
  String get mcpConversationSheetConnected => '已連線';

  @override
  String mcpConversationSheetToolsCount(Object enabled, Object total) {
    return '工具: $enabled/$total';
  }

  @override
  String modelDetailSheetModelIdDisabledHint(Object modelId) {
    return '$modelId';
  }

  @override
  String get modelDetailSheetSearchTool => '搜尋';

  @override
  String get modelDetailSheetSearchToolDescription => '啟用 Google 搜尋整合';

  @override
  String get modelDetailSheetModelIdExistsError => '模型 ID 已存在';

  @override
  String get providerDetailPageSaveButton => '儲存';

  @override
  String get providerDetailPageSavedSnackbar => '已儲存';

  @override
  String get providersPageModelsCountSuffix => ' models';

  @override
  String get providersPageModelsCountSingleSuffix => '個模型';

  @override
  String get addProviderSheetCancelButton => '取消';

  @override
  String get importProviderSheetInputHint => 'ai-provider:v1:...';

  @override
  String get desktopProviderContextMenuShare => '分享';

  @override
  String get desktopProviderShareCopyText => '複製文字';

  @override
  String get desktopProviderShareCopyQr => '複製 QR 碼';

  @override
  String get providerModelsGetButton => '取得';

  @override
  String get providerDetailPageCapsVision => '視覺';

  @override
  String get providerDetailPageCapsImage => '生圖';

  @override
  String get providerDetailPageCapsTool => '工具';

  @override
  String get providerDetailPageCapsReasoning => '推理';

  @override
  String get searchServicesPageEdit => '編輯';

  @override
  String get searchServicesPageEditServiceTooltip => '編輯服務';

  @override
  String get searchServicesPageDeleteServiceTooltip => '刪除服務';

  @override
  String get searchServicesAddDialogServiceType => '服務類型';

  @override
  String get searchServicesAddDialogBingLocal => '本機';

  @override
  String get searchServicesAddDialogCancel => '取消';

  @override
  String get searchServicesEditDialogEdit => '編輯';

  @override
  String get searchServicesEditDialogCancel => '取消';

  @override
  String get searchSettingsSheetBuiltinSearchDescription => '是否啟用模型內建的搜尋功能';

  @override
  String get searchSettingsSheetClaudeDynamicSearchTitle => '模型內建搜尋（新）';

  @override
  String get searchSettingsSheetClaudeDynamicSearchDescription =>
      '在支援的 Claude 官方模型上使用 `web_search_20260209`，支援動態過濾能力。';

  @override
  String get searchSettingsSheetWebSearchDescription => '是否啟用網頁搜尋';

  @override
  String get aboutPageEasterEggMessage => '\n（好吧現在還沒彩蛋）';

  @override
  String get displaySettingsPageShowUserAvatarSubtitle => '是否在聊天訊息中顯示使用者頭像';

  @override
  String get displaySettingsPageShowUserNameTimestampSubtitle =>
      '是否在聊天訊息中顯示使用者名稱以時間戳';

  @override
  String get displaySettingsPageShowUserMessageActionsSubtitle =>
      '在使用者訊息下方顯示複製、重傳與更多按鈕';

  @override
  String get displaySettingsPageShowModelNameTimestampSubtitle =>
      '是否在聊天訊息中顯示模型名稱及時間戳';

  @override
  String get displaySettingsPageChatModelIconSubtitle => '是否在聊天訊息中顯示模型圖示';

  @override
  String get displaySettingsPageShowTokenStatsSubtitle => '顯示 token 用量與訊息數量';

  @override
  String get displaySettingsPageAutoCollapseThinkingSubtitle =>
      '思考完成後自動折疊，保持介面簡潔';

  @override
  String get displaySettingsPageReplayToolResultsSubtitle =>
      '將上一輪的工具呼叫與結果隨歷史一併傳送給模型，讓模型記住工具執行結果';

  @override
  String get displaySettingsPageShowChatListDateSubtitle => '在左側對話列表中顯示日期分組標籤';

  @override
  String get displaySettingsPageShowUpdatesSubtitle => '顯示應用程式更新通知';

  @override
  String get displaySettingsPageMessageNavButtonsSubtitle => '滾動時顯示快速跳轉按鈕';

  @override
  String get displaySettingsPageHapticsOnSidebarSubtitle => '開啟/關閉側邊欄時啟用觸覺回饋';

  @override
  String get displaySettingsPageHapticsOnGenerateSubtitle => '生成訊息時啟用觸覺回饋';

  @override
  String get displaySettingsPageAutoSwitchTopicsTitle => '自動切換話題';

  @override
  String get desktopDisplaySettingsTopicPositionTitle => '主題位置';

  @override
  String get desktopDisplaySettingsTopicPositionLeft => '左側';

  @override
  String get desktopDisplaySettingsTopicPositionRight => '右側';

  @override
  String get displaySettingsPageNewChatOnLaunchSubtitle => '應用程式啟動時自動建立新對話';

  @override
  String get displaySettingsPageThemeColorTitle => '主題顏色';

  @override
  String get desktopSettingsFontsTitle => '字體設定';

  @override
  String get displaySettingsPageTrayTitle => '系統匣';

  @override
  String get displaySettingsPageTrayShowTrayTitle => '顯示系統匣圖示';

  @override
  String get displaySettingsPageTrayMinimizeOnCloseTitle => '關閉視窗時最小化到系統匣';

  @override
  String get desktopFontAppLabel => '應用字體';

  @override
  String get desktopFontCodeLabel => '程式碼字體';

  @override
  String get desktopFontFilterHint => '輸入以過濾字體…';

  @override
  String get desktopFontLoading => '正在載入字體…';

  @override
  String get displaySettingsPageOtherSettingsTitle => '其他設定';

  @override
  String get themeSettingsPageColorPalettesSection => '配色方案';

  @override
  String get ttsServicesPageAddNotImplemented => '新增 TTS 服務暫未實現';

  @override
  String get ttsServicesPageConfigureTooltip => '設定';

  @override
  String get ttsServicesPageTestVoiceTooltip => '測試語音';

  @override
  String get ttsServicesPageStopTooltip => '停止';

  @override
  String get ttsServicesPageDeleteTooltip => '刪除';

  @override
  String get ttsServicesPageNetworkSectionTitle => '網路 TTS';

  @override
  String get ttsServicesPageNoNetworkServices => '暫無語音服務';

  @override
  String get ttsServicesDialogCancelButton => '取消';

  @override
  String get ttsServicesDialogAddButton => '新增';

  @override
  String get ttsServicesDialogSaveButton => '儲存';

  @override
  String get imageViewerPageShareButton => '分享圖片';

  @override
  String get displaySettingsPageEnableDollarLatexSubtitle =>
      '將 \$...\$ 之間的內容以行內數學公式渲染';

  @override
  String get displaySettingsPageEnableMathSubtitle => '渲染 LaTeX 數學公式（行內與區塊）';

  @override
  String get quickPhraseEditButton => '編輯';

  @override
  String get quickPhraseMenuTitle => '快捷片語';

  @override
  String get assistantEditManageQuickPhraseButton => '管理快捷片語';

  @override
  String get assistantEditMemorySwitchDescription => '允許專案主動儲存並在對話間引用使用者相關資訊';

  @override
  String get assistantEditRecentChatsSwitchDescription =>
      '在新對話中引用最近的對話標題以增強上下文';

  @override
  String get assistantEditPresetRoleUser => '使用者';

  @override
  String get assistantEditPresetRoleAssistant => '專案';

  @override
  String get assistantTagsCreateButton => '建立';

  @override
  String get assistantTagsRenameButton => '重新命名';

  @override
  String get assistantTagsDeleteButton => '刪除';

  @override
  String get mcpTransportTagStdio => 'STDIO';

  @override
  String get networkProxySettingsHeader => '代理設定';

  @override
  String get desktopShowProviderInModelCapsule => '模型膠囊顯示供應商';

  @override
  String get logViewerOpenFolder => '開啟日誌目錄';

  @override
  String get settingsPageStatistics => '統計';

  @override
  String get statsPageTitle => '統計';

  @override
  String get statsPageRangeAllTime => '全部';

  @override
  String get statsPageRangeLast30Days => '最近 30 天';

  @override
  String get statsPageRangePreviousMonth => '上個月';

  @override
  String get statsPageRangePreviousQuarter => '上個季度';

  @override
  String get statsPageRangeCustom => '自訂';

  @override
  String get statsPageHeatmapTitle => '聊天熱力圖';

  @override
  String get statsPageHeatmapLess => '少';

  @override
  String get statsPageHeatmapMore => '多';

  @override
  String get statsPageSummaryTitle => '總覽';

  @override
  String get statsPageTotalConversations => '總對話數';

  @override
  String get statsPageTotalMessages => '總消息數';

  @override
  String get statsPageInputTokens => '輸入 Tokens';

  @override
  String get statsPageOutputTokens => '輸出 Tokens';

  @override
  String get statsPageCachedTokens => '快取 Tokens';

  @override
  String get statsPageLaunchCount => '應用啟動次數';

  @override
  String get statsPageUsageTrendTitle => '用量趨勢';

  @override
  String get statsPageModelUsageTitle => '模型使用率';

  @override
  String get statsPageAssistantUsageTitle => '專案使用率';

  @override
  String get statsPageModelColumn => '模型';

  @override
  String get statsPageAssistantColumn => '專案';

  @override
  String get statsPageMessagesColumn => '消息數';

  @override
  String get statsPageTopicsColumn => '對話數';

  @override
  String get statsPageEmptyTitle => '暫無統計資料';

  @override
  String get statsPageShowAllTooltip => '查看全部';

  @override
  String get statsPageClose => '關閉';

  @override
  String get statsPageUnknownProvider => '未知供應商';

  @override
  String get statsPageUnknownAssistant => '預設專案';

  @override
  String get statsPageUnknownModel => '未知模型';

  @override
  String get statsPageCustomRangeTitle => '自訂時間段';

  @override
  String get statsPageCustomRangeStart => '開始';

  @override
  String get statsPageCustomRangeEnd => '結束';

  @override
  String get statsPageCustomRangeCancel => '取消';

  @override
  String get statsPageCustomRangeApply => '套用';

  @override
  String tokenDetailTotalTokens(int count) {
    return '$count Tokens';
  }

  @override
  String get workspaceTitle => '工作區';

  @override
  String get workspaceNotSet => '未設定（使用預設私有目錄）';

  @override
  String get workspaceChooseFolder => '選擇資料夾';

  @override
  String get workspaceUseDefaultDirectory => '使用預設目錄';

  @override
  String get workspaceClear => '清除工作區';

  @override
  String get workspaceDoNotUse => '不使用工作區';

  @override
  String get workspaceUseProjectDirectory => '使用專案預設目錄';

  @override
  String get workspaceDefaultDirectorySettings => '預設工作目錄';

  @override
  String get workspaceEnableToggle => '啟用工作區';

  @override
  String get workspaceDisabledHint => '工作區未啟用';

  @override
  String get workspaceDirectoryMenu => '工作區目錄';

  @override
  String get workspaceToolsMenu => '工具';

  @override
  String get workspaceToolsTitle => '工具';

  @override
  String get workspaceToolsDescription => '已停用的工具不會提供給模型。工作區未啟用時檔案工具會關閉。';

  @override
  String get workspacePermissionsTitle => '權限';

  @override
  String get workspaceFilesOutsideAllowAllTitle => '工作區外的檔案';

  @override
  String get workspaceFilesOutsideAllowAllSubtitle => '讀取或寫入工作區外時詢問。開啟後全部允許。';

  @override
  String get workspaceShellAllowAllTitle => 'Shell 命令';

  @override
  String get workspaceShellAllowAllSubtitle => '執行 Shell 命令前詢問。開啟後全部允許。';

  @override
  String get addonsWriteTodosSubtitle => '為多步驟任務維護待辦清單';

  @override
  String get addonsAskUserSubtitle => '讓助理在需要決策時向你提問';

  @override
  String get addonsSubagentSubtitle => '把可獨立完成的子任務交給隔離的子代理，只收回結果';

  @override
  String get builtInToolWriteTodosName => '撰寫待辦';

  @override
  String get builtInToolAskUserName => '詢問使用者';

  @override
  String get builtInToolSubagentName => '子代理';

  @override
  String get workspaceDefaultDirectoryPrivate => 'App 私有目錄';

  @override
  String get workspaceUseAppPrivateDirectory => '使用 App 私有目錄';

  @override
  String get workspaceDefaultDirectoryDescription => '這會套用到設定為使用預設目錄的專案與對話。';

  @override
  String get workspaceFiles => '檔案';

  @override
  String get workspaceDiskUsageTitle => '磁碟用量';

  @override
  String workspaceDiskUsageSummary(String size, int count) {
    return '$size · $count 個檔案';
  }

  @override
  String get workspaceDiskUsageHint => '僅計入工作區檔案。';

  @override
  String get workspaceDiskUsageLoading => '正在計算工作區用量…';

  @override
  String get workspaceDiskUsageError => '無法計算此工作區的用量。';

  @override
  String workspaceDiskUsagePartial(int count) {
    return '僅部分掃描：停在 $count 個項目。';
  }

  @override
  String get workspaceDiskUsageRefresh => '重新整理磁碟用量';

  @override
  String get workspaceToolsDeveloperWriteLimit =>
      '開發者模式會將單檔寫入上限提高到 2 MB（預設 512 KB）。';

  @override
  String get workspaceSelectFolderDialogTitle => '選擇工作區';

  @override
  String get workspaceFileBrowserEmpty => '此目錄是空的。';

  @override
  String workspaceFileBrowserReadError(Object error) {
    return '無法讀取此目錄：$error';
  }

  @override
  String workspaceFileBrowserOpenError(Object error) {
    return '無法開啟項目：$error';
  }

  @override
  String get chatMessageWidgetShowInFolder => '顯示所在資料夾';

  @override
  String get workspaceShowInFolderUnavailable => '此資料夾無法在系統檔案管理員中開啟。';

  @override
  String get chatMessageWidgetOpenExternally => '外部開啟';

  @override
  String get chatMessageWidgetDownload => '下載';

  @override
  String get chatMessageWidgetFileActions => '檔案操作';

  @override
  String get markdownTableLabel => '表格';

  @override
  String get markdownTableExportMarkdownButton => '匯出 Markdown';

  @override
  String get markdownAlertNoteTitle => '注意';

  @override
  String get markdownAlertTipTitle => '提示';

  @override
  String get markdownAlertImportantTitle => '重要';

  @override
  String get markdownAlertWarningTitle => '警告';

  @override
  String get markdownAlertCautionTitle => '小心';

  @override
  String get mermaidImageTab => '圖形';

  @override
  String get mermaidCodeTab => '程式碼';

  @override
  String get webView2NotAvailableTitle => 'WebView2 不可用';

  @override
  String get webView2NotAvailableMessage =>
      '系統缺少 Microsoft Edge WebView2 Runtime，無法在此顯示內容。請安裝 WebView2 Runtime 後重試，或改用外部瀏覽器開啟。';

  @override
  String get webView2InstallAction => '安裝 WebView2 Runtime';

  @override
  String get aboutPageAiContentPolicy => 'AI 內容政策';

  @override
  String get aiContentPolicyDisclaimer =>
      '回覆由 AI 生成，可能不準確、過時、有偏見或不當。在依賴重要資訊前請務必自行查證。';

  @override
  String get aiContentPolicyReportAction => '開啟 GitHub Issues';

  @override
  String get aiContentPolicyReportHint => '如需回報有害或不當內容，請至 GitHub 建立 Issue。';

  @override
  String get softStopMaxStepsNote => '執行已達步數上限並停止，傳送訊息即可繼續。';

  @override
  String get softStopTokenBudgetNote => '執行已達 Token 預算並停止，傳送訊息即可繼續。';

  @override
  String get modelDetailReasoningSectionTitle => '推理檔位覆寫';

  @override
  String get modelDetailReasoningModeInherited => '跟隨內建規則';

  @override
  String get modelDetailReasoningModeCustom => '自訂';

  @override
  String get modelDetailReasoningDescription =>
      '覆寫此模型可選的推理檔位。除非模型缺少某些檔位或拒收某個檔位，否則建議保持\"跟隨內建規則\"。';

  @override
  String get modelDetailReasoningEffortsLabel => '支援的檔位';

  @override
  String get modelDetailReasoningOffFallbackLabel => '推理關閉時傳送';

  @override
  String get modelDetailReasoningOffFallbackOmit => '省略該參數';

  @override
  String get modelDetailReasoningAlwaysThinking => '模型始終推理（隱藏關閉）';

  @override
  String get modelDetailReasoningStripSampling => '推理時剝離 temperature / top_p';

  @override
  String get modelDetailReasoningAdaptive => '自適應思考（Claude）';

  @override
  String get modelDetailReasoningResetToBuiltin => '重設為內建規則';

  @override
  String get modelDetailReasoningProbeButton => '自動偵測檔位';

  @override
  String get modelDetailReasoningProbeUnsupportedTransport =>
      '自動偵測僅支援 OpenAI 相容服務商';

  @override
  String get modelDetailReasoningProbeRunning => '正在偵測檔位…';

  @override
  String get modelDetailReasoningProbeFailed => '偵測失敗：模型不可達或未授權';

  @override
  String get modelDetailReasoningProbeResultTitle => '偵測結果';

  @override
  String get modelDetailReasoningProbeApply => '套用偵測到的檔位';

  @override
  String get modelDetailReasoningProbeKeepCurrent => '保留目前設定';

  @override
  String get modelDetailReasoningProbeCancelled => '偵測已取消';

  @override
  String get modelDetailReasoningWireLabel => '推理參數格式';

  @override
  String get modelDetailReasoningWireDescription =>
      '為此模型選擇推理參數的寫入格式。選錯格式可能被供應商拒絕（400）。自訂 body 會覆蓋此設定。';

  @override
  String get modelDetailReasoningWireAuto => '自動（依供應商判斷）';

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
  String get modelDetailReasoningWireNone => '不送';

  @override
  String get modelDetailReasoningWireResponsesEffort => 'reasoning.effort';

  @override
  String get modelDetailReasoningWireClaudeBudget => 'thinking.budget_tokens';

  @override
  String get modelDetailReasoningWireClaudeAdaptive =>
      'adaptive + output_config.effort';

  @override
  String get modelDetailReasoningWireClaudeAdaptiveBetweenTools =>
      'adaptive／between_tools';

  @override
  String get modelDetailReasoningWireGeminiBudget => 'thinkingBudget';

  @override
  String get modelDetailReasoningWireGeminiLevel => 'thinkingLevel';

  @override
  String get modelDetailReasoningWireToggleOnlyNote => '此格式只對應開／關，不支援預算檔位。';

  @override
  String get settingsPageSkills => '技能';

  @override
  String get skillsTitle => '技能';

  @override
  String get skillsPreloadTitle => '預載技能';

  @override
  String get skillsPreloadDescription =>
      '預先將技能描述載入 LLM 上下文，讓模型可自行調用。關閉時仍可用 /skill 指令調用。';

  @override
  String skillsInstalledSection(int count) {
    return '已安裝（$count）';
  }

  @override
  String get skillsEmptyMessage => '尚未安裝技能。可新增、匯入或從 GitHub 下載。';

  @override
  String get skillsLoading => '載入技能中…';

  @override
  String get skillsLoadError => '技能載入失敗';

  @override
  String get skillsAddTooltip => '新增技能';

  @override
  String get skillsAddTitle => '新增技能';

  @override
  String get skillsImportTooltip => '匯入技能檔案';

  @override
  String skillsImportSuccess(int count) {
    return '已匯入 $count 個技能';
  }

  @override
  String get skillsImportFailed => '匯入失敗';

  @override
  String get skillsGithubTooltip => '從 GitHub 下載';

  @override
  String get skillsDeleteTooltip => '刪除技能';

  @override
  String skillsDeleteConfirm(String name) {
    return '刪除技能「$name」？整個資料夾將被移除。';
  }

  @override
  String skillsDeleteSuccess(String name) {
    return '已刪除技能「$name」';
  }

  @override
  String skillsDeleteShadowedProject(String name) {
    return '已刪除全域技能「$name」，但工作區仍有同名專案技能（唯讀）——輸入列的技能選單仍會顯示它。';
  }

  @override
  String get skillsDeleteFailed => '刪除失敗';

  @override
  String skillsOverwriteConfirm(String name) {
    return '已有同名技能「$name」，要覆寫嗎？';
  }

  @override
  String get skillsConfirmButton => '確認';

  @override
  String get skillNameLabel => '名稱';

  @override
  String get skillNameInvalid => '僅限小寫字母、數字與單一連字號（例如 my-skill）。';

  @override
  String get skillDescriptionLabel => '描述';

  @override
  String get skillBodyLabel => '內容（Markdown）';

  @override
  String get skillScopeGlobal => '全域';

  @override
  String get skillScopeProject => '專案';

  @override
  String get skillSourceManual => '手動';

  @override
  String get skillSourceFile => '匯入';

  @override
  String get skillSourceGithub => 'GitHub';

  @override
  String get skillSourceExternal => '外部';

  @override
  String skillFilesCount(int count) {
    return '$count 個檔案';
  }

  @override
  String get skillsFolderConfirmTitle => '安裝技能資料夾';

  @override
  String skillsFolderConfirmFiles(int count) {
    return '此 SKILL.md 旁有 $count 個檔案，要一併安裝整個資料夾嗎？';
  }

  @override
  String get skillsFolderConfirmHint => '取消則只匯入 SKILL.md（不含其他檔案）。';

  @override
  String get skillsImportFolderTooltip => '匯入技能資料夾';

  @override
  String get skillsImportFolderDialogTitle => '選擇技能資料夾';

  @override
  String get skillsImportFolderConfirmTitle => '安裝技能資料夾';

  @override
  String skillsImportFolderConfirmFiles(int count) {
    return '此資料夾有 $count 個檔案，要整包安裝為一個技能嗎？';
  }

  @override
  String get skillsImportFolderConfirmHint => '取消則不匯入任何內容。';

  @override
  String get skillsImportFolderNoSkillMd => '選取的資料夾中找不到 SKILL.md，未匯入任何內容。';

  @override
  String get skillsImportFolderMultipleSkills => '此資料夾包含多個技能，請選擇單一技能資料夾。';

  @override
  String get skillsImportFolderUnreadable => '無法讀取選取的資料夾，未匯入任何內容。';

  @override
  String get skillsMobileFileImportNote =>
      'iOS 上匯入檔案只會安裝 SKILL.md；技能的附屬檔案請改用 GitHub 下載取得。';

  @override
  String get skillsMobilePickUnresolvedNote =>
      '讀不到此檔案所屬的資料夾，只安裝了 SKILL.md；要一併帶入附屬檔案，請改從「內部儲存空間」重新挑選同一個 SKILL.md，或改用 GitHub 下載。';

  @override
  String get skillsGithubDialogTitle => '從 GitHub 下載技能';

  @override
  String get skillsGithubRepoHint => 'owner/repo 或 GitHub 網址';

  @override
  String get skillsGithubListButton => '列出技能';

  @override
  String get skillsGithubListing => '讀取儲存庫中…';

  @override
  String get skillsGithubDownloadButton => '下載';

  @override
  String skillsGithubDownloadSuccess(String name) {
    return '已安裝技能「$name」';
  }

  @override
  String get skillsGithubError404 => '找不到儲存庫，可能是私人儲存庫。僅支援公開儲存庫。';

  @override
  String get skillsGithubRateLimit => '已達 GitHub API 速率限制（未驗證每小時 60 次），請稍後再試。';

  @override
  String get skillsGithubInvalidRepo =>
      '儲存庫格式錯誤。請使用 owner/repo 或 github.com 網址。';

  @override
  String get skillsGithubNoSkills => '此儲存庫中沒有含 SKILL.md 的資料夾。';

  @override
  String get skillsGithubTruncated => 'GitHub 回應已截斷，部分技能可能未列出。';

  @override
  String get skillsGithubListFailed => '列出技能失敗';

  @override
  String get skillsFormatHelp =>
      '技能是 .agents/skills/ 下包含 SKILL.md（YAML frontmatter，name 必須等於資料夾名）的資料夾，與 Claude Code 等其他工具相容。在聊天輸入列輸入 /skill <名稱>，或點技能按鈕即可載入。';

  @override
  String get skillsInvocationEmptyPlaceholder => '請按照上方載入的技能內容執行。';

  @override
  String skillsDesktopDeleteHint(String path) {
    return '全域技能位於 $path。該目錄與 Claude Code 等其他工具共用，因此本應用不提供刪除——請手動刪除對應資料夾。';
  }

  @override
  String get skillsProjectHint => '專案技能從對話工作區的 .agents/skills/ 自動發現，為唯讀。';

  @override
  String get skillsNoBackupNote => '技能是磁碟上的普通檔案，不包含在備份中。';

  @override
  String get skillsOpenFolderTooltip => '開啟技能資料夾';

  @override
  String get chatInputBarSkillsTooltip => '技能';

  @override
  String skillInvocationFailed(String name) {
    return '技能「$name」未安裝';
  }

  @override
  String chatMessageWidgetSkillLoad(String name) {
    return '載入技能：$name';
  }

  @override
  String chatMessageWidgetSkillToken(String name) {
    return '技能：$name';
  }

  @override
  String chatMessageWidgetWebFetch(String url) {
    return '讀取：$url';
  }

  @override
  String get searchWebFetchSectionTitle => '網頁讀取';

  @override
  String get searchWebFetchEnabledTitle => '啟用網頁讀取';

  @override
  String get searchWebFetchEnabledDescription => '允許模型透過內建 web_fetch 工具讀取網頁內容。';

  @override
  String get searchWebFetchSourceTitle => '讀取來源';

  @override
  String get searchWebFetchSourceLocal => '本機';

  @override
  String get searchWebFetchSourceFollow => '跟隨搜尋';

  @override
  String get searchWebFetchSourceProvider => '指定供應商';

  @override
  String get searchWebFetchAllowPostTitle => '允許 POST';

  @override
  String get searchWebFetchAllowPostDescription =>
      'POST 請求可能改變伺服器狀態。僅在需要呼叫 API 時開啟。';

  @override
  String get searchWebFetchAllowPrivateHostsTitle => '允許內網位址';

  @override
  String get searchWebFetchAllowPrivateHostsDescription =>
      '僅在信任的網路環境中開啟。開啟後可存取本機與區域網路服務。';

  @override
  String get searchWebFetchTier2Note => '使用供應商來源時，URL 會傳送給該供應商，並依其方案計費。';

  @override
  String get addProviderSheetAccountTab => '帳號登入';

  @override
  String get oauthSignInButton => '登入';

  @override
  String get oauthAddAnotherAccount => '新增帳號';

  @override
  String get oauthWaitingBrowser => '正在等待瀏覽器完成登入，完成後請回到 OmniChat。';

  @override
  String get oauthOpenBrowserAgain => '重新開啟登入頁';

  @override
  String get oauthCancel => '取消';

  @override
  String get oauthManualHint => '貼上授權碼、code#state 或完整回呼網址';

  @override
  String get oauthManualSubmit => '送出授權碼';

  @override
  String get oauthManualWaiting => '自動回呼未完成，請改從瀏覽器貼上授權碼。';

  @override
  String get oauthDeviceRequesting => '正在申請裝置碼…';

  @override
  String get oauthDeviceWaiting => '等待在裝置頁面確認…';

  @override
  String get oauthExchanging => '正在交換授權碼…';

  @override
  String get oauthDeviceCodeHint => '請在供應商頁面輸入此代碼：';

  @override
  String get oauthOpenDevicePage => '開啟裝置頁面';

  @override
  String get oauthSignInFailed => '登入失敗';

  @override
  String get oauthRiskNotice => '本功能以非官方客戶端方式使用訂閱帳號，供應商條款可能變動，帳號風險由您自行承擔。';

  @override
  String get oauthDisabledNotice => '帳號登入功能已關閉，請到帳號頁面開啟後再登入。';

  @override
  String get oauthClaudeAccount => 'Claude 訂閱帳號';

  @override
  String get oauthGrokAccount => 'Grok 訂閱帳號';

  @override
  String get oauthKimiAccount => 'Kimi Code 訂閱帳號';

  @override
  String get oauthChatGptAccount => 'ChatGPT 訂閱帳號';

  @override
  String get oauthConnected => '已連線';

  @override
  String get oauthNotSignedIn => '未登入';

  @override
  String get oauthLoginRequired => '需要登入';

  @override
  String get oauthChatRecoveryReadyTitle => '可以重試';

  @override
  String oauthChatRecoveryBody(String provider) {
    return '$provider 的訂閱帳號登入已失效。請重新登入後按「重試」，本輪不會自動重送。';
  }

  @override
  String get oauthChatRecoveryNotice => '本輪因帳號需要重新登入而中止。';

  @override
  String get oauthChatRecoverySignIn => '重新登入';

  @override
  String get oauthChatRecoveryRetry => '重試';

  @override
  String get oauthChatRecoveryDone => '已重新登入，按「重試」繼續本輪。';

  @override
  String get oauthSignedIn => '已登入';

  @override
  String get oauthPlanLabel => '方案';

  @override
  String get oauthUsageSession => '5 小時視窗';

  @override
  String get oauthUsageMonthly => '30 天視窗';

  @override
  String get oauthUsageWindow => '用量視窗';

  @override
  String get oauthCopyCode => '複製代碼';

  @override
  String get oauthAuthorizationCode => '授權碼';

  @override
  String get oauthUsageWeekly => '每週視窗';

  @override
  String get oauthUsageScoped => '模型視窗';

  @override
  String get oauthUsageCredits => '額度用量';

  @override
  String get oauthUsageOnDemand => '按需用量';

  @override
  String get oauthUsageAdvisory => '估算用量';

  @override
  String get oauthUsageExtra => '額外用量';

  @override
  String oauthUsageResets(String time) {
    return '重置於 $time';
  }

  @override
  String get oauthStageRequestDeviceCode => '正在請求裝置碼';

  @override
  String get oauthStageWaitDeviceAuthorization => '等待授權確認';

  @override
  String get oauthStagePrepareBrowser => '開啟登入頁';

  @override
  String get oauthStageBrowserAuthorization => '等待登入頁確認';

  @override
  String get oauthStageExchangeToken => '交換登入碼';

  @override
  String get oauthStageRefreshToken => '更新憑證';

  @override
  String get oauthTransportDns => '網域解析失敗';

  @override
  String get oauthTransportTls => 'TLS 交握失敗';

  @override
  String get oauthTransportProxy => '代理連線失敗';

  @override
  String get oauthTransportConnection => '連線失敗';

  @override
  String get oauthTransportConnectionTimeout => '連線逾時';

  @override
  String get oauthTransportSendTimeout => '請求送出逾時';

  @override
  String get oauthTransportReceiveTimeout => '回應逾時';

  @override
  String get oauthTransportRequestTimeout => '請求逾時';

  @override
  String get oauthRefreshUsage => '重新整理用量';

  @override
  String get oauthSyncModels => '同步模型';

  @override
  String oauthSyncSuccess(int count) {
    return '模型已更新（$count 個）';
  }

  @override
  String get oauthSyncFailed => '模型同步失敗';

  @override
  String oauthModelsTitle(int count) {
    return '模型（$count）';
  }

  @override
  String get oauthModelsEmpty => '尚未同步模型，請使用「同步模型」。';

  @override
  String get oauthPromptCaching => '提示快取';

  @override
  String get oauthPromptCacheTtl5m => '5 分鐘';

  @override
  String get oauthPromptCacheTtl1h => '1 小時';

  @override
  String get oauthEndpointLabel => '端點';

  @override
  String get oauthSignedInAccountId => '帳號 ID';

  @override
  String get oauthLogout => '登出';

  @override
  String get oauthLogoutConfirm => '要登出此帳號嗎？已同步的模型清單會保留。';

  @override
  String get searchServiceNameAnySearch => 'AnySearch';

  @override
  String get searchServiceNameDeepSeekSearch => 'DeepSeek 搜尋';

  @override
  String get searchServiceNameParallel => 'Parallel';

  @override
  String get searchServiceNameYou => 'You.com';

  @override
  String get searchServiceNameExaMcp => 'Exa MCP';

  @override
  String get searchProviderAnySearchDescription =>
      'AnySearch 統一搜尋 API，無金鑰也可使用免費額度。';

  @override
  String get searchProviderDeepSeekSearchDescription =>
      'DeepSeek 搜尋 API，可選網頁抓取，依成功呼叫計費。';

  @override
  String get searchProviderParallelDescription =>
      'Parallel AI 搜尋，支援 fast／advanced 模式與網頁抽取。';

  @override
  String get searchProviderYouDescription =>
      'You.com 搜尋 API，支援 highlights／snippets 與網頁內容。';

  @override
  String get searchProviderExaMcpDescription =>
      'Exa 託管的 MCP 服務，API 金鑰可選，搜尋與抓頁共用一個端點。';

  @override
  String get searchServicesDialogMode => '模式';

  @override
  String get searchServicesDialogContentMode => '內容模式';

  @override
  String get searchServicesDialogZone => '區域';

  @override
  String get searchSettingsSheetBuiltinFetchTitle => '內建網頁讀取';

  @override
  String get searchSettingsSheetBuiltinFetchDescription =>
      '允許此供應商讀取 URL。開啟後會隱藏客戶端的 web_fetch 工具，避免重複工具。';

  @override
  String get searchSettingsSheetBuiltinFetchCostNote => 'URL 會送到供應商，並由供應商計費。';

  @override
  String get searchSettingsSheetBuiltinFetchAdvanced => '進階設定';

  @override
  String get searchSettingsSheetBuiltinFetchSave => '儲存';

  @override
  String get searchSettingsSheetWebFetchMaxContentTokens => '最大內容 token 數';

  @override
  String get searchSettingsSheetWebFetchMaxUses => '最大使用次數';

  @override
  String get searchSettingsSheetWebFetchAllowedDomains => '允許的網域（逗號分隔）';

  @override
  String get searchSettingsSheetWebFetchBlockedDomains => '封鎖的網域（逗號分隔）';

  @override
  String get searchSettingsSheetWebFetchEngine => '引擎（OpenRouter，可選）';

  @override
  String get openCodeErrorMissingSession =>
      'OpenCode 因缺少工作階段標頭而拒絕請求，請更新 OmniChat。';

  @override
  String get openCodeErrorFreeTier => 'OpenCode 免費模型僅限官方用戶端使用，請改用付費或 Go 模型。';

  @override
  String get openCodeErrorInsufficientBalance => 'OpenCode 餘額不足。';

  @override
  String get openCodeErrorProtocolUnsupported =>
      '此模型不支援目前的 API 協定，請嘗試啟用 Responses API。';

  @override
  String get messageUsageTitle => '用量與成本';

  @override
  String get messageUsageTokens => 'Token';

  @override
  String get messageUsageCostSection => '成本';

  @override
  String get messageUsageFree => '免費';

  @override
  String get messageUsageAllowance => 'Go 配額';

  @override
  String get messageUsageListCost => '定價';

  @override
  String get messageUsageCost => '實際扣款';

  @override
  String get messageUsageEstimated => '估算';

  @override
  String get messageUsageBillingSource => '計費方式';

  @override
  String get messageUsageInputTokens => '輸入';

  @override
  String get messageUsageOutputTokens => '輸出';

  @override
  String get messageUsageReasoningTokens => '推理';

  @override
  String get messageUsageCacheReadTokens => '快取讀取';

  @override
  String get messageUsageCacheWrite5mTokens => '快取寫入 5m';

  @override
  String get messageUsageCacheWrite1hTokens => '快取寫入 1h';

  @override
  String get messageUsageProviderEstimate => '供應商定價估算';

  @override
  String get messageUsageReferenceEstimate => 'models.dev 參考估算';

  @override
  String get messageUsageByokFee => '服務費';

  @override
  String get messageUsageByokUpstreamNote => '上游模型費用由你的供應商另行收取。';

  @override
  String get messageUsageUnknown => '無法估算';

  @override
  String get messageUsageUnknownMissingPrice => '缺少價格資料';

  @override
  String get messageUsageUnknownIncompleteUsage => '用量或快取明細不完整';

  @override
  String get messageUsageUnknownUnsupportedPricing => '不支援此計費方式';

  @override
  String get messageUsageUnknownUntrustedHost => '此端點沒有可用的價格來源';

  @override
  String get messageUsageUnknownOAuthSubscription =>
      'OAuth 訂閱端點不使用官方按 token 定價';

  @override
  String get messageUsageUnknownVertexAI => 'Vertex AI 暫不支援自動估算';

  @override
  String get messageUsagePriceSource => '價格來源';

  @override
  String get messageUsagePriceUpdated => '價格資料日期';

  @override
  String get messageUsagePriceModel => '計價模型';

  @override
  String get messageUsageTotalTokens => '總計';

  @override
  String messageUsageCacheHitRate(int percent) {
    return '快取命中 $percent%';
  }

  @override
  String get messageUsageStatsTooltipHint => '點擊檢視用量明細';

  @override
  String get messageUsageEstimateDisclaimer =>
      '僅估算模型 token 費用，不含平台手續費、按次費、工具、搜尋與媒體等費用。';

  @override
  String get messageUsageCacheWriteTokens => '快取寫入';

  @override
  String get messageUsageProviderEstimateShort => '估算';

  @override
  String get messageUsageCustomEstimate => '自訂單價估算';

  @override
  String get messageUsageCustomSource => '自訂單價';

  @override
  String get messageUsageMixedEstimate => '混合估算';

  @override
  String get messageUsageMixedSource => '混合（含實際扣款與估算）';

  @override
  String get messageUsageUnknownMixedRounds => '部分回合無法估算';

  @override
  String get messageUsageUnknownLegacy => '此訊息沒有完整用量／費用紀錄';

  @override
  String get modelDetailSheetPricingLabel => '模型單價';

  @override
  String get modelDetailSheetPricingUnit => 'USD / 1M';

  @override
  String get modelDetailSheetPricingInputLabel => '輸入';

  @override
  String get modelDetailSheetPricingOutputLabel => '輸出';

  @override
  String get modelDetailSheetPricingCacheReadLabel => '快取讀取';

  @override
  String get modelDetailSheetPricingCacheWriteLabel => '快取寫入';

  @override
  String get modelDetailSheetPricingCacheToggle => '快取讀取／寫入單價';

  @override
  String get modelDetailSheetPricingAuto => '自動';

  @override
  String get modelDetailSheetPricingUnavailable => '尚無自動單價';

  @override
  String get modelDetailSheetPricingOverrideNote => '自訂單價僅用於估算；供應商回報的實際扣款仍優先。';

  @override
  String get modelDetailSheetPricingInvalid => '請輸入有效的非負數單價';

  @override
  String get modelDetailSheetPricingTieredHint => '含長上下文分級';

  @override
  String get modelDetailSheetPricingTieredOverrideNote =>
      '已自訂的桶在所有分級皆使用固定單價；其餘桶依自動分級計價。';

  @override
  String get modelDetailSheetPricingOAuthNote =>
      'OAuth 訂閱端點可能沒有自動單價；仍可手動輸入自訂估算單價。';

  @override
  String get modelDetailSheetPricingOpenCodeNote =>
      'OpenCode 回報的實際扣款優先；自訂單價僅用於估算。';

  @override
  String get contextCostTotal => '對話費用';

  @override
  String get contextCostEstimated => '對話費用估算';

  @override
  String get contextCostPartial => '對話費用（不完整）';

  @override
  String get contextCostUnknown => '無法估算';

  @override
  String contextCostPartialKnown(String amount) {
    return '已計 $amount';
  }

  @override
  String contextCostUnknownCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 則訊息無法估算',
    );
    return '$_temp0';
  }

  @override
  String contextCostActualBreakdown(String actual, String estimated) {
    return '實際 $actual・估算 ~$estimated';
  }

  @override
  String contextCostByokFee(String amount) {
    return 'OpenRouter BYOK 服務費 $amount（上游另計）';
  }

  @override
  String contextCostGoAllowance(String amount) {
    return 'Go 額度 $amount';
  }

  @override
  String get contextCostNoUsage => '此對話尚無用量資料';

  @override
  String get storageSpaceSubCachePricing => '價格快取';

  @override
  String get settingsPageMemory => '記憶';

  @override
  String get memorySettingsTitle => '記憶';

  @override
  String get memorySettingsMaxItemsTitle => '每類型注入條數';

  @override
  String memorySettingsMaxItemsSubtitle(int count) {
    return '目前上限：$count。超出的條目會讓該類型改為摘要模式，模型可用 memory_read 分頁查看。';
  }

  @override
  String get memorySettingsFullInjectionTitle => '全量注入';

  @override
  String get memorySettingsFullInjectionSubtitle => '勾選的類型不受每類型條數上限限制。';

  @override
  String get memorySettingsOrganizeModelTitle => '整理模型';

  @override
  String get memorySettingsOrganizeModelSubtitle => '僅供手動「整理記憶」使用。';

  @override
  String memorySettingsMigrated(int count) {
    return '已匯入 $count 條舊版記憶';
  }

  @override
  String get memorySettingsCustom => '自訂…';

  @override
  String get memorySettingsGlobalEntriesTitle => '全域記憶';

  @override
  String get memorySettingsNotSet => '未設定';

  @override
  String get memorySettingsReset => '重設';

  @override
  String get memoryWriteScopeTitle => '寫入範圍';

  @override
  String get memoryWriteScopeAlwaysGlobal => '一律全域';

  @override
  String get memoryWriteScopeAlwaysAssistant => '一律本助理';

  @override
  String get memoryWriteScopeToolDefaultGlobal => '模型可選（預設全域）';

  @override
  String get memoryWriteScopeToolDefaultAssistant => '模型可選（預設本助理）';

  @override
  String get memoryDedupeTitle => '去重模式';

  @override
  String get memoryDedupeStrict => '嚴格（完全相符）';

  @override
  String get memoryDedupeLlm => '智慧（LLM 合併）';

  @override
  String get memoryOrganizeButton => '整理記憶';

  @override
  String get memoryOrganizeRunning => '整理中…';

  @override
  String get memoryOrganizeNoModel => '請先在設定 → 記憶選擇整理模型。';

  @override
  String get memoryOrganizeNoModelShort => '未選模型';

  @override
  String get memoryOrganizeNoHistory => '此助理尚無對話紀錄。';

  @override
  String get memoryOrganizeFailed => '整理記憶失敗，請稍後再試。';

  @override
  String get memoryOrganizeGated => '沒有值得長期記錄的新內容。';

  @override
  String memoryOrganizeSummary(int extracted, int merged, int skipped) {
    return '抽取 $extracted、合併 $merged、略過 $skipped';
  }

  @override
  String get memoryArchivedTitle => '已封存';

  @override
  String get memoryRestore => '恢復';

  @override
  String get memoryDeleteForever => '永久刪除';

  @override
  String get memoryEditType => '類型';

  @override
  String get memoryEditScope => '範圍';

  @override
  String get memoryEditContentHint => '記憶內容';

  @override
  String get memoryTypeIdentity => '身分';

  @override
  String get memoryTypeWorkflow => '工作流程';

  @override
  String get memoryTypeVoice => '語氣';

  @override
  String get memoryTypeInstruction => '指令';

  @override
  String get memoryScopeGlobal => '全域';

  @override
  String get memoryScopeAssistant => '助理';

  @override
  String get chatMessageWidgetMemoryRead => '讀取記憶';

  @override
  String get chatMessageWidgetMemoryUpdate => '更新記憶';

  @override
  String get chatMessageWidgetMemoryEdit => '編輯記憶';

  @override
  String get chatMessageWidgetMemoryDelete => '封存記憶';

  @override
  String get devPreviewTitle => '網站預覽';

  @override
  String get devPreviewMenuEntry => '預覽網站';

  @override
  String get devPreviewOpenInPanel => '在預覽面板開啟';

  @override
  String get devPreviewEmptyTitle => '還沒有開啟任何頁面';

  @override
  String get devPreviewEmptyHint =>
      '預覽真正的頁面，而不只是單一檔案。CSS、JS、圖片與字型都從工作區根目錄載入，編輯後會自動重新整理。';

  @override
  String get devPreviewEntryPoints => '此工作區中的 HTML 頁面';

  @override
  String get devPreviewNoEntryPoints =>
      '尚未找到 HTML 檔案。請讓模型先建立 index.html，然後重新掃描。';

  @override
  String get devPreviewRescan => '重新掃描';

  @override
  String get devPreviewOpenFailed => '無法啟動預覽伺服器。請確認工作區資料夾可存取後重試。';

  @override
  String get devPreviewSessionClosed => '預覽伺服器已停止，請重新開啟預覽。';

  @override
  String get devPreviewWorkspaceMissing => '請先為此對話啟用工作區。';

  @override
  String get devPreviewNotSupported => 'Linux 不支援網站預覽，請改用瀏覽器開啟頁面。';

  @override
  String get devPreviewConsoleTitle => '主控台';

  @override
  String get devPreviewConsoleErrors => '錯誤';

  @override
  String get devPreviewConsoleWarnings => '警告';

  @override
  String get devPreviewConsoleAll => '全部';

  @override
  String get devPreviewConsoleClear => '清除主控台';

  @override
  String get devPreviewConsoleClose => '隱藏主控台';

  @override
  String get devPreviewViewportDesktop => '桌面';

  @override
  String get devPreviewViewportTablet => '平板';

  @override
  String get devPreviewViewportMobile => '手機';

  @override
  String get contextUsageEstimatedBadge => '≈ 估算';

  @override
  String get toolNameFileRead => '讀取檔案';

  @override
  String get toolNameFileWrite => '寫入檔案';

  @override
  String get toolNameFileAppend => '附加內容';

  @override
  String get toolNameFileEdit => '編輯檔案';

  @override
  String get toolNameFilePatch => '套用修補';

  @override
  String get toolNameFileDelete => '刪除檔案';

  @override
  String get toolNameFileList => '列出資料夾';

  @override
  String get toolNameFileMkdir => '建立資料夾';

  @override
  String get toolNameFileInfo => '檔案資訊';

  @override
  String get toolNameFileMove => '移動檔案';

  @override
  String get toolNameFileCopy => '複製檔案';

  @override
  String get toolNameFileSearch => '搜尋檔案';

  @override
  String get toolNameFileGrep => '搜尋內容';

  @override
  String get toolNameFileViewImage => '檢視圖片';

  @override
  String get toolNameFileExtractText => '擷取文件文字';

  @override
  String get toolNameFileExtractZip => '解壓縮';

  @override
  String get toolNameFileCreatePdf => '建立 PDF';

  @override
  String get toolNameConsoleErrors => '讀取主控台錯誤';

  @override
  String get toolNameShellRun => '執行 Shell 命令';

  @override
  String get toolNameSearchWeb => '聯網檢索';

  @override
  String get toolNameWebFetch => '讀取網頁';

  @override
  String get toolNameSkill => '載入技能';

  @override
  String get toolNameRecentChatsSearch => '搜尋歷史對話';

  @override
  String get toolNameRecentChatsRead => '讀取歷史對話';

  @override
  String get toolNameBuiltinSearch => '模型內建搜尋';

  @override
  String get toolNameIllustrate => '搜尋圖片';

  @override
  String get toolGroupRead => '讀取與檢視';

  @override
  String get toolGroupReadDescription => '開啟、列出並檢視工作區中的檔案。';

  @override
  String get toolGroupWrite => '寫入與編輯';

  @override
  String get toolGroupWriteDescription => '建立、編輯、修補與整理檔案內容。';

  @override
  String get toolGroupSearch => '搜尋';

  @override
  String get toolGroupSearchDescription => '依檔名尋找檔案，或搜尋檔案內容。';

  @override
  String get toolGroupOrganize => '整理';

  @override
  String get toolGroupOrganizeDescription => '刪除、移動與複製檔案或資料夾。';

  @override
  String get toolGroupDocuments => '文件';

  @override
  String get toolGroupDocumentsDescription => '擷取文字、解壓縮與輸出 PDF。';

  @override
  String get toolGroupSystem => '系統';

  @override
  String get toolGroupSystemDescription => 'Shell 命令與即時預覽的主控台輸出。';

  @override
  String get toolGroupOther => '其他';

  @override
  String get toolGroupOtherDescription => '尚未歸類的工具。';

  @override
  String get toolDescFilePatch => '以 Unified Diff 修補單一檔案；「path」參數優先於 diff 標頭。';

  @override
  String get toolDescFileExtractText => '從 PDF、DOCX、PPTX、XLSX 逐頁擷取文字。';

  @override
  String get toolDescFileExtractZip => '在工作區內解壓縮 .zip；逐條目驗證邊界。';

  @override
  String get toolDescFileCreatePdf => '將 Markdown 輸出為 PDF，中文可正確顯示。';

  @override
  String get toolDescConsoleErrors => '讀取即時網站預覽擷取的主控台錯誤。';

  @override
  String get chatMessageWidgetToolImageNotSent => '圖片未傳給模型';

  @override
  String get chatMessageWidgetToolImageNotSentModel => '目前模型不接受圖片。';

  @override
  String get chatMessageWidgetToolImageNotSentSetting => '設定中的「傳送工具結果圖片」已關閉。';

  @override
  String get chatMessageWidgetToolImageNotSentTransport => '此供應商無法在工具結果中接收圖片。';

  @override
  String get chatMessageWidgetToolImageNotSentUnavailable => '圖片不存在、已變更或無法讀取。';

  @override
  String get chatMessageWidgetToolImageNotSentProvider => '供應商拒絕圖片內容，已改用純文字重試。';

  @override
  String get chatMessageWidgetToolImageNotSentLimit => '已達單次請求的圖片上限。';

  @override
  String get chatMessageWidgetGeneratedImage => '生成的圖片';

  @override
  String get toolNameShellExec => '執行 Shell 命令';

  @override
  String get androidShellTitle => 'Android Shell';

  @override
  String get androidShellPageTitle => 'Android Shell（PRoot）';

  @override
  String get androidShellStatusNotInstalled => '尚未安裝';

  @override
  String get androidShellStatusNeedsRepair => '需要修復';

  @override
  String get androidShellStatusReady => '就緒';

  @override
  String get androidShellStatusInstalling => '安裝中';

  @override
  String get androidShellStatusUnsupported => '此裝置不支援';

  @override
  String get androidShellEnvironmentSubtitle =>
      '工作區 Shell 命令的 PRoot Ubuntu 環境。';

  @override
  String get androidShellInstall => '安裝';

  @override
  String get androidShellRepair => '重新安裝';

  @override
  String get androidShellCancel => '取消';

  @override
  String get androidShellRemove => '移除';

  @override
  String get androidShellRemoveTitle => '移除 Android Shell？';

  @override
  String get androidShellRemoveMessage =>
      '這會刪除已安裝的 Ubuntu rootfs 與執行階段檔案。工作區檔案不受影響。';

  @override
  String get androidShellRemoveConfirm => '移除';

  @override
  String get androidShellVersion => '安裝於';

  @override
  String get androidShellDiskUsage => '已安裝大小';

  @override
  String get androidShellFreeSpace => '可用空間';

  @override
  String get androidShellInstalling => '正在安裝 Android Shell…';

  @override
  String get androidShellStageVerify => '驗證安裝包…';

  @override
  String get androidShellStageExtract => '解壓縮 rootfs…';

  @override
  String get androidShellStagePatch => '設定 rootfs…';

  @override
  String get androidShellStageActivate => '啟用 rootfs…';

  @override
  String get androidShellStageReady => '就緒';

  @override
  String get androidShellForegroundOnly => '僅限前景';

  @override
  String get androidShellForegroundOnlyBody =>
      '一次只能執行一個命令。不支援背景工作；關閉 App 可能會停止正在執行的命令。';

  @override
  String get androidShellNotSandbox => '這不是安全沙盒';

  @override
  String get androidShellNotSandboxBody =>
      '命令以 App 權限執行，可存取已掛載的工作區。請只核准你信任的命令。';

  @override
  String get androidShellExternal => '共享儲存限制';

  @override
  String get androidShellExternalBody =>
      '外部工作區可讀寫，但不支援執行權限與符號連結（FUSE noexec）。請把腳本與建置放在 App 私有工作區。若外部工作區無法讀取，請到 Android 設定 → 特殊應用程式存取權 → 所有檔案存取權限開啟。';

  @override
  String get androidShellLicenses => '第三方聲明';

  @override
  String get androidShellLicensesBody =>
      'PRoot（GPL-2.0-or-later）、libtalloc（LGPL-3.0-or-later）、libandroid-shmem（Apache-2.0）與 Ubuntu Base rootfs。來源與授權詳見 THIRD_PARTY_NOTICES.md。';

  @override
  String get androidShellUnsupportedBody =>
      '此版本需要 arm64 Android 裝置與 PRoot 原生函式庫；其他裝置不會啟用此工具。';

  @override
  String androidShellInstallFailed(String error) {
    return 'Android Shell 安裝失敗：$error';
  }

  @override
  String get composerQueueTooltip => '排入佇列 (Enter)';

  @override
  String get composerSendNowTooltip => '立即插入 (Ctrl/Cmd+Enter)';

  @override
  String get composerSendNowAttachmentsHint => '含附件，只能排入佇列';

  @override
  String get composerSendNowCommandHint => '斜線指令只能排入佇列';

  @override
  String get composerSendNowDelegationHint => '子代理 @提及 只能排入佇列';

  @override
  String get composerSendNowConversationHint => '對話引用只能排入佇列';

  @override
  String get composerSendNowTeamHint => 'AI Team 進行中無法插入';

  @override
  String queueDockTitle(int n) {
    return '$n 則排隊中';
  }

  @override
  String get queueDockPausedHint => '已暫停——停止後不自動續送，按「繼續」或另行送出解除';

  @override
  String get queueDockResume => '繼續';

  @override
  String get queueDockSendNow => '立即插入';

  @override
  String get queueDockSendNowIdle => '生成中才能插入';

  @override
  String get queueDockEdit => '編輯文字';

  @override
  String get queueDockEditSave => '儲存';

  @override
  String get queueDockRemove => '移除';

  @override
  String get queueDockPromote => '移到最前';

  @override
  String get queueDockSendFailed => '佇列訊息送出失敗，已放回隊首';

  @override
  String subagentTraceMore(String count) {
    return '（另有 $count 筆）';
  }

  @override
  String get subagentTraceTitle => '輔助代理軌跡';

  @override
  String subagentTraceSteps(String count) {
    return '$count 步';
  }

  @override
  String subagentTraceToolCalls(String count) {
    return '$count 次呼叫';
  }

  @override
  String subagentTraceTokens(String tokens) {
    return '$tokens tokens';
  }

  @override
  String get subagentTraceEmpty => '沒有記錄到工具呼叫。';

  @override
  String get subagentTraceRunning => '執行中…';

  @override
  String subagentTraceStepMeta(String ms, String chars) {
    return '$ms 毫秒 · $chars 字元';
  }

  @override
  String subagentTraceRunningTool(String tool) {
    return '正在執行 $tool…';
  }

  @override
  String subagentDelegatedTo(String name) {
    return '已委派給 $name';
  }

  @override
  String get subagentDelegatedContinue => '繼續';

  @override
  String get subagentDelegatedContinueHint => '在這個 session 繼續追問';

  @override
  String get subagentDelegatedFailed => '子代理未能完成此任務。';

  @override
  String get subagentDelegatedEmpty => '子代理沒有回傳結果。';

  @override
  String get toolNameDelegateSubagent => '子代理委派';

  @override
  String get subagentProfilesTitle => '子代理設定檔';

  @override
  String get subagentProfilesDescription =>
      '具名輔助代理決定 spawn_subagent 可用的工具、權限與模型。';

  @override
  String get subagentMaxConcurrencyTitle => '最大並行數';

  @override
  String get subagentMaxConcurrencySubtitle =>
      '僅純讀取輔助代理（檔案與網頁讀取）可在同一工作區並行；寫入、MCP 工具與終端機任務一律串行，供應商回傳 HTTP 429 時自動降回一次一隻。';

  @override
  String get subagentMaxConcurrencySerialOption => '1 · 串行';

  @override
  String get subagentProfileNew => '新增設定檔';

  @override
  String get subagentProfileEdit => '編輯設定檔';

  @override
  String get subagentProfileName => '名稱';

  @override
  String get subagentProfileNameHint => '例如：測試執行器';

  @override
  String get subagentProfileDescriptionLabel => '說明';

  @override
  String get subagentProfileInstructions => '指示';

  @override
  String get subagentProfileInstructionsHint => '附加到輔助代理系統提示詞的指引。';

  @override
  String get subagentProfileAllowedTools => '允許的工具';

  @override
  String get subagentProfileToolsAll => '所有工具';

  @override
  String get subagentProfileToolsCustom => '僅允許勾選的工具';

  @override
  String get subagentProfileToolsNone => '不使用任何工具';

  @override
  String get subagentProfileToolsNoneShort => '無工具';

  @override
  String get subagentProfileToolsScopedMcp => 'Chrome DevTools';

  @override
  String get subagentProfileToolsAllHint =>
      '允許所有符合條件的子工具（即使開啟「唯讀」，讀取與 search_web／web_fetch 等聯網工具仍可使用）。';

  @override
  String get subagentProfileToolsCustomHint => '僅允許下方勾選或手動填入的工具，其餘工具一律封鎖。';

  @override
  String get subagentProfileToolsNoneHint => '停用此設定檔的所有工具（僅依提示詞與繼承的上下文進行純推理）。';

  @override
  String get subagentProfileToolsScopedOnly => '僅使用 Chrome DevTools';

  @override
  String get subagentProfileToolsScopedOnlyHint =>
      '只使用按需的 Chrome DevTools MCP 工具，不附加任何父工具。若還需要工作區脈絡，可在下方勾選唯讀工具。';

  @override
  String get subagentProfileToolsCustomEmptyWarning =>
      '尚未勾選或填入任何工具——現在儲存將會停用此設定檔的所有工具。';

  @override
  String get subagentProfileReadOnly => '唯讀';

  @override
  String get subagentProfileReadOnlySubtitle =>
      '一律封鎖寫入、shell 與記憶寫入工具；讀取與聯網工具除非下方限制，否則仍可使用。';

  @override
  String get subagentProfileModel => '模型';

  @override
  String get subagentProfileProvider => '供應商';

  @override
  String get subagentProfileFollowConversation => '跟隨對話';

  @override
  String get subagentProfileMaxSteps => '最大步數';

  @override
  String get subagentProfileMaxStepsHint => '預設 50（留空使用預設值）';

  @override
  String get subagentProfileTokenBudget => 'Token 預算';

  @override
  String get subagentProfileTokenBudgetHint => '不限制（留空為不限）';

  @override
  String get subagentProfileDelete => '刪除';

  @override
  String get subagentProfileDeleteConfirm => '刪除這個設定檔？';

  @override
  String get subagentProfileDuplicate => '複製';

  @override
  String get subagentProfileReset => '回復預設';

  @override
  String get subagentProfileSave => '儲存';

  @override
  String get subagentProfileCancel => '取消';

  @override
  String get subagentProfileBuiltIn => '內建';

  @override
  String get subagentProfileCustom => '自訂';

  @override
  String get subagentProfileNameRequired => '請輸入名稱。';

  @override
  String get subagentProfileIdInvalid => 'ID 只能是小寫字母、數字、- 或 _（最多 40 字）。';

  @override
  String get subagentProfileIdInUse => '已有同名 profile，請換一個名稱。';

  @override
  String get subagentProfileModelPair => '請同時選擇供應商與模型，或選擇跟隨對話。';

  @override
  String get subagentProfileCustomTools => '其他工具名稱';

  @override
  String get subagentProfileCustomToolsHint => '以逗號分隔；可加入 MCP 或記憶工具。';

  @override
  String get subagentProfileWriteBlocked => '唯讀模式會封鎖此工具。';

  @override
  String get subagentProfileProviderMissing => '所選供應商已停用或不存在，請改選其他供應商或跟隨對話。';

  @override
  String get subagentProfileNoEnabledModels => '此供應商沒有已啟用的模型。請先到「供應商」新增或啟用模型。';

  @override
  String get subagentProfileModelUnavailable => '此模型已停用，請選擇其他模型。';

  @override
  String get subagentProfileMaxStepsRange => '最大步數必須是正整數。';

  @override
  String get subagentProfileTokenBudgetRange => 'Token 預算必須是正整數。';

  @override
  String get subagentProfileValueTooLong => '此欄位內容過長。';

  @override
  String get subagentProfileIdReserved => '此 ID 為內建 profile 保留。';

  @override
  String get subagentProfileLimitReached => '已達上限（20 個設定檔）。';

  @override
  String subagentProfileToolsCount(String count) {
    return '$count 個工具';
  }

  @override
  String get addonsSubagentEnable => '啟用子代理';

  @override
  String addonsSubagentProfileCount(String count) {
    return '$count 個子代理';
  }

  @override
  String get addonsSubagentPickHint => '選擇子代理以插入 @提及。';

  @override
  String get subagentProfileContextMode => '上下文繼承';

  @override
  String get subagentProfileContextNone => '隔離（不繼承）';

  @override
  String get subagentProfileContextToolResults => '僅工具執行結果';

  @override
  String get subagentProfileContextConversationOnly => '僅對話脈絡';

  @override
  String get subagentProfileContextConversation => '對話脈絡與工具結果';

  @override
  String get subagentProfileContextFull => '完整繼承（Prompt Cache）';

  @override
  String get subagentProfileContextNoneHint => '完全隔離，僅接收任務說明與工作區簡報。';

  @override
  String get subagentProfileContextToolResultsHint =>
      '共享父代理的工具執行結果但不含推理文字（最適合審查角色）。';

  @override
  String get subagentProfileContextConversationOnlyHint =>
      '僅共享近期對話脈絡的預算快照，不含原始工具輸出。';

  @override
  String get subagentProfileContextConversationHint =>
      '共享近期對話脈絡與工具結果的預算快照（會消耗更多 token）。';

  @override
  String get subagentProfileContextFullHint =>
      '原樣繼承父對話提示詞、工具與記憶以共享同模型 Prompt Cache（跨模型時自動降級為對話脈絡與工具結果）。';

  @override
  String get composerAutocompleteNoSkills => '找不到符合的技能';

  @override
  String get composerAutocompleteNoSubagents => '找不到符合的子代理';

  @override
  String get composerAutocompleteNoConversations => '找不到符合的對話';

  @override
  String get composerAutocompleteConversations => '對話';

  @override
  String get composerAutocompleteConversationsHint => '引用先前的對話';

  @override
  String get toolNameReadConversation => '讀取對話';

  @override
  String get defaultModelPageImageModelTitle => '圖片生成模型';

  @override
  String get defaultModelPageImageModelSubtitle =>
      '供 generate_image 工具使用。支援 OpenAI 相容圖片模型、Gemini Nano Banana（Nano Banana 3 支援 8K 與透明背景）、xAI Grok Imagine、Seedream（方舟）、Qwen-Image 與 OpenRouter 圖片模型。';

  @override
  String get defaultModelPageImageModelNone => '未設定 — 需要時再選擇模型';

  @override
  String get defaultModelPageImageModelUnavailable => '所選模型無法用於圖片生成，請選擇其他模型。';

  @override
  String get defaultModelPageImageModelEmpty =>
      '沒有相容的圖片模型。請先在供應商設定中加入圖片模型（OpenAI 相容、Gemini Nano Banana、xAI Grok Imagine、Seedream、Qwen-Image 或 OpenRouter）。';

  @override
  String get defaultModelPageImageModelEditUnsupported =>
      '所選模型可以生成圖片，但不能使用來源圖片。請選擇支援參考圖的模型。';

  @override
  String get builtInToolGenerateImageName => '圖片生成';

  @override
  String get addonsGenerateImageSubtitle => '生成圖片，或以來源圖片作為參考。';

  @override
  String get addonsGenerateImageNoModel => '未選模型';

  @override
  String get toolNameGenerateImage => '生成圖片';

  @override
  String get imageToolSelectModelTitle => '選擇圖片模型';

  @override
  String get imageToolSelectModelBody => '請選擇一個圖片模型以繼續。該模型只用於圖片生成與以圖生圖。';

  @override
  String get imageToolSelectModelButton => '選擇模型';

  @override
  String imageToolSelectedModel(String model) {
    return '已選擇：$model';
  }

  @override
  String get imageToolRetryButton => '重試';

  @override
  String get imageToolNoCompatibleModels => '沒有相容的圖片模型。請在供應商設定中加入。';

  @override
  String get imageToolOpenProviderSettings => '開啟供應商設定';

  @override
  String imageToolSourceCount(int count) {
    return '附帶 $count 張來源圖片';
  }

  @override
  String get imageToolResendHint => '已選擇模型。請重新傳送請求以繼續。';

  @override
  String get subagentProfileImageGeneration => '圖片生成';

  @override
  String get subagentProfileImageGenerationSubtitle =>
      '允許此設定檔呼叫 generate_image。使用「設定 > 預設模型」中的模型。唯讀設定檔無法使用。';

  @override
  String get subagentProfileImageGenerationNoModel =>
      '尚未選擇圖片模型。請先在預設模型中選擇，再使用此設定檔。';

  @override
  String get sketchTooltip => '草圖';

  @override
  String get sketchTitle => '草圖';

  @override
  String get sketchInsert => '插入';

  @override
  String get sketchCancel => '取消';

  @override
  String get sketchDiscardTitle => '捨棄草圖？';

  @override
  String get sketchDiscardBody => '你的繪畫內容將會遺失。';

  @override
  String get sketchDiscardConfirm => '捨棄';

  @override
  String get sketchUndo => '復原';

  @override
  String get sketchRedo => '重做';

  @override
  String get sketchClear => '清空';

  @override
  String get sketchClearConfirmTitle => '清空畫布？';

  @override
  String get sketchClearConfirmBody => '你可以用復原鈕還原。';

  @override
  String get sketchPaper => '畫布';

  @override
  String get sketchPaperSquare => '正方形 (1:1)';

  @override
  String get sketchPaper4x3 => '橫式 (4:3)';

  @override
  String get sketchPaper3x4 => '直式 (3:4)';

  @override
  String get sketchPaper16x9 => '寬螢幕 (16:9)';

  @override
  String get sketchPaper9x16 => '直向 (9:16)';

  @override
  String get sketchPaperFit => '符合畫面';

  @override
  String get sketchBackground => '底圖';

  @override
  String get sketchBackgroundPick => '使用照片';

  @override
  String get sketchBackgroundRemove => '移除底圖';

  @override
  String get sketchBackgroundDecodeFailed => '無法載入這張圖片。';

  @override
  String get sketchBackgroundTooLarge => '圖片過大（上限 20 MB）。';

  @override
  String get sketchToolPen => '鋼筆';

  @override
  String get sketchToolMarker => '麥克筆';

  @override
  String get sketchToolFlat => '平頭筆';

  @override
  String get sketchToolCalligraphy => '毛筆';

  @override
  String get sketchToolHighlighter => '螢光筆';

  @override
  String get sketchToolDashed => '虛線';

  @override
  String get sketchToolEraser => '橡皮擦';

  @override
  String get sketchToolText => '文字';

  @override
  String get sketchToolSelect => '選取';

  @override
  String get sketchWidth => '粗細';

  @override
  String get sketchCustomColor => '自訂顏色';

  @override
  String get sketchTextHint => '輸入文字';

  @override
  String get sketchTextConfirm => '完成';

  @override
  String get sketchDeleteSelection => '刪除選取';

  @override
  String get sketchCanvasLabel => '繪圖區';

  @override
  String get sketchEmptyHint => '在這裡畫點什麼';

  @override
  String get sketchAnnotateHint => '在原圖上圈畫';

  @override
  String get sketchExporting => '匯出中…';

  @override
  String get sketchCanvasFull => '畫布已滿。';

  @override
  String get sketchExportFailed => '草圖匯出失敗。';

  @override
  String get sketchExportTooLarge => '草圖太大。';

  @override
  String sketchSaveFailed(String error) {
    return '無法儲存草圖：$error';
  }

  @override
  String get sketchAnnotateTooltip => '在這張圖片上繪圖';

  @override
  String get sketchAnnotateUnsupported => '這張圖片無法標註。';

  @override
  String get sketchChangePaperConfirmTitle => '變更畫布？';

  @override
  String get sketchChangePaperConfirmBody => '變更畫布或底圖會清空內容，且無法復原。';

  @override
  String get sketchChangePaperConfirm => '繼續';

  @override
  String get sketchToolCrop => '裁切';

  @override
  String get sketchCropTitle => '裁切圖片';

  @override
  String get sketchCropApply => '套用';

  @override
  String get sketchCropReset => '重設';

  @override
  String get sketchCropRatioFree => '自由';

  @override
  String get sketchCropRatioOriginal => '原始';

  @override
  String get sketchWidthThin => '細';

  @override
  String get sketchWidthMedium => '中';

  @override
  String get sketchWidthThick => '粗';

  @override
  String get videoModelBadge => '影片';

  @override
  String get videoComposerHintNoContext => '描述影片內容（每次生成獨立，不讀取對話紀錄）';

  @override
  String get videoOptionAspectRatio => '畫面比例';

  @override
  String get videoOptionDuration => '時長';

  @override
  String get videoOptionResolution => '解析度';

  @override
  String get videoOptionAuto => '自動';

  @override
  String get videoOptionAutoFromFirstFrame => '自動（依首幀）';

  @override
  String get videoInputModeTitle => '素材用途';

  @override
  String get videoInputModeText => '純文字';

  @override
  String get videoInputModeFrames => '首尾幀';

  @override
  String get videoInputModeReferences => '參考圖';

  @override
  String get videoFirstFrame => '首幀';

  @override
  String get videoLastFrame => '尾幀';

  @override
  String videoReferenceCount(int count, int max) {
    return '$count/$max';
  }

  @override
  String get videoGenerateButton => '生成影片';

  @override
  String get videoJobSubmitting => '送出中…';

  @override
  String get videoJobGenerating => '影片生成中…';

  @override
  String get videoJobDownloading => '下載影片中…';

  @override
  String get videoJobSucceeded => '影片已完成';

  @override
  String get videoJobFailed => '生成失敗';

  @override
  String get videoJobCancelled => '已取消生成';

  @override
  String get videoJobInterrupted => '生成已中斷';

  @override
  String get videoJobCancel => '取消';

  @override
  String get videoJobRetryDownload => '重新下載';

  @override
  String get videoJobRegenerate => '重新生成';

  @override
  String get videoJobRegenerateCostHint => '重新生成會建立新任務，可能再次計費。';

  @override
  String get videoJobOpenFailed => '無法開啟影片';

  @override
  String get videoJobFileMissing => '本機影片檔案已不存在';

  @override
  String get videoJobStillGenerating => '影片仍在生成中';

  @override
  String get videoSourceTooLarge => '來源圖片超過大小限制（單張最多 10 MB，合計最多 20 MB）';

  @override
  String get videoFirstFrameRequired => '請先選擇首幀';

  @override
  String get videoModelUnavailable => '此影片模型目前不可用，請檢查供應商設定';

  @override
  String get videoErrorAuth => '影片服務驗證失敗，請檢查供應商 API 金鑰';

  @override
  String get videoErrorQuota => '影片額度或餘額不足';

  @override
  String get videoErrorRateLimit => '影片服務觸發速率限制，請稍後再試';

  @override
  String get videoErrorFailed => '影片生成失敗';

  @override
  String get videoJobLocalQueued => '本機排隊中';

  @override
  String get videoJobRemoteQueued => '雲端排隊中';

  @override
  String get videoConversationGenerating => '影片生成中';

  @override
  String get videoConversationDone => '影片已完成';

  @override
  String get videoSaveAs => '另存新檔…';

  @override
  String get videoShowInFolder => '在資料夾中顯示';

  @override
  String get videoLoadPrompt => '載入 prompt 修改';

  @override
  String get videoSwapFrames => '對調首尾幀';

  @override
  String get videoSendBlockedTextStreaming => '請先停止或等待目前文字回覆';

  @override
  String get videoDocumentNotSupported => '影片模型不支援文件附件，請移除後再送出';

  @override
  String videoBudgetUsage(String used, String max) {
    return '$used / $max MB';
  }

  @override
  String get videoProtocolLabel => '影片協議';

  @override
  String get videoProtocolAuto => '自動';

  @override
  String get videoProtocolArk => 'Ark Video';

  @override
  String get videoProtocolRelayHint =>
      '此模型可能位於自架 relay；若要使用 Ark 影片協議，請在進階設定選擇 Ark Video';

  @override
  String get videoImageSourceTitle => '選擇圖片來源';

  @override
  String get videoErrorRestoredInterrupted => '應用程式關閉時生成已中斷，請重新生成';

  @override
  String get videoErrorTaskExpired => '遠端影片任務已過期';

  @override
  String videoDurationSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get videoOptionNotSupported => '所選模型不支援此選項';

  @override
  String get videoImageNotSupported => '此模型無法使用附加的圖片，請移除或切換素材用途';

  @override
  String get videoImageSlotFull => '首尾幀槽位已滿';

  @override
  String get videoReferenceLimit => '已達參考圖上限，多餘圖片已忽略';

  @override
  String get videoJobPlay => '播放';

  @override
  String get videoJobShare => '分享';

  @override
  String get videoJobMore => '更多';

  @override
  String get videoJobCopyPrompt => '複製 prompt';

  @override
  String get videoJobDelete => '刪除';

  @override
  String get videoJobPrompt => '提示詞';

  @override
  String get videoJobOptions => '選項';

  @override
  String get videoJobModel => '模型';

  @override
  String videoJobMissingSources(int count) {
    return '部分來源圖片已不在磁碟上（$count 張）';
  }

  @override
  String get videoJobDeleteTitle => '刪除影片？';

  @override
  String get videoJobDeleteBody => '這會刪除影片、prompt 與本機檔案';

  @override
  String get storageSpaceCategoryVideos => '影片';
}
