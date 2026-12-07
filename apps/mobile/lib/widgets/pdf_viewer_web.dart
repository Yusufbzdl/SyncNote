import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

int _pdfViewCounter = 0;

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
  return _WebPdfViewer(
    key: ValueKey('$fileName-${pdfBytes.lengthInBytes}'),
    pdfBytes: pdfBytes,
    onTextExtracted: onTextExtracted,
    extractController: extractController,
  );
}

class _WebPdfViewer extends StatefulWidget {
  final Uint8List pdfBytes;
  final void Function(String text, int page) onTextExtracted;
  final PdfExtractController? extractController;

  const _WebPdfViewer({
    super.key,
    required this.pdfBytes,
    required this.onTextExtracted,
    this.extractController,
  });

  @override
  State<_WebPdfViewer> createState() => _WebPdfViewerState();
}

class _WebPdfViewerState extends State<_WebPdfViewer> {
  late final String _viewType;
  late final String _htmlBlobUrl;
  web.HTMLIFrameElement? _iframe;
  JSFunction? _messageListener;

  @override
  void initState() {
    super.initState();
    _pdfViewCounter++;
    _viewType = 'syncnote-pdfjs-viewer-$_pdfViewCounter';

    final b64Pdf = base64Encode(widget.pdfBytes);
    final html = _buildPdfJsHtml(b64Pdf);

    final blob = web.Blob(
      [html.toJS].toJS,
      web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
    );
    _htmlBlobUrl = web.URL.createObjectURL(blob);

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = _htmlBlobUrl
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%';
      _iframe = iframe;
      return iframe;
    });

    widget.extractController?.bind((Rect normRect) {
      final win = _iframe?.contentWindow;
      if (win == null) return;
      final msg = jsonEncode({
        'type': 'syncnote-extract-rect',
        'x': normRect.left,
        'y': normRect.top,
        'w': normRect.width,
        'h': normRect.height,
      });
      win.postMessage(msg.toJS, '*'.toJS);
    });

    _messageListener = ((web.MessageEvent event) {
      final raw = event.data;
      if (raw == null) return;
      try {
        final str = (raw as JSString).toDart;
        final decoded = jsonDecode(str) as Map<String, dynamic>;
        if (decoded['type'] == 'syncnote-extracted-text') {
          final text = (decoded['text'] ?? '').toString().trim();
          final page = (decoded['page'] as num?)?.toInt() ?? 1;
          if (text.isNotEmpty) {
            widget.onTextExtracted(text, page);
          }
        }
      } catch (_) {
        // Ignore unrelated window messages
      }
    }).toJS;

    web.window.addEventListener('message', _messageListener);
  }

  @override
  void dispose() {
    if (_messageListener != null) {
      web.window.removeEventListener('message', _messageListener);
    }
    web.URL.revokeObjectURL(_htmlBlobUrl);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}

