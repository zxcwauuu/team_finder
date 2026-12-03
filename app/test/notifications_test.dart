// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teamfinder/main.dart';

void main() {
  for (final width in [360.0, 1200.0]) {
    testWidgets('notification tab loads and refreshes at width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, width >= 1000 ? 370 : 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var loads = 0;
      var markedRead = 0;
      await http.runWithClient(() async {
        await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
        await tester.pumpAndSettle();
        expect(loads, 0);
        expect(find.text('2'), findsOneWidget);
        final tab = find.descendant(
            of: find.byType(width >= 1000 ? NavigationRail : NavigationBar),
            matching: find.text('Уведомления'));
        await tester.ensureVisible(tab);
        await tester.pumpAndSettle();
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(find.text('Не удалось загрузить уведомления'), findsOneWidget);
        await tester.tap(find.text('Повторить'));
        await tester.pumpAndSettle();
        expect(find.text('Твою заявку приняли'), findsOneWidget);
        expect(markedRead, 1);
        expect(find.text('2'), findsNothing);
        await tester.tap(find.text('Обновить уведомления'));
        await tester.pumpAndSettle();
        expect(find.text('Причина: Изменилось расписание'), findsOneWidget);
        expect(find.text('Твою заявку отклонили'), findsOneWidget);
        expect(find.text('Тебя исключили из команды'), findsOneWidget);
        expect(loads, 3);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
          () => MockClient((request) async {
                if (request.url.path ==
                    '/api/users/me/notifications/unread-count') {
                  return http.Response(
                    jsonEncode({'count': markedRead > 0 ? 0 : 2}),
                    200,
                    headers: {
                      'content-type': 'application/json; charset=utf-8'
                    },
                  );
                }
                if (request.url.path == '/api/users/me/notifications/read') {
                  markedRead++;
                  return http.Response('', 204);
                }
                if (request.url.path != '/api/users/me/notifications') {
                  return http.Response('[]', 200);
                }
                if (++loads == 1) return http.Response('', 500);
                return http.Response(
                  jsonEncode(loads == 2
                      ? [
                          {
                            'id': 2,
                            'type': 'APPLICATION_ACCEPTED',
                            'projectTitle': 'Команда Dart',
                            'actorName': 'Анна',
                            'memberName': 'Сергей',
                            'reason': null,
                            'createdAt': '2026-12-01T10:00:00Z',
                            'read': false,
                            'forSelf': false,
                          }
                        ]
                      : [
                          {
                            'id': 3,
                            'type': 'MEMBER_LEFT',
                            'projectTitle': 'Команда Dart',
                            'actorName': 'Анна',
                            'memberName': 'Сергей',
                            'reason': 'Изменилось расписание',
                            'createdAt': '2026-12-01T10:00:00Z',
                            'read': true,
                            'forSelf': false,
                          },
                          {
                            'id': 4,
                            'type': 'APPLICATION_REJECTED',
                            'projectTitle': 'StudyBuddy',
                            'actorName': 'Илья',
                            'memberName': null,
                            'reason': null,
                            'createdAt': '2026-12-01T09:00:00Z',
                            'read': true,
                            'forSelf': false,
                          },
                          {
                            'id': 5,
                            'type': 'MEMBER_REMOVED',
                            'projectTitle': 'EcoTrack',
                            'actorName': 'Мария',
                            'memberName': 'Анна',
                            'reason': 'Смена роли',
                            'createdAt': '2026-12-01T08:00:00Z',
                            'read': true,
                            'forSelf': true,
                          },
                        ]),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }));
    });
  }
}
