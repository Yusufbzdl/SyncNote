import 'dart:convert';
import 'package:http/http.dart' as http;

class StudySessionItem {
  final String id;
  final String title;
  final double lastVideoTime;
  final int lastPdfPage;

  const StudySessionItem({
    required this.id,
    required this.title,
    required this.lastVideoTime,
    required this.lastPdfPage,
  });

  factory StudySessionItem.fromJson(Map<String, dynamic> json) {
    return StudySessionItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Çalışma Oturumu').toString(),
      lastVideoTime: (json['lastVideoTime'] as num?)?.toDouble() ?? 0,
      lastPdfPage: (json['lastPdfPage'] as num?)?.toInt() ?? 1,
    );
  }
}

class SyncNoteApiClient {
  final String baseUrl;

  const SyncNoteApiClient({this.baseUrl = 'http://localhost:4000'});

  Future<List<StudySessionItem>> fetchSessions() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/sessions'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final list = (data['sessions'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(StudySessionItem.fromJson)
            .toList();
        if (list.isNotEmpty) return list;
      }
    } catch (_) {
      // Fallback to offline demo sessions when local API is unreachable
    }

    return const [
      StudySessionItem(
        id: 's-1',
        title: 'Hafta 4: İkili Arama Ağaçları (BST) ve AVL Dengesi',
        lastVideoTime: 765,
        lastPdfPage: 4,
      ),
      StudySessionItem(
        id: 's-2',
        title: 'Gradient Descent ve Kayıp Fonksiyonları',
        lastVideoTime: 410,
        lastPdfPage: 1,
      ),
    ];
  }
}
