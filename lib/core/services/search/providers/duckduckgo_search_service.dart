import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../search_service.dart';

@Deprecated(
  'DuckDuckGo web search was retired due to DuckDuckGo anti-bot '
  '(HTTP 202 CAPTCHA) restrictions.',
)
// ignore: deprecated_member_use_from_same_package
class DuckDuckGoSearchService extends SearchService<DuckDuckGoOptions> {
  @override
  String get name => 'DuckDuckGo';

  @override
  Widget description(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Text(
      l10n.searchProviderDuckDuckGoDescription,
      style: const TextStyle(fontSize: 12),
    );
  }

  @override
  Future<SearchResult> search({
    required String query,
    required SearchCommonOptions commonOptions,
    // ignore: deprecated_member_use_from_same_package
    required DuckDuckGoOptions serviceOptions,
  }) async {
    throw UnsupportedError(
      'DuckDuckGo web search has been retired due to DuckDuckGo anti-bot '
      'restrictions. Please switch to another search provider.',
    );
  }
}
