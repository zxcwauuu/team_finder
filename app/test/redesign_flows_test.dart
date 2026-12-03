// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamfinder/main.dart';

import 'fixtures/project_feed.dart';

void main() {
  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets('feed, filters and navigation fit width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await http.runWithClient(() async {
        await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
        await tester.pumpAndSettle();
      }, () => MockClient(respondWithProjects));
      expect(Theme.of(tester.element(find.byType(FeedScreen))).brightness,
          Brightness.dark);
      // Framework reports layout errors at the end of the test.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pet-проекты'));
      await tester.pumpAndSettle();
      expect(find.text('EcoTrack — умный город'), findsNothing);
      expect(find.text('StudyBuddy'), findsWidgets);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Все проекты'));
      await tester.pumpAndSettle();
      expect(find.text('EcoTrack — умный город'), findsOneWidget);
      if (width >= 1000) {
        await tester.tap(find.descendant(
            of: find.byType(NavigationRail), matching: find.text('Создать')));
      } else {
        await tester.tap(find.descendant(
            of: find.byType(NavigationBar), matching: find.text('Создать')));
      }
      await tester.pumpAndSettle();
      final publish = find.text('Опубликовать проект');
      await tester.ensureVisible(publish);
      await tester.tap(publish);
      await tester.pumpAndSettle();
      expect(find.text('Заполни поле'), findsWidgets);
      // Framework reports layout errors at the end of the test.
    });
  }

  testWidgets('details and application sheet remain usable on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
    }, () => MockClient(respondWithProjects));
    final feedScroll = find
        .descendant(
            of: find.byType(FeedScreen), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(find.text('EcoTrack — умный город'), 300,
        scrollable: feedScroll);
    final details = find.text('Подробнее').first;
    await tester.ensureVisible(details);
    await tester.pumpAndSettle();
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.byType(ProjectDetailsScreen), findsOneWidget);
    final apply = find.text('Подать заявку');
    await tester.scrollUntilVisible(apply, 300,
        scrollable: find
            .descendant(
                of: find.byType(ProjectDetailsScreen),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    final send = find.text('Отправить заявку');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('Расскажи немного о себе'), findsOneWidget);
    expect(find.text('Укажи хотя бы один навык'), findsOneWidget);
    expect(find.text('Укажи контакты для связи'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login and registration retain required fields and validation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const TeamFinderApp());
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    await tester.tap(find.text('Нет аккаунта? Зарегистрироваться'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(3));
    final register = find.widgetWithText(FilledButton, 'Зарегистрироваться');
    await tester.ensureVisible(register);
    await tester.tap(register);
    await tester.pumpAndSettle();
    expect(find.text('Заполни поле'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
  testWidgets('large text keeps the mobile feed accessible', (tester) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(() async {
      await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: const TeamFinderApp(skipAuth: true)));
      await tester.pumpAndSettle();
    }, () => MockClient(respondWithProjects));
    expect(find.text('Найди свою\nкоманду'), findsOneWidget);
    // Layout exceptions are reported by the framework.
  });
}
