import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/features/home/controllers/conversation_title_defaults.dart';

void main() {
  group('defaultConversationTitles', () {
    test('covers every supported locale\'s default title', () {
      final titles = defaultConversationTitles();
      for (final locale in AppLocalizations.supportedLocales) {
        expect(
          titles.contains(lookupAppLocalizations(locale).titleForLocale),
          isTrue,
          reason: 'missing default for $locale',
        );
      }
    });

    test('contains the English and Chinese defaults', () {
      final titles = defaultConversationTitles();
      expect(titles, containsAll(<String>['New Chat', '新對話', '新对话']));
    });
  });

  group('isDefaultConversationTitle', () {
    test('empty title is default', () {
      expect(isDefaultConversationTitle(''), isTrue);
    });

    test('every supported locale default is default', () {
      for (final locale in AppLocalizations.supportedLocales) {
        expect(
          isDefaultConversationTitle(
            lookupAppLocalizations(locale).titleForLocale,
          ),
          isTrue,
          reason: '$locale default not recognized',
        );
      }
    });

    test('a user-renamed title is not default', () {
      expect(isDefaultConversationTitle('週末旅行計畫'), isFalse);
      expect(isDefaultConversationTitle('Design talk'), isFalse);
    });
  });
}
