import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';

final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
});

/// Error returned by the backend (ApiError) or a network failure, in UI-friendly form.
class ApiException implements Exception {
  ApiException(this.message, {this.status, this.fieldErrors = const {}});

  final String message;
  final int? status;

  /// Field name (without "details." prefix) -> message.
  final Map<String, String> fieldErrors;

  bool get isConflict => status == 409;

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final res = error.response;
      final data = res?.data;
      if (data is Map) {
        final fe = <String, String>{};
        final raw = data['fieldErrors'];
        if (raw is Map) {
          raw.forEach(
            (k, v) =>
                fe[k.toString().replaceFirst('details.', '')] = v.toString(),
          );
        }
        return ApiException(
          (data['message'] ?? 'Request failed').toString(),
          status: res?.statusCode,
          fieldErrors: fe,
        );
      }
      if (res == null) {
        return ApiException('Cannot reach the server. Is the backend running?');
      }
      return ApiException(
        'Request failed (${res.statusCode})',
        status: res.statusCode,
      );
    }
    return ApiException(error.toString());
  }

  @override
  String toString() => message;
}
