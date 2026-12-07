import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../models/studio_models.dart';
import '../state/studio_controller.dart';

class StudioScreen extends StatefulWidget {
  final StudioController controller;

  const StudioScreen({super.key, required this.controller});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  final GlobalKey _inkBoundaryKey = GlobalKey();

  Color _penColor = const Color(0xFF0F172A);
  bool _isHighlighter = false;
  bool _stylusOnly = false;
  bool _showMediaPane = false;
  bool _converting = false;
  InkStroke? _activeStroke;

  Future<void> _convertHandwriting(StudioController c) async {
    final sess = c.activeSession;
    if (sess == null) return;
    final strokes = sess.pageAnnotations[c.currentPdfPage] ?? [];
    if (strokes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Önce kağıt üzerine kalemle bir şeyler yazın.'),
        ),
      );
      return;
    }

    setState(() => _converting = true);
    String? pngBase64;
    try {
      final boundary = _inkBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          pngBase64 = base64Encode(byteData.buffer.asUint8List());
        }
      }
    } catch (_) {
      // Proceed with stroke metadata fallback if RepaintBoundary capture fails
    }

    final result = await c.convertInkToTypedText(pngBase64);
    if (!mounted) return;
    setState(() => _converting = false);

    if (result.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El yazınız klavye metnine dönüştürüldü.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final sess = c.activeSession;
    if (sess == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0B0F19) : const Color(0xFFF1F5F9);
    final barColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);
    final strokes = sess.pageAnnotations[c.currentPdfPage] ?? [];

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Single Minimal Top Bar
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 12),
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
                        fontSize: 15,
                      ),
                    ),
                  ),
                  FilterChip(
                    avatar: Icon(
                      _showMediaPane
                          ? Icons.visibility_off_outlined
                          : Icons.ondemand_video_outlined,
                      size: 16,
                    ),
                    label: const Text('Video / PDF',
                        style: TextStyle(fontSize: 12)),
                    selected: _showMediaPane,
                    onSelected: (v) => setState(() => _showMediaPane = v),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed:
                        _converting ? null : () => _convertHandwriting(c),
                    icon: _converting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.text_fields_rounded, size: 17),
                    label: Text(
                        _converting ? 'Çevriliyor...' : 'Yazıya Çevir'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'PDF Kaydet',
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                    onPressed: () {
                      final rec =
                          c.exportCurrentSession(ExportTemplate.academicMinimal);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'PDF Arşive Kaydedildi (${rec.shareCode})'),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Tema',
                    icon: Icon(
                      c.themeMode == ThemeMode.dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      size: 20,
                    ),
                    onPressed: c.toggleTheme,
                  ),
                ],
              ),
            ),

            // Optional Compact Video / PDF Reference Strip
            if (_showMediaPane) _buildCompactMediaDrawer(c, sess, isDark, borderColor),

            // Main Pen-First Paper Workspace
            Expanded(
              child: Stack(
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(16, 16, 16, 84),
                      constraints: const BoxConstraints(maxWidth: 880),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF111827) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Column(
                          children: [
                            // Converted Typed Text Section (if any)
                            if (sess.blocks.isNotEmpty)
                              Container(
                                constraints:
                                    const BoxConstraints(maxHeight: 220),
                                decoration: BoxDecoration(
                                  border: Border(
                                      bottom: BorderSide(color: borderColor)),
                                ),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  padding: const EdgeInsets.all(16),
                                  itemCount: sess.blocks.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (_, idx) {
                                    final b = sess.blocks[idx];
                                    return _buildTypedNoteRow(c, b);
                                  },
                                ),
                              ),

                            // Open Pen / Handwriting Paper Canvas
                            Expanded(
                              child: Listener(
                                onPointerDown: (e) {
                                  if (_stylusOnly &&
                                      e.kind != PointerDeviceKind.stylus &&
                                      e.kind !=
                                          PointerDeviceKind.invertedStylus) {
                                    return;
                                  }
                                  _activeStroke = InkStroke(
                                    points: [e.localPosition],
                                    color: _penColor,
                                    strokeWidth: _isHighlighter ? 16.0 : 2.8,
                                    isHighlighter: _isHighlighter,
                                  );
                                  c.addInkStroke(_activeStroke!);
                                },
                                onPointerMove: (e) {
                                  if (_activeStroke == null) return;
                                  setState(() {
                                    _activeStroke!.points.add(e.localPosition);
                                  });
                                },
                                onPointerUp: (_) => _activeStroke = null,
                                child: RepaintBoundary(
                                  key: _inkBoundaryKey,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: CustomPaint(
                                          painter: _NotebookPaperPainter(
                                            isDark: isDark,
                                          ),
                                        ),
                                      ),
                                      if (strokes.isEmpty)
                                        Center(
                                          child: IgnorePointer(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.draw_outlined,
                                                  size: 36,
                                                  color: Colors.grey
                                                      .withValues(alpha: 0.45),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  'Kalemle buraya yazın, ardından üstteki "Yazıya Çevir" ile metne dönüştürün',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.grey
                                                        .withValues(alpha: 0.7),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      Positioned.fill(
                                        child: CustomPaint(
                                          painter: _NotebookInkPainter(
                                            strokes: strokes,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Floating Minimal Pen Dock (Bottom Center)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 16,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: borderColor),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _dockTool(
                              icon: Icons.edit,
                              tooltip: 'Kalem',
                              active: !_isHighlighter,
                              onTap: () =>
                                  setState(() => _isHighlighter = false),
                            ),
                            _dockTool(
                              icon: Icons.border_color,
                              tooltip: 'Vurgulayıcı',
                              active: _isHighlighter,
                              onTap: () =>
                                  setState(() => _isHighlighter = true),
                            ),
                            const SizedBox(width: 6),
                            for (final col in [
                              isDark
                                  ? const Color(0xFFF8FAFC)
                                  : const Color(0xFF0F172A),
                              const Color(0xFF4F46E5),
                              const Color(0xFFDC2626),
                              const Color(0xFF059669),
                            ])
                              GestureDetector(
                                onTap: () => setState(() => _penColor = col),
                                child: Container(
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: col,
                                    shape: BoxShape.circle,
                                    border: _penColor == col
                                        ? Border.all(
                                            color: const Color(0xFF4F46E5),
                                            width: 2.5,
                                          )
                                        : Border.all(
                                            color: Colors.grey
                                                .withValues(alpha: 0.4),
                                          ),
                                  ),
                                ),
                              ),
                            const SizedBox(width: 6),
                            _dockTool(
                              icon: Icons.draw_outlined,
                              tooltip: 'Sadece Kalem (Avuç İçi Reddi)',
                              active: _stylusOnly,
                              onTap: () =>
                                  setState(() => _stylusOnly = !_stylusOnly),
                            ),
                            IconButton(
                              tooltip: 'Geri Al',
                              icon: const Icon(Icons.undo, size: 19),
                              onPressed:
                                  strokes.isEmpty ? null : c.undoInkStroke,
                            ),
                            IconButton(
                              tooltip: 'Sayfayı Temizle',
                              icon: const Icon(Icons.delete_outline, size: 19),
                              onPressed:
                                  strokes.isEmpty ? null : c.clearPageInk,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dockTool({
    required IconData icon,
    required String tooltip,
    required bool active,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(
        icon,
        size: 19,
        color: active ? const Color(0xFF4F46E5) : Colors.grey,
      ),
      style: IconButton.styleFrom(
        backgroundColor: active
            ? const Color(0xFF4F46E5).withValues(alpha: 0.12)
            : Colors.transparent,
      ),
    );
  }

  Widget _buildTypedNoteRow(StudioController c, NoteBlock block) {
    final text = block.type == NoteBlockType.qa
        ? 'S: ${block.question ?? ""}\nC: ${block.answer ?? ""}'
        : block.text;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (block.timestampSec != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 8),
            child: InkWell(
              onTap: () => c.seekVideo(block.timestampSec!),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  '[${formatTimestamp(block.timestampSec!)}]',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            ),
          )
        else if (block.pdfPage != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 8),
            child: InkWell(
              onTap: () => c.jumpToPdfPage(block.pdfPage!),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  '[S. ${block.pdfPage}]',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7C3AED),
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: TextFormField(
            key: ValueKey('typed-${block.id}-${block.text.hashCode}'),
            initialValue: text,
            onChanged: (v) => block.text = v,
            maxLines: null,
            style: TextStyle(
              fontSize: block.type == NoteBlockType.heading ? 15.5 : 13.5,
              fontWeight: block.type == NoteBlockType.heading
                  ? FontWeight.w700
                  : FontWeight.w400,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 2),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Yazıyı Düzenle / Toparla',
          icon: const Icon(Icons.auto_fix_high, size: 16, color: Colors.grey),
          onPressed: () => c.polishBlockText(block.id),
        ),
        IconButton(
          tooltip: 'Sil',
          icon: const Icon(Icons.close, size: 15, color: Colors.grey),
          onPressed: () => c.deleteBlock(block.id),
        ),
      ],
    );
  }

  Widget _buildCompactMediaDrawer(
    StudioController c,
    StudySession sess,
    bool isDark,
    Color borderColor,
  ) {
    final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            IconButton(
              icon: Icon(c.isPlaying ? Icons.pause : Icons.play_arrow),
              onPressed: c.togglePlayPause,
            ),
            Text(
              '${formatTimestamp(c.currentVideoTime)} / ${formatTimestamp(sess.videoDurationSec)}',
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: () => c.seekVideo(c.currentVideoTime - 5),
              child: const Text('-5s'),
            ),
            TextButton(
              onPressed: () => c.seekVideo(c.currentVideoTime + 5),
              child: const Text('+5s'),
            ),
            const VerticalDivider(width: 24),
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: c.currentPdfPage > 1
                  ? () => c.jumpToPdfPage(c.currentPdfPage - 1)
                  : null,
            ),
            Text(
              'PDF S. ${c.currentPdfPage}/${sess.totalPdfPages}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: c.currentPdfPage < sess.totalPdfPages
                  ? () => c.jumpToPdfPage(c.currentPdfPage + 1)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _NotebookPaperPainter extends CustomPainter {
  final bool isDark;

  _NotebookPaperPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = (isDark ? Colors.white : Colors.indigo).withValues(alpha: 0.06)
      ..strokeWidth = 1.0;

    const spacing = 32.0;
    for (double y = spacing; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NotebookPaperPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _NotebookInkPainter extends CustomPainter {
  final List<InkStroke> strokes;

  _NotebookInkPainter({required this.strokes});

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
  bool shouldRepaint(covariant _NotebookInkPainter oldDelegate) => true;
}
