// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamfinder/main.dart';
import 'package:teamfinder/services/auth_service.dart';

void main() {
  tearDown(() => AuthService.instance.session = null);

  testWidgets('auth screen shows backend error messages and survives bad json',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    var attempt = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp());
      await tester.pumpAndSettle();
      Finder input(String label) => find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.labelText == label);
      await tester.enterText(input('Email'), 'anna@example.com');
      await tester.enterText(input('Пароль'), 'wrong-pass');
      await tester.tap(find.widgetWithText(FilledButton, 'Войти'));
      await tester.pumpAndSettle();
      expect(find.text('Неверный email или пароль'), findsOneWidget);

      await tester.tap(find.text('Нет аккаунта? Зарегистрироваться'));
      await tester.pumpAndSettle();
      await tester.enterText(input('Имя'), 'Анна');
      await tester.enterText(input('Email'), 'anna@example.com');
      await tester.enterText(input('Пароль'), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Зарегистрироваться'));
      await tester.pumpAndSettle();
      expect(find.text('Email уже зарегистрирован'), findsOneWidget);

      // Non-JSON 500 should show fallback without FormatException
      await tester.tap(find.widgetWithText(FilledButton, 'Зарегистрироваться'));
      await tester.pumpAndSettle();
      expect(find.text('Не удалось выполнить запрос'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              attempt++;
              if (attempt == 1) {
                return http.Response(
                  jsonEncode({'message': 'Неверный email или пароль'}),
                  401,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              if (attempt == 2) {
                return http.Response(
                  jsonEncode({'message': 'Email уже зарегистрирован'}),
                  409,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              return http.Response('Internal Server Error', 500);
            }));
  });

  testWidgets('restoreSession clears expired session on 401 from users/me',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'teamfinder_auth_session': jsonEncode({
        'token': 'expired-token',
        'user': {
          'id': 7,
          'email': 'owner@example.com',
          'displayName': 'Автор',
        },
      }),
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp());
      await tester.pumpAndSettle();
      expect(AuthService.instance.session, isNull);
      expect(find.text('С возвращением'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.url.path == '/api/users/me') {
                return http.Response('', 401);
              }
              return http.Response('[]', 200);
            }));
  });

  testWidgets(
      'auth screen surfaces StateError and TLS errors instead of generic message',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    var attempt = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp());
      await tester.pumpAndSettle();
      Finder input(String label) => find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.labelText == label);
      await tester.enterText(input('Email'), 'anna@example.com');
      await tester.enterText(input('Пароль'), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Войти'));
      await tester.pumpAndSettle();
      expect(find.text('Укажите API_BASE_URL при сборке приложения.'),
          findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Войти'));
      await tester.pumpAndSettle();
      expect(
          find.text(
              'Ошибка SSL/TLS-соединения. Проверь дату на ПК, антивирус или VPN.'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              attempt++;
              if (attempt == 1) {
                throw StateError('Укажите API_BASE_URL при сборке приложения.');
              }
              throw Exception('HandshakeException: CERTIFICATE_VERIFY_FAILED');
            }));
  });
}
