import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/project.dart';
import '../models/application.dart';
import 'auth_service.dart';

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class ProjectApi {
  ProjectApi({http.Client? client}) : _client = client ?? http.Client();

  static final _baseUrl = Uri.parse('http://localhost:8080/api');
  final http.Client _client;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        ...AuthService.instance.authHeaders,
      };

  Future<List<Project>> getProjects() async {
    try {
      final response = await _client
          .get(_baseUrl.resolve('/api/projects'), headers: _headers)
          .timeout(const Duration(seconds: 3));
      if (response.statusCode != 200) {
        if (_isAuthFailure(response)) {
          await _throwForResponse(response, 'Не удалось загрузить проекты');
        }
        return Project.demoProjects;
      }
      final json = jsonDecode(response.body) as List<dynamic>;
      return json
          .map((item) => Project.fromJson(item as Map<String, dynamic>))
          .toList();
    } on ApiException {
      rethrow;
    } catch (_) {
      return Project.demoProjects;
    }
  }

  Future<bool> createApplication({
    required int projectId,
    required String about,
    required String skills,
    required String contacts,
  }) async {
    try {
      final response = await _client.post(
        _baseUrl.resolve('/api/projects/$projectId/applications'),
        headers: _headers,
        body: jsonEncode(
            {'about': about, 'skills': skills, 'contacts': contacts}),
      );
      if (response.statusCode != 201) {
        await _throwForResponse(response, 'Не удалось отправить заявку');
      }
      return true;
    } on ApiException {
      rethrow;
    } catch (_) {
      return false;
    }
  }

  Future<List<Application>> getApplications() =>
      _getApplications('/api/applications');

  Future<List<Application>> getMyApplications() =>
      _getApplications('/api/users/me/applications');

  Future<List<Application>> _getApplications(String path) async {
    final response = await _client
        .get(_baseUrl.resolve(path), headers: _headers)
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      await _throwForResponse(response, 'Не удалось загрузить заявки');
    }
    final json = jsonDecode(response.body) as List<dynamic>;
    return json
        .map((item) => Application.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<Project>> getMyProjects() async {
    final response = await _client
        .get(_baseUrl.resolve('/api/users/me/projects'), headers: _headers)
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      await _throwForResponse(response, 'Не удалось загрузить проекты');
    }
    final json = jsonDecode(response.body) as List<dynamic>;
    return json
        .map((item) => Project.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Project?> createProject({
    required String title,
    required String type,
    required String description,
    required List<String> skills,
    required String location,
    int maxMembers = 4,
  }) async {
    try {
      final response = await _client.post(
        _baseUrl.resolve('/api/projects'),
        headers: _headers,
        body: jsonEncode({
          'title': title,
          'type': type,
          'description': description,
          'skills': skills,
          'location': location,
          'maxMembers': maxMembers,
        }),
      );
      if (response.statusCode != 201) {
        await _throwForResponse(response, 'Не удалось создать проект');
      }
      return Project.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<bool> updateApplicationStatus(
      {required int id, required String status}) async {
    try {
      final response = await _client.patch(
        _baseUrl.resolve('/api/applications/$id/status'),
        headers: _headers,
        body: jsonEncode({'status': status}),
      );
      if (response.statusCode != 200) {
        await _throwForResponse(response, 'Не удалось изменить статус заявки');
      }
      return true;
    } on ApiException {
      rethrow;
    } catch (_) {
      return false;
    }
  }

  void dispose() => _client.close();

  bool _isAuthFailure(http.Response response) =>
      response.statusCode == 401 || response.statusCode == 403;

  Future<Never> _throwForResponse(
      http.Response response, String fallbackMessage) async {
    if (response.statusCode == 401) {
      await AuthService.instance.logout();
    }
    var message = fallbackMessage;
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic> && body['message'] is String) {
        message = body['message'] as String;
      }
    } catch (_) {
      // Keep the fallback when the server response is not JSON.
    }
    throw ApiException(response.statusCode, message);
  }
}
