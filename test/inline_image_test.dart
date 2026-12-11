import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/utils/inline_image.dart';

void main() {
  test('inline image data round-trips bytes with its MIME type', () {
    final source = Uint8List.fromList([1, 2, 3, 4]);
    final encoded = InlineImageData.encode(source, mimeType: 'image/png');

    expect(encoded, startsWith('data:image/png;base64,'));
    expect(InlineImageData.decode(encoded), source);
  });

  test(
    'inline images reject payloads larger than the Firestore-safe limit',
    () {
      final oversized = Uint8List(InlineImageData.maxBytes + 1);

      expect(
        () => InlineImageData.encode(oversized),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('inline images reject unsupported MIME types', () {
    expect(
      () => InlineImageData.encode(
        Uint8List.fromList([1]),
        mimeType: 'image/heic',
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
