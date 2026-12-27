/// Klient HTTP publicznego API Centralnego Rejestru Umów (rejestrumow.gov.pl).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/contract.dart';
import '../models/search_criteria.dart';
import 'cru_exceptions.dart';

class CruApiClient {
  CruApiClient({
    String baseUrl = defaultBaseUrl,
    this.timeout = const Duration(seconds: 30),
    this.maxRetries = 4,
    this.backoffFactor = const Duration(seconds: 1),
    this.maxRetryAfter = const Duration(seconds: 60),
    this.minRequestInterval = const Duration(milliseconds: 500),
    String? userAgent,
    http.Client? httpClient,
    Random? random,
    Future<void> Function(Duration)? sleepFn,
  })  : baseUrl = _normalizeBaseUrl(baseUrl),
        userAgent = userAgent ?? 'cru-mobile/1.0.0 (Flutter; publiczne API CRU)',
        _client = httpClient ?? http.Client(),
        _ownsClient = httpClient == null,
        _random = random ?? Random(),
        _sleep = sleepFn ?? Future<void>.delayed;

  static const String defaultBaseUrl = 'https://rejestrumow.gov.pl/api-dp/v1';
  static const int maxPageSize = 50;
  static const int maxSearchOffset = 10000;
  static const String _rateLimitMarker = 'Przekroczono limit';

  String baseUrl;
  Duration timeout;
  int maxRetries;
  Duration backoffFactor;
  Duration maxRetryAfter;
  Duration minRequestInterval;
  String userAgent;

  final http.Client _client;
  final bool _ownsClient;
  final Random _random;
  final Future<void> Function(Duration) _sleep;

  DateTime? _lastRequestAt;
  Future<void> _throttleQueue = Future<void>.value();

  static String _normalizeBaseUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  void updateConfig({
    String? baseUrl,
    Duration? minRequestInterval,
    String? userAgent,
  }) {
    if (baseUrl != null) {
      this.baseUrl = _normalizeBaseUrl(baseUrl);
    }
    if (minRequestInterval != null) {
      this.minRequestInterval = minRequestInterval;
    }
    if (userAgent != null && userAgent.trim().isNotEmpty) {
      this.userAgent = userAgent.trim();
    }
  }

  Future<SearchPageResult> search(
    CruSearchCriteria criteria, {
    int limit = 20,
    int offset = 0,
  }) async {
    final clampedLimit = limit.clamp(1, maxPageSize);
    final clampedOffset = offset < 0 ? 0 : offset;
    final body = criteria.toApiBody();

    final data = await _request(
      'POST',
      '/agreements/search',
      queryParams: {
        'offset': clampedOffset.toString(),
        'limit': clampedLimit.toString(),
      },
      jsonBody: body,
    );

    final rawContent = data['content'];
    final contracts = rawContent is List
        ? rawContent
            .whereType<Map<String, dynamic>>()
            .map(Contract.fromSummaryJson)
            .toList()
        : <Contract>[];

    final rawTotalMatching = data['totalMatchingElements'];
    final rawTotalElements = data['totalElements'];
    return SearchPageResult(
      contracts: contracts,
      offset: clampedOffset,
      limit: clampedLimit,
      totalMatchingElements: _asInt(rawTotalMatching),
      totalElements: _asInt(rawTotalElements),
    );
  }

  Future<int> count(CruSearchCriteria criteria) async {
    final result = await search(criteria, limit: 1, offset: 0);
    return result.totalMatchingElements ?? 0;
  }

