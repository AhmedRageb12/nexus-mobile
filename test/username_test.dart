import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/utils/username.dart';

void main() {
  test('username normalization is case-insensitive and trims whitespace', () {
    expect(normalizeUsername('  NexusDev  '), 'nexusdev');
    expect(isValidUsername('  NexusDev  '), isTrue);
  });

  test('username validation enforces handle format and length', () {
    expect(isValidUsername('dev_42'), isTrue);
    expect(isValidUsername('42dev'), isFalse);
    expect(isValidUsername('ab'), isFalse);
    expect(isValidUsername('a-name'), isFalse);
    expect(isValidUsername('this_username_is_way_too_long'), isFalse);
  });
}
