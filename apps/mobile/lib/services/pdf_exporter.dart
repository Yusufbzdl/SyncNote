import 'dart:convert';
import '../models/studio_models.dart';

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Compiles all annotated screenshots (SS + pen strokes) and text notes into an A4 print-ready PDF HTML document.
String buildCompiledStudyPdfHtml({
  required StudySession session,
  required Course course,
}) {
  final blocksHtml = session.blocks.map((b) {
    final badge = b.timestampSec != null
        ? '<span class="badge time">${formatTimestamp(b.timestampSec!)}</span>'
        : (b.pdfPage != null
            ? '<span class="badge page">S. ${b.pdfPage}</span>'
            : '');

    if (b.imageBytes != null) {
      final b64 = base64Encode(b.imageBytes!);
      return '''
      <div class="card">
        <div class="card-head">$badge <strong>${_esc(b.snippetTitle ?? 'Ekran Görüntüsü Notu')}</strong></div>
        <img class="ss-img" src="data:image/png;base64,$b64" alt="Annotated Screenshot" />
        ${b.text.trim().isNotEmpty ? '<p class="caption">${_esc(b.text)}</p>' : ''}
      </div>
      ''';
    }

    if (b.type == NoteBlockType.summary) {
      return '''
      <div class="highlight-card">
        <div class="card-head">$badge <strong>Önemli Vurgu</strong></div>
        <p>${_esc(b.text)}</p>
      </div>
      ''';
    }

    return '''
    <div class="note-row">
      $badge
      <div class="note-body">${_esc(b.text).replaceAll('\n', '<br/>')}</div>
    </div>
    ''';
  }).join('\n');

  return '''<!DOCTYPE html>
<html lang="tr">
<head>
  <meta charset="utf-8" />
  <title>${_esc(session.title)} — SyncNote</title>
  <style>
    @page { size: A4; margin: 16mm; }
    * { box-sizing: border-box; }
    body {
      font-family: Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      color: #0f172a;
      background: #ffffff;
      margin: 0;
      padding: 20px;
      line-height: 1.55;
    }
    header {
      border-bottom: 2px solid #4f46e5;
      padding-bottom: 10px;
      margin-bottom: 18px;
      display: flex;
      justify-content: space-between;
      align-items: flex-end;
    }
    .pill {
      display: inline-block;
      background: #4f46e5;
      color: #fff;
      font-size: 11px;
      font-weight: 600;
      padding: 2px 9px;
      border-radius: 99px;
      margin-bottom: 5px;
    }
    h1 { margin: 0; font-size: 20px; }
    .meta { font-size: 12px; color: #64748b; }
    .badge {
      display: inline-block;
      font-size: 11px;
      font-weight: 700;
      padding: 2px 7px;
      border-radius: 5px;
      color: #fff;
      margin-right: 6px;
    }
    .time { background: #2563eb; }
    .page { background: #7c3aed; }
    .card, .highlight-card {
      border: 1px solid #e2e8f0;
      border-radius: 10px;
      padding: 12px 14px;
      margin-bottom: 14px;
      page-break-inside: avoid;
    }
    .highlight-card {
      border-color: #8b5cf6;
      background: #faf5ff;
    }
    .card-head { margin-bottom: 8px; font-size: 13px; }
    .ss-img {
      max-width: 100%;
      max-height: 360px;
      display: block;
      margin: 6px auto;
      border-radius: 6px;
      border: 1px solid #cbd5e1;
    }
    .caption {
      margin: 8px 0 0;
      font-size: 13px;
      color: #334155;
    }
    .note-row {
      display: flex;
      align-items: flex-start;
      gap: 8px;
      padding: 8px 0;
      border-bottom: 1px solid #f1f5f9;
      page-break-inside: avoid;
    }
    .note-body { font-size: 13.5px; flex: 1; }
  </style>
</head>
<body>
  <header>
    <div>
      <div class="pill">${_esc(course.title)}</div>
      <h1>${_esc(session.title)}</h1>
    </div>
    <div class="meta">SyncNote Studio · ${DateTime.now().toString().substring(0, 10)}</div>
  </header>
  <main>
    $blocksHtml
  </main>
</body>
</html>''';
}
