import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncnote_mobile/main.dart';

void main() {
  testWidgets('SyncNoteStudioApp renders dashboard without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const SyncNoteStudioApp());
    expect(find.text('SyncNote Studio'), findsOneWidget);
    expect(find.text('Çalışma Alanım'), findsOneWidget);
  });
}
