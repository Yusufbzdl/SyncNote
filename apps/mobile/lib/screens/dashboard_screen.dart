import 'package:flutter/material.dart';
import '../models/studio_models.dart';
import '../state/studio_controller.dart';

class DashboardScreen extends StatefulWidget {
  final StudioController controller;

  const DashboardScreen({super.key, required this.controller});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _showArchive = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final isWide = MediaQuery.of(context).size.width >= 820;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Row(
          children: [
            if (isWide) _buildSidebar(context, c, isDark),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(context, c, isWide, isDark),
                  Expanded(
                    child: _showArchive
                        ? _buildArchiveView(context, c, isDark)
                        : _buildSessionsView(context, c, isDark),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      drawer: isWide ? null : Drawer(child: _buildSidebar(context, c, isDark)),
      floatingActionButton: isWide
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openNewSessionDialog(context, c),
              icon: const Icon(Icons.add),
              label: const Text('Yeni Oturum'),
            ),
    );
  }

  Widget _buildSidebar(
      BuildContext context, StudioController c, bool isDark) {
    final panelColor =
        isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: panelColor,
        border: Border(right: BorderSide(color: borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'SN',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'SyncNote Studio',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tema Değiştir',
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
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(
              onChanged: c.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Oturum ara...',
                prefixIcon: const Icon(Icons.search, size: 18),
                isDense: true,
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF0B0F19)
                    : const Color(0xFFF1F5F9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _navItem(
            icon: Icons.history,
            label: 'Son Çalışmalar',
            selected: !_showArchive && c.selectedCourseId == null,
            onTap: () {
              setState(() => _showArchive = false);
              c.selectCourse(null);
            },
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 16, 8),
            child: Text(
              'DERS KLASÖRLERİ',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: Colors.grey,
              ),
            ),
          ),
          for (final course in c.courses)
            _navItem(
              dotColor: course.color,
              label: course.title,
              selected: !_showArchive && c.selectedCourseId == course.id,
              onTap: () {
                setState(() => _showArchive = false);
                c.selectCourse(
                  c.selectedCourseId == course.id ? null : course.id,
                );
              },
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 16, 8),
            child: Text(
              'ÇIKTILAR',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: Colors.grey,
              ),
            ),
          ),
          _navItem(
            icon: Icons.picture_as_pdf_outlined,
            label: 'Derlenmiş PDF Arşivi',
            badge: c.exportedGuides.isEmpty
                ? null
                : '${c.exportedGuides.length}',
            selected: _showArchive,
            onTap: () => setState(() => _showArchive = true),
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    IconData? icon,
    Color? dotColor,
    required String label,
    String? badge,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF4F46E5).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: 18,
                  color: selected ? const Color(0xFF4F46E5) : Colors.grey,
                )
              else if (dotColor != null)
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? const Color(0xFF4F46E5) : null,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
      BuildContext context, StudioController c, bool isWide, bool isDark) {
    final panelColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: panelColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          if (!isWide)
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
          Text(
            _showArchive
                ? 'Derlenmiş PDF Arşivi'
                : (c.selectedCourseId != null
                    ? c.courseFor(c.selectedCourseId!).title
                    : 'Çalışma Alanım'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          if (isWide)
            FilledButton.icon(
              onPressed: () => _openNewSessionDialog(context, c),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Yeni Çalışma Oturumu'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSessionsView(
      BuildContext context, StudioController c, bool isDark) {
    final list = c.filteredSessions;
    final panelColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        // Compact Action Banner
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Senkronize Video, PDF & Kalem Stüdyosu',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Video izlerken zaman damgalı not alın, PDF üzerinde kalemle çizin, kare kırpın ve tek tıkla ders notu PDF’ine dönüştürün.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: () => _openNewSessionDialog(context, c),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Oturum Başlat'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF4F46E5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Devam Eden Oturumlar (${list.length})',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Container(
            padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(
              color: panelColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            alignment: Alignment.center,
            child: const Text('Eşleşen oturum bulunamadı.'),
          )
        else
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final s in list)
                SizedBox(
                  width: 360,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => c.openSession(s.id),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: panelColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: c
                                        .courseFor(s.courseId)
                                        .color
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    c.courseFor(s.courseId).title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: c.courseFor(s.courseId).color,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                s.updatedAt,
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Icon(Icons.play_circle_outline,
                                  size: 16, color: Color(0xFF2563EB)),
                              const SizedBox(width: 4),
                              Text(
                                formatTimestamp(s.lastVideoTime),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Icon(Icons.description_outlined,
                                  size: 16, color: Color(0xFF7C3AED)),
                              const SizedBox(width: 4),
                              Text(
                                'S. ${s.lastPdfPage}/${s.totalPdfPages}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF7C3AED),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${s.blocks.length} blok',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: (s.lastPdfPage / s.totalPdfPages)
                                  .clamp(0.0, 1.0),
                              minHeight: 5,
                              backgroundColor: borderColor,
                              valueColor: const AlwaysStoppedAnimation(
                                  Color(0xFF4F46E5)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildArchiveView(
      BuildContext context, StudioController c, bool isDark) {
    final panelColor = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);

    if (c.exportedGuides.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          margin: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: panelColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: const Text(
            'Henüz derlenmiş PDF çıktısı yok.\nBir oturumu açıp "PDF Derle" butonunu kullanabilirsiniz.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(24),
      itemCount: c.exportedGuides.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final item = c.exportedGuides[i];
        return ListTile(
          tileColor: panelColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderColor),
          ),
          leading: const Icon(Icons.picture_as_pdf, color: Color(0xFF4F46E5)),
          title: Text(item.sessionTitle,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
              '${item.courseTitle} · Kod: ${item.shareCode} · ${item.createdAt}'),
          trailing: const Icon(Icons.open_in_new, size: 18),
          onTap: () => c.openSession(item.sessionId),
        );
      },
    );
  }

  Future<void> _openNewSessionDialog(
      BuildContext context, StudioController c) async {
    final titleCtrl = TextEditingController();
    final videoCtrl = TextEditingController();
    final pdfCtrl = TextEditingController();
    String selectedCourse = c.courses.first.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Yeni Çalışma Oturumu Başlat'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Oturum Başlığı',
                    hintText: 'Örn: Hafta 5 — Dinamik Programlama',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedCourse,
                  decoration: const InputDecoration(
                    labelText: 'Ders Klasörü',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final course in c.courses)
                      DropdownMenuItem(
                        value: course.id,
                        child: Text(course.title),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedCourse = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: videoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'YouTube veya Video URL (İsteğe Bağlı)',
                    hintText: 'https://www.youtube.com/watch?v=...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pdfCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ders PDF Adı (İsteğe Bağlı)',
                    hintText: 'Ders_Sunumu_Hafta5.pdf',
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
                c.createSession(
                  title: titleCtrl.text,
                  courseId: selectedCourse,
                  videoUrl: videoCtrl.text,
                  pdfTitle: pdfCtrl.text,
                );
                Navigator.pop(ctx);
              },
              child: const Text('Stüdyoda Aç'),
            ),
          ],
        ),
      ),
    );
  }
}
