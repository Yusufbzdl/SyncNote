import 'package:flutter/gestures.dart';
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
  final TextEditingController _quickNoteCtrl = TextEditingController();
  Color _penColor = const Color(0xFF4F46E5);
  bool _isHighlighter = false;
  bool _drawMode = true;
  bool _stylusOnly = false;
  InkStroke? _activeStroke;

  @override
  void dispose() {
    _quickNoteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final sess = c.activeSession;
    if (sess == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.of(context).size.width >= 920;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeaderBar(context, c, sess, isWide, isDark),
            Expanded(
              child: isWide
                  ? _buildWideWorkspace(context, c, sess, isDark)
                  : _buildCompactWorkspace(context, c, sess, isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderBar(
    BuildContext context,
    StudioController c,
    StudySession sess,
    bool isWide,
    bool isDark,
  ) {
    final course = c.courseFor(sess.courseId);
    final panelColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: panelColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: c.closeSession,
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('Panel'),
          ),
          const VerticalDivider(width: 16, indent: 12, endIndent: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: course.color,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              course.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              sess.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
          if (isWide) ...[
            SegmentedButton<StudioLayoutMode>(
              showSelectedIcon: false,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStateProperty.all(
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              segments: const [
                ButtonSegment(
                  value: StudioLayoutMode.videoNote,
                  label: Text('Video + Not'),
                ),
                ButtonSegment(
                  value: StudioLayoutMode.pdfNote,
                  label: Text('PDF + Not'),
                ),
                ButtonSegment(
                  value: StudioLayoutMode.triple,
                  label: Text('3\'lü Stüdyo'),
                ),
              ],
              selected: {c.layoutMode},
              onSelectionChanged: (s) => c.setLayoutMode(s.first),
            ),
            const SizedBox(width: 10),
          ],
          OutlinedButton.icon(
            onPressed: () => _openAiDialog(context, c),
            icon: const Icon(Icons.auto_awesome,
                size: 16, color: Color(0xFFF59E0B)),
            label: Text(isWide ? 'AI Sentez' : 'AI'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => _openExportDialog(context, c, sess),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
            label: Text(isWide ? 'PDF Derle' : 'PDF'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Tema',
            icon: Icon(
              c.themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              size: 19,
            ),
            onPressed: c.toggleTheme,
          ),
        ],
      ),
    );
  }

  Widget _buildWideWorkspace(
    BuildContext context,
    StudioController c,
    StudySession sess,
    bool isDark,
  ) {
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    if (c.layoutMode == StudioLayoutMode.triple) {
      return Row(
        children: [
          Expanded(
            flex: 32,
            child: Container(
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: borderColor)),
              ),
              child: _buildVideoPanel(context, c, sess),
            ),
          ),
          Expanded(
            flex: 33,
            child: Container(
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: borderColor)),
              ),
              child: _buildPdfPanel(context, c, sess, isDark),
            ),
          ),
          Expanded(
            flex: 35,
            child: _buildEditorPanel(context, c, sess, isDark),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: borderColor)),
            ),
            child: Column(
              children: [
                _buildMediaTabs(c, sess, isDark),
                Expanded(
                  child: c.activeMediaTab == ActiveMediaTab.video
                      ? _buildVideoPanel(context, c, sess)
                      : _buildPdfPanel(context, c, sess, isDark),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: _buildEditorPanel(context, c, sess, isDark),
        ),
      ],
    );
  }

  Widget _buildCompactWorkspace(
    BuildContext context,
    StudioController c,
    StudySession sess,
    bool isDark,
  ) {
    return Column(
      children: [
        _buildMediaTabs(c, sess, isDark),
        SizedBox(
          height: 300,
          child: c.activeMediaTab == ActiveMediaTab.video
              ? _buildVideoPanel(context, c, sess)
              : _buildPdfPanel(context, c, sess, isDark),
        ),
        Expanded(child: _buildEditorPanel(context, c, sess, isDark)),
      ],
    );
  }

  Widget _buildMediaTabs(
      StudioController c, StudySession sess, bool isDark) {
    final panelColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: panelColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          _tabBtn(
            icon: Icons.ondemand_video,
            label: sess.videoTitle ?? 'Ders Videosu',
            active: c.activeMediaTab == ActiveMediaTab.video,
            activeColor: const Color(0xFF2563EB),
            onTap: () => c.setActiveMediaTab(ActiveMediaTab.video),
          ),
          const SizedBox(width: 12),
          _tabBtn(
            icon: Icons.picture_as_pdf_outlined,
            label: sess.pdfTitle ?? 'Ders Slaytı.pdf',
            active: c.activeMediaTab == ActiveMediaTab.pdf,
            activeColor: const Color(0xFF7C3AED),
            onTap: () => c.setActiveMediaTab(ActiveMediaTab.pdf),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn({
    required IconData icon,
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? activeColor : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: active ? activeColor : Colors.grey),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? activeColor : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoPanel(
      BuildContext context, StudioController c, StudySession sess) {
    return Container(
      color: const Color(0xFF020617),
      child: Column(
        children: [
          // Simulated Interactive Lecture Stage
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  margin: const EdgeInsets.all(14),
                  padding: const EdgeInsets.all(18),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.blueAccent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '${sess.videoTitle ?? "Ders Videosu"} · ${formatTimestamp(c.currentVideoTime)}',
                              style: const TextStyle(
                                  color: Colors.lightBlueAccent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            sess.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            c.isPlaying
                                ? 'Video oynatılıyor (${c.playbackRate}x) — Aldığınız her not otomatik olarak ${formatTimestamp(c.currentVideoTime)} saniyesine kilitlenir.'
                                : 'Oynatmak için Play tuşuna basın veya notlarınızdaki mavi zaman rozetlerine tıklayın.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton.filled(
                  onPressed: c.togglePlayPause,
                  iconSize: 34,
                  style: IconButton.styleFrom(
                    backgroundColor:
                        const Color(0xFF4F46E5).withValues(alpha: 0.85),
                    foregroundColor: Colors.white,
                  ),
                  icon: Icon(c.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
              ],
            ),
          ),
          // Action Bar above controls
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              border: Border(top: BorderSide(color: Colors.white10)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilledButton.icon(
                    onPressed: () => c.addSyncedNoteBlock(
                      text: 'Video notu...',
                      forceVideo: true,
                    ),
                    icon: const Icon(Icons.add_alarm, size: 15),
                    label: Text(
                        '+ Zaman Damgalı Not (${formatTimestamp(c.currentVideoTime)})'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => c.addSnippetBlock(
                      kind: 'video',
                      title:
                          'Video Karesi (${formatTimestamp(c.currentVideoTime)})',
                      caption: 'Tahta / formül görüntüsü',
                    ),
                    icon: const Icon(Icons.crop, size: 15),
                    label: const Text('Kareyi Kırp & Ekle'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Player Controls
          Container(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            color: const Color(0xFF0F172A),
            child: Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                  ),
                  child: Slider(
                    value: c.currentVideoTime.clamp(0, sess.videoDurationSec),
                    max: sess.videoDurationSec,
                    activeColor: const Color(0xFF4F46E5),
                    inactiveColor: Colors.white24,
                    onChanged: c.seekVideo,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        c.isPlaying ? Icons.pause : Icons.play_arrow,
                        color: Colors.white,
                      ),
                      onPressed: c.togglePlayPause,
                    ),
                    TextButton(
                      onPressed: () => c.seekVideo(c.currentVideoTime - 5),
                      child: const Text('-5s',
                          style: TextStyle(color: Colors.white70)),
                    ),
                    TextButton(
                      onPressed: () => c.seekVideo(c.currentVideoTime + 5),
                      child: const Text('+5s',
                          style: TextStyle(color: Colors.white70)),
                    ),
                    Text(
                      '${formatTimestamp(c.currentVideoTime)} / ${formatTimestamp(sess.videoDurationSec)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const Spacer(),
                    for (final r in [1.0, 1.25, 1.5, 2.0])
                      InkWell(
                        onTap: () => c.setPlaybackRate(r),
                        child: Container(
                          margin: const EdgeInsets.only(left: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.playbackRate == r
                                ? const Color(0xFF4F46E5)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${r}x',
                            style: TextStyle(
                              fontSize: 11,
                              color: c.playbackRate == r
                                  ? Colors.white
                                  : Colors.white54,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfPanel(
    BuildContext context,
    StudioController c,
    StudySession sess,
    bool isDark,
  ) {
    final panelColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);
    final pageStrokes = sess.pageAnnotations[c.currentPdfPage] ?? [];

    return Column(
      children: [
        // PDF & Apple Pencil Toolbar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: panelColor,
            border: Border(bottom: BorderSide(color: borderColor)),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 19),
                onPressed: c.currentPdfPage > 1
                    ? () => c.jumpToPdfPage(c.currentPdfPage - 1)
                    : null,
              ),
              Text(
                'S. ${c.currentPdfPage} / ${sess.totalPdfPages}',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 19),
                onPressed: c.currentPdfPage < sess.totalPdfPages
                    ? () => c.jumpToPdfPage(c.currentPdfPage + 1)
                    : null,
              ),
              const SizedBox(width: 4),
              FilterChip(
                label: Text(_drawMode ? 'Kalem Açık' : 'Kalem Kapalı',
                    style: const TextStyle(fontSize: 11)),
                selected: _drawMode,
                onSelected: (v) => setState(() => _drawMode = v),
              ),
              FilterChip(
                label: const Text('Vurgula', style: TextStyle(fontSize: 11)),
                selected: _isHighlighter,
                onSelected: (v) => setState(() => _isHighlighter = v),
              ),
              FilterChip(
                label: const Text('Sadece Stylus',
                    style: TextStyle(fontSize: 11)),
                selected: _stylusOnly,
                onSelected: (v) => setState(() => _stylusOnly = v),
              ),
              for (final col in const [
                Color(0xFF4F46E5),
                Color(0xFFEF4444),
                Color(0xFF10B981),
                Color(0xFFF59E0B),
              ])
                GestureDetector(
                  onTap: () => setState(() => _penColor = col),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: col,
                      shape: BoxShape.circle,
                      border: _penColor == col
                          ? Border.all(
                              color: isDark ? Colors.white : Colors.black,
                              width: 2)
                          : null,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Çizimi Geri Al',
                icon: const Icon(Icons.undo, size: 18),
                onPressed: pageStrokes.isEmpty ? null : c.undoInkStroke,
              ),
              IconButton(
                tooltip: 'Sayfayı Temizle',
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: pageStrokes.isEmpty ? null : c.clearPageInk,
              ),
              FilledButton.icon(
                onPressed: () => c.addSnippetBlock(
                  kind: 'pdf',
                  title: 'PDF Alan Kırpması (S. ${c.currentPdfPage})',
                  caption: '${sess.pdfTitle} — Sayfa ${c.currentPdfPage}',
                ),
                icon: const Icon(Icons.crop, size: 14),
                label: const Text('Alan Seç & Gönder'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),
        // PDF Slide Page + Ink Drawing Overlay
        Expanded(
          child: Listener(
            onPointerDown: (e) {
              if (!_drawMode) return;
              if (_stylusOnly &&
                  e.kind != PointerDeviceKind.stylus &&
                  e.kind != PointerDeviceKind.invertedStylus) {
                return;
              }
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
            child: Stack(
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.all(20),
                    padding: const EdgeInsets.all(26),
                    constraints: const BoxConstraints(maxWidth: 560),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              sess.pdfTitle ?? 'Ders_Slayti.pdf',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3E8FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Sayfa ${c.currentPdfPage}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF7E22CE),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Text(
                          '${sess.title} — Slayt ${c.currentPdfPage}',
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          '• Temel tanımlar, zaman/uzay karmaşıklığı ve algoritmik denge koşulları.\n'
                          '• Kalem veya Vurgulayıcı moduyla bu slayt üzerinde doğrudan çizim yapabilirsiniz.\n'
                          '• "Alan Seç & Gönder" ile bu sayfayı editöre [S. X] rozetiyle ekleyebilirsiniz.',
                          style: TextStyle(
                            color: Color(0xFF334155),
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _StudioInkPainter(strokes: pageStrokes),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditorPanel(
    BuildContext context,
    StudioController c,
    StudySession sess,
    bool isDark,
  ) {
    final panelColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    return Container(
      color: panelColor,
      child: Column(
        children: [
          // Editor Quick Actions Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => c.addHeadingBlock('Yeni Konu Başlığı'),
                  icon: const Icon(Icons.title, size: 15),
                  label: const Text('Başlık'),
                ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: () => c.addSyncedNoteBlock(
                      text: 'Yeni ders notu...', forceVideo: true),
                  icon: const Icon(Icons.schedule,
                      size: 15, color: Color(0xFF2563EB)),
                  label: Text(formatTimestamp(c.currentVideoTime)),
                ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: () => c.addSyncedNoteBlock(
                      text: 'Slayt açıklaması...', forcePdf: true),
                  icon: const Icon(Icons.bookmark_add_outlined,
                      size: 15, color: Color(0xFF7C3AED)),
                  label: Text('S. ${c.currentPdfPage}'),
                ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: () => c.addQaBlock(
                    question: 'Çalışma sorusu...',
                    answer: 'Cevap...',
                  ),
                  icon: const Icon(Icons.help_outline,
                      size: 15, color: Color(0xFFF59E0B)),
                  label: const Text('/soru'),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: borderColor.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    c.syncLabel,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          // Smart Note Composer (Auto-Timestamp / Auto-Page)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quickNoteCtrl,
                    onSubmitted: (val) {
                      if (val.trim().isEmpty) return;
                      if (val.trim() == '/soru') {
                        c.addQaBlock(question: '', answer: '');
                      } else {
                        c.addSyncedNoteBlock(text: val.trim());
                      }
                      _quickNoteCtrl.clear();
                    },
                    decoration: InputDecoration(
                      hintText:
                          'Not yazıp Enter’a basın (aktif medyaya otomatik rozet eklenir, /soru ile soru kartı açılır)...',
                      isDense: true,
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF0B0F19)
                          : const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: borderColor),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final val = _quickNoteCtrl.text.trim();
                    if (val.isEmpty) return;
                    if (val == '/soru') {
                      c.addQaBlock(question: '', answer: '');
                    } else {
                      c.addSyncedNoteBlock(text: val);
                    }
                    _quickNoteCtrl.clear();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Ekle'),
                ),
              ],
            ),
          ),
          // Block List
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: sess.blocks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final block = sess.blocks[idx];
                return _buildNoteBlockWidget(c, block, isDark, borderColor);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteBlockWidget(
    StudioController c,
    NoteBlock block,
    bool isDark,
    Color borderColor,
  ) {
    if (block.type == NoteBlockType.heading) {
      return Row(
        children: [
          Expanded(
            child: TextFormField(
              key: ValueKey('h-${block.id}'),
              initialValue: block.text,
              onChanged: (v) => block.text = v,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16, color: Colors.grey),
            onPressed: () => c.deleteBlock(block.id),
          ),
        ],
      );
    }

    if (block.type == NoteBlockType.summary) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: const Border(
            left: BorderSide(color: Color(0xFF4F46E5), width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome,
                    size: 15, color: Color(0xFF4F46E5)),
                const SizedBox(width: 6),
                const Text(
                  'AI GENEL ÖZET',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4F46E5),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, size: 15),
                  onPressed: () => c.deleteBlock(block.id),
                ),
              ],
            ),
            Text(block.text, style: const TextStyle(fontSize: 13)),
          ],
        ),
      );
    }

    if (block.type == NoteBlockType.snippet) {
      final isVideo = block.snippetKind == 'video';
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InkWell(
                  onTap: () {
                    if (isVideo && block.timestampSec != null) {
                      c.seekVideo(block.timestampSec!);
                    } else if (!isVideo && block.pdfPage != null) {
                      c.jumpToPdfPage(block.pdfPage!);
                    }
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (isVideo
                              ? const Color(0xFF2563EB)
                              : const Color(0xFF7C3AED))
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      block.snippetTitle ?? 'Görsel Kırpması',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isVideo
                            ? const Color(0xFF2563EB)
                            : const Color(0xFF7C3AED),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () => c.deleteBlock(block.id),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 92,
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0B0F19)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(isVideo ? Icons.photo_camera : Icons.crop,
                      color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(
                    block.snippetTitle ?? 'Kırpılan Kare',
                    style: const TextStyle(color: Colors.grey, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: ValueKey('cap-${block.id}'),
              initialValue: block.text,
              onChanged: (v) => block.text = v,
              style: const TextStyle(fontSize: 12.5),
              decoration: const InputDecoration(
                hintText: 'Görsel açıklaması ekleyin...',
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ],
        ),
      );
    }

    if (block.type == NoteBlockType.qa) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.help_outline,
                    size: 16, color: Color(0xFFD97706)),
                const SizedBox(width: 6),
                const Text(
                  'Çalışma Sorusu (Soru & Cevap)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD97706),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, size: 15),
                  onPressed: () => c.deleteBlock(block.id),
                ),
              ],
            ),
            TextFormField(
              key: ValueKey('q-${block.id}'),
              initialValue: block.question ?? '',
              onChanged: (v) => block.question = v,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                hintText: 'Soru...',
                border: InputBorder.none,
                isDense: true,
              ),
            ),
            TextFormField(
              key: ValueKey('a-${block.id}'),
              initialValue: block.answer ?? '',
              onChanged: (v) => block.answer = v,
              maxLines: null,
              style: const TextStyle(fontSize: 12.5),
              decoration: const InputDecoration(
                hintText: 'Cevap...',
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ],
        ),
      );
    }

    // Standard timestamped / page-referenced note row
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (block.timestampSec != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 8),
            child: InkWell(
              onTap: () => c.seekVideo(block.timestampSec!),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '[${formatTimestamp(block.timestampSec!)}]',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            ),
          )
        else if (block.pdfPage != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 8),
            child: InkWell(
              onTap: () => c.jumpToPdfPage(block.pdfPage!),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '[S. ${block.pdfPage}]',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7C3AED),
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: TextFormField(
            key: ValueKey('n-${block.id}'),
            initialValue: block.text,
            onChanged: (v) => block.text = v,
            maxLines: null,
            style: const TextStyle(fontSize: 13.5, height: 1.45),
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close, size: 15, color: Colors.grey),
          onPressed: () => c.deleteBlock(block.id),
        ),
      ],
    );
  }

  Future<void> _openAiDialog(
      BuildContext context, StudioController c) async {
    final transcriptCtrl = TextEditingController(
      text:
          '[02:15] Sol alt ağaç her zaman kökten küçük değerleri içerir.\n[12:45] AVL ağaçlarında denge faktörü {-1, 0, +1} aralığında tutulur.',
    );
    Map<String, dynamic>? result;
    bool loading = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: Color(0xFFF59E0B)),
              SizedBox(width: 8),
              Text('AI Ders Asistanı'),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: transcriptCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Video Transkripti',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: loading
                        ? null
                        : () async {
                            setDlgState(() => loading = true);
                            final res =
                                await c.runAiSynthesis(transcriptCtrl.text);
                            setDlgState(() {
                              result = res;
                              loading = false;
                            });
                          },
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: Text(
                        loading ? 'Sentezleniyor...' : 'Analiz Et ve Sentezle'),
                  ),
                  if (result != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Genel Özet:\n${result!['summary']}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
            FilledButton(
              onPressed: result == null
                  ? null
                  : () {
                      c.applyAiResult(result!);
                      Navigator.pop(ctx);
                    },
              child: const Text('Notlara Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openExportDialog(
    BuildContext context,
    StudioController c,
    StudySession sess,
  ) async {
    ExportTemplate tpl = ExportTemplate.academicMinimal;
    bool showBadges = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('PDF Derleme & Önizleme Stüdyosu'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<ExportTemplate>(
                  segments: const [
                    ButtonSegment(
                      value: ExportTemplate.academicMinimal,
                      label: Text('Akademik'),
                    ),
                    ButtonSegment(
                      value: ExportTemplate.cornellNotes,
                      label: Text('Cornell'),
                    ),
                    ButtonSegment(
                      value: ExportTemplate.visualCards,
                      label: Text('Görsel'),
                    ),
                  ],
                  selected: {tpl},
                  onSelectionChanged: (s) =>
                      setDlgState(() => tpl = s.first),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Zaman & Sayfa Rozetlerini Göster',
                      style: TextStyle(fontSize: 13)),
                  value: showBadges,
                  onChanged: (v) => setDlgState(() => showBadges = v),
                ),
                const Divider(),
                Container(
                  height: 220,
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tpl == ExportTemplate.visualCards
                        ? const Color(0xFF0F172A)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: ListView(
                    children: [
                      Text(
                        sess.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: tpl == ExportTemplate.visualCards
                              ? Colors.white
                              : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final b in sess.blocks)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            b.type == NoteBlockType.qa
                                ? 'S: ${b.question}\nC: ${b.answer}'
                                : '${showBadges && b.timestampSec != null ? "[${formatTimestamp(b.timestampSec!)}] " : ""}${showBadges && b.pdfPage != null ? "[S. ${b.pdfPage}] " : ""}${b.text}',
                            style: TextStyle(
                              fontSize: 12,
                              color: tpl == ExportTemplate.visualCards
                                  ? Colors.white70
                                  : Colors.black87,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
            FilledButton.icon(
              onPressed: () {
                final record = c.exportCurrentSession(tpl);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'PDF Arşive Kaydedildi · Paylaşım Kodu: ${record.shareCode}'),
                  ),
                );
              },
              icon: const Icon(Icons.download, size: 16),
              label: const Text('Arşive Kaydet / İndir'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudioInkPainter extends CustomPainter {
  final List<InkStroke> strokes;

  _StudioInkPainter({required this.strokes});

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
  bool shouldRepaint(covariant _StudioInkPainter oldDelegate) => true;
}
