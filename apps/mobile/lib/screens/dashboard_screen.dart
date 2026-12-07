import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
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
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0B0E17) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF131624) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF23283D) : const Color(0xFFE2E8F0);
    final sessions = c.filteredSessions;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Minimal Top Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                          ),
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
                      const Text(
                        'SyncNote',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Tema Değiştir',
                        icon: Icon(
                          c.themeMode == ThemeMode.dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          size: 20,
                        ),
                        onPressed: c.toggleTheme,
                      ),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        onPressed: () => _openNewNoteDialog(context, c),
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Yeni Not'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF6366F1),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Search + Course Filter Chips
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TextField(
                    onChanged: c.setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Notlarda ara...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      isDense: true,
                      filled: true,
                      fillColor: cardColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderColor),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      ChoiceChip(
                        label: const Text('Tümü', style: TextStyle(fontSize: 12)),
                        selected: c.selectedCourseId == null,
                        onSelected: (_) => c.selectCourse(null),
                      ),
                      const SizedBox(width: 8),
                      for (final course in c.courses) ...[
                        ChoiceChip(
                          avatar: CircleAvatar(
                            backgroundColor: course.color,
                            radius: 5,
                          ),
                          label: Text(course.title,
                              style: const TextStyle(fontSize: 12)),
                          selected: c.selectedCourseId == course.id,
                          onSelected: (_) => c.selectCourse(
                            c.selectedCourseId == course.id ? null : course.id,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Clean Notes List
                Expanded(
                  child: sessions.isEmpty
                      ? const Center(
                          child: Text(
                            'Henüz not yok. "Yeni Not" ile başlayın.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          itemCount: sessions.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, idx) {
                            final s = sessions[idx];
                            final course = c.courseFor(s.courseId);
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => c.openSession(s.id),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: course.color,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${course.title} · ${formatTimestamp(s.lastVideoTime)} · ${s.pdfTitle ?? "PDF"}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 15,
                                      color: Colors.grey,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openNewNoteDialog(
      BuildContext context, StudioController c) async {
    final titleCtrl = TextEditingController();
    final customCourseCtrl = TextEditingController();
    String selectedCourseId = c.courses.first.id;
    String? pickedPdfName;
    Uint8List? pickedPdfBytes;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Yeni Kalem Notu'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Not Başlığı',
                      hintText: 'Örn: Hafta 5 — Dinamik Programlama',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: customCourseCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ders Adı (Yeni ders yazın veya aşağıdan seçin)',
                      hintText: 'Örn: Yapay Zeka, Fizik 101...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final course in c.courses)
                        ChoiceChip(
                          label: Text(course.title,
                              style: const TextStyle(fontSize: 11)),
                          selected: customCourseCtrl.text.trim().isEmpty &&
                              selectedCourseId == course.id,
                          onSelected: (_) {
                            setDlg(() {
                              customCourseCtrl.clear();
                              selectedCourseId = course.id;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res = await FilePicker.platform.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['pdf'],
                        withData: true,
                      );
                      if (res != null && res.files.isNotEmpty) {
                        setDlg(() {
                          pickedPdfName = res.files.first.name;
                          pickedPdfBytes = res.files.first.bytes;
                        });
                      }
                    },
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: Text(
                      pickedPdfName ?? 'Ders PDF\'i Yükle (İsteğe Bağlı)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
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
                  courseId: selectedCourseId,
                  customCourseTitle: customCourseCtrl.text,
                  pdfTitle: pickedPdfName,
                  pdfBytes: pickedPdfBytes,
                );
                Navigator.pop(ctx);
              },
              child: const Text('Defteri Aç'),
            ),
          ],
        ),
      ),
    );
  }
}
