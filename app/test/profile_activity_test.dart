// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamfinder/main.dart';
import 'package:teamfinder/models/auth_session.dart';
import 'package:teamfinder/services/auth_service.dart';

void main() {
  testWidgets(
      'profile manages members and leaving, validates reasons, and refreshes activity',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AuthService.instance.session = const AuthSession(
      token: 'test-token',
      user: AuthUser(id: 7, email: 'anna@example.com', displayName: 'Анна'),
    );
    addTearDown(() => AuthService.instance.session = null);
    var status = 'PENDING';
    var profileLoads = 0;
    var removalAttempts = 0;
    var removed = false;
    var expired = false;
    SharedPreferences.setMockInitialValues({});
    final project = {
      'id': 3,
      'ownerId': 7,
      'title': 'Мой тестовый проект',
      'type': 'Pet-проект',
      'author': 'Анна',
      'currentMembers': 1,
      'maxMembers': 4,
      'description': 'Описание',
      'skills': ['Dart'],
      'location': 'Онлайн',
    };
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      final profileTab = find.descendant(
          of: find.byType(NavigationBar), matching: find.text('Профиль'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      expect(profileLoads, 1); // Lazy load when opening the profile tab.
      final profileScrollElement = find
          .ancestor(
              of: find.text('Мой профиль'), matching: find.byType(Scrollable))
          .first
          .evaluate()
          .single;
      final profileScroll = find.byElementPredicate(
          (element) => identical(element, profileScrollElement));
      await tester.scrollUntilVisible(find.text('Мои проекты'), 400,
          scrollable: profileScroll);
      expect(find.text('Мой тестовый проект'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Участники').hitTestable(), 200,
          scrollable: profileScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Участники'));
      await tester.pumpAndSettle();
      expect(find.text('Сергей'), findsOneWidget);
      await tester.tap(find.text('Исключить'));
      await tester.pumpAndSettle();
      final reasonDialog = find.widgetWithText(AlertDialog, 'Причина');
      final reasonField = find.descendant(
          of: reasonDialog, matching: find.byType(TextFormField));
      final confirm = find.text('Подтвердить');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Укажи причину'), findsOneWidget);
      expect(removalAttempts, 0);
      await tester.enterText(reasonField, '  Смена роли  ');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Попробуй позже'), findsOneWidget);
      expect(find.text('  Смена роли  '), findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Сергей'), findsNothing);
      expect(removed, isTrue);
      await tester.tap(find.text('Закрыть'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('На рассмотрении'), 400,
          scrollable: profileScroll);
      expect(find.text('Этот список виден только тебе'), findsOneWidget);
      expect(find.text('Для связи: @anna'), findsOneWidget);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      status = 'ACCEPTED';
      await tester.scrollUntilVisible(
          find.text('Обновить списки').hitTestable(), -200,
          scrollable: profileScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Обновить списки'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Принята'), 400,
          scrollable: profileScroll);
      expect(find.text('Контакты владельца: @ilya_owner'), findsOneWidget);
      expect(find.text('Команда'), findsOneWidget);
      expect(profileLoads, 3);
      await tester.scrollUntilVisible(
          find.text('Покинуть команду').hitTestable(), 160,
          scrollable: profileScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Покинуть команду'));
      await tester.pumpAndSettle();
      await tester.enterText(reasonField, '   ');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Укажи причину'), findsOneWidget);
      expect(status, 'ACCEPTED');
      await tester.enterText(reasonField, 'Нет времени');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(status, 'LEFT');
      expect(find.text('Покинул команду'), findsOneWidget);

      removed = false;
      await tester.scrollUntilVisible(
          find.text('Участники').hitTestable(), -200,
          scrollable: profileScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Участники'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Исключить'));
      await tester.pumpAndSettle();
      expired = true;
      await tester.enterText(reasonField, 'Смена роли');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(AuthService.instance.session, isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              expect(request.headers['Authorization'], 'Bearer test-token');
              if (request.url.path == '/api/applications/11/remove') {
                expect(request.method, 'POST');
                expect(jsonDecode(request.body), {'reason': 'Смена роли'});
                if (expired) return http.Response('', 401);
                if (++removalAttempts == 1) {
                  return http.Response(
                    jsonEncode({'message': 'Попробуй позже'}),
                    409,
                    headers: {
                      'content-type': 'application/json; charset=utf-8'
                    },
                  );
                }
                removed = true;
                return http.Response('', 204);
              }
              if (request.url.path == '/api/applications/8/leave') {
                expect(request.method, 'POST');
                expect(jsonDecode(request.body), {'reason': 'Нет времени'});
                status = 'LEFT';
                return http.Response('', 204);
              }
              final data = switch (request.url.path) {
                '/api/projects' => <Object>[],
                '/api/users/me/projects' => [project],
                '/api/projects/3/members' => removed
                    ? <Object>[]
                    : [
                        {'applicationId': 11, 'displayName': 'Сергей'}
                      ],
                '/api/users/me/applications' => [
                    {
                      'id': 8,
                      'projectId': 10,
                      'projectTitle': 'Чужой проект',
                      'applicant': 'Анна',
                      'about': 'Разработчик',
                      'skills': 'Dart',
                      'contacts': '@anna',
                      'ownerName': 'Илья',
                      'ownerContacts':
                          status == 'ACCEPTED' ? '@ilya_owner' : null,
                      'status': status
                    },
                  ],
                '/api/applications' => <Object>[],
                '/api/users/me/notifications/unread-count' => {'count': 0},
                _ => throw StateError('Unexpected path ${request.url.path}'),
              };
              if (request.url.path == '/api/users/me/applications') {
                profileLoads++;
              }
              return http.Response(jsonEncode(data), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            }));
  });
}
