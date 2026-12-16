import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/features/backup/utils/backup_error_text.dart';

void main() {
  test('collapses whitespace and keeps short details', () {
    expect(
      backupErrorDetail(
        '  Upload failed: 500\n <html>\n  <body>x</body>\n</html>  ',
      ),
      'Upload failed: 500 <html> <body>x</body> </html>',
    );
  });

  test('truncates long details with an ellipsis', () {
    final result = backupErrorDetail('x' * 300);
    expect(result.length, 160);
    expect(result.endsWith('…'), isTrue);
    expect(result.startsWith('x' * 159), isTrue);
  });

  test('handles null, empty and non-positive limits', () {
    expect(backupErrorDetail(null), '');
    expect(backupErrorDetail('   \n\t'), '');
    expect(backupErrorDetail('abcdef', maxChars: 0), '');
  });

  test('does not split surrogate pairs when truncating', () {
    final result = backupErrorDetail('😀' * 200, maxChars: 10);
    expect(result.runes.length, 10);
    expect(result.endsWith('…'), isTrue);
    expect(result.contains('\uFFFD'), isFalse);
  });
}
