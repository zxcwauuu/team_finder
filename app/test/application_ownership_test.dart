// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamfinder/main.dart';
import 'package:teamfinder/models/auth_session.dart';
import 'package:teamfinder/models/project.dart';
import 'package:teamfinder/services/auth_service.dart';

void main() {
  testWidgets('a full team hides the application form', (tester) async {
    final project = Project.fromJson({
      'id': 1,
      'ownerId': 7,
      'title': 'Full project',
      'type': 'Pet-проект',
      'author': 'Owner',
      'currentMembers': 2,
      'maxMembers': 2,
      'description': 'Description',
      'skills': ['Dart'],
      'location': 'Онлайн',
    });
    await tester
        .pumpWidget(MaterialApp(home: ProjectDetailsScreen(project: project)));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Команда набрана'), findsOneWidget);
    expect(find.text('Подать заявку'), findsNothing);
  });

  testWidgets('project owner cannot open the application form', (tester) async {
    AuthService.instance.session = const AuthSession(
      token: 'test-token',
      user: AuthUser(id: 7, email: 'owner@example.com', displayName: 'Owner'),
    );
    addTearDown(() => AuthService.instance.session = null);
    final project = Project.fromJson({
      'id': 1,
      'ownerId': 7,
      'title': 'Own project',
      'type': 'Pet-проект',
      'author': 'Owner',
      'currentMembers': 1,
      'maxMembers': 4,
      'description': 'Description',
      'skills': ['Dart'],
      'location': 'Онлайн',
    });
    await tester
        .pumpWidget(MaterialApp(home: ProjectDetailsScreen(project: project)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Это твой проект'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Подать заявку'), findsNothing);
    expect(find.text('Это твой проект'), findsOneWidget);
  });
}
