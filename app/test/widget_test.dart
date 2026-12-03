// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teamfinder/main.dart';

import 'fixtures/project_feed.dart';

void main() {
  testWidgets('does not show demo projects while loading', (tester) async {
    final response = Completer<http.Response>();
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      expect(find.text('EcoTrack — умный город'), findsNothing);
      response.complete(http.Response('[]', 200));
      await tester.pumpAndSettle();
    }, () => MockClient((_) => response.future));
  });

  for (final failure in ['HTTP 500', 'timeout', 'offline']) {
    testWidgets('feed offers retry after $failure', (tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<http.Response>();
      var projectLoads = 0;
      await http.runWithClient(() async {
        await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
        if (failure == 'timeout') {
          await tester.pump(const Duration(seconds: 3));
          pending.complete(http.Response('[]', 200));
        }
        await tester.pumpAndSettle();
        expect(find.text('Не удалось загрузить проекты'), findsOneWidget);
        expect(find.text('EcoTrack — умный город'), findsNothing);
        final retry = find.text('Повторить');
        await tester.ensureVisible(retry);
        await tester.tap(retry);
        await tester.pumpAndSettle();
        if (failure == 'HTTP 500') {
          expect(find.text('Не удалось загрузить проекты'), findsOneWidget);
          await tester.tap(retry);
          await tester.pumpAndSettle();
        }
        expect(projectLoads, failure == 'HTTP 500' ? 3 : 2);
        expect(find.text('Проекты не найдены'), findsOneWidget);
        expect(retry, findsNothing);
      },
          () => MockClient((request) async {
                if (request.url.path != '/api/projects') {
                  return http.Response('[]', 200);
                }
                if (++projectLoads > (failure == 'HTTP 500' ? 2 : 1)) {
                  return http.Response('[]', 200);
                }
                if (failure == 'timeout') return pending.future;
                if (failure == 'offline') throw http.ClientException('Offline');
                return http.Response('Server error', 500);
              }));
    });
  }

  testWidgets('shows the TeamFinder feed', (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
    }, () => MockClient(respondWithProjects));

    expect(find.text('Найди свою\nкоманду'), findsOneWidget);
    expect(find.text('EcoTrack — умный город'), findsOneWidget);
    expect(find.byIcon(Icons.tune), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Учебные'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Коммерческие'), findsOneWidget);

    final searchField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Найти проект или навык',
    );
    await tester.enterText(searchField, 'StudyBuddy');
    await tester.pump();
    expect(find.text('StudyBuddy'), findsWidgets);
    expect(find.text('EcoTrack — умный город'), findsNothing);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(find.text('EcoTrack — умный город'), findsOneWidget);
  });
}
