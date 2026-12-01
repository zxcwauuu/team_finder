import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_session.dart';
import 'api_url.dart';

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
      return session;
    } catch (_) {
      await logout();
      return null;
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
  }) async {
    final response = await http.put(
      apiUri('users/me'),
      headers: {'Content-Type': 'application/json', ...authHeaders},
      body: jsonEncode({
        'displayName': displayName,
        'about': about,
        'skills': skills,
      }),
    );
    if (response.statusCode == 401) {
      await logout();
    }
    if (response.statusCode != 200) {
      var message = 'Не удалось сохранить профиль';
      try {
        final body = jsonDecode(response.body);
        if (body is Map<String, dynamic> && body['message'] is String) {
          message = body['message'] as String;
        }
      } catch (_) {
        // Keep the fallback when the server response is not JSON.
      }
      throw Exception(message);
    }
    final user =
        AuthUser.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    final current = session;
    if (current == null) throw Exception('Сессия завершена');
    final body = {
      'token': current.token,
      'user': {
        'id': user.id,
        'email': user.email,
        'displayName': user.displayName,
        'about': user.about,
        'skills': user.skills,
      },
    };
    session = AuthSession.fromJson(body);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_sessionKey, jsonEncode(body));
    notifyListeners();
    return user;
  }

  Future<AuthSession> _saveResponse(http.Response response) async {
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(body['message'] ?? 'Не удалось выполнить запрос');
    }
    final nextSession = AuthSession.fromJson(body);
    session = nextSession;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_sessionKey, jsonEncode(body));
    notifyListeners();
    return nextSession;
  }
}
