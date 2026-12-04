import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/network/api_exception.dart';

void main() {
  test('reads the documented error envelope', () {
    final error = ApiException.fromResponse(422, {
      'error': {
        'code': 'validation_error',
        'message': 'Request validation failed',
        'details': {'hour': 'must be <= 23'},
      },
    });
    expect(error.code, 'validation_error');
    expect(error.statusCode, 422);
    expect(error.details['hour'], 'must be <= 23');
  });

  test('tolerates a body without an envelope', () {
    final error = ApiException.fromResponse(500, null);
    expect(error.code, 'unknown_error');
    expect(error.isUnauthorized, isFalse);
  });

  test('flags auth, model and network failures', () {
    expect(
      const ApiException(
        code: 'x',
        message: 'y',
        statusCode: 401,
      ).isUnauthorized,
      isTrue,
    );
    expect(
      const ApiException(
        code: 'model_unavailable',
        message: 'y',
      ).isModelUnavailable,
      isTrue,
    );
    expect(ApiException.network('down').isNetwork, isTrue);
    expect(ApiException.network('down').toString(), contains('network_error'));
  });
}
