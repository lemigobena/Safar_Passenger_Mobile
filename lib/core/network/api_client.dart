import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'socket_error.dart';

/// Base typed exception for Safar API errors.
class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;
  final Map<String, dynamic>? details;

  const ApiException(
    this.message, {
    this.code,
    this.statusCode,
    this.details,
  });

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, code: $code, message: $message)';
}

/// 401 — missing or expired JWT.
class UnauthorizedException extends ApiException {
  const UnauthorizedException(super.message, {super.code, super.details})
      : super(statusCode: 401);
}

/// 403 — forbidden (e.g. `PAY_AT_STATION_NOT_ALLOWED`).
class ForbiddenException extends ApiException {
  const ForbiddenException(super.message, {super.code, super.details})
      : super(statusCode: 403);
}

/// 409 — conflict (e.g. `SEAT_ALREADY_LOCKED`, `SEAT_ALREADY_BOOKED`).
class ConflictException extends ApiException {
  const ConflictException(super.message, {super.code, super.details})
      : super(statusCode: 409);
}

/// 410 — resource expired (e.g. `RESERVATION_LOCK_EXPIRED`).
class GoneException extends ApiException {
  const GoneException(super.message, {super.code, super.details})
      : super(statusCode: 410);
}

/// 423 / 429 — temporary login lockout after repeated failures.
class LockoutException extends ApiException {
  final Duration? retryAfter;

  const LockoutException(
    super.message, {
    super.code,
    super.statusCode,
    super.details,
    this.retryAfter,
  });
}

/// Connectivity / timeout error.
class OfflineException extends ApiException {
  const OfflineException([
    super.message = 'Unable to reach Safar servers. Check your connection.',
  ]) : super(code: 'OFFLINE');
}

typedef TokenProvider = String? Function();
typedef UnauthorizedCallback = void Function();
typedef DelayFn = Future<void> Function(Duration delay);

/// Lightweight HTTP client for `Safar_Backend` `{ success, data, error }` envelope.
///
/// - Attaches `Authorization: Bearer <token>` when present.
/// - Retries safe `GET` requests with exponential backoff (`500ms`, `1s`, `2s`).
/// - Never blind-retries mutations (`POST`, `PATCH`, `DELETE`).
class ApiClient {
  final String baseUrl;
  final http.Client _client;
  final TokenProvider? _tokenProvider;
  final UnauthorizedCallback? _onUnauthorized;
  final Duration timeout;
  final List<Duration> retryDelays;
  final DelayFn _delay;

  ApiClient({
    String? baseUrl,
    http.Client? client,
    TokenProvider? tokenProvider,
    UnauthorizedCallback? onUnauthorized,
    this.timeout = AppConfig.requestTimeout,
    this.retryDelays = AppConfig.getRetryDelays,
    DelayFn? delayFn,
  })  : baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(RegExp(r'/$'), ''),
        _client = client ?? http.Client(),
        _tokenProvider = tokenProvider,
        _onUnauthorized = onUnauthorized,
        _delay = delayFn ?? Future<void>.delayed;

