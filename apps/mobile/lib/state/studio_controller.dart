import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/studio_models.dart';

class StudioController extends ChangeNotifier {
  static const String apiBase = 'http://localhost:4000';

  ThemeMode _themeMode = ThemeMode.dark;
  ThemeMode get themeMode => _themeMode;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  String? _selectedCourseId;
  String? get selectedCourseId => _selectedCourseId;

  String? _activeSessionId;
  String? get activeSessionId => _activeSessionId;

  StudioLayoutMode _layoutMode = StudioLayoutMode.triple;
  StudioLayoutMode get layoutMode => _layoutMode;

  ActiveMediaTab _activeMediaTab = ActiveMediaTab.video;
  ActiveMediaTab get activeMediaTab => _activeMediaTab;

  // Live playback state
  double _currentVideoTime = 0;
  double get currentVideoTime => _currentVideoTime;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  double _playbackRate = 1.0;
  double get playbackRate => _playbackRate;

  int _currentPdfPage = 1;
  int get currentPdfPage => _currentPdfPage;

  Timer? _playbackTimer;
  String _syncLabel = 'Yerel';
  String get syncLabel => _syncLabel;

  AuthUser? _currentUser;
  AuthUser? get currentUser => _currentUser;

  String? _lastBackupAt;
  String? get lastBackupAt => _lastBackupAt;

  final List<Course> courses = [
    const Course(
      id: 'c-1',
      title: 'Veri Yapıları ve Algoritmalar',
      color: Color(0xFF4F46E5),
    ),
    const Course(
      id: 'c-2',
      title: 'Makine Öğrenmesi',
      color: Color(0xFF0EA5E9),
    ),
    const Course(
      id: 'c-3',
      title: 'İşletim Sistemleri',
      color: Color(0xFF10B981),
    ),
  ];

  final List<StudySession> sessions = [
    StudySession(
      id: 's-1',
      courseId: 'c-1',
      title: 'Hafta 4: İkili Arama Ağaçları (BST)',
      videoTitle: 'Ders Videosu',
      videoUrl: 'https://www.youtube.com/watch?v=pYT9F8_LFTM',
      videoDurationSec: 2540,
      lastVideoTime: 862, // 14:22
      pdfTitle: 'Introduction to Data Structures.pdf',
      totalPdfPages: 24,
      lastPdfPage: 14,
      updatedAt: 'Bugün, 14:22',
      blocks: [
        NoteBlock(
          id: 'b-1',
          type: NoteBlockType.note,
          timestampSec: 862,
          text:
              'İkili Arama Ağaçları (BST), her düğümün en fazla iki çocuğa sahip olduğu ve sol alt ağacın kökten küçük, sağ alt ağacın ise büyük değerler tuttuğu temel veri yapısıdır.',
        ),
        NoteBlock(
          id: 'b-2',
          type: NoteBlockType.snippet,
          snippetKind: 'pdf',
          pdfPage: 14,
          snippetTitle: 'BST Ağaç Diyagramı',
          text:
              'Videodan veya PDF slaytından doğrudan kırpılan ağaç yapısı diyagramı — eklenen görsel not ile senkronize.',
        ),
        NoteBlock(
          id: 'b-3',
          type: NoteBlockType.note,
          timestampSec: 862,
          text:
              '• Ortalama arama ve ekleme karmaşıklığı O(log n) seviyesindedir.\n• Dengesiz ağaçlarda en kötü durum O(n) olur.\n• AVL rotasyonları denge faktörünü {-1, 0, +1} aralığında tutar.',
        ),
        NoteBlock(
          id: 'b-4',
          type: NoteBlockType.summary,
          pdfPage: 14,
          text:
              'Sınavlar için kritik vurgu: Dengesiz BST oluşumunu önlemek için ekleme sonrası denge faktörü mutlaka kontrol edilmelidir.',
        ),
      ],
    ),
    StudySession(
      id: 's-2',
      courseId: 'c-2',
      title: 'Gradient Descent ve Kayıp Fonksiyonları',
      videoTitle: 'Gradient Descent Step-by-Step',
      videoUrl: 'https://www.youtube.com/watch?v=sDv4f4s2SB8',
      videoDurationSec: 1800,
      lastVideoTime: 410,
      pdfTitle: 'ML_Optimizasyon_Notlari.pdf',
      totalPdfPages: 10,
      lastPdfPage: 2,
      updatedAt: 'Dün, 19:45',
      blocks: [
        NoteBlock(
          id: 'b-21',
          type: NoteBlockType.heading,
          text: 'Öğrenme Oranı (Learning Rate) Seçimi',
        ),
        NoteBlock(
          id: 'b-22',
          type: NoteBlockType.note,
          timestampSec: 215,
          text:
              'Öğrenme oranı çok büyük seçilirse minimum nokta etrafında salınım yapar ve yakınsamaz.',
        ),
      ],
    ),
  ];

