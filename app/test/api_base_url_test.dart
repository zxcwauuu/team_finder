import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamfinder/services/auth_service.dart';
import 'package:teamfinder/services/project_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('login and project requests use the same API base URL', () async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(AuthService.instance.logout);

    final requests = <Uri>[];
    await http.runWithClient(() async {
      await AuthService.instance.login(
        email: 'test@example.com',
        password: 'test-password',
      );
      final api = ProjectApi();
      addTearDown(api.dispose);
      expect(await api.getProjects(), isEmpty);
    },
        () => MockClient((request) async {
              requests.add(request.url);
              if (request.method == 'POST') {
                return http.Response(
                    jsonEncode({
                      'token': 'test-token',
                      'user': {
                        'id': 1,
                        'email': 'test@example.com',
                        'displayName': 'Test'
                      },
                    }),
                    200);
              }
              return http.Response('[]', 200);
            }));

    const configured = String.fromEnvironment('API_BASE_URL');
    final base = configured.isEmpty ? 'http://localhost:8080' : configured;
    final prefix = base.endsWith('/') ? base : '$base/';
    expect(requests, [
      Uri.parse('${prefix}api/auth/login'),
      Uri.parse('${prefix}api/projects'),
    ]);
  });
}
