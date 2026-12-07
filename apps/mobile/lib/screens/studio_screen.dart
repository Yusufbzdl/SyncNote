import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../models/studio_models.dart';
import '../services/pdf_exporter.dart';
import '../services/screen_capture.dart';
import '../state/studio_controller.dart';
import '../widgets/pdf_viewer_pane.dart';

class StudioScreen extends StatefulWidget {
  final StudioController controller;

  const StudioScreen({super.key, required this.controller});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  final GlobalKey _canvasAreaKey = GlobalKey();
  final TextEditingController _ssNoteCtrl = TextEditingController();
  final PdfExtractController _pdfExtractCtrl = PdfExtractController();

  Color _penColor = const Color(0xFFEF4444);
  double _penSize = 3.5;
  bool _isHighlighter = false;
  bool _drawMode = true; // false = Metin Seç / Gezin, true = Kalem / Vurgula
  bool _compactOverlayMode = false;
  bool _converting = false;

  // Collapsible & movable Notes panel (1. Not yazma kısmı aç/kapa & alta alınabilir)
  bool _notesVisible = true;
  bool _notesAtBottom = false;

  // Active Screenshot (SS) being annotated
  Uint8List? _activeSsBytes;
  ui.Image? _decodedSsImage;
  final List<InkStroke> _ssStrokes = [];
  InkStroke? _activeStroke;

  @override
  void initState() {
    super.initState();
    // When a PDF is loaded, default to text-select/browse or keep PDF mounted
    if (widget.controller.activeSession?.pdfBytes != null) {
      _drawMode = false;
    }
  }

