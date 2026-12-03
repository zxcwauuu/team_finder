import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_session.dart';
import 'api_url.dart';
import 'project_api.dart';

class AuthService extends ChangeNotifier {
  AuthService._();

  static final instance = AuthService._();
  static const _sessionKey = 'teamfinder_auth_session';
  static const _authTimeout = Duration(seconds: 10);

  AuthSession? session;

  Map<String, String> get authHeaders => {
        if (session != null) 'Authorization': 'Bearer ${session!.token}',
      };

  Future<AuthSession?> restoreSession() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_sessionKey);
    if (raw == null) return null;
    try {
      session = AuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await logout();
      return null;
    }
    await refreshProfile();
    return session;
  }

  Future<AuthUser?> refreshProfile() async {
    final current = session;
    if (current == null) return null;
    try {
      final response = await http
          .get(apiUri('users/me'), headers: authHeaders)
          .timeout(_authTimeout);
      if (response.statusCode == 401 || response.statusCode == 404) {
        await logout();
        return null;
      }
      if (response.statusCode != 200) {
        return session?.user;
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> || body['id'] is! int) {
        return session?.user;
      }
      final user = AuthUser.fromJson(body);
      final updatedPayload = {
        'token': current.token,
        'user': {
          'id': user.id,
          'email': user.email,
          'displayName': user.displayName,
          'about': user.about,
          'skills': user.skills,
          'contacts': user.contacts,
        },
      };
      session = AuthSession.fromJson(updatedPayload);
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_sessionKey, jsonEncode(updatedPayload));
      notifyListeners();
      return user;
    } catch (_) {
      return session?.user;
    }
  }

  Future<AuthSession> register(
      {required String email,
      required String password,
      required String displayName}) async {
    final response = await http
        .post(
          apiUri('auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
            'displayName': displayName
          }),
        )
        .timeout(_authTimeout);
    return _saveResponse(response);
  }

  Future<AuthSession> login(
      {required String email, required String password}) async {
    final response = await http
        .post(
          apiUri('auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(_authTimeout);
    return _saveResponse(response);
  }

  Future<void> logout() async {
    session = null;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_sessionKey);
    notifyListeners();
  }

  Future<AuthUser> updateProfile({
    required String displayName,
    required String about,
    required List<String> skills,
    String contacts = '',
  }) async {
    final response = await http
        .put(
          apiUri('users/me'),
          headers: {'Content-Type': 'application/json', ...authHeaders},
          body: jsonEncode({
            'displayName': displayName,
            'about': about,
            'skills': skills,
            'contacts': contacts,
          }),
        )
        .timeout(_authTimeout);
    if (response.statusCode == 401) {
      await logout();
    }
    if (response.statusCode != 200) {
      final message = _extractErrorMessage(
        response,
        fallback: response.statusCode == 401
            ? 'Сессия завершена. Войди заново'
            : 'Не удалось сохранить профиль',
      );
      throw ApiException(response.statusCode, message);
    }
    final user =
        AuthUser.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    final current = session;
    if (current == null) throw const ApiException(401, 'Сессия завершена');
    final body = {
      'token': current.token,
      'user': {
        'id': user.id,
        'email': user.email,
        'displayName': user.displayName,
        'about': user.about,
        'skills': user.skills,
        'contacts': user.contacts,
      },
    };
    session = AuthSession.fromJson(body);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_sessionKey, jsonEncode(body));
    notifyListeners();
    return user;
  }

  Future<AuthSession> _saveResponse(http.Response response) async {
    if (response.statusCode != 200 && response.statusCode != 201) {
      final fallback = switch (response.statusCode) {
        401 => 'Неверный email или пароль',
        409 => 'Email уже зарегистрирован',
        400 => 'Проверь корректность введённых данных',
        429 => 'Слишком много попыток. Попробуй позже.',
        _ => 'Не удалось выполнить запрос',
      };
      throw ApiException(
        response.statusCode,
        _extractErrorMessage(response, fallback: fallback),
      );
    }
    final dynamic parsed;
    try {
      parsed = jsonDecode(response.body);
    } catch (_) {
      throw const ApiException(500, 'Некорректный ответ сервера');
    }
    if (parsed is! Map<String, dynamic>) {
      throw const ApiException(500, 'Некорректный ответ сервера');
    }
    final nextSession = AuthSession.fromJson(parsed);
    session = nextSession;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_sessionKey, jsonEncode(parsed));
    notifyListeners();
    return nextSession;
  }

  String _extractErrorMessage(
    http.Response response, {
    required String fallback,
  }) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> &&
          decoded['message'] is String &&
          (decoded['message'] as String).trim().isNotEmpty) {
        return decoded['message'] as String;
      }
    } catch (_) {
      // Keep the fallback when the server response is not JSON.
    }
    return fallback;
  }
}
