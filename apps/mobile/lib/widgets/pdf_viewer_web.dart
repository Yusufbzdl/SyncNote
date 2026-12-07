import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

int _pdfViewCounter = 0;

Widget buildEmbeddedPdfView({
  required Uint8List pdfBytes,
  required String fileName,
}) {
  return _WebPdfViewer(
    key: ValueKey('$fileName-${pdfBytes.lengthInBytes}'),
    pdfBytes: pdfBytes,
  );
}

class _WebPdfViewer extends StatefulWidget {
  final Uint8List pdfBytes;

  const _WebPdfViewer({super.key, required this.pdfBytes});

  @override
  State<_WebPdfViewer> createState() => _WebPdfViewerState();
}

class _WebPdfViewerState extends State<_WebPdfViewer> {
  late final String _viewType;
  late final String _blobUrl;

  @override
  void initState() {
    super.initState();
    _pdfViewCounter++;
    _viewType = 'syncnote-pdf-viewer-$_pdfViewCounter';

    final blob = web.Blob(
      [widget.pdfBytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    );
    _blobUrl = web.URL.createObjectURL(blob);

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = _blobUrl
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%';
      return iframe;
    });
  }

  @override
  void dispose() {
    web.URL.revokeObjectURL(_blobUrl);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
