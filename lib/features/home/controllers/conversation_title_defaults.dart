import '../../../l10n/app_localizations.dart';

/// All localized "New Chat" default titles across the app's supported
/// locales.
///
/// Auto title generation must compare against every supported locale's
/// default, not just the current one: a conversation created while the app
/// ran in another language keeps that language's default title, and an
/// exact match against the current locale alone would orphan it forever
/// (the title looks default to the user but never regenerates).
/// Cached after first use: supported locales and their default strings are
/// static for the process lifetime.
Set<String>? _cachedDefaultTitles;

Set<String> defaultConversationTitles() =>
    _cachedDefaultTitles ??= <String>{
      for (final locale in AppLocalizations.supportedLocales)
        lookupAppLocalizations(locale).titleForLocale,
    };

/// Whether [title] is still an auto-generated candidate: empty, or any
/// locale's default "New Chat" string. User-renamed titles are never
/// default.
///
/// Known trade-off: a user who deliberately renames a conversation to the
/// literal default string ("New Chat" / 「新對話」) is indistinguishable from
/// an auto-titled one and may be re-titled; a persisted isDefaultTitle
/// flag on the conversation would remove the ambiguity.
bool isDefaultConversationTitle(String title) =>
    title.isEmpty || defaultConversationTitles().contains(title);
