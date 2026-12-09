import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('contacts can be added, edited, persisted, and deleted', (
    tester,
  ) async {
    var pageId = 0;
    Widget buildPage() => MaterialApp(
      home: Scaffold(body: EmergencyContactsPage(key: ValueKey(pageId++))),
    );

    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();
    expect(find.text('家人'), findsNothing);
    expect(find.text('登山隊長'), findsNothing);
    expect(find.text('尚未新增緊急聯絡人'), findsOneWidget);

    await tester.tap(find.text('新增'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('contact-name-field')), '家人');
    await tester.enterText(
      find.byKey(const Key('contact-phone-field')),
      '0912-345-678',
    );
    await tester.tap(find.text('儲存'));
    await tester.pumpAndSettle();
    expect(find.text('家人'), findsOneWidget);
    expect(find.text('0912-345-678'), findsOneWidget);

    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();
    expect(find.text('家人'), findsOneWidget);

    await tester.tap(find.byTooltip('聯絡人操作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('編輯'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('contact-name-field')), '緊急家人');
    await tester.tap(find.text('儲存'));
    await tester.pumpAndSettle();
    expect(find.text('緊急家人'), findsOneWidget);

    await tester.tap(find.byTooltip('聯絡人操作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('刪除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('刪除').last);
    await tester.pumpAndSettle();
    expect(find.text('緊急家人'), findsNothing);
    expect(find.text('尚未新增緊急聯絡人'), findsOneWidget);
  });
}
