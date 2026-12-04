import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teamfinder/services/auth_service.dart';
import 'package:teamfinder/services/project_api.dart';

void main() {
  final operations = <String, Future<Object?> Function(ProjectApi)>{
    'login': (_) => AuthService.instance
        .login(email: 'test@example.com', password: 'test-password'),
    'registration': (_) => AuthService.instance.register(
        email: 'test@example.com',
        password: 'test-password',
        displayName: 'Test'),
    'registrationVerify': (_) => AuthService.instance
        .verifyRegistration(email: 'test@example.com', code: '123456'),
    'registrationResend': (_) =>
        AuthService.instance.resendRegistrationCode(email: 'test@example.com'),
    'publication': (api) => api.createProject(
        title: 'Project',
        type: 'Pet-проект',
        description: 'Description',
        skills: ['Dart'],
        location: 'Online'),
    'application': (api) => api.createApplication(
        projectId: 1, about: 'Developer', skills: 'Dart', contacts: '@test'),
    'applicationStatus': (api) =>
        api.updateApplicationStatus(id: 1, status: 'ACCEPTED'),
    'profileUpdate': (_) => AuthService.instance
        .updateProfile(displayName: 'Test', about: 'Bio', skills: ['Dart']),
  };

  for (final operation in operations.entries) {
    testWidgets('${operation.key} ends after ten seconds without a response',
        (tester) async {
      final pending = Completer<http.Response>();
      final client = MockClient((_) => pending.future);
      final api = ProjectApi(client: client);
      addTearDown(api.dispose);
      Object? failure;
      final result = http.runWithClient(
          () =>
              operation.value(api).then<void>((_) {}, onError: (Object error) {
                failure = error;
              }),
          () => client);

      await tester.pump(const Duration(seconds: 9));
      expect(failure, isNull);
      await tester.pump(const Duration(seconds: 1));
      final failureAtDeadline = failure;
      pending.complete(http.Response('', 500));
      await result;
      expect(failureAtDeadline, isA<TimeoutException>());
    });
  }
}
