import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'services/api_client.dart';

void main() {
  runApp(const SyncNoteMobileApp());
}

class SyncNoteMobileApp extends StatelessWidget {
  const SyncNoteMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SyncNote Studio Mobile',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF4F46E5),
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF4F46E5),
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: const SessionsDashboardScreen(),
    );
  }
}

class SessionsDashboardScreen extends StatefulWidget {
  const SessionsDashboardScreen({super.key});

  @override
  State<SessionsDashboardScreen> createState() =>
      _SessionsDashboardScreenState();
}

class _SessionsDashboardScreenState extends State<SessionsDashboardScreen> {
  final _api = const SyncNoteApiClient();
  late Future<List<StudySessionItem>> _sessionsFuture;

  @override
  void initState() {
    super.initState();
    _sessionsFuture = _api.fetchSessions();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SyncNote Studio — Okuyucu'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                _sessionsFuture = _api.fetchSessions();
              });
            },
          ),
        ],
      ),
      body: FutureBuilder<List<StudySessionItem>>(
        future: _sessionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final sessions = snapshot.data ?? [];
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: sessions.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final s = sessions[index];
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  title: Text(
                    s.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Son Video: ${(s.lastVideoTime ~/ 60).toString().padLeft(2, '0')}:${(s.lastVideoTime.toInt() % 60).toString().padLeft(2, '0')} · Sayfa ${s.lastPdfPage}',
                    ),
                  ),
                  trailing: const Icon(Icons.edit_document),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TabletReaderScreen(session: s),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class InkStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  InkStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
  });
}

class TabletReaderScreen extends StatefulWidget {
  final StudySessionItem session;

  const TabletReaderScreen({super.key, required this.session});

  @override
  State<TabletReaderScreen> createState() => _TabletReaderScreenState();
}

class _TabletReaderScreenState extends State<TabletReaderScreen> {
  final List<InkStroke> _strokes = [];
  InkStroke? _activeStroke;
  Color _penColor = const Color(0xFF4F46E5);
  bool _stylusOnly = false;
  late int _currentPage;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.session.lastPdfPage;
  }

  bool _acceptPointer(PointerEvent event) {
    if (!_stylusOnly) return true;
    return event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.session.title, overflow: TextOverflow.ellipsis),
        actions: [
          FilterChip(
            label: const Text('Kalem Modu'),
            selected: _stylusOnly,
            onSelected: (v) => setState(() => _stylusOnly = v),
          ),
          IconButton(
            tooltip: 'Geri Al',
            icon: const Icon(Icons.undo),
            onPressed: _strokes.isEmpty
                ? null
                : () => setState(() => _strokes.removeLast()),
          ),
          IconButton(
            tooltip: 'Temizle',
            icon: const Icon(Icons.delete_outline),
            onPressed: _strokes.isEmpty
                ? null
                : () => setState(() => _strokes.clear()),
          ),
        ],
      ),
      body: Column(
        children: [
          // Sayfa & Kalem Renk Barı
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                ),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _currentPage > 1
                      ? () => setState(() => _currentPage--)
                      : null,
                ),
                Text(
                  'Sayfa $_currentPage',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() => _currentPage++),
                ),
                const Spacer(),
                for (final c in const [
                  Color(0xFF4F46E5),
                  Color(0xFFEF4444),
                  Color(0xFF10B981),
                  Color(0xFFF59E0B),
                ])
                  GestureDetector(
                    onTap: () => setState(() => _penColor = c),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: _penColor == c
                            ? Border.all(color: Colors.black, width: 2.5)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Apple Pencil / Stylus PDF İşaretleme Tuvali
          Expanded(
            child: Listener(
              onPointerDown: (e) {
                if (!_acceptPointer(e)) return;
                setState(() {
                  _activeStroke = InkStroke(
                    points: [e.localPosition],
                    color: _penColor,
                    strokeWidth: 2.8,
                  );
                  _strokes.add(_activeStroke!);
                });
              },
              onPointerMove: (e) {
                if (_activeStroke == null || !_acceptPointer(e)) return;
                setState(() {
                  _activeStroke!.points.add(e.localPosition);
                });
              },
              onPointerUp: (_) => _activeStroke = null,
              child: Stack(
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.all(24),
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sayfa $_currentPage — PDF Okuma & İşaretleme Alanı',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Apple Pencil veya parmağınızla doğrudan sayfa üzerine çizim ve işaretleme yapabilirsiniz.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _InkPainter(strokes: _strokes),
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
}

class _InkPainter extends CustomPainter {
  final List<InkStroke> strokes;

  _InkPainter({required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.length < 2) continue;
      final paint = Paint()
        ..color = stroke.color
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
