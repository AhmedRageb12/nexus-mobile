import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrService {
  final TextRecognizer _recognizer = TextRecognizer();

  Future<String> recognize(File image) async {
    final result = await _recognizer.processImage(InputImage.fromFile(image));
    return result.text;
  }

  void dispose() => _recognizer.close();
}
