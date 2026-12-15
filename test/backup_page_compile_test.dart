import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/features/backup/pages/backup_page.dart';

void main() {
  // Regression guard: no widget test loaded this page before, so a
  // "directive after declaration" error in backup_page.dart shipped while
  // every existing test stayed green. Constructing the widget forces the whole
  // page (and its imports) through the compiler.
  test('backup page can be constructed', () {
    const page = BackupPage();
    expect(page, isA<BackupPage>());
  });
}