  Future<dynamic> get(
    String path, {
    Map<String, String?>? query,
    bool retryOnFailure = true,
  }) async {
    final uri = _buildUri(path, query);
    final maxAttempts = retryOnFailure ? retryDelays.length + 1 : 1;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final response =
            await _client.get(uri, headers: _headers()).timeout(timeout);
        return _parseResponse(response);
      } on TimeoutException {
        if (attempt < maxAttempts - 1) {
          await _delay(retryDelays[attempt]);
          continue;
        }
        throw const OfflineException('Request timed out. Please retry.');
      } on http.ClientException {
        if (attempt < maxAttempts - 1) {
          await _delay(retryDelays[attempt]);
          continue;
        }
        throw const OfflineException();
      } catch (error) {
        if (isSocketException(error)) {
          if (attempt < maxAttempts - 1) {
            await _delay(retryDelays[attempt]);
            continue;
          }
          throw const OfflineException();
        }
        rethrow;
      }
    }

    throw const OfflineException();
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _sendMutation(
      () => _client.post(
        _buildUri(path),
        headers: _headers(hasJsonBody: true),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _sendMutation(
      () => _client.patch(
        _buildUri(path),
        headers: _headers(hasJsonBody: true),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> delete(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _sendMutation(
      () => _client.delete(
        _buildUri(path),
        headers: _headers(hasJsonBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> _sendMutation(Future<http.Response> Function() send) async {
    try {
      final response = await send().timeout(timeout);
      return _parseResponse(response);
    } on TimeoutException {
      throw const OfflineException('Request timed out. Please retry.');
    } on http.ClientException {
      throw const OfflineException();
    } catch (error) {
      if (isSocketException(error)) {
        throw const OfflineException();
      }
      rethrow;
    }
  }

  Uri _buildUri(String path, [Map<String, String?>? query]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final filteredQuery = query == null
        ? null
        : <String, String>{
            for (final entry in query.entries)
              if (entry.value != null && entry.value!.isNotEmpty)
                entry.key: entry.value!,
          };
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (filteredQuery == null || filteredQuery.isEmpty) return uri;
    return uri.replace(queryParameters: filteredQuery);
  }

  Map<String, String> _headers({bool hasJsonBody = false}) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (hasJsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    final token = _tokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  dynamic _parseResponse(http.Response response) {
    Map<String, dynamic>? envelope;
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          envelope = decoded;
        }
      } catch (_) {
        // Non-JSON response falls back to status message below.
      }
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      if (envelope != null && envelope.containsKey('success')) {
        if (envelope['success'] == true) {
          return envelope['data'];
        }
        throw _mapError(status, envelope, response.headers);
      }
      return envelope ?? response.body;
    }

    throw _mapError(status, envelope, response.headers);
  }

  ApiException _mapError(
    int status,
    Map<String, dynamic>? envelope,
    Map<String, String> headers,
  ) {
    String message = 'Request failed ($status).';
    String? code;
    Map<String, dynamic>? details;

    final err = envelope?['error'];
    if (err is Map<String, dynamic>) {
      message = (err['message'] as String?) ?? message;
      code = err['code'] as String?;
      final nestedDetails = err['details'];
      details = nestedDetails is Map<String, dynamic> ? nestedDetails : err;
    } else if (err is String && err.isNotEmpty) {
      message = err;
    } else if (envelope?['message'] is String) {
      message = envelope!['message'] as String;
    }

    switch (status) {
      case 401:
        _onUnauthorized?.call();
        return UnauthorizedException(message, code: code, details: details);
      case 403:
        if (code == 'ACCOUNT_LOCKED') {
          final lockedUntilRaw = details?['lockedUntil'] as String?;
          final lockedUntil =
              lockedUntilRaw != null ? DateTime.tryParse(lockedUntilRaw) : null;
          final remaining = lockedUntil?.difference(DateTime.now());
          return LockoutException(
            message,
            code: code,
            statusCode: status,
            details: details,
            retryAfter:
                remaining != null && !remaining.isNegative ? remaining : null,
          );
        }
        return ForbiddenException(message, code: code, details: details);
      case 409:
        return ConflictException(message, code: code, details: details);
      case 410:
        return GoneException(message, code: code, details: details);
      case 423:
      case 429:
        final retryAfterSeconds =
            int.tryParse(headers['retry-after'] ?? '') ??
                (details?['retryAfterSeconds'] as num?)?.toInt();
        return LockoutException(
          message,
          code: code,
          statusCode: status,
          details: details,
          retryAfter: retryAfterSeconds != null
              ? Duration(seconds: retryAfterSeconds)
              : null,
        );
      default:
        return ApiException(
          message,
          code: code,
          statusCode: status,
          details: details,
        );
    }
  }

  void close() => _client.close();
}
