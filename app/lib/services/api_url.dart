import 'package:flutter/foundation.dart';

final _apiBaseUrl = _resolveApiBaseUrl();

Uri apiUri(String path) => _apiBaseUrl.resolve('api/$path');

Uri _resolveApiBaseUrl() {
  const configured = String.fromEnvironment('API_BASE_URL');
  if (configured.isNotEmpty) {
    final uri = Uri.tryParse(configured);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw StateError('API_BASE_URL должен быть абсолютным URL сервера.');
    }
    return uri.path.endsWith('/') ? uri : uri.replace(path: '${uri.path}/');
  }

  if (!kReleaseMode) return Uri.parse('http://localhost:8080/');
  if (kIsWeb) return Uri.base.resolve('/');
  throw StateError('Укажите API_BASE_URL при сборке приложения.');
}
