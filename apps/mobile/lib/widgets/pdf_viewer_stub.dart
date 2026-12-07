import 'dart:typed_data';
import 'package:flutter/material.dart';

class PdfExtractController {
  void Function(Rect normalizedRect)? _onExtract;

  void bind(void Function(Rect normalizedRect) handler) {
    _onExtract = handler;
  }

  void extractTextInRect(Rect normalizedRect) {
    _onExtract?.call(normalizedRect);
  }
}

Widget buildEmbeddedPdfView({
  required Uint8List pdfBytes,
  required String fileName,
  required void Function(String text, int page) onTextExtracted,
  PdfExtractController? extractController,
}) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        'PDF yüklendi: $fileName (${(pdfBytes.lengthInBytes / 1024).round()} KB)',
        textAlign: TextAlign.center,
      ),
    ),
  );
}