String _buildPdfJsHtml(String base64Pdf) {
  return '''<!DOCTYPE html>
<html lang="tr">
<head>
  <meta charset="utf-8" />
  <style>
    * { box-sizing: border-box; }
    body {
      margin: 0;
      background: #1e293b;
      font-family: Inter, -apple-system, sans-serif;
      color: #f8fafc;
      display: flex;
      flex-direction: column;
      height: 100vh;
      overflow: hidden;
    }
    #toolbar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: 6px 12px;
      background: #0f172a;
      border-bottom: 1px solid #334155;
      font-size: 12px;
      gap: 8px;
      flex-shrink: 0;
    }
    .btn {
      background: #1e293b;
      color: #e2e8f0;
      border: 1px solid #334155;
      border-radius: 6px;
      padding: 4px 10px;
      cursor: pointer;
      font-size: 12px;
    }
    .btn:hover { background: #334155; }
    #viewer-wrap {
      flex: 1;
      overflow: auto;
      display: flex;
      justify-content: center;
      padding: 16px;
      position: relative;
    }
    #page-container {
      position: relative;
      background: #ffffff;
      box-shadow: 0 10px 30px rgba(0,0,0,0.4);
      height: fit-content;
    }
    #pdf-canvas { display: block; }
    #text-layer {
      position: absolute;
      inset: 0;
      overflow: hidden;
      line-height: 1.0;
      user-select: text;
      -webkit-user-select: text;
    }
    #text-layer span {
      position: absolute;
      white-space: pre;
      color: transparent;
      cursor: text;
      transform-origin: 0% 0%;
    }
    #text-layer ::selection {
      background: rgba(99, 102, 241, 0.35);
    }
    #sel-popover {
      display: none;
      position: fixed;
      z-index: 9999;
      background: #4f46e5;
      color: #fff;
      border: none;
      border-radius: 99px;
      padding: 6px 14px;
      font-size: 12px;
      font-weight: 600;
      cursor: pointer;
      box-shadow: 0 6px 20px rgba(0,0,0,0.35);
    }
  </style>
  <script src="https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.min.js"></script>
</head>
<body>
  <div id="toolbar">
    <div>
      <button class="btn" id="prev-btn">◀</button>
      <span id="page-info" style="margin:0 8px;">1 / 1</span>
      <button class="btn" id="next-btn">▶</button>
    </div>
    <span style="color:#94a3b8;font-size:11px;">Cümle seçip notlara ekleyin veya sağdan kalemle üstünü çizin</span>
    <div>
      <button class="btn" id="zoom-out">-</button>
      <button class="btn" id="zoom-fit">Sığdır</button>
      <button class="btn" id="zoom-in">+</button>
    </div>
  </div>
  <div id="viewer-wrap">
    <div id="page-container">
      <canvas id="pdf-canvas"></canvas>
      <div id="text-layer"></div>
    </div>
  </div>
  <button id="sel-popover">+ Seçili Metni Nota Ekle</button>

  <script>
    pdfjsLib.GlobalWorkerOptions.workerSrc =
      'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.worker.min.js';

    const raw = atob("$base64Pdf");
    const bytes = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);

    let pdfDoc = null;
    let currentPage = 1;
    let scale = 1.0;
    let hasAutoFit = false;
    let currentViewport = null;

    const canvas = document.getElementById('pdf-canvas');
    const ctx = canvas.getContext('2d');
    const textLayer = document.getElementById('text-layer');
    const container = document.getElementById('page-container');
    const pageInfo = document.getElementById('page-info');
    const popover = document.getElementById('sel-popover');

    async function renderPage(num) {
      if (!pdfDoc) return;
      currentPage = Math.max(1, Math.min(pdfDoc.numPages, num));
      pageInfo.textContent = currentPage + ' / ' + pdfDoc.numPages;

      const page = await pdfDoc.getPage(currentPage);
      if (!hasAutoFit) {
        hasAutoFit = true;
        const baseVp = page.getViewport({ scale: 1.0 });
        const wrapW = Math.max(300, document.getElementById('viewer-wrap').clientWidth - 40);
        scale = Math.max(0.7, Math.min(1.25, wrapW / baseVp.width));
      }
      const viewport = page.getViewport({ scale });
      currentViewport = viewport;

      canvas.width = viewport.width;
      canvas.height = viewport.height;
      container.style.width = viewport.width + 'px';
      container.style.height = viewport.height + 'px';

      await page.render({ canvasContext: ctx, viewport }).promise;

      textLayer.innerHTML = '';
      const textContent = await page.getTextContent();
      pdfjsLib.renderTextLayer({
        textContentSource: textContent,
        container: textLayer,
        viewport: viewport,
        textDivs: []
      });
    }

    pdfjsLib.getDocument({ data: bytes }).promise.then((doc) => {
      pdfDoc = doc;
      renderPage(1);
    });

    document.getElementById('prev-btn').onclick = () => renderPage(currentPage - 1);
    document.getElementById('next-btn').onclick = () => renderPage(currentPage + 1);
    document.getElementById('zoom-in').onclick = () => { scale = Math.min(2.4, scale + 0.15); renderPage(currentPage); };
    document.getElementById('zoom-out').onclick = () => { scale = Math.max(0.5, scale - 0.15); renderPage(currentPage); };
    document.getElementById('zoom-fit').onclick = () => { hasAutoFit = false; renderPage(currentPage); };

    let pendingSelection = '';
    document.addEventListener('mouseup', () => {
      setTimeout(() => {
        const sel = window.getSelection();
        const txt = (sel ? sel.toString() : '').trim();
        if (txt.length > 2 && sel.rangeCount > 0) {
          pendingSelection = txt;
          const rect = sel.getRangeAt(0).getBoundingClientRect();
          popover.style.left = Math.max(12, rect.left) + 'px';
          popover.style.top = Math.max(46, rect.top - 36) + 'px';
          popover.style.display = 'block';
        } else {
          popover.style.display = 'none';
        }
      }, 20);
    });

    popover.onclick = () => {
      if (pendingSelection) {
        window.parent.postMessage(JSON.stringify({
          type: 'syncnote-extracted-text',
          text: pendingSelection,
          page: currentPage
        }), '*');
        popover.style.display = 'none';
        window.getSelection()?.removeAllRanges();
      }
    };

    window.addEventListener('message', (event) => {
      try {
        const msg = typeof event.data === 'string' ? JSON.parse(event.data) : event.data;
        if (msg && msg.type === 'syncnote-extract-rect') {
          const bodyRect = document.body.getBoundingClientRect();
          const rx1 = bodyRect.left + msg.x * bodyRect.width;
          const ry1 = bodyRect.top + msg.y * bodyRect.height;
          const rx2 = rx1 + msg.w * bodyRect.width;
          const ry2 = ry1 + msg.h * bodyRect.height;

          const spans = textLayer.querySelectorAll('span');
          const hits = [];
          spans.forEach((sp) => {
            const sr = sp.getBoundingClientRect();
            const overlap = !(sr.right < rx1 || sr.left > rx2 || sr.bottom < ry1 || sr.top > ry2);
            if (overlap && sp.textContent && sp.textContent.trim()) {
              hits.push(sp.textContent.trim());
            }
          });
          if (hits.length > 0) {
            window.parent.postMessage(JSON.stringify({
              type: 'syncnote-extracted-text',
              text: hits.join(' '),
              page: currentPage
            }), '*');
          }
        }
      } catch (_) {}
    });
  </script>
</body>
</html>''';
}