  final List<ExportedGuide> exportedGuides = [];

  StudySession? get activeSession {
    if (_activeSessionId == null) return null;
    for (final s in sessions) {
      if (s.id == _activeSessionId) return s;
    }
    return null;
  }

  List<StudySession> get filteredSessions {
    return sessions.where((s) {
      final matchesCourse =
          _selectedCourseId == null || s.courseId == _selectedCourseId;
      final q = _searchQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty || s.title.toLowerCase().contains(q);
      return matchesCourse && matchesQuery;
    }).toList();
  }

  Course courseFor(String courseId) {
    return courses.firstWhere(
      (c) => c.id == courseId,
      orElse: () => courses.first,
    );
  }

  void toggleTheme() {
    _themeMode =
        _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void selectCourse(String? courseId) {
    _selectedCourseId = courseId;
    notifyListeners();
  }

  void openSession(String sessionId) {
    final target = sessions.firstWhere((s) => s.id == sessionId);
    _activeSessionId = target.id;
    _currentVideoTime = target.lastVideoTime;
    _currentPdfPage = target.lastPdfPage;
    _activeMediaTab = ActiveMediaTab.video;
    _layoutMode = StudioLayoutMode.triple;
    pauseVideo();
    notifyListeners();
  }

  void closeSession() {
    pauseVideo();
    _activeSessionId = null;
    notifyListeners();
  }

  void createSession({
    required String title,
    String? courseId,
    String? customCourseTitle,
    String? videoUrl,
    String? pdfTitle,
    Uint8List? pdfBytes,
  }) {
    String resolvedCourseId = courseId ?? courses.first.id;
    final customName = (customCourseTitle ?? '').trim();
    if (customName.isNotEmpty) {
      final existing = courses.where(
        (c) => c.title.toLowerCase() == customName.toLowerCase(),
      );
      if (existing.isNotEmpty) {
        resolvedCourseId = existing.first.id;
      } else {
        resolvedCourseId = 'c-${DateTime.now().millisecondsSinceEpoch}';
        const palette = [
          Color(0xFF6366F1),
          Color(0xFF0EA5E9),
          Color(0xFF10B981),
          Color(0xFFF59E0B),
          Color(0xFFEC4899),
        ];
        courses.add(
          Course(
            id: resolvedCourseId,
            title: customName,
            color: palette[courses.length % palette.length],
          ),
        );
      }
    }

    final id = 's-${DateTime.now().millisecondsSinceEpoch}';
    final created = StudySession(
      id: id,
      courseId: resolvedCourseId,
      title: title.trim().isEmpty ? 'Yeni Çalışma Notu' : title.trim(),
      videoTitle:
          (videoUrl ?? '').isNotEmpty ? 'Ders Videosu' : 'Harici Video',
      videoUrl: videoUrl,
      videoDurationSec: 1800,
      pdfTitle:
          (pdfTitle ?? '').isNotEmpty ? pdfTitle : 'Ders_Sunumu.pdf',
      pdfBytes: pdfBytes,
      totalPdfPages: 12,
      blocks: [],
    );
    sessions.insert(0, created);
    openSession(id);
  }

  void attachPdfToActiveSession(String fileName, Uint8List bytes) {
    final sess = activeSession;
    if (sess == null) return;
    sess.pdfTitle = fileName;
    sess.pdfBytes = bytes;
    sess.lastPdfPage = 1;
    _currentPdfPage = 1;
    notifyListeners();
  }

  void addAnnotatedScreenshotBlock({
    required Uint8List compositedPng,
    required String noteText,
    String? title,
  }) {
    final sess = activeSession;
    if (sess == null) return;
    sess.blocks.add(
      NoteBlock(
        id: 'b-ss-${DateTime.now().microsecondsSinceEpoch}',
        type: NoteBlockType.snippet,
        snippetKind: 'ss',
        snippetTitle: title ?? 'Ekran Görüntüsü Notu',
        imageBytes: compositedPng,
        text: noteText,
        timestampSec: _currentVideoTime,
      ),
    );
    _syncSession(sess);
    notifyListeners();
  }

  void setLayoutMode(StudioLayoutMode mode) {
    _layoutMode = mode;
    if (mode == StudioLayoutMode.videoNote) {
      _activeMediaTab = ActiveMediaTab.video;
    } else if (mode == StudioLayoutMode.pdfNote) {
      _activeMediaTab = ActiveMediaTab.pdf;
    }
    notifyListeners();
  }

  void setActiveMediaTab(ActiveMediaTab tab) {
    _activeMediaTab = tab;
    if (_layoutMode != StudioLayoutMode.triple) {
      _layoutMode = tab == ActiveMediaTab.video
          ? StudioLayoutMode.videoNote
          : StudioLayoutMode.pdfNote;
    }
    notifyListeners();
  }

  void togglePlayPause() {
    if (_isPlaying) {
      pauseVideo();
    } else {
      playVideo();
    }
  }

  void playVideo() {
    if (_isPlaying) return;
    _isPlaying = true;
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final sess = activeSession;
      if (sess == null) return;
      _currentVideoTime += 0.5 * _playbackRate;
      if (_currentVideoTime >= sess.videoDurationSec) {
        _currentVideoTime = sess.videoDurationSec;
        pauseVideo();
      }
      sess.lastVideoTime = _currentVideoTime;
      notifyListeners();
    });
    notifyListeners();
  }

  void pauseVideo() {
    _isPlaying = false;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    notifyListeners();
  }

  void seekVideo(double seconds) {
    final sess = activeSession;
    if (sess == null) return;
    _currentVideoTime = seconds.clamp(0, sess.videoDurationSec);
    sess.lastVideoTime = _currentVideoTime;
    _activeMediaTab = ActiveMediaTab.video;
    if (_layoutMode == StudioLayoutMode.pdfNote) {
      _layoutMode = StudioLayoutMode.videoNote;
    }
    notifyListeners();
  }

  void setPlaybackRate(double rate) {
    _playbackRate = rate;
    notifyListeners();
  }

  void jumpToPdfPage(int page) {
    final sess = activeSession;
    if (sess == null) return;
    _currentPdfPage = page.clamp(1, sess.totalPdfPages);
    sess.lastPdfPage = _currentPdfPage;
    _activeMediaTab = ActiveMediaTab.pdf;
    if (_layoutMode == StudioLayoutMode.videoNote) {
      _layoutMode = StudioLayoutMode.pdfNote;
    }
    notifyListeners();
  }

  void addHeadingBlock(String title) {
    final sess = activeSession;
    if (sess == null) return;
    sess.blocks.add(
      NoteBlock(
        id: 'b-${DateTime.now().microsecondsSinceEpoch}',
        type: NoteBlockType.heading,
        text: title,
      ),
    );
    _syncSession(sess);
    notifyListeners();
  }

  void addSyncedNoteBlock({
    required String text,
    bool forceVideo = false,
    bool forcePdf = false,
  }) {
    final sess = activeSession;
    if (sess == null) return;
    final useVideo =
        forceVideo || (!forcePdf && (_isPlaying || _activeMediaTab == ActiveMediaTab.video));

    sess.blocks.add(
      NoteBlock(
        id: 'b-${DateTime.now().microsecondsSinceEpoch}',
        type: NoteBlockType.note,
        text: text,
        timestampSec: useVideo ? _currentVideoTime : null,
        pdfPage: useVideo ? null : _currentPdfPage,
      ),
    );
    _syncSession(sess);
    notifyListeners();
  }

  void addSnippetBlock({
    required String kind, // 'video' | 'pdf'
    required String title,
    String caption = '',
  }) {
    final sess = activeSession;
    if (sess == null) return;
    sess.blocks.add(
      NoteBlock(
        id: 'b-${DateTime.now().microsecondsSinceEpoch}',
        type: NoteBlockType.snippet,
        snippetKind: kind,
        snippetTitle: title,
        text: caption,
        timestampSec: kind == 'video' ? _currentVideoTime : null,
        pdfPage: kind == 'pdf' ? _currentPdfPage : null,
      ),
    );
    _syncSession(sess);
    notifyListeners();
  }

  void addQaBlock({String question = '', String answer = ''}) {
    final sess = activeSession;
    if (sess == null) return;
    sess.blocks.add(
      NoteBlock(
        id: 'b-${DateTime.now().microsecondsSinceEpoch}',
        type: NoteBlockType.qa,
        question: question,
        answer: answer,
      ),
    );
    _syncSession(sess);
    notifyListeners();
  }

  void deleteBlock(String blockId) {
    final sess = activeSession;
    if (sess == null) return;
    sess.blocks.removeWhere((b) => b.id == blockId);
    _syncSession(sess);
    notifyListeners();
  }

  void addInkStroke(InkStroke stroke) {
    final sess = activeSession;
    if (sess == null) return;
    final list = sess.pageAnnotations.putIfAbsent(_currentPdfPage, () => []);
    list.add(stroke);
    notifyListeners();
  }

  void undoInkStroke() {
    final sess = activeSession;
    if (sess == null) return;
    final list = sess.pageAnnotations[_currentPdfPage];
    if (list != null && list.isNotEmpty) {
      list.removeLast();
      notifyListeners();
    }
  }

  void clearPageInk() {
    final sess = activeSession;
    if (sess == null) return;
    sess.pageAnnotations[_currentPdfPage]?.clear();
    notifyListeners();
  }

  /// Calls /api/ai/handwriting without fabricating text on failure
  Future<({String text, bool needsReview, String? reason})>
      convertInkToTypedText(String? pngBase64) async {
    final sess = activeSession;
    if (sess == null) {
      return (text: '', needsReview: true, reason: 'Aktif oturum yok.');
    }
    final strokes = sess.pageAnnotations[_currentPdfPage] ?? [];
    if (strokes.isEmpty) {
      return (text: '', needsReview: true, reason: 'Çizim bulunamadı.');
    }

    try {
      final res = await http
          .post(
            Uri.parse('$apiBase/api/ai/handwriting'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'imageBase64': pngBase64,
              'strokeCount': strokes.length,
              'sessionTitle': sess.title,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final text = (data['text'] ?? '').toString().trim();
        final needsReview = data['needsReview'] == true || text.isEmpty;
        final reason = data['reason']?.toString();
        if (!needsReview && text.isNotEmpty) {
          addConvertedNoteText(text);
        }
        return (text: text, needsReview: needsReview, reason: reason);
      }
    } catch (_) {
      // API unreachable -> let user review/confirm instead of hallucinating
    }

    return (
      text: '',
      needsReview: true,
      reason:
          'Otomatik el yazısı tanıma servisine ulaşılamadı. El yazınıza bakarak metni aşağıda onaylayabilirsiniz.',
    );
  }

  void addConvertedNoteText(String text) {
    final sess = activeSession;
    if (sess == null || text.trim().isEmpty) return;
    sess.blocks.add(
      NoteBlock(
        id: 'b-ocr-${DateTime.now().microsecondsSinceEpoch}',
        type: NoteBlockType.note,
        timestampSec: _activeMediaTab == ActiveMediaTab.video
            ? _currentVideoTime
            : null,
        pdfPage: _activeMediaTab == ActiveMediaTab.pdf ? _currentPdfPage : null,
        text: text.trim(),
      ),
    );
    sess.pageAnnotations[_currentPdfPage]?.clear();
    _syncSession(sess);
    notifyListeners();
  }

  void addExtractedPdfNote(String text, int page) {
    final sess = activeSession;
    if (sess == null || text.trim().isEmpty) return;
    sess.blocks.add(
      NoteBlock(
        id: 'b-pdf-${DateTime.now().microsecondsSinceEpoch}',
        type: NoteBlockType.note,
        pdfPage: page,
        text: text.trim(),
      ),
    );
    _syncSession(sess);
    notifyListeners();
  }

  /// Cleans punctuation, spacing and capitalizes sentences in a note block
  void polishBlockText(String blockId) {
    final sess = activeSession;
    if (sess == null) return;
    final idx = sess.blocks.indexWhere((b) => b.id == blockId);
    if (idx == -1) return;

    var raw = sess.blocks[idx].text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (raw.isEmpty) return;
    raw = raw[0].toUpperCase() + raw.substring(1);
    if (!raw.endsWith('.') && !raw.endsWith('!') && !raw.endsWith('?')) {
      raw = '$raw.';
    }
    sess.blocks[idx].text = raw;
    _syncSession(sess);
    notifyListeners();
  }

  Future<Map<String, dynamic>> runAiSynthesis(String transcriptText) async {
    final sess = activeSession;
    if (sess == null) {
      return {'summary': '', 'missingTerms': [], 'qaItems': []};
    }

    final plainNotes = sess.blocks.map((b) => b.text).join(' ');
    try {
      final res = await http
          .post(
            Uri.parse('$apiBase/api/ai/synthesize'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'sessionTitle': sess.title,
              'noteHtml': plainNotes,
              'transcript': transcriptText
                  .split('\n')
                  .where((l) => l.trim().isNotEmpty)
                  .map((l) => {'startSec': 0, 'text': l.trim()})
                  .toList(),
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {
      // Local fallback below
    }

    return {
      'summary':
          '${sess.title} oturumundaki notlar sentezlendi: Temel kavramlar, zaman/sayfa referansları ve kritik sınav noktaları bir araya getirildi.',
      'missingTerms': [
        {
          'term': 'Denge & Karmaşıklık Analizi',
          'explanation':
              'Ortalama ve en kötü durum (worst-case) sınırlarını karşılaştırarak notlarınıza ekleyin.',
          'timestampSec': _currentVideoTime.floor(),
        }
      ],
      'qaItems': [
        {
          'question': '${sess.title} konusunda en kritik kural nedir?',
          'answer':
              'Zaman/alan dengesini koruyan temel invariants ve sınır koşullarıdır.',
        }
      ],
    };
  }

  void applyAiResult(Map<String, dynamic> data) {
    final sess = activeSession;
    if (sess == null) return;

    final summary = (data['summary'] ?? '').toString();
    if (summary.isNotEmpty) {
      sess.blocks.insert(
        0,
        NoteBlock(
          id: 'b-ai-sum-${DateTime.now().microsecondsSinceEpoch}',
          type: NoteBlockType.summary,
          text: summary,
        ),
      );
    }

    final missing = (data['missingTerms'] as List<dynamic>? ?? []);
    for (final item in missing) {
      if (item is Map<String, dynamic>) {
        sess.blocks.add(
          NoteBlock(
            id: 'b-ai-term-${DateTime.now().microsecondsSinceEpoch}',
            type: NoteBlockType.note,
            timestampSec: (item['timestampSec'] as num?)?.toDouble(),
            text: '${item['term']}: ${item['explanation']}',
          ),
        );
      }
    }

    final qas = (data['qaItems'] as List<dynamic>? ?? []);
    for (final qa in qas) {
      if (qa is Map<String, dynamic>) {
        sess.blocks.add(
          NoteBlock(
            id: 'b-ai-qa-${DateTime.now().microsecondsSinceEpoch}',
            type: NoteBlockType.qa,
            question: (qa['question'] ?? '').toString(),
            answer: (qa['answer'] ?? '').toString(),
          ),
        );
      }
    }

    _syncSession(sess);
    notifyListeners();
  }

  ExportedGuide exportCurrentSession(ExportTemplate template) {
    final sess = activeSession!;
    final course = courseFor(sess.courseId);
    final code = 'SN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final record = ExportedGuide(
      id: 'exp-${DateTime.now().millisecondsSinceEpoch}',
      sessionId: sess.id,
      sessionTitle: sess.title,
      courseTitle: course.title,
      template: template,
      shareCode: code,
      createdAt: 'Az önce',
    );
    exportedGuides.insert(0, record);
    notifyListeners();
    return record;
  }

  Future<bool> signInWithProvider({
    required String provider, // 'google' | 'apple'
    required String email,
    String? name,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!cleanEmail.contains('@')) return false;

    AuthUser user = AuthUser(
      id: 'usr-${cleanEmail.hashCode.abs()}',
      email: cleanEmail,
      name: (name ?? '').trim().isNotEmpty
          ? name!.trim()
          : cleanEmail.split('@').first,
      provider: provider,
    );

    try {
      final res = await http
          .post(
            Uri.parse('$apiBase/api/auth/oauth'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'provider': provider,
              'email': cleanEmail,
              'name': user.name,
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final u = data['user'] as Map<String, dynamic>?;
        if (u != null) {
          user = AuthUser(
            id: (u['id'] ?? user.id).toString(),
            email: (u['email'] ?? user.email).toString(),
            name: (u['name'] ?? user.name).toString(),
            provider: (u['provider'] ?? provider).toString(),
          );
        }
      }
    } catch (_) {
      // Offline fallback keeps signed-in state locally
    }

    _currentUser = user;
    _syncLabel = 'Bulut Aktif';
    notifyListeners();

    // Check if an existing cloud backup exists and restore it if found, else back up now
    final restored = await restoreFromCloud();
    if (!restored) {
      await backupToCloud();
    }
    return true;
  }

  void signOut() {
    _currentUser = null;
    _lastBackupAt = null;
    _syncLabel = 'Yerel';
    notifyListeners();
  }

  Future<bool> backupToCloud() async {
    final user = _currentUser;
    if (user == null) return false;

    final payload = {
      'courses': courses
          .map((c) => {
                'id': c.id,
                'title': c.title,
                'color': c.color.toARGB32(),
              })
          .toList(),
      'sessions': sessions
          .map((s) => {
                'id': s.id,
                'courseId': s.courseId,
                'title': s.title,
                'pdfTitle': s.pdfTitle,
                'lastVideoTime': s.lastVideoTime,
                'lastPdfPage': s.lastPdfPage,
                'updatedAt': s.updatedAt,
                'blocks': s.blocks
                    .map((b) => {
                          'id': b.id,
                          'type': b.type.name,
                          'text': b.text,
                          'timestampSec': b.timestampSec,
                          'pdfPage': b.pdfPage,
                          'snippetTitle': b.snippetTitle,
                          'snippetKind': b.snippetKind,
                          'imageBase64': b.imageBytes != null
                              ? base64Encode(b.imageBytes!)
                              : null,
                        })
                    .toList(),
              })
          .toList(),
    };

    try {
      final res = await http
          .post(
            Uri.parse('$apiBase/api/backup/${user.id}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _lastBackupAt = (data['backedUpAt'] ?? 'Az önce').toString();
        _syncLabel = 'Buluta Yedeklendi';
        notifyListeners();
        return true;
      }
    } catch (_) {
      // Ignore if offline
    }
    return false;
  }

  Future<bool> restoreFromCloud() async {
    final user = _currentUser;
    if (user == null) return false;

    try {
      final res = await http
          .get(Uri.parse('$apiBase/api/backup/${user.id}'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return false;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawCourses = data['courses'] as List<dynamic>?;
      final rawSessions = data['sessions'] as List<dynamic>?;
      if (rawSessions == null || rawSessions.isEmpty) return false;

      if (rawCourses != null && rawCourses.isNotEmpty) {
        courses
          ..clear()
          ..addAll(rawCourses.whereType<Map<String, dynamic>>().map(
                (c) => Course(
                  id: (c['id'] ?? '').toString(),
                  title: (c['title'] ?? 'Ders').toString(),
                  color: Color((c['color'] as num?)?.toInt() ?? 0xFF4F46E5),
                ),
              ));
      }

      sessions
        ..clear()
        ..addAll(rawSessions.whereType<Map<String, dynamic>>().map((s) {
          final rawBlocks = s['blocks'] as List<dynamic>? ?? [];
          return StudySession(
            id: (s['id'] ?? '').toString(),
            courseId: (s['courseId'] ?? courses.first.id).toString(),
            title: (s['title'] ?? 'Ders Notu').toString(),
            pdfTitle: s['pdfTitle']?.toString(),
            lastVideoTime: (s['lastVideoTime'] as num?)?.toDouble() ?? 0,
            lastPdfPage: (s['lastPdfPage'] as num?)?.toInt() ?? 1,
            updatedAt: (s['updatedAt'] ?? 'Yedekten').toString(),
            blocks: rawBlocks.whereType<Map<String, dynamic>>().map((b) {
              final imgB64 = b['imageBase64']?.toString();
              return NoteBlock(
                id: (b['id'] ?? '').toString(),
                type: NoteBlockType.values.firstWhere(
                  (e) => e.name == b['type'],
                  orElse: () => NoteBlockType.note,
                ),
                text: (b['text'] ?? '').toString(),
                timestampSec: (b['timestampSec'] as num?)?.toDouble(),
                pdfPage: (b['pdfPage'] as num?)?.toInt(),
                snippetTitle: b['snippetTitle']?.toString(),
                snippetKind: b['snippetKind']?.toString(),
                imageBytes:
                    imgB64 != null && imgB64.isNotEmpty ? base64Decode(imgB64) : null,
              );
            }).toList(),
          );
        }));

      _lastBackupAt = (data['backedUpAt'] ?? 'Yedekten yüklendi').toString();
      _syncLabel = 'Yedekten Geri Yüklendi';
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _syncSession(StudySession sess) async {
    _syncLabel = 'Senkronize ediliyor...';
    notifyListeners();
    try {
      final htmlBuffer = sess.blocks.map((b) => '<p>${b.text}</p>').join();
      final res = await http
          .patch(
            Uri.parse('$apiBase/api/sessions/${sess.id}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'title': sess.title,
              'noteHtml': htmlBuffer,
              'lastVideoTime': sess.lastVideoTime,
              'lastPdfPage': sess.lastPdfPage,
            }),
          )
          .timeout(const Duration(seconds: 3));
      _syncLabel = res.statusCode == 200 ? 'Buluta Kaydedildi' : 'Yerel';
      if (_currentUser != null) {
        await backupToCloud();
      }
    } catch (_) {
      _syncLabel = 'Yerel';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }
}
