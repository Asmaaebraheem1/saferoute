import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../storage/preferences.dart';
import 'api_exception.dart';

typedef TokenRefresher = Future<bool> Function();

/// Thin Dio wrapper: attaches the access token, unwraps the `{data: ...}` envelope
/// and refreshes the token pair exactly once on a 401.
class ApiClient {
  ApiClient({Dio? dio, required this.preferences, this.onAuthFailure})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: AppConfig.connectTimeout,
                receiveTimeout: AppConfig.receiveTimeout,
                headers: {'Accept': 'application/json'},
                contentType: 'application/json',
              ),
            );

  final Dio _dio;
  final Preferences preferences;
  final void Function()? onAuthFailure;

  Dio get raw => _dio;

  void setBaseUrl(String baseUrl) => _dio.options.baseUrl = baseUrl;

  Map<String, dynamic> get _localeHeaders =>
      {'X-Locale': preferences.locale.languageCode};

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    return _send(
      () => _dio.get<dynamic>(
        path,
        queryParameters: _clean(query),
        options: Options(headers: _localeHeaders),
      ),
    );
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) {
    return _send(
      () => _dio.post<dynamic>(
        path,
        data: body,
        queryParameters: _clean(query),
        options: Options(headers: _localeHeaders),
      ),
    );
  }

  Future<dynamic> patch(String path, {Object? body}) {
    return _send(
      () => _dio.patch<dynamic>(
        path,
        data: body,
        options: Options(headers: _localeHeaders),
      ),
    );
  }

  Future<dynamic> delete(String path) {
    return _send(
      () => _dio.delete<dynamic>(
        path,
        options: Options(headers: _localeHeaders),
      ),
    );
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? query) {
    if (query == null) return null;
    final result = <String, dynamic>{};
    query.forEach((key, value) {
      if (value != null && value != '') result[key] = value;
    });
    return result;
  }

  Future<dynamic> _send(
    Future<Response<dynamic>> Function() request, {
    bool retry = true,
  }) async {
    try {
      final response = await request();
      return _unwrap(response);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 && retry) {
        if (preferences.refreshToken != null) {
          final refreshed = await _refreshToken();
          if (refreshed) {
            return _send(request, retry: false);
          }
          onAuthFailure?.call();
        } else {
          // Nothing to trade for a new access token: drop the stale header and try once as a
          // guest so public endpoints (`/trips/plan`, `/predict`) still answer.
          await preferences.clearTokens();
          attachToken(null);
          return _send(request, retry: false);
        }
      }
      throw _mapError(error);
    }
  }

  dynamic _unwrap(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body.containsKey('data')) {
      return body['data'];
    }
    return body;
  }

  Future<bool> _refreshToken() async {
    final refresh = preferences.refreshToken;
    if (refresh == null) return false;
    try {
      final response = await _dio.post<dynamic>(
        '/auth/refresh',
        data: {'refresh_token': refresh},
        options: Options(headers: {'Authorization': 'Bearer $refresh'}),
      );
      final data = _unwrap(response) as Map<String, dynamic>?;
      if (data == null) return false;
      final accessToken = data['access_token'] as String;
      await preferences.saveTokens(
        accessToken: accessToken,
        refreshToken: data['refresh_token'] as String,
      );
      // The retried request reads the default header, so the new token has to go there too.
      // Saving it to Preferences alone left the expired header attached and the retry 401'd.
      attachToken(accessToken);
      return true;
    } on DioException {
      await preferences.clearTokens();
      attachToken(null);
      return false;
    }
  }

  ApiException _mapError(DioException error) {
    final response = error.response;
    if (response != null) {
      final body = response.data is Map
          ? (response.data as Map).cast<String, dynamic>()
          : null;
      return ApiException.fromResponse(response.statusCode, body);
    }
    return ApiException.network(error.message ?? 'Network error');
  }

  void attachToken(String? token) {
    if (token == null) {
      _dio.options.headers.remove('Authorization');
    } else {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }
}
