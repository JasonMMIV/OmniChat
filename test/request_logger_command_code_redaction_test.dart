import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/network/request_logger.dart';

void main() {
  test('masks the Command Code session header', () {
    final headers = RequestLogger.redactHeaders(<String, String>{
      'CommandCode-Session-Id': 'conversation-123',
      'accept': 'application/json',
    });

    expect(headers['CommandCode-Session-Id'], '***');
    expect(headers['accept'], 'application/json');
    expect(headers.values.contains('conversation-123'), isFalse);
  });
}
