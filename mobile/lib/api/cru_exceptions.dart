/// Wyjątki zgłaszane przez klienta publicznego API CRU.
library;

class CruException implements Exception {
  CruException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CruConnectionException extends CruException {
  CruConnectionException(super.message);
}

class CruTimeoutException extends CruConnectionException {
  CruTimeoutException(super.message);
}

class CruHttpException extends CruException {
  CruHttpException(
    super.message, {
    this.statusCode,
    this.path,
    this.raw,
  });

  final int? statusCode;
  final String? path;
  final String? raw;

  @override
  String toString() =>
      statusCode != null ? 'HTTP $statusCode: $message' : message;
}

class CruRateLimitException extends CruHttpException {
  CruRateLimitException(
    super.message, {
    super.statusCode,
    super.path,
    super.raw,
  });
}

class CruNotFoundException extends CruHttpException {
  CruNotFoundException(
    super.message, {
    super.statusCode = 404,
    super.path,
    super.raw,
  });
}

class CruServerException extends CruHttpException {
  CruServerException(
    super.message, {
    super.statusCode,
    super.path,
    super.raw,
  });
}
