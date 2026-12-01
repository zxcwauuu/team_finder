// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teamfinder/main.dart';

void main() {
  for (final draft in {
    'Создать': {
      'Название проекта': 'Черновик проекта',
      'Расскажи об идее': 'Несохранённое описание',
      'Количество участников': '7',
    },
    'Профиль': {
      'Имя': 'Новое имя',
      'О себе': 'Несохранённые изменения',
      'Навыки': 'Dart, Flutter',
    },
  }.entries) {
    testWidgets('${draft.key} draft survives crossing the desktop breakpoint',
        (tester) async {
      tester.view.physicalSize = const Size(999, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await http.runWithClient(() async {
        await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(
            of: find.byType(NavigationBar), matching: find.text(draft.key)));
        await tester.pumpAndSettle();
        Finder input(String label) => find.byWidgetPredicate((widget) =>
            widget is TextField && widget.decoration?.labelText == label);
        for (final field in draft.value.entries) {
          await tester.ensureVisible(input(field.key));
          await tester.enterText(input(field.key), field.value);
        }
        for (final width in [1001.0, 999.0, 1440.0, 390.0]) {
          tester.view.physicalSize = Size(width, 1000);
          await tester.pumpAndSettle();
          for (final field in draft.value.entries) {
            expect(tester.widget<TextField>(input(field.key)).controller!.text,
                field.value,
                reason: '${field.key} at width $width');
          }
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      }, () => MockClient((_) async => http.Response('[]', 200)));
    });
  }
}
