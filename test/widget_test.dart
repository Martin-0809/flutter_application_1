// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('Home page displays title and navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('登山跌落偵測'), findsOneWidget);
    expect(find.text('首頁'), findsOneWidget);
    expect(find.text('地圖'), findsOneWidget);
    expect(find.text('緊急連絡'), findsOneWidget);
    expect(find.text('設定'), findsOneWidget);

    await tester.tap(find.text('設定'));
    await tester.pump();

    expect(find.text('跌落偵測'), findsOneWidget);
    expect(find.text('背景監控'), findsOneWidget);

    await tester.tap(find.text('地圖'));
    await tester.pump();
    expect(find.text('目前位置'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('附近資源'), findsOneWidget);

    await tester.tap(find.text('緊急連絡'));
    await tester.pump();
    expect(find.text('緊急求助'), findsOneWidget);
    expect(find.text('緊急聯絡人'), findsOneWidget);
  });
}
