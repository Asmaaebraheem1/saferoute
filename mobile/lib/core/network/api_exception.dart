/// Typed failure carrying the backend error code (`not_found`, `rate_limited`, ...).
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details = const {},
    this.isNetwork = false,
  });

  final String code;
  final String message;
  final int? statusCode;
  final Map<String, dynamic> details;
  final bool isNetwork;

  bool get isUnauthorized => statusCode == 401;
  bool get isModelUnavailable => code == 'model_unavailable';

  factory ApiException.network(String message) {
    return ApiException(
      code: 'network_error',
      message: message,
      isNetwork: true,
    );
  }

  factory ApiException.fromResponse(int? status, Map<String, dynamic>? body) {
    final error = (body?['error'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    return ApiException(
      code: (error['code'] ?? 'unknown_error').toString(),
      message: (error['message'] ?? 'Request failed').toString(),
      statusCode: status,
      details: (error['details'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}
