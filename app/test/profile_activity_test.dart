// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teamfinder/main.dart';
import 'package:teamfinder/models/auth_session.dart';
import 'package:teamfinder/services/auth_service.dart';

void main() {
  testWidgets(
      'profile shows own projects and read-only applications and refreshes decisions',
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
      expect(profileLoads, 2); // Initial load and opening the profile.
      final profileScroll = find
          .ancestor(
              of: find.text('Мой профиль'), matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(find.text('Мои проекты'), 400,
          scrollable: profileScroll);
      expect(find.text('Мой тестовый проект'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('На рассмотрении'), 400,
          scrollable: profileScroll);
      expect(find.text('Этот список виден только тебе'), findsOneWidget);
      expect(find.text('Для связи: @anna'), findsOneWidget);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      status = 'ACCEPTED';
      await tester.scrollUntilVisible(find.text('Обновить списки'), -400,
          scrollable: profileScroll);
      await tester.tap(find.text('Обновить списки'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Принята'), 400,
          scrollable: profileScroll);
      expect(profileLoads, 3);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              expect(request.headers['Authorization'], 'Bearer test-token');
              final data = switch (request.url.path) {
                '/api/projects' => <Object>[],
                '/api/users/me/projects' => [project],
                '/api/users/me/applications' => [
                    {
                      'id': 8,
                      'projectId': 10,
                      'projectTitle': 'Чужой проект',
                      'applicant': 'Анна',
                      'about': 'Разработчик',
                      'skills': 'Dart',
                      'contacts': '@anna',
                      'status': status
                    },
                  ],
                '/api/applications' => <Object>[],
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
