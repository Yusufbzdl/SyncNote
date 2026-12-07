import 'dart:typed_data';
import 'package:flutter/material.dart';

Widget buildEmbeddedPdfView({
  required Uint8List pdfBytes,
  required String fileName,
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
