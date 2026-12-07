import 'dart:typed_data';
import 'package:flutter/material.dart';

enum StudioLayoutMode { videoNote, pdfNote, triple }

enum ActiveMediaTab { video, pdf }

enum NoteBlockType { heading, note, snippet, qa, summary }

enum ExportTemplate { academicMinimal, cornellNotes, visualCards }

String formatTimestamp(double totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds.floor();
  final hrs = safe ~/ 3600;
  final mins = (safe % 3600) ~/ 60;
  final secs = safe % 60;
  String pad(int n) => n.toString().padLeft(2, '0');
  if (hrs > 0) return '$hrs:${pad(mins)}:${pad(secs)}';
  return '${pad(mins)}:${pad(secs)}';
}

class AuthUser {
  final String id;
  final String email;
  final String name;
  final String provider; // 'google' | 'apple'

  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    required this.provider,
  });
}

class Course {
  final String id;
  final String title;
  final Color color;

  const Course({
    required this.id,
    required this.title,
    required this.color,
  });
}

class NoteBlock {
  final String id;
  final NoteBlockType type;
  String text;
  double? timestampSec;
  int? pdfPage;
  String? snippetTitle;
  String? snippetKind; // 'video' | 'pdf' | 'ss'
  Uint8List? imageBytes;
  String? question;
  String? answer;

  NoteBlock({
    required this.id,
    required this.type,
    this.text = '',
    this.timestampSec,
    this.pdfPage,
    this.snippetTitle,
    this.snippetKind,
    this.imageBytes,
    this.question,
    this.answer,
  });
}

class InkStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  final bool isHighlighter;

  InkStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.isHighlighter = false,
  });
}

class StudySession {
  final String id;
  final String courseId;
  String title;
  String? videoTitle;
  String? videoUrl;
  double videoDurationSec;
  double lastVideoTime;
  String? pdfTitle;
  Uint8List? pdfBytes;
  int totalPdfPages;
  int lastPdfPage;
  String updatedAt;
  List<NoteBlock> blocks;
  Map<int, List<InkStroke>> pageAnnotations;

  StudySession({
    required this.id,
    required this.courseId,
    required this.title,
    this.videoTitle,
    this.videoUrl,
    this.videoDurationSec = 1800,
    this.lastVideoTime = 0,
    this.pdfTitle,
    this.pdfBytes,
    this.totalPdfPages = 12,
    this.lastPdfPage = 1,
    this.updatedAt = 'Az önce',
    List<NoteBlock>? blocks,
    Map<int, List<InkStroke>>? pageAnnotations,
  })  : blocks = blocks ?? [],
        pageAnnotations = pageAnnotations ?? {};
}

class ExportedGuide {
  final String id;
  final String sessionId;
  final String sessionTitle;
  final String courseTitle;
  final ExportTemplate template;
  final String shareCode;
  final String createdAt;

  const ExportedGuide({
    required this.id,
    required this.sessionId,
    required this.sessionTitle,
    required this.courseTitle,
    required this.template,
    required this.shareCode,
    required this.createdAt,
  });
}
