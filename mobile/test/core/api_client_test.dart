import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/network/api_client.dart';
import 'package:saferoute/core/network/api_exception.dart';
import 'package:saferoute/core/storage/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records every request and answers from a switchboard, so the refresh/retry flow can be
/// asserted on the headers the server would actually see.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> seen = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    seen.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

const _unauthorized = {
  'error': {'code': 'unauthorized', 'message': 'Token has expired'},
};

ApiClient _client(_Adapter adapter, Preferences preferences) {
  final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api/v1'));
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, preferences: preferences);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a 401 refreshes once and retries with the NEW access token', () async {
    final preferences = await Preferences.create();
    await preferences.saveTokens(
      accessToken: 'old-access',
      refreshToken: 'old-refresh',
    );

    final adapter = _Adapter((options) async {
      final auth = options.headers['Authorization'];
      if (options.path == '/auth/refresh') {
        return _json(200, {
          'data': {
            'access_token': 'new-access',
            'refresh_token': 'new-refresh',
          },
        });
      }
      if (auth == 'Bearer new-access') {
        return _json(200, {
          'data': {'routes': []},
        });
      }
      return _json(401, _unauthorized);
    });

    final api = _client(adapter, preferences)..attachToken('old-access');
    final data = await api.post('/trips/plan', body: {'transport_mode': 'car'});

    expect(data, {'routes': []});
    expect(adapter.seen.map((r) => r.path).toList(), [
      '/trips/plan',
      '/auth/refresh',
      '/trips/plan',
    ]);
    expect(adapter.seen.last.headers['Authorization'], 'Bearer new-access');
    expect(preferences.accessToken, 'new-access');
    expect(preferences.refreshToken, 'new-refresh');
  });

  test('a failed refresh clears the stale header and reports the error',
      () async {
    final preferences = await Preferences.create();
    await preferences.saveTokens(
      accessToken: 'old-access',
      refreshToken: 'dead-refresh',
    );

    final adapter = _Adapter((options) async {
      if (options.path == '/auth/refresh') {
        return _json(401, _unauthorized);
      }
      return _json(401, _unauthorized);
    });

    final api = _client(adapter, preferences)..attachToken('old-access');

    await expectLater(
      api.post('/trips/plan', body: const {}),
      throwsA(isA<ApiException>()),
    );
    expect(adapter.seen.map((r) => r.path).toList(), [
      '/trips/plan',
      '/auth/refresh',
    ]);
    expect(api.raw.options.headers.containsKey('Authorization'), isFalse);
    expect(preferences.accessToken, isNull);
    expect(preferences.refreshToken, isNull);
  });

  test('a 401 with no refresh token retries once as a guest', () async {
    final preferences = await Preferences.create();
    final adapter = _Adapter((options) async {
      if (options.headers.containsKey('Authorization')) {
        return _json(401, _unauthorized);
      }
      return _json(200, {
        'data': {'risk_score': 12.5},
      });
    });

    final api = _client(adapter, preferences)..attachToken('stale-access');
    final data = await api.post('/predict', body: const {'hour': 14});

    expect(data, {'risk_score': 12.5});
    expect(adapter.seen.length, 2);
    expect(adapter.seen.last.headers.containsKey('Authorization'), isFalse);
    expect(api.raw.options.headers.containsKey('Authorization'), isFalse);
  });

  test('requests carry the saved locale as X-Locale', () async {
    final preferences = await Preferences.create();
    await preferences.setLocale('ar');
    final adapter = _Adapter((options) async => _json(200, {'data': {}}));
    final api = _client(adapter, preferences);

    await api.get('/hotspots');
    expect(adapter.seen.single.headers['X-Locale'], 'ar');

    await preferences.setLocale('en');
    await api.get('/areas');
    expect(adapter.seen.last.headers['X-Locale'], 'en');
  });
}