  Future<Contract> getAgreement(String idUmowy) async {
    final trimmed = idUmowy.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Identyfikator umowy nie może być pusty.');
    }
    final encodedId = Uri.encodeComponent(trimmed);
    final data = await _request('GET', '/agreement/$encodedId');
    return Contract.fromDetailJson(data);
  }

  Future<void> _throttle() {
    if (minRequestInterval <= Duration.zero) {
      return Future<void>.value();
    }
    final next = _throttleQueue.then((_) async {
      final now = DateTime.now();
      if (_lastRequestAt != null) {
        final elapsed = now.difference(_lastRequestAt!);
        if (elapsed < minRequestInterval) {
          await _sleep(minRequestInterval - elapsed);
        }
      }
      _lastRequestAt = DateTime.now();
    });
    _throttleQueue = next.catchError((_) {});
    return next;
  }

  static bool _isRateLimited(int statusCode, dynamic payload, String text) {
    if (statusCode == 429) return true;
    if (statusCode == 200) {
      if (payload is Map<String, dynamic> &&
          !payload.containsKey('content') &&
          !payload.containsKey('idUmowy')) {
        final errText =
            '${payload['error'] ?? ''} ${payload['message'] ?? ''}';
        return errText.contains(_rateLimitMarker);
      }
      return false;
    }
    return text.contains(_rateLimitMarker);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? queryParams,
    Map<String, dynamic>? jsonBody,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: queryParams,
    );

    CruException? lastError;

    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      await _throttle();

      http.Response response;
      var retryable = false;

      try {
        final headers = <String, String>{
          'Accept': 'application/json',
          'User-Agent': userAgent,
        };
        if (method == 'POST') {
          headers['Content-Type'] = 'application/json; charset=utf-8';
          response = await _client
              .post(
                uri,
                headers: headers,
                body: jsonEncode(jsonBody ?? const <String, dynamic>{}),
              )
              .timeout(timeout);
        } else {
          response = await _client.get(uri, headers: headers).timeout(timeout);
        }
      } on TimeoutException catch (e) {
        lastError = CruTimeoutException(
          'Przekroczono limit czasu żądania $method $path: $e',
        );
        retryable = true;
        if (attempt >= maxRetries) throw lastError;
        await _sleep(_computeBackoff(attempt));
        continue;
      } on SocketException catch (e) {
        lastError = CruConnectionException(
          'Błąd połączenia z serwerem ($uri): ${e.message}',
        );
        retryable = true;
        if (attempt >= maxRetries) throw lastError;
        await _sleep(_computeBackoff(attempt));
        continue;
      } on http.ClientException catch (e) {
        lastError = CruConnectionException(
          'Błąd klienta HTTP ($uri): ${e.message}',
        );
        retryable = true;
        if (attempt >= maxRetries) throw lastError;
        await _sleep(_computeBackoff(attempt));
        continue;
      }

      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      dynamic parsed;
      Map<String, dynamic> payload = const {};

      if (text.trim().isNotEmpty) {
        try {
          parsed = jsonDecode(text);
          if (parsed is Map<String, dynamic>) {
            payload = parsed;
          }
        } on FormatException catch (e) {
          if (response.statusCode == 200) {
            throw CruHttpException(
              'Niepoprawna odpowiedź JSON z $path: ${e.message}',
              statusCode: response.statusCode,
              path: path,
              raw: text,
            );
          }
        }
      }

      if (response.statusCode == 200) {
        if (parsed is! Map<String, dynamic>) {
          throw CruHttpException(
            'Nieoczekiwany format odpowiedzi JSON z $path.',
            statusCode: response.statusCode,
            path: path,
            raw: text,
          );
        }
        if (!_isRateLimited(response.statusCode, parsed, text)) {
          return parsed;
        }
      }

      final preview = text.length > 400 ? text.substring(0, 400) : text;
      final message =
          (payload['message'] ?? payload['error'] ?? preview).toString();

      if (_isRateLimited(response.statusCode, payload, text)) {
        lastError = CruRateLimitException(
          message.isNotEmpty
              ? message
              : 'Przekroczono limit żądań serwisu CRU.',
          statusCode: response.statusCode,
          path: path,
          raw: text,
        );
        retryable = true;
        final retryAfterRaw = response.headers['retry-after'];
        if (retryAfterRaw != null && attempt < maxRetries) {
          final seconds = double.tryParse(retryAfterRaw.trim());
          if (seconds != null && seconds >= 0) {
            final waitMs = (seconds * 1000)
                .clamp(0, maxRetryAfter.inMilliseconds.toDouble())
                .round();
            await _sleep(Duration(milliseconds: waitMs));
            continue;
          }
        }
      } else if (response.statusCode == 404) {
        throw CruNotFoundException(
          message.isNotEmpty ? message : 'Nie znaleziono umowy.',
          statusCode: 404,
          path: path,
          raw: text,
        );
      } else if (response.statusCode >= 500) {
        lastError = CruServerException(
          message.isNotEmpty ? message : 'Błąd serwera CRU.',
          statusCode: response.statusCode,
          path: path,
          raw: text,
        );
        retryable = true;
      } else {
        throw CruHttpException(
          message.isNotEmpty ? message : 'Błąd HTTP ${response.statusCode}',
          statusCode: response.statusCode,
          path: path,
          raw: text,
        );
      }

      if (!retryable || attempt >= maxRetries) {
        throw lastError;
      }
      await _sleep(_computeBackoff(attempt));
    }

    throw lastError ?? CruException('Nieznany błąd żądania.');
  }

  Duration _computeBackoff(int attempt) {
    final baseMs = backoffFactor.inMilliseconds * (1 << attempt);
    final jitterMs =
        baseMs > 0 ? (_random.nextDouble() * 0.25 * baseMs).round() : 0;
    return Duration(milliseconds: baseMs + jitterMs);
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
