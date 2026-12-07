import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../models/studio_models.dart';
import '../state/studio_controller.dart';

class StudioScreen extends StatefulWidget {
  final StudioController controller;

  const StudioScreen({super.key, required this.controller});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  Color _penColor = const Color(0xFFF8FAFC);
  bool _isHighlighter = false;
  bool _showPenPad = false;
  bool _converting = false;
  InkStroke? _activeStroke;

  /// Renders strokes onto a crisp white background with dark ink for high-accuracy OCR
  Future<Uint8List?> _renderStrokesToCrispPng(List<InkStroke> strokes) async {
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final s in strokes) {
      for (final p in s.points) {
        if (p.dx < minX) minX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy > maxY) maxY = p.dy;
      }
    }
    if (!minX.isFinite) return null;

    const pad = 24.0;
    final width = ((maxX - minX) + pad * 2).clamp(120.0, 1600.0);
    final height = ((maxY - minY) + pad * 2).clamp(80.0, 1200.0);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = Colors.white,
    );

    canvas.translate(-minX + pad, -minY + pad);
    for (final stroke in strokes) {
      if (stroke.points.length < 2) continue;
      final paint = Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = stroke.isHighlighter ? 10.0 : 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (int i = 1; i < stroke.points.length; i++) {
        path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.ceil(), height.ceil());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<void> _convertHandwriting(StudioController c) async {
    final sess = c.activeSession;
    if (sess == null) return;
    final strokes = sess.pageAnnotations[c.currentPdfPage] ?? [];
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
      setState(() => _showPenPad = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El yazınız metne dönüştürüldü.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    // Never hallucinate: show the user's actual handwriting image + editable text box
    final confirmCtrl = TextEditingController(text: result.text);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('El Yazısını Onayla / Düzenle'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pngBytes != null)
                Container(
                  constraints: const BoxConstraints(maxHeight: 140),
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
              const SizedBox(height: 12),
              TextField(
                controller: confirmCtrl,
                autofocus: true,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Dönüştürülecek Metin',
                  hintText: 'El yazınızın karşılığını yazın veya düzenleyin...',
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
              if (confirmCtrl.text.trim().isNotEmpty) {
                c.addConvertedNoteText(confirmCtrl.text);
                setState(() => _showPenPad = false);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Notlara Ekle'),
          ),
        ],
      ),
    );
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
            // Top Studio Header (Matching Mockup)
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: barColor,
                border: Border(bottom: BorderSide(color: borderColor)),
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: c.closeSession,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                              ),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: const Icon(Icons.layers_rounded,
                                color: Colors.white, size: 15),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'SyncNote Studio',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Center(
                      child: Text(
                        sess.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openAiDialog(context, c),
                    icon: const Icon(Icons.auto_awesome,
                        size: 15, color: Color(0xFFA78BFA)),
                    label: Text(isWide ? 'AI Sentez' : 'AI'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.white : Colors.black87,
                      side: const BorderSide(color: Color(0xFF4F46E5)),
                      backgroundColor:
                          const Color(0xFF4F46E5).withValues(alpha: 0.12),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Tema Değiştir',
                    icon: Icon(
                      isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      size: 18,
                    ),
                    onPressed: c.toggleTheme,
                  ),
                  const SizedBox(width: 4),
                  FilledButton.icon(
                    onPressed: () {
                      final rec =
                          c.exportCurrentSession(ExportTemplate.academicMinimal);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'PDF Derlendi · Paylaşım Kodu: ${rec.shareCode}'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                    label: Text(isWide ? 'PDF Olarak Derle' : 'PDF'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            // Split Workspace (Left: Stacked Video + PDF, Right: Structured Notes + Pen)
            Expanded(
              child: isWide
                  ? Row(
                      children: [
                        if (c.layoutMode != StudioLayoutMode.pdfNote ||
                            c.layoutMode == StudioLayoutMode.triple)
                          Expanded(
                            flex: 43,
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border(
                                    right: BorderSide(color: borderColor)),
                              ),
                              child: Column(
                                children: [
                                  if (c.layoutMode != StudioLayoutMode.pdfNote)
                                    Expanded(
                                      flex: 46,
                                      child: _buildVideoCard(c, sess),
                                    ),
                                  if (c.layoutMode != StudioLayoutMode.videoNote)
                                    Expanded(
                                      flex: 54,
                                      child: _buildPdfCard(c, sess, borderColor),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        Expanded(
                          flex: 57,
                          child: _buildRightNotesColumn(
                              c, sess, isDark, borderColor),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        SizedBox(
                          height: 240,
                          child: c.activeMediaTab == ActiveMediaTab.video
                              ? _buildVideoCard(c, sess)
                              : _buildPdfCard(c, sess, borderColor),
                        ),
                        Expanded(
                          child: _buildRightNotesColumn(
                              c, sess, isDark, borderColor),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoCard(StudioController c, StudySession sess) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF23283D)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Whiteboard / Lecture Stage
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                    ),
                  ),
                  child: CustomPaint(
                    painter: _BstDiagramPainter(darkBg: true),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 34),
                        child: Text(
                          c.isPlaying
                              ? 'Ders Oynatılıyor (${c.playbackRate}x)'
                              : 'Hafta 4: İkili Arama Ağaçları',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Floating Glass Action Pill (Add Note | Capture | Highlight)
                Positioned(
                  bottom: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _videoPillBtn(
                          icon: Icons.access_time,
                          label: 'Not Ekle',
                          onTap: () => c.addSyncedNoteBlock(
                            text: 'Yeni zaman damgalı not...',
                            forceVideo: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _videoPillBtn(
                          icon: Icons.content_cut,
                          label: 'Kırp',
                          onTap: () => c.addSnippetBlock(
                            kind: 'video',
                            title: 'Video Kare Kırpması',
                            caption:
                                '${formatTimestamp(c.currentVideoTime)} anından alınan tahta görüntüsü.',
                          ),
                        ),
                        const SizedBox(width: 8),
                        _videoPillBtn(
                          icon: Icons.edit_outlined,
                          label: 'Kalem',
                          onTap: () => setState(() => _showPenPad = true),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Sleek Scrubber Bar
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            color: const Color(0xFF0B0E17),
            child: Row(
              children: [
                InkWell(
                  onTap: c.togglePlayPause,
                  child: Icon(
                    c.isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 5),
                    ),
                    child: Slider(
                      value: c.currentVideoTime.clamp(0, sess.videoDurationSec),
                      max: sess.videoDurationSec,
                      activeColor: Colors.white,
                      inactiveColor: Colors.white24,
                      onChanged: c.seekVideo,
                    ),
                  ),
                ),
                Text(
                  formatTimestamp(c.currentVideoTime),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _videoPillBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          children: [
            Icon(icon, size: 13, color: Colors.white70),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfCard(
    StudioController c,
    StudySession sess,
    Color borderColor,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // PDF Page Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                const Text(
                  'Introduction to Data Structures',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: c.currentPdfPage > 1
                      ? () => c.jumpToPdfPage(c.currentPdfPage - 1)
                      : null,
                  child: const Icon(Icons.chevron_left,
                      size: 17, color: Colors.black54),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '${c.currentPdfPage}',
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                InkWell(
                  onTap: c.currentPdfPage < sess.totalPdfPages
                      ? () => c.jumpToPdfPage(c.currentPdfPage + 1)
                      : null,
                  child: const Icon(Icons.chevron_right,
                      size: 17, color: Colors.black54),
                ),
              ],
            ),
          ),

          // Crisp White PDF Content + Tree Diagram with Purple Crop Frame
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'İkili Arama Ağaçları (BST), her düğümün en fazla iki çocuğa sahip olduğu dinamik bir arama yapısıdır. Sol alt ağaç kökten küçük, sağ alt ağaç ise kökten büyük anahtarları saklar.',
                    style: TextStyle(
                      color: Color(0xFF334155),
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => c.addSnippetBlock(
                        kind: 'pdf',
                        title: 'BST Diyagramı (S. ${c.currentPdfPage})',
                        caption:
                            'Sayfa ${c.currentPdfPage} üzerinden kırpılan ağaç diyagramı.',
                      ),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFF8B5CF6),
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          color: const Color(0xFFFAF5FF),
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _BstDiagramPainter(darkBg: false),
                              ),
                            ),
                            Positioned(
                              right: 8,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7C3AED),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'Kırp & Gönder',
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 9.5),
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
        ],
      ),
    );
  }

  Widget _buildRightNotesColumn(
    StudioController c,
    StudySession sess,
    bool isDark,
    Color borderColor,
  ) {
    final cardColor = isDark ? const Color(0xFF15192B) : Colors.white;
    final strokes = sess.pageAnnotations[c.currentPdfPage] ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-Toolbar: [Video] [PDF] [Split] + Kalem Yazı Modu Toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
          child: Row(
            children: [
              _modeChip(
                icon: Icons.ondemand_video,
                label: 'Video',
                selected: c.layoutMode == StudioLayoutMode.videoNote,
                onTap: () => c.setLayoutMode(StudioLayoutMode.videoNote),
              ),
              const SizedBox(width: 8),
              _modeChip(
                icon: Icons.description_outlined,
                label: 'PDF',
                selected: c.layoutMode == StudioLayoutMode.pdfNote,
                onTap: () => c.setLayoutMode(StudioLayoutMode.pdfNote),
              ),
              const SizedBox(width: 8),
              _modeChip(
                icon: Icons.vertical_split_outlined,
                label: 'Split',
                selected: c.layoutMode == StudioLayoutMode.triple,
                onTap: () => c.setLayoutMode(StudioLayoutMode.triple),
              ),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: () => setState(() => _showPenPad = !_showPenPad),
                icon: Icon(
                  _showPenPad ? Icons.keyboard_hide : Icons.draw_outlined,
                  size: 16,
                ),
                label: Text(
                  _showPenPad ? 'Kalemi Gizle' : 'Kalemle Yaz',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),

        // Large Session Title
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Text(
            sess.title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ),

        // Timeline-style Note Cards Stream
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            itemCount: sess.blocks.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, idx) {
              final block = sess.blocks[idx];
              return _buildMockupNoteCard(c, block, cardColor, borderColor, isDark);
            },
          ),
        ),

        // Collapsible Pen / Handwriting-to-Text Pad (Bottom of Notes)
        if (_showPenPad)
          Container(
            height: 200,
            margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111422) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF4F46E5)),
            ),
            child: Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.draw, size: 16, color: Color(0xFF6366F1)),
                      const SizedBox(width: 6),
                      const Text(
                        'Kalem Alanı',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 10),
                      for (final col in [
                        isDark ? Colors.white : Colors.black,
                        const Color(0xFF6366F1),
                        const Color(0xFFEF4444),
                      ])
                        GestureDetector(
                          onTap: () => setState(() => _penColor = col),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: col,
                              shape: BoxShape.circle,
                              border: _penColor == col
                                  ? Border.all(
                                      color: const Color(0xFF8B5CF6), width: 2)
                                  : null,
                            ),
                          ),
                        ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Vurgulayıcı',
                        icon: Icon(
                          Icons.border_color,
                          size: 17,
                          color: _isHighlighter
                              ? const Color(0xFFF59E0B)
                              : Colors.grey,
                        ),
                        onPressed: () =>
                            setState(() => _isHighlighter = !_isHighlighter),
                      ),
                      IconButton(
                        icon: const Icon(Icons.undo, size: 17),
                        onPressed: strokes.isEmpty ? null : c.undoInkStroke,
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 17),
                        onPressed: strokes.isEmpty ? null : c.clearPageInk,
                      ),
                      FilledButton(
                        onPressed:
                            _converting ? null : () => _convertHandwriting(c),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF4F46E5),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                        ),
                        child: Text(
                          _converting ? 'Çevriliyor...' : 'Yazıya Çevir',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: Listener(
                    onPointerDown: (e) {
                      _activeStroke = InkStroke(
                        points: [e.localPosition],
                        color: _penColor,
                        strokeWidth: _isHighlighter ? 14.0 : 2.6,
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
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _NotebookInkPainter(strokes: strokes),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _modeChip({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF23283D)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? const Color(0xFF3E4566)
                : Colors.grey.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                size: 14,
                color: selected ? Colors.white : Colors.grey),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMockupNoteCard(
    StudioController c,
    NoteBlock block,
    Color cardColor,
    Color borderColor,
    bool isDark,
  ) {
    final isPdf = block.pdfPage != null;
    final badgeText = block.timestampSec != null
        ? formatTimestamp(block.timestampSec!)
        : (block.pdfPage != null ? 'S. ${block.pdfPage}' : 'NOT');
    final badgeColor =
        isPdf ? const Color(0xFF7C3AED) : const Color(0xFF2563EB);

    final isHighlight = block.type == NoteBlockType.summary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left-aligned Blue 14:22 or Purple S. 14 Pill Badge
        Padding(
          padding: const EdgeInsets.only(top: 4, right: 12),
          child: InkWell(
            onTap: () {
              if (block.timestampSec != null) {
                c.seekVideo(block.timestampSec!);
              } else if (block.pdfPage != null) {
                c.jumpToPdfPage(block.pdfPage!);
              }
            },
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                badgeText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),

        // Right Card Content
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isHighlight
                  ? const Color(0xFF7C3AED).withValues(alpha: 0.12)
                  : cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isHighlight
                    ? const Color(0xFF7C3AED).withValues(alpha: 0.5)
                    : borderColor,
              ),
            ),
            child: block.type == NoteBlockType.snippet
                ? Row(
                    children: [
                      Container(
                        width: 120,
                        height: 82,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: CustomPaint(
                          painter: _BstDiagramPainter(darkBg: false),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          block.text,
                          style: const TextStyle(fontSize: 12.5, height: 1.4),
                        ),
                      ),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('card-${block.id}-${block.text.hashCode}'),
                          initialValue: block.text,
                          onChanged: (v) => block.text = v,
                          maxLines: null,
                          style: const TextStyle(fontSize: 13, height: 1.45),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Yazıyı Düzenle',
                        icon: const Icon(Icons.auto_fix_high,
                            size: 15, color: Colors.grey),
                        onPressed: () => c.polishBlockText(block.id),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _openAiDialog(
      BuildContext context, StudioController c) async {
    final res = await c.runAiSynthesis('');
    if (!context.mounted) return;
    c.applyAiResult(res);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('AI Sentez özeti notlarınıza eklendi.')),
    );
  }
}

class _BstDiagramPainter extends CustomPainter {
  final bool darkBg;

  _BstDiagramPainter({required this.darkBg});

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = darkBg ? Colors.white38 : const Color(0xFF64748B)
      ..strokeWidth = 1.6;
    final nodeFill = Paint()
      ..color = darkBg ? const Color(0xFF3B82F6) : const Color(0xFFDBEAFE);
    final nodeBorder = Paint()
      ..color = darkBg ? Colors.white70 : const Color(0xFF2563EB)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final cx = size.width * 0.5;
    final r = (size.height * 0.1).clamp(7.0, 14.0);

    final root = Offset(cx, size.height * 0.25);
    final left = Offset(cx - size.width * 0.2, size.height * 0.55);
    final right = Offset(cx + size.width * 0.2, size.height * 0.55);
    final ll = Offset(cx - size.width * 0.3, size.height * 0.82);
    final lr = Offset(cx - size.width * 0.1, size.height * 0.82);
    final rr = Offset(cx + size.width * 0.3, size.height * 0.82);

    canvas.drawLine(root, left, linePaint);
    canvas.drawLine(root, right, linePaint);
    canvas.drawLine(left, ll, linePaint);
    canvas.drawLine(left, lr, linePaint);
    canvas.drawLine(right, rr, linePaint);

    for (final pt in [root, left, right, ll, lr, rr]) {
      canvas.drawCircle(pt, r, nodeFill);
      canvas.drawCircle(pt, r, nodeBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _BstDiagramPainter oldDelegate) =>
      oldDelegate.darkBg != darkBg;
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
