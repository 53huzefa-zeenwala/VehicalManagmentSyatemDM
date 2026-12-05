import 'package:dm_core/dm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

ApiException _error(int? status, String code) => ApiException(status: status, code: code, title: 't', detail: 'd');

void main() {
  test('server problems and app bugs are reported; expected answers are not', () {
    expect(ErrorReporting.reportLevel(_error(500, 'INTERNAL_ERROR')), SentryLevel.error);
    expect(ErrorReporting.reportLevel(_error(503, 'DATABASE_NOT_READY')), SentryLevel.error);
    expect(ErrorReporting.reportLevel(_error(502, 'UNEXPECTED_RESPONSE')), SentryLevel.error);
    expect(ErrorReporting.reportLevel(_error(404, 'ROUTE_NOT_FOUND')), SentryLevel.error);
    expect(ErrorReporting.reportLevel(_error(400, 'MALFORMED_REQUEST')), SentryLevel.error);
    expect(ErrorReporting.reportLevel(_error(403, 'FORBIDDEN')), SentryLevel.error);
    expect(ErrorReporting.reportLevel(_error(null, ApiException.networkTimeout)), SentryLevel.warning);

    for (final expected in [
      _error(400, 'VALIDATION_FAILED'),
      _error(401, 'INVALID_CREDENTIALS'),
      _error(401, 'UNAUTHENTICATED'),
      _error(404, 'NOT_FOUND'),
      _error(409, 'CONCURRENCY_CONFLICT'),
      _error(409, 'STAFF_HAS_ACTIVE_TRIP'),
      _error(426, 'UPDATE_REQUIRED'),
      _error(null, ApiException.networkUnavailable),
      _error(null, ApiException.cancelled),
    ]) {
      expect(ErrorReporting.shouldReport(expected), isFalse, reason: expected.code);
    }
  });

  test('record IDs are grouped out of endpoints and screens', () {
    expect(ErrorReporting.normalizePath('trips/123/end'), 'trips/:id/end');
    expect(ErrorReporting.normalizePath('/transfers/7'), '/transfers/:id');
    expect(ErrorReporting.normalizePath('vehicles/by-qr?qr=ABC'), 'vehicles/by-qr');
    expect(ErrorReporting.normalizePath('settings/app-versions'), 'settings/app-versions');
  });

  test('reporting is off without a SENTRY_DSN (tests and local builds)', () {
    expect(ErrorReporting.enabled, isFalse);
  });
}
