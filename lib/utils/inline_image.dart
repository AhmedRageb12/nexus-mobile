import 'dart:convert';
import 'dart:typed_data';

class InlineImageData {
  static const maxBytes = 500 * 1024;
  static const maxDataUriLength = 700000;
  static const _supportedMimeTypes = {'image/jpeg', 'image/png', 'image/webp'};

  static String encode(Uint8List bytes, {String? mimeType}) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Choose an image smaller than 500 KB.');
    }
    final type = mimeType ?? 'image/jpeg';
    if (!_supportedMimeTypes.contains(type)) {
      throw const FormatException('Choose a JPEG, PNG, or WebP image.');
    }
    final dataUri = 'data:$type;base64,${base64Encode(bytes)}';
    if (dataUri.length > maxDataUriLength) {
      throw const FormatException('Choose a smaller image.');
    }
    return dataUri;
  }

  static bool isInline(String value) => value.startsWith('data:image/');

  static Uint8List decode(String dataUri) {
    final separator = dataUri.indexOf(',');
    if (separator < 0 || !isInline(dataUri)) {
      throw const FormatException('Invalid inline image.');
    }
    final bytes = base64Decode(dataUri.substring(separator + 1));
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Invalid inline image size.');
    }
    return bytes;
  }
}
