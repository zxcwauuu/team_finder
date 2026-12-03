// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamfinder/main.dart';
import 'package:teamfinder/models/auth_session.dart';
import 'package:teamfinder/services/auth_service.dart';

Map<String, Object> application(String status) => {
      'id': 8,
      'projectId': 3,
      'projectTitle': 'Тестовый проект',
      'applicant': 'Участник',
      'about': 'Разработчик',
      'skills': 'Dart',
      'contacts': '@member',
      'status': status,
    };

Map<String, Object> project(int maxMembers) => {
      'id': 3,
      'ownerId': 7,
      'title': 'Новый проект',
      'type': 'Pet-проект',
      'author': 'Автор',
      'currentMembers': 1,
      'maxMembers': maxMembers,
      'description': 'Описание',
      'skills': ['Dart'],
      'location': 'Онлайн',
    };

http.Response jsonResponse(Object data, [int status = 200]) => http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> selectTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AuthService.instance.session = const AuthSession(
        token: 'test-token',
        user:
            AuthUser(id: 7, email: 'owner@example.com', displayName: 'Автор'));
  });
  tearDown(() => AuthService.instance.session = null);

  for (final decision in [
    ('Принять', 'ACCEPTED', 'Принята'),
    ('Отклонить', 'REJECTED', 'Отклонена')
  ]) {
    testWidgets('${decision.$1} refreshes the status without reloading the app',
        (tester) async {
      final patch = Completer<http.Response>();
      var loads = 0;
      var storedStatus = 'PENDING';
      await http.runWithClient(() async {
        await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
        await tester.pumpAndSettle();
        await selectTab(tester, 'Заявки');
        final before = loads;
        await tester.ensureVisible(find.byType(PopupMenuButton<String>));
        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(decision.$1));
        await tester.pumpAndSettle();
        expect(find.text('На рассмотрении'), findsOneWidget);
        storedStatus = decision.$2;
        patch.complete(jsonResponse(application(storedStatus)));
        await tester.pumpAndSettle();
        expect(find.text(decision.$3), findsOneWidget);
        expect(find.text('На рассмотрении'), findsNothing);
        expect(loads, before + 1);
        await selectTab(tester, 'Лента');
        expect(
            find.textContaining(
                decision.$2 == 'ACCEPTED' ? '2/2 участника' : '1/2 участника'),
            findsOneWidget);
        final status = decision.$2 == 'ACCEPTED' ? 'Команда набрана' : 'Открыт';
        expect(find.text('• $status'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
          () => MockClient((request) async {
                if (request.method == 'PATCH') {
                  expect(jsonDecode(request.body)['status'], decision.$2);
                  return patch.future;
                }
                if (request.url.path == '/api/applications') {
                  loads++;
                  return jsonResponse([application(storedStatus)]);
                }
                if (request.url.path == '/api/projects') {
                  return jsonResponse([
                    {
                      ...project(2),
                      'currentMembers': storedStatus == 'ACCEPTED' ? 2 : 1
                    }
                  ]);
                }
                return jsonResponse([]);
              }));
    });
  }

  testWidgets('failed decision keeps the pending status and allows retry',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      await selectTab(tester, 'Заявки');
      await tester.ensureVisible(find.byType(PopupMenuButton<String>));
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Принять'));
      await tester.pumpAndSettle();
      expect(find.text('На рассмотрении'), findsOneWidget);
      expect(find.text('Сервис недоступен'), findsOneWidget);
      expect(
          tester
              .widget<PopupMenuButton<String>>(
                  find.byType(PopupMenuButton<String>))
              .enabled,
          isTrue);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              if (request.method == 'PATCH') {
                return jsonResponse({'message': 'Сервис недоступен'}, 503);
              }
              return jsonResponse(request.url.path == '/api/applications'
                  ? [application('PENDING')]
                  : []);
            }));
  });

  testWidgets(
      'team size validates and publication refreshes feed and own projects',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    int? savedSize;
    var publishRequests = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      await selectTab(tester, 'Создать');
      Finder input(String label) => find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.labelText == label);
      await tester.enterText(input('Название проекта'), 'Новый проект');
      await tester.pumpAndSettle();
      expect(find.text('12/80'), findsOneWidget);
      await tester.enterText(input('Расскажи об идее'), '😀' * 2001);
      await tester.enterText(input('Какие навыки нужны?'), 'a' * 51);
      await tester.ensureVisible(find.text('Опубликовать проект'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Опубликовать проект'));
      await tester.pumpAndSettle();
      expect(publishRequests, 0);
      expect(
          tester
              .widget<TextField>(input('Расскажи об идее'))
              .decoration
              ?.errorText,
          'До 2000 символов');
      expect(find.text('До 50 символов на навык'), findsOneWidget);
      await tester.enterText(input('Расскажи об идее'), '😀' * 2000);
      await tester.enterText(
          input('Какие навыки нужны?'), 'Dart, Dart, Flutter');
      await tester.enterText(input('Дедлайн (необязательно)'), '25 мая');
      final size = input('Количество участников');
      await tester.ensureVisible(size);
      expect(tester.widget<TextField>(size).controller!.text, '4');
      for (final invalid in ['', '1', '2.5', 'abc']) {
        await tester.enterText(size, invalid);
        await tester.ensureVisible(find.text('Опубликовать проект'));
        await tester.tap(find.text('Опубликовать проект'));
        await tester.pumpAndSettle();
        expect(find.text('Укажи целое число от 2'), findsOneWidget);
        expect(savedSize, isNull);
      }
      await tester.enterText(size, '7');
      await tester.tap(find.text('Опубликовать проект'));
      await tester.pumpAndSettle();
      expect(savedSize, 7);
      await selectTab(tester, 'Лента');
      expect(find.text('Новый проект'), findsOneWidget);
      expect(find.textContaining('1/7 участника'), findsOneWidget);
      await selectTab(tester, 'Профиль');
      final scroll = find
          .ancestor(
              of: find.text('Мой профиль'), matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(find.text('Мои проекты'), 400,
          scrollable: scroll);
      expect(find.text('Новый проект'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              if (request.method == 'POST' &&
                  request.url.path == '/api/projects') {
                publishRequests++;
                final body = jsonDecode(request.body);
                expect(body['description'], '😀' * 2000);
                expect(body['type'], 'Pet-проект');
                expect(body['deadline'], '25 мая');
                expect(body['skills'], ['Dart', 'Flutter']);
                savedSize = body['maxMembers'] as int;
                return jsonResponse(project(savedSize!), 201);
              }
              if (request.url.path == '/api/projects' ||
                  request.url.path == '/api/users/me/projects') {
                return jsonResponse(
                    savedSize == null ? [] : [project(savedSize!)]);
              }
              return jsonResponse([]);
            }));
  });
  testWidgets('profile save updates both the profile header and feed greeting',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'teamfinder_auth_session': jsonEncode({
        'token': 'test-token',
        'user': {'id': 7, 'email': 'owner@example.com', 'displayName': 'Автор'},
      }),
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp());
      await tester.pumpAndSettle();
      await selectTab(tester, 'Профиль');
      final name = find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.labelText == 'Имя');
      await tester.ensureVisible(name);
      await tester.enterText(name, 'Новое имя');
      await tester.ensureVisible(find.text('Сохранить профиль'));
      await tester.tap(find.text('Сохранить профиль'));
      await tester.pumpAndSettle();
      expect(AuthService.instance.session!.user.displayName, 'Новое имя');
      expect(find.text('Новое имя'), findsWidgets);
      await selectTab(tester, 'Лента');
      expect(find.text('Проекты / Новое имя'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              if (request.method == 'PUT') {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                return jsonResponse(
                    {'id': 7, 'email': 'owner@example.com', ...body});
              }
              return jsonResponse([]);
            }));
  });

  testWidgets('successful application appears in profile when the tab opens',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var submitted = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Подробнее'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(FeedScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подробнее'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Подать заявку'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(ProjectDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подать заявку'));
      await tester.pumpAndSettle();
      Finder input(String label) => find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.labelText == label);
      await tester.enterText(input('Коротко о себе'), '😀' * 256);
      await tester.enterText(input('Твои навыки'), 'Dart');
      await tester.enterText(input('Для связи'), '@member');
      await tester.ensureVisible(find.text('Отправить заявку'));
      await tester.tap(find.text('Отправить заявку'));
      await tester.pumpAndSettle();
      expect(submitted, isFalse);
      await tester.enterText(input('Коротко о себе'), '😀' * 255);
      await tester.enterText(input('Твои навыки'), 'a' * 151);
      await tester.pumpAndSettle();
      expect(find.text('151/150'), findsOneWidget);
      await tester.ensureVisible(find.text('Отправить заявку'));
      await tester.tap(find.text('Отправить заявку'));
      await tester.pumpAndSettle();
      expect(submitted, isFalse);
      await tester.enterText(input('Твои навыки'), 'Dart');
      await tester.ensureVisible(find.text('Отправить заявку'));
      await tester.tap(find.text('Отправить заявку'));
      await tester.pumpAndSettle();
      expect(submitted, isTrue);
      expect(find.text('Заявка отправлена'), findsOneWidget);
      expect(find.text('Заявка на рассмотрении'), findsOneWidget);
      expect(find.text('Отозвать заявку'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await selectTab(tester, 'Профиль');
      await tester.scrollUntilVisible(find.text('На рассмотрении'), 400,
          scrollable: find
              .ancestor(
                  of: find.text('Мой профиль'),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.text('Для связи: @member'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                submitted = true;
                final body = jsonDecode(request.body);
                expect(body['about'], '😀' * 255);
                expect(body['contacts'], '@member');
                return jsonResponse(application('PENDING'), 201);
              }
              if (request.url.path == '/api/projects') {
                return jsonResponse([
                  {...project(4), 'ownerId': 9}
                ]);
              }
              if (request.url.path == '/api/users/me/applications') {
                return jsonResponse(submitted ? [application('PENDING')] : []);
              }
              return jsonResponse([]);
            }));
  });

  testWidgets('application sheet prefills profile data and allows withdrawal',
      (tester) async {
    AuthService.instance.session = const AuthSession(
      token: 'test-token',
      user: AuthUser(
        id: 7,
        email: 'member@example.com',
        displayName: 'Участник',
        about: 'Пишу на Flutter',
        skills: ['Dart', 'Flutter'],
        contacts: '@member_tg',
      ),
    );
    var withdrawn = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Подробнее'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(FeedScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подробнее'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Подать заявку'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(ProjectDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.tap(find.text('Подать заявку'));
      await tester.pumpAndSettle();
      expect(find.text('Пишу на Flutter'), findsOneWidget);
      expect(find.text('Dart, Flutter'), findsOneWidget);
      expect(find.text('@member_tg'), findsOneWidget);
      await tester.ensureVisible(find.text('Отправить заявку'));
      await tester.tap(find.text('Отправить заявку'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Отозвать заявку'), findsOneWidget);
      await tester.ensureVisible(find.text('Отозвать заявку'));
      await tester.tap(find.text('Отозвать заявку'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Отозвать'));
      await tester.pumpAndSettle();
      expect(withdrawn, isTrue);
      expect(find.text('Подать заявку'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              if (request.method == 'POST' &&
                  request.url.path == '/api/projects/3/applications') {
                return jsonResponse(application('PENDING'), 201);
              }
              if (request.method == 'DELETE' &&
                  request.url.path == '/api/applications/8') {
                withdrawn = true;
                return http.Response('', 204);
              }
              if (request.url.path == '/api/projects') {
                return jsonResponse([
                  {...project(4), 'ownerId': 9}
                ]);
              }
              return jsonResponse([]);
            }));
  });

  testWidgets(
      'open ProjectDetailsScreen refreshes count and status after removing member',
      (tester) async {
    AuthService.instance.session = const AuthSession(
      token: 'test-token',
      user: AuthUser(id: 7, email: 'owner@example.com', displayName: 'Автор'),
    );
    var removed = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Подробнее'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(FeedScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подробнее'));
      await tester.pumpAndSettle();
      expect(find.text('2/2 участника'), findsOneWidget);
      expect(find.text('• Команда набрана'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Участники'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(ProjectDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.tap(find.text('Участники'));
      await tester.pumpAndSettle();
      expect(find.text('Сергей'), findsOneWidget);
      await tester.tap(find.text('Исключить'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(AlertDialog, 'Причина'),
              matching: find.byType(TextFormField)),
          'Изменение состава');
      await tester.tap(find.text('Подтвердить'));
      await tester.pumpAndSettle();
      expect(removed, isTrue);
      await tester.tap(find.text('Закрыть'));
      await tester.pumpAndSettle();
      expect(find.text('1/2 участника'), findsOneWidget);
      expect(find.text('2/2 участника'), findsNothing);
      await tester.scrollUntilVisible(find.text('• Открыт'), -300,
          scrollable: find
              .descendant(
                  of: find.byType(ProjectDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.text('• Открыт'), findsOneWidget);
      expect(find.text('• Команда набрана'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              final currentProject = {
                ...project(2),
                'currentMembers': removed ? 1 : 2,
                'status': removed ? 'Открыт' : 'Команда набрана',
              };
              if (request.url.path == '/api/projects') {
                return jsonResponse([currentProject]);
              }
              if (request.url.path == '/api/projects/3') {
                return jsonResponse(currentProject);
              }
              if (request.url.path == '/api/projects/3/members') {
                return jsonResponse(removed
                    ? []
                    : [
                        {
                          'applicationId': 11,
                          'displayName': 'Сергей',
                          'contacts': '@sergey',
                        }
                      ]);
              }
              if (request.url.path == '/api/applications/11/remove') {
                removed = true;
                return http.Response('', 204);
              }
              return jsonResponse([]);
            }));
  });

  testWidgets(
      'accepted member can leave team directly from ProjectDetailsScreen',
      (tester) async {
    AuthService.instance.session = const AuthSession(
      token: 'test-token',
      user:
          AuthUser(id: 7, email: 'member@example.com', displayName: 'Участник'),
    );
    var left = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Подробнее'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(FeedScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подробнее'));
      await tester.pumpAndSettle();
      expect(find.text('2/2 участника'), findsOneWidget);
      expect(find.text('• Команда набрана'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Покинуть команду'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(ProjectDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.text('Ты в команде'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Команда'), findsOneWidget);
      await tester.tap(find.text('Покинуть команду'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подтвердить'));
      await tester.pumpAndSettle();
      expect(find.text('Укажи причину'), findsOneWidget);
      expect(left, isFalse);
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(AlertDialog, 'Покинуть команду?'),
              matching: find.byType(TextFormField)),
          'Не успеваю');
      await tester.tap(find.text('Подтвердить'));
      await tester.pumpAndSettle();
      expect(left, isTrue);
      expect(find.text('Покинуть команду'), findsNothing);
      expect(find.text('Ты покинул команду'), findsWidgets);
      expect(find.text('1/2 участника'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('• Открыт'), -300,
          scrollable: find
              .descendant(
                  of: find.byType(ProjectDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.text('• Открыт'), findsOneWidget);
      expect(find.text('• Команда набрана'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              final currentProject = {
                ...project(2),
                'ownerId': 9,
                'currentMembers': left ? 1 : 2,
                'status': left ? 'Открыт' : 'Команда набрана',
                'myApplicationId': 8,
                'myApplicationStatus': left ? 'LEFT' : 'ACCEPTED',
              };
              if (request.url.path == '/api/projects') {
                return jsonResponse([currentProject]);
              }
              if (request.url.path == '/api/projects/3') {
                return jsonResponse(currentProject);
              }
              if (request.method == 'POST' &&
                  request.url.path == '/api/applications/8/leave') {
                expect(jsonDecode(request.body), {'reason': 'Не успеваю'});
                left = true;
                return http.Response('', 204);
              }
              return jsonResponse([]);
            }));
  });

  testWidgets(
      'accepted member can leave team from team members dialog on ProjectDetailsScreen',
      (tester) async {
    AuthService.instance.session = const AuthSession(
      token: 'test-token',
      user:
          AuthUser(id: 7, email: 'member@example.com', displayName: 'Участник'),
    );
    var left = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Подробнее'), 300,
          scrollable: find
              .descendant(
                  of: find.byType(FeedScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подробнее'));
      await tester.pumpAndSettle();
      final teamButton = find.widgetWithText(OutlinedButton, 'Команда');
      await tester.scrollUntilVisible(teamButton, 300,
          scrollable: find
              .descendant(
                  of: find.byType(ProjectDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      await tester.tap(teamButton);
      await tester.pumpAndSettle();
      final leaveInDialog = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Покинуть команду'));
      expect(leaveInDialog, findsOneWidget);
      await tester.tap(leaveInDialog);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(AlertDialog, 'Покинуть команду?'),
              matching: find.byType(TextFormField)),
          'Другие планы');
      await tester.tap(find.text('Подтвердить'));
      await tester.pumpAndSettle();
      expect(left, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Ты покинул команду'), findsWidgets);
      expect(find.text('1/2 участника'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              final currentProject = {
                ...project(2),
                'ownerId': 9,
                'currentMembers': left ? 1 : 2,
                'status': left ? 'Открыт' : 'Команда набрана',
                'myApplicationId': 8,
                'myApplicationStatus': left ? 'LEFT' : 'ACCEPTED',
              };
              if (request.url.path == '/api/projects') {
                return jsonResponse([currentProject]);
              }
              if (request.url.path == '/api/projects/3') {
                return jsonResponse(currentProject);
              }
              if (request.url.path == '/api/projects/3/members') {
                return jsonResponse([
                  {
                    'applicationId': 8,
                    'displayName': 'Участник',
                    'contacts': '@member',
                  }
                ]);
              }
              if (request.method == 'POST' &&
                  request.url.path == '/api/applications/8/leave') {
                expect(jsonDecode(request.body), {'reason': 'Другие планы'});
                left = true;
                return http.Response('', 204);
              }
              return jsonResponse([]);
            }));
  });
}
