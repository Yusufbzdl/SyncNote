import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// Captures a single frame from another window/app using browser Screen Capture API.
Future<Uint8List?> captureScreenPng() async {
  try {
    final mediaDevices = web.window.navigator.mediaDevices;
    final stream = await mediaDevices
        .getDisplayMedia(web.DisplayMediaStreamOptions(video: true.toJS))
        .toDart;

    final video = web.HTMLVideoElement()
      ..srcObject = stream
      ..muted = true
      ..autoplay = true;

    await video.play().toDart;

    // Wait a moment for video dimensions to populate
    var attempts = 0;
    while ((video.videoWidth == 0 || video.videoHeight == 0) && attempts < 20) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      attempts++;
    }

    final w = video.videoWidth > 0 ? video.videoWidth : 1280;
    final h = video.videoHeight > 0 ? video.videoHeight : 720;

    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = canvas.context2D;
    ctx.drawImage(video, 0, 0, w.toDouble(), h.toDouble());

    // Stop screen share tracks immediately after capturing single frame
    final tracks = stream.getTracks().toDart;
    for (final t in tracks) {
      t.stop();
    }

    final dataUrl = canvas.toDataURL('image/png');
    final commaIdx = dataUrl.indexOf(',');
    if (commaIdx == -1) return null;
    return base64Decode(dataUrl.substring(commaIdx + 1));
  } catch (_) {
    return null;
  }
}

/// Opens compiled A4 HTML in a clean print-to-PDF window.
void printCompiledHtml(String htmlContent) {
  final blob = web.Blob(
    [htmlContent.toJS].toJS,
    web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final win = web.window.open(url, '_blank');
  if (win != null) {
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      win.print();
    });
  }
}