  @override
  void dispose() {
    _ssNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadScreenshotBytes(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    if (!mounted) return;
    setState(() {
      _activeSsBytes = bytes;
      _decodedSsImage = frame.image;
      _ssStrokes.clear();
      _drawMode = true;
    });
  }

  Future<void> _captureOtherWindowSs() async {
    final bytes = await captureScreenPng();
    if (!mounted) return;
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Ekran yakalama iptal edildi veya izin verilmedi. "SS Yükle" ile de görsel seçebilirsiniz.'),
        ),
      );
      return;
    }
    await _loadScreenshotBytes(bytes);
  }

  Future<void> _pickScreenshotFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (res != null && res.files.isNotEmpty && res.files.first.bytes != null) {
      await _loadScreenshotBytes(res.files.first.bytes!);
    }
  }

  Future<void> _pickPdfFile(StudioController c) async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (res != null && res.files.isNotEmpty && res.files.first.bytes != null) {
      c.attachPdfToActiveSession(res.files.first.name, res.files.first.bytes!);
      if (!mounted) return;
      setState(() {
        _activeSsBytes = null;
        _decodedSsImage = null;
        _drawMode = false; // Ready for scrolling/selecting text right away
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF açıldı: ${res.files.first.name}')),
      );
    }
  }

  Future<Uint8List?> _compositeSsWithStrokes(Size canvasSize) async {
    final bgImg = _decodedSsImage;
    if (bgImg == null) return _activeSsBytes;

    final outW = bgImg.width.toDouble();
    final outH = bgImg.height.toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outW, outH));

    canvas.drawImage(bgImg, Offset.zero, Paint());

    final fitted = applyBoxFit(
      BoxFit.contain,
      Size(outW, outH),
      canvasSize,
    );
    final destRect = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & canvasSize,
    );
    final scaleX = outW / destRect.width;
    final scaleY = outH / destRect.height;

    for (final stroke in _ssStrokes) {
      if (stroke.points.length < 2) continue;
      final paint = Paint()
        ..color = stroke.isHighlighter
            ? stroke.color.withValues(alpha: 0.35)
            : stroke.color
        ..strokeWidth = stroke.strokeWidth * ((scaleX + scaleY) / 2)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final path = Path();
      final p0 = stroke.points.first;
      path.moveTo(
        (p0.dx - destRect.left) * scaleX,
        (p0.dy - destRect.top) * scaleY,
      );
      for (int i = 1; i < stroke.points.length; i++) {
        final pi = stroke.points[i];
        path.lineTo(
          (pi.dx - destRect.left) * scaleX,
          (pi.dy - destRect.top) * scaleY,
        );
      }
      canvas.drawPath(path, paint);
    }

    final pic = recorder.endRecording();
    final outImg = await pic.toImage(outW.round(), outH.round());
    final data = await outImg.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _saveAnnotatedSs(StudioController c, Size canvasSize) async {
    if (_activeSsBytes == null) return;
    final composited = await _compositeSsWithStrokes(canvasSize);
    if (composited == null) return;

    c.addAnnotatedScreenshotBlock(
      compositedPng: composited,
      noteText: _ssNoteCtrl.text.trim(),
      title: 'Video / Ekran Notu',
    );

    if (!mounted) return;
    setState(() {
      _activeSsBytes = null;
      _decodedSsImage = null;
      _ssStrokes.clear();
      _ssNoteCtrl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('İşaretlenmiş ekran görüntüsü notlara eklendi.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _convertFreehandToText(StudioController c) async {
    final sess = c.activeSession;
    if (sess == null) return;
    final strokes = _activeSsBytes != null
        ? _ssStrokes
        : (sess.pageAnnotations[c.currentPdfPage] ?? []);

    if (strokes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce kalemle bir şeyler yazın.')),
      );
      return;
    }

    setState(() => _converting = true);
    final pngBytes = await _renderStrokesToCrispPng(strokes);
    final pngBase64 = pngBytes != null ? base64Encode(pngBytes) : null;
    final result = await c.convertInkToTypedText(pngBase64);
    if (!mounted) return;
    setState(() => _converting = false);

    if (!result.needsReview && result.text.isNotEmpty) {
      if (_activeSsBytes != null) {
        _ssNoteCtrl.text = result.text;
      }
      return;
    }

    final confirmCtrl = TextEditingController(text: result.text);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('El Yazısını Onayla / Düzenle'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pngBytes != null)
                Container(
                  constraints: const BoxConstraints(maxHeight: 130),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Image.memory(pngBytes, fit: BoxFit.contain),
                ),
              if (result.reason != null) ...[
                const SizedBox(height: 8),
                Text(
                  result.reason!,
                  style: const TextStyle(fontSize: 11.5, color: Colors.amber),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: confirmCtrl,
                autofocus: true,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Metin',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () {
              final txt = confirmCtrl.text.trim();
              if (txt.isNotEmpty) {
                if (_activeSsBytes != null) {
                  _ssNoteCtrl.text = txt;
                } else {
                  c.addConvertedNoteText(txt);
                }
              }
              Navigator.pop(ctx);
            },
            child: const Text('Onayla'),
          ),
        ],
      ),
    );
  }

  Future<Uint8List?> _renderStrokesToCrispPng(List<InkStroke> strokes) async {
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final s in strokes) {
      for (final p in s.points) {
        if (p.dx < minX) minX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy > maxY) maxY = p.dy;
      }
    }
    if (!minX.isFinite) return null;

    const pad = 20.0;
    final w = ((maxX - minX) + pad * 2).clamp(120.0, 1600.0);
    final h = ((maxY - minY) + pad * 2).clamp(80.0, 1200.0);
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec, Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
    canvas.translate(-minX + pad, -minY + pad);

    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final paint = Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = s.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (int i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].dx, s.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }

    final img = await rec.endRecording().toImage(w.ceil(), h.ceil());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  void _exportCompiledPdf(StudioController c, StudySession sess) {
    final course = c.courseFor(sess.courseId);
    final html = buildCompiledStudyPdfHtml(session: sess, course: course);
    c.exportCurrentSession(ExportTemplate.academicMinimal);
    printCompiledHtml(html);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('PDF derlendi ve yazdırma/indirme penceresi açıldı.'),
      ),
    );
  }

  void _extractHighlightedParagraphIfNeeded(
      InkStroke stroke, Size canvasSize) {
    if (!_isHighlighter || stroke.points.length < 2) return;
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final p in stroke.points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy > maxY) maxY = p.dy;
    }
    if (!minX.isFinite || canvasSize.width <= 0 || canvasSize.height <= 0) {
      return;
    }
    // Expand vertically slightly to catch the full line under the highlighter stroke
    final rect = Rect.fromLTRB(
      (minX / canvasSize.width).clamp(0.0, 1.0),
      ((minY - 8) / canvasSize.height).clamp(0.0, 1.0),
      (maxX / canvasSize.width).clamp(0.0, 1.0),
      ((maxY + 8) / canvasSize.height).clamp(0.0, 1.0),
    );
    _pdfExtractCtrl.extractTextInRect(rect);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final sess = c.activeSession;
    if (sess == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.of(context).size.width >= 880;
    final bgColor = isDark ? const Color(0xFF0B0E17) : const Color(0xFFF1F5F9);
    final barColor = isDark ? const Color(0xFF111422) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF23283D) : const Color(0xFFE2E8F0);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Single Clean Top Bar
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: barColor,
                border: Border(bottom: BorderSide(color: borderColor)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Notlara Dön',
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                    onPressed: c.closeSession,
                  ),
                  Expanded(
                    child: Text(
                      sess.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _captureOtherWindowSs,
                    icon: const Icon(Icons.screenshot_monitor, size: 15),
                    label: Text(isWide ? 'SS Al' : 'SS'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                    ),
                  ),
                  const SizedBox(width: 5),
                  OutlinedButton.icon(
                    onPressed: _pickScreenshotFile,
                    icon: const Icon(Icons.image_outlined, size: 15),
                    label: Text(isWide ? 'SS Yükle' : 'Görsel'),
                  ),
                  const SizedBox(width: 5),
                  OutlinedButton.icon(
                    onPressed: () => _pickPdfFile(c),
                    icon: const Icon(Icons.upload_file, size: 15),
                    label: Text(isWide ? 'PDF Yükle' : 'PDF'),
                  ),
                  const SizedBox(width: 5),
                  // Notes Open/Close Toggle (1. Aç/Kapa)
                  FilterChip(
                    avatar: Icon(
                      _notesVisible
                          ? Icons.visibility
                          : Icons.visibility_off_outlined,
                      size: 15,
                    ),
                    label: Text(
                      _notesVisible ? 'Notlar Açık' : 'Notlar Gizli',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: _notesVisible,
                    onSelected: (v) => setState(() => _notesVisible = v),
                  ),
                  if (_notesVisible && isWide) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _notesAtBottom
                          ? 'Notları Sağa Al'
                          : 'Notları Alta Al',
                      icon: Icon(
                        _notesAtBottom
                            ? Icons.view_sidebar_outlined
                            : Icons.vertical_align_bottom,
                        size: 19,
                      ),
                      onPressed: () =>
                          setState(() => _notesAtBottom = !_notesAtBottom),
                    ),
                  ],
                  const SizedBox(width: 4),
                  OutlinedButton.icon(
                    onPressed: () => setState(
                        () => _compactOverlayMode = !_compactOverlayMode),
                    icon: Icon(
                      _compactOverlayMode
                          ? Icons.open_in_full
                          : Icons.picture_in_picture_alt,
                      size: 15,
                    ),
                    label: Text(
                      _compactOverlayMode
                          ? 'Stüdyo'
                          : (isWide ? 'Yüzen Çubuk' : 'Yüzen'),
                    ),
                  ),
                  const SizedBox(width: 5),
                  FilledButton.icon(
                    onPressed: () => _exportCompiledPdf(c, sess),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                    label: Text(isWide ? 'PDF Olarak Derle' : 'Derle'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                  ),
                ],
              ),
            ),

            // Workspace Body
            Expanded(
              child: _compactOverlayMode
                  ? _buildCompactFloatingMode(c, sess, isDark, borderColor)
                  : _buildMainWorkspace(
                      c, sess, isWide, isDark, borderColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainWorkspace(
    StudioController c,
    StudySession sess,
    bool isWide,
    bool isDark,
    Color borderColor,
  ) {
    final canvasArea = KeyedSubtree(
      key: _canvasAreaKey,
      child: _buildCanvasWithRightPenBar(c, sess, isDark, borderColor),
    );

    final useVerticalSplit = !isWide || _notesAtBottom;

    return Flex(
      direction: useVerticalSplit ? Axis.vertical : Axis.horizontal,
      children: [
        Expanded(flex: 6, child: canvasArea),
        if (_notesVisible) ...[
          Container(
            width: useVerticalSplit ? double.infinity : 1,
            height: useVerticalSplit ? 2 : double.infinity,
            color: borderColor,
          ),
          Expanded(
            flex: 4,
            child: _buildNotesStream(c, sess, isDark, borderColor),
          ),
        ],
      ],
    );
  }

  /// Keeps PDF mounted at all times so switching to Pen/Highlighter NEVER resets the PDF!
  /// Places the Pen Settings vertically on the right side (sağda üstten aşağıya).
  Widget _buildCanvasWithRightPenBar(
    StudioController c,
    StudySession sess,
    bool isDark,
    Color borderColor,
  ) {
    final strokes = _activeSsBytes != null
        ? _ssStrokes
        : (sess.pageAnnotations[c.currentPdfPage] ?? []);

    return Row(
      children: [
        // Main PDF / SS / Pen Area
        Expanded(
          child: Column(
            children: [
              if (sess.pdfBytes != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF131624) : Colors.white,
                    border: Border(bottom: BorderSide(color: borderColor)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf,
                          size: 16, color: Color(0xFF7C3AED)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${sess.pdfTitle} (${(sess.pdfBytes!.lengthInBytes / 1024).round()} KB)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        _drawMode
                            ? (_isHighlighter
                                ? 'Vurgulama Modu (Üstünü çizdiğiniz metin nota eklenir)'
                                : 'Kalem Modu (PDF sabit kalır)')
                            : 'Metin Seçme Modu',
                        style: TextStyle(
                          fontSize: 11,
                          color: _drawMode
                              ? const Color(0xFF6366F1)
                              : const Color(0xFF10B981),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => _pickPdfFile(c),
                        child: const Text('Değiştir',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                ),

              Expanded(
                child: LayoutBuilder(
                  builder: (ctx, box) {
                    final canvasSize = Size(box.maxWidth, box.maxHeight);
                    return Column(
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // 1. Persistent PDF layer (kept mounted so it never restarts!)
                              if (sess.pdfBytes != null &&
                                  _activeSsBytes == null)
                                buildEmbeddedPdfView(
                                  pdfBytes: sess.pdfBytes!,
                                  fileName: sess.pdfTitle ?? 'Ders.pdf',
                                  extractController: _pdfExtractCtrl,
                                  onTextExtracted: (txt, page) {
                                    c.addExtractedPdfNote(txt, page);
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'PDF S.$page metni notlara eklendi.'),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                )
                              else if (_activeSsBytes != null)
                                Container(
                                  color: Colors.black,
                                  child: Image.memory(
                                    _activeSsBytes!,
                                    fit: BoxFit.contain,
                                  ),
                                )
                              else
                                Container(
                                  margin: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF131624)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: strokes.isEmpty
                                      ? Center(
                                          child: IgnorePointer(
                                            child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.screenshot_monitor,
                                                    size: 38,
                                                    color: Colors.grey
                                                        .withValues(alpha: 0.45),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  const Text(
                                                    'Üstten PDF yükleyin, SS alın veya sağdaki kalemle doğrudan buraya yazın.',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                        color: Colors.grey,
                                                        fontSize: 12.5),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),

                              // 2. Transparent Pen/Highlighter Overlay (always visible; interactive only when _drawMode is true)
                              Positioned.fill(
                                child: IgnorePointer(
                                  ignoring: !_drawMode,
                                  child: Listener(
                                    behavior: HitTestBehavior.opaque,
                                    onPointerDown: (e) {
                                      final newStroke = InkStroke(
                                        points: [e.localPosition],
                                        color: _penColor,
                                        strokeWidth: _isHighlighter
                                            ? _penSize * 3.5
                                            : _penSize,
                                        isHighlighter: _isHighlighter,
                                      );
                                      setState(() {
                                        _activeStroke = newStroke;
                                        if (_activeSsBytes != null) {
                                          _ssStrokes.add(newStroke);
                                        } else {
                                          c.addInkStroke(newStroke);
                                        }
                                      });
                                    },
                                    onPointerMove: (e) {
                                      if (_activeStroke == null) return;
                                      setState(() {
                                        _activeStroke!.points
                                            .add(e.localPosition);
                                      });
                                    },
                                    onPointerUp: (_) {
                                      final finished = _activeStroke;
                                      _activeStroke = null;
                                      if (finished != null &&
                                          sess.pdfBytes != null &&
                                          _activeSsBytes == null) {
                                        _extractHighlightedParagraphIfNeeded(
                                            finished, canvasSize);
                                      }
                                    },
                                    child: CustomPaint(
                                      painter: _InkPainter(strokes: strokes),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // SS Save Bar when annotating a captured SS
                        if (_activeSsBytes != null)
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _ssNoteCtrl,
                                    decoration: InputDecoration(
                                      hintText:
                                          'Bu SS için not ekleyin (isteğe bağlı)...',
                                      isDense: true,
                                      filled: true,
                                      fillColor: isDark
                                          ? const Color(0xFF131624)
                                          : Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () => setState(() {
                                    _activeSsBytes = null;
                                    _decodedSsImage = null;
                                    _ssStrokes.clear();
                                  }),
                                  child: const Text('Vazgeç'),
                                ),
                                const SizedBox(width: 4),
                                FilledButton.icon(
                                  onPressed: () =>
                                      _saveAnnotatedSs(c, canvasSize),
                                  icon: const Icon(Icons.check, size: 16),
                                  label: const Text('Kaydet ve Devam Et'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF14B8A6),
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        // 2. Right-Side Vertical Pen Settings Bar (Sağda üstten aşağıya)
        _buildVerticalPenBar(
          c: c,
          strokes: strokes,
          isDark: isDark,
          borderColor: borderColor,
          onUndo: () {
            if (_activeSsBytes != null) {
              setState(() {
                if (_ssStrokes.isNotEmpty) _ssStrokes.removeLast();
              });
            } else {
              c.undoInkStroke();
            }
          },
          onClear: () {
            if (_activeSsBytes != null) {
              setState(() => _ssStrokes.clear());
            } else {
              c.clearPageInk();
            }
          },
        ),
      ],
    );
  }

  Widget _buildVerticalPenBar({
    required StudioController c,
    required List<InkStroke> strokes,
    required bool isDark,
    required Color borderColor,
    required VoidCallback onUndo,
    required VoidCallback onClear,
  }) {
    final bg = isDark ? const Color(0xFF111422) : Colors.white;
    return Container(
      width: 50,
      decoration: BoxDecoration(
        color: bg,
        border: Border(left: BorderSide(color: borderColor)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minHeight: 32, minWidth: 36),
              tooltip: 'Metin Seç / PDF Gezin',
              icon: Icon(
                Icons.near_me_outlined,
                size: 18,
                color: !_drawMode ? const Color(0xFF10B981) : Colors.grey,
              ),
              onPressed: () => setState(() => _drawMode = false),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minHeight: 32, minWidth: 36),
              tooltip: 'Kalem (Çiz)',
              icon: Icon(
                Icons.edit,
                size: 18,
                color: (_drawMode && !_isHighlighter)
                    ? const Color(0xFF6366F1)
                    : Colors.grey,
              ),
              onPressed: () => setState(() {
                _drawMode = true;
                _isHighlighter = false;
              }),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minHeight: 32, minWidth: 36),
              tooltip: 'Vurgulayıcı (Paragrafı Nota Aktar)',
              icon: Icon(
                Icons.border_color,
                size: 18,
                color: (_drawMode && _isHighlighter)
                    ? const Color(0xFFF59E0B)
                    : Colors.grey,
              ),
              onPressed: () => setState(() {
                _drawMode = true;
                _isHighlighter = true;
              }),
            ),
            const Divider(height: 8, indent: 8, endIndent: 8),
            for (final col in const [
              Color(0xFFEF4444),
              Color(0xFF3B82F6),
              Color(0xFF10B981),
              Color(0xFFF59E0B),
              Color(0xFFF8FAFC),
              Color(0xFF0F172A),
            ])
              GestureDetector(
                onTap: () => setState(() {
                  _penColor = col;
                  _drawMode = true;
                }),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 2.5),
                  width: 17,
                  height: 17,
                  decoration: BoxDecoration(
                    color: col,
                    shape: BoxShape.circle,
                    border: _penColor == col
                        ? Border.all(
                            color: const Color(0xFF6366F1), width: 2.5)
                        : Border.all(color: Colors.grey.withValues(alpha: 0.4)),
                  ),
                ),
              ),
            const Divider(height: 8, indent: 8, endIndent: 8),
            Text('${_penSize.toStringAsFixed(0)}px',
                style: const TextStyle(fontSize: 9.5, color: Colors.grey)),
            SizedBox(
              height: 62,
              child: RotatedBox(
                quarterTurns: 3,
                child: Slider(
                  value: _penSize,
                  min: 1.5,
                  max: 14.0,
                  divisions: 5,
                  onChanged: (v) => setState(() => _penSize = v),
                ),
              ),
            ),
            const Divider(height: 8, indent: 8, endIndent: 8),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minHeight: 30, minWidth: 36),
              tooltip: 'Geri Al',
              icon: const Icon(Icons.undo, size: 17),
              onPressed: strokes.isEmpty ? null : onUndo,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minHeight: 30, minWidth: 36),
              tooltip: 'Temizle',
              icon: const Icon(Icons.delete_outline, size: 17),
              onPressed: strokes.isEmpty ? null : onClear,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minHeight: 30, minWidth: 36),
              tooltip: 'El Yazısını Metne Çevir',
              icon: _converting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.text_fields,
                      size: 17, color: Color(0xFF6366F1)),
              onPressed:
                  _converting ? null : () => _convertFreehandToText(c),
            ),
          ],
        ),
      ),
    );
  }

  /// Floating Overlay Bar + "Hızlı Not" ("Kaydet ve Devam Et") flow
  Widget _buildCompactFloatingMode(
    StudioController c,
    StudySession sess,
    bool isDark,
    Color borderColor,
  ) {
    return Stack(
      children: [
        if (_activeSsBytes != null)
          Center(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 86, 16),
              constraints: const BoxConstraints(maxWidth: 500),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131624) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF2DD4BF), width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: borderColor)),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_ios_new, size: 16),
                          onPressed: () => setState(() {
                            _activeSsBytes = null;
                            _decodedSsImage = null;
                            _ssStrokes.clear();
                          }),
                        ),
                        const Text(
                          'Hızlı Not',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _buildCanvasWithRightPenBar(
                        c, sess, isDark, borderColor),
                  ),
                ],
              ),
            ),
          )
        else
          Center(
            child: Container(
              margin: const EdgeInsets.fromLTRB(20, 20, 92, 20),
              constraints: const BoxConstraints(maxWidth: 460),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131624) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.ondemand_video,
                      size: 42, color: Color(0xFF2DD4BF)),
                  const SizedBox(height: 12),
                  const Text(
                    'Yüzen Çubuk Aktif',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sağdaki Yüzen Çubuk’tan istediğiniz an ekran görüntüsü (SS) alıp üzerine kalemle not yazabilirsiniz.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Kaydedilen Notlar: ${sess.blocks.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2DD4BF),
                    ),
                  ),
                ],
              ),
            ),
          ),

        Positioned(
          right: 16,
          top: 0,
          bottom: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF111422),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: const Color(0xFF2A314A)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Ekran Görüntüsü Al (SS)',
                    icon: const Icon(Icons.screenshot_monitor,
                        color: Color(0xFF2DD4BF)),
                    onPressed: _captureOtherWindowSs,
                  ),
                  const SizedBox(height: 8),
                  IconButton(
                    tooltip: 'Görsel / SS Yükle',
                    icon: const Icon(Icons.edit_note, color: Colors.white),
                    onPressed: _pickScreenshotFile,
                  ),
                  const SizedBox(height: 8),
                  IconButton(
                    tooltip: 'PDF Olarak Derle',
                    icon: const Icon(Icons.picture_as_pdf_outlined,
                        color: Color(0xFFA78BFA)),
                    onPressed: () => _exportCompiledPdf(c, sess),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotesStream(
    StudioController c,
    StudySession sess,
    bool isDark,
    Color borderColor,
  ) {
    final cardColor = isDark ? const Color(0xFF15192B) : Colors.white;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Derlenecek Notlar & SS (${sess.blocks.length})',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => c.addSyncedNoteBlock(text: 'Yeni not...'),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Metin', style: TextStyle(fontSize: 12)),
              ),
              IconButton(
                tooltip: _notesAtBottom ? 'Sağa Al' : 'Alta Al',
                icon: Icon(
                  _notesAtBottom
                      ? Icons.view_sidebar_outlined
                      : Icons.vertical_align_bottom,
                  size: 17,
                ),
                onPressed: () =>
                    setState(() => _notesAtBottom = !_notesAtBottom),
              ),
              IconButton(
                tooltip: 'Notları Gizle',
                icon: const Icon(Icons.close, size: 17),
                onPressed: () => setState(() => _notesVisible = false),
              ),
            ],
          ),
        ),
        Expanded(
          child: sess.blocks.isEmpty
              ? const Center(
                  child: Text(
                    'Henüz eklenmiş SS veya not yok.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: sess.blocks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final b = sess.blocks[idx];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: b.imageBytes != null
                                      ? const Color(0xFF10B981)
                                      : (b.pdfPage != null
                                          ? const Color(0xFF7C3AED)
                                          : const Color(0xFF2563EB)),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  b.imageBytes != null
                                      ? 'SS + Kalem'
                                      : (b.pdfPage != null
                                          ? 'PDF S.${b.pdfPage}'
                                          : (b.timestampSec != null
                                              ? formatTimestamp(b.timestampSec!)
                                              : 'Not')),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Yazıyı Toparla',
                                icon: const Icon(Icons.auto_fix_high,
                                    size: 15, color: Colors.grey),
                                onPressed: () => c.polishBlockText(b.id),
                              ),
                              IconButton(
                                tooltip: 'Sil',
                                icon: const Icon(Icons.close,
                                    size: 15, color: Colors.grey),
                                onPressed: () => c.deleteBlock(b.id),
                              ),
                            ],
                          ),
                          if (b.imageBytes != null) ...[
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                b.imageBytes!,
                                fit: BoxFit.contain,
                                height: 160,
                                width: double.infinity,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          TextFormField(
                            key: ValueKey('blk-${b.id}-${b.text.hashCode}'),
                            initialValue: b.text,
                            onChanged: (v) => b.text = v,
                            maxLines: null,
                            style: const TextStyle(fontSize: 13),
                            decoration: const InputDecoration(
                              hintText: 'Not metni...',
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _InkPainter extends CustomPainter {
  final List<InkStroke> strokes;

  _InkPainter({required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.length < 2) continue;
      final paint = Paint()
        ..color = stroke.isHighlighter
            ? stroke.color.withValues(alpha: 0.35)
            : stroke.color
        ..strokeWidth = stroke.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (int i = 1; i < stroke.points.length; i++) {
        path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) => true;
}
