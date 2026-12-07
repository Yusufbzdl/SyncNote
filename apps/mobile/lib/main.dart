import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'screens/studio_screen.dart';
import 'state/studio_controller.dart';

void main() {
  runApp(const SyncNoteStudioApp());
}

class SyncNoteStudioApp extends StatefulWidget {
  const SyncNoteStudioApp({super.key});

  @override
  State<SyncNoteStudioApp> createState() => _SyncNoteStudioAppState();
}

class _SyncNoteStudioAppState extends State<SyncNoteStudioApp> {
  final StudioController _controller = StudioController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'SyncNote Studio',
          debugShowCheckedModeBanner: false,
          themeMode: _controller.themeMode,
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
          home: _controller.activeSession == null
              ? DashboardScreen(controller: _controller)
              : StudioScreen(controller: _controller),
        );
      },
    );
  }
}
