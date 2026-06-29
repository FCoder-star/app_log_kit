import 'package:app_log_kit/app_log_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple/main.dart';

void main() {
  testWidgets('simple app shows logging actions and floating entry', (
    tester,
  ) async {
    await tester.pumpWidget(const SimpleApp());

    expect(find.text('app_log_kit simple'), findsWidgets);
    expect(find.text('Write info log'), findsOneWidget);
    expect(find.text('Write caught Dart error'), findsOneWidget);
    expect(find.text('Crash Android: null pointer'), findsOneWidget);
    expect(find.byType(AppLogFloatingButton), findsOneWidget);
    expect(find.byIcon(Icons.article_outlined), findsOneWidget);
  });
}
