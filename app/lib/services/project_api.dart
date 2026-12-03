import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/project.dart';
import '../models/application.dart';
import '../models/team_member.dart';
import '../models/team_notification.dart';
import 'api_url.dart';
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

  static const _submissionTimeout = Duration(seconds: 10);
  final http.Client _client;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        ...AuthService.instance.authHeaders,
      };

  Future<List<Project>> getProjects() async {
    final response = await _client
        .get(apiUri('projects'), headers: _headers)
        .timeout(const Duration(seconds: 3));
    if (response.statusCode != 200) {
      await _throwForResponse(response, 'Не удалось загрузить проекты');
    }
    final json = jsonDecode(response.body) as List<dynamic>;
    return json
        .map((item) => Project.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Project> getProject(int id) async {
    final response = await _client
        .get(apiUri('projects/$id'), headers: _headers)
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      await _throwForResponse(response, 'Не удалось загрузить проект');
    }
    return Project.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Application?> createApplication({
    required int projectId,
    required String about,
    required String skills,
    required String contacts,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri('projects/$projectId/applications'),
            headers: _headers,
            body: jsonEncode(
                {'about': about, 'skills': skills, 'contacts': contacts}),
          )
          .timeout(_submissionTimeout);
      if (response.statusCode != 201) {
        await _throwForResponse(response, 'Не удалось отправить заявку');
      }
      return Application.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    } on TimeoutException {
      rethrow;
    } on ApiException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<void> withdrawApplication(int applicationId) async {
    final response = await _client
        .delete(apiUri('applications/$applicationId'), headers: _headers)
        .timeout(_submissionTimeout);
    if (response.statusCode != 204) {
      await _throwForResponse(response, 'Не удалось отозвать заявку');
    }
  }

  Future<List<Application>> getApplications() =>
      _getApplications('applications');

  Future<List<Application>> getMyApplications() =>
      _getApplications('users/me/applications');

  Future<List<TeamMember>> getTeamMembers(int projectId) => _getList(
      'projects/$projectId/members',
      'Не удалось загрузить участников',
      TeamMember.fromJson);

  Future<List<TeamNotification>> getNotifications() => _getList(
      'users/me/notifications',
      'Не удалось загрузить уведомления',
      TeamNotification.fromJson);

  Future<int> getUnreadNotificationsCount() async {
    final response = await _client
        .get(apiUri('users/me/notifications/unread-count'), headers: _headers)
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) return 0;
    final body = jsonDecode(response.body);
    if (body is Map<String, dynamic> && body['count'] is num) {
      return (body['count'] as num).toInt();
    }
    return 0;
  }

  Future<void> markNotificationsRead() async {
    final response = await _client
        .post(apiUri('users/me/notifications/read'), headers: _headers)
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 204 && response.statusCode != 200) {
      await _throwForResponse(response, 'Не удалось обновить уведомления');
    }
  }

  Future<void> removeMember(int applicationId, String reason) => _endMembership(
      applicationId, 'remove', reason, 'Не удалось исключить участника');

  Future<void> leaveTeam(int applicationId, String reason) => _endMembership(
      applicationId, 'leave', reason, 'Не удалось покинуть команду');

  Future<void> _endMembership(
      int id, String action, String reason, String fallback) async {
    final response = await _client
        .post(apiUri('applications/$id/$action'),
            headers: _headers, body: jsonEncode({'reason': reason}))
        .timeout(_submissionTimeout);
    if (response.statusCode != 204) {
      await _throwForResponse(response, fallback);
    }
  }

  Future<List<Application>> _getApplications(String path) =>
      _getList(path, 'Не удалось загрузить заявки', Application.fromJson);

  Future<List<T>> _getList<T>(String path, String fallback,
      T Function(Map<String, dynamic>) fromJson) async {
    final response = await _client
        .get(apiUri(path), headers: _headers)
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      await _throwForResponse(response, fallback);
    }
    final json = jsonDecode(response.body) as List<dynamic>;
    return json.map((item) => fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<List<Project>> getMyProjects() async {
    final response = await _client
        .get(apiUri('users/me/projects'), headers: _headers)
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
    String? deadline,
    int maxMembers = 4,
  }) async {
    try {
      final normalizedDeadline = deadline?.trim();
      final response = await _client
          .post(
            apiUri('projects'),
            headers: _headers,
            body: jsonEncode({
              'title': title,
              'type': type,
              'description': description,
              'skills': skills,
              'location': location,
              if (normalizedDeadline != null && normalizedDeadline.isNotEmpty)
                'deadline': normalizedDeadline,
              'maxMembers': maxMembers,
            }),
          )
          .timeout(_submissionTimeout);
      if (response.statusCode != 201) {
        await _throwForResponse(response, 'Не удалось создать проект');
      }
      return Project.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    } on TimeoutException {
      rethrow;
    } on ApiException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<Project> updateProject({
    required int id,
    required String title,
    required String type,
    required String description,
    required List<String> skills,
    required String location,
    String? deadline,
    required int maxMembers,
  }) async {
    final normalizedDeadline = deadline?.trim();
    final response = await _client
        .put(
          apiUri('projects/$id'),
          headers: _headers,
          body: jsonEncode({
            'title': title,
            'type': type,
            'description': description,
            'skills': skills,
            'location': location,
            'deadline': normalizedDeadline == null || normalizedDeadline.isEmpty
                ? null
                : normalizedDeadline,
            'maxMembers': maxMembers,
          }),
        )
        .timeout(_submissionTimeout);
    if (response.statusCode != 200) {
      await _throwForResponse(response, 'Не удалось сохранить проект');
    }
    return Project.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Project> updateProjectStatus({
    required int id,
    required String status,
  }) async {
    final response = await _client
        .patch(
          apiUri('projects/$id/status'),
          headers: _headers,
          body: jsonEncode({'status': status}),
        )
        .timeout(_submissionTimeout);
    if (response.statusCode != 200) {
      await _throwForResponse(response, 'Не удалось изменить статус проекта');
    }
    return Project.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> deleteProject(int id) async {
    final response = await _client
        .delete(apiUri('projects/$id'), headers: _headers)
        .timeout(_submissionTimeout);
    if (response.statusCode != 204) {
      await _throwForResponse(response, 'Не удалось удалить проект');
    }
  }

  Future<bool> updateApplicationStatus(
      {required int id, required String status}) async {
    try {
      final response = await _client
          .patch(
            apiUri('applications/$id/status'),
            headers: _headers,
            body: jsonEncode({'status': status}),
          )
          .timeout(_submissionTimeout);
      if (response.statusCode != 200) {
        await _throwForResponse(response, 'Не удалось изменить статус заявки');
      }
      return true;
    } on TimeoutException {
      rethrow;
    } on ApiException {
      rethrow;
    } catch (_) {
      return false;
    }
  }

  void dispose() => _client.close();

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
