import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_session.dart';

class AuthService extends ChangeNotifier {
  AuthService._();

  static final instance = AuthService._();
  static final _baseUrl = Uri.parse('http://localhost:8080/api');
  static const _sessionKey = 'teamfinder_auth_session';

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
    final response = await http.post(
      _baseUrl.resolve('/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(
          {'email': email, 'password': password, 'displayName': displayName}),
    );
    return _saveResponse(response);
  }

  Future<AuthSession> login(
      {required String email, required String password}) async {
    final response = await http.post(
      _baseUrl.resolve('/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    return _saveResponse(response);
  }

  Future<void> logout() async {
    session = null;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_sessionKey);
    notifyListeners();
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
