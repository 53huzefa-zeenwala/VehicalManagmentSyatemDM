import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../models/models.dart';
import '../net/api_exception.dart';
import 'app_config.dart';

/// Crash and error reporting to Sentry (D-060). Off when the build has no `SENTRY_DSN`, so local builds and tests
/// report nothing.
///
/// Every report carries what is needed to find and repeat the problem:
/// - **App:** tag `app` (guard / admin), the release (`com.dm.vms.staff@1.0.3+2004`) and environment.
/// - **Person:** account ID, login ID (e.g. DM0007) and role. No names, phone numbers, IP addresses or screenshots.
/// - **Where:** tag `screen` (e.g. `/trips/:id`) and a trail of the screens opened and API calls made before it.
/// - **Device:** model, Android version, memory, locale and time zone (added by Sentry).
/// - **API failures:** method, endpoint, status, error code, server message, the server's `traceId` (the same ID
///   is in the API's error log, D-032) and how long the call took.
///
/// What is reported:
/// - Crashes: unhandled Flutter, Dart and Android errors.
/// - API failures that point to a bug or a server problem ([shouldReport]). Expected answers (validation, wrong
///   password, conflicts, business rules, offline) only go into the trail, so they show up next to a real error.
/// - Errors caught by a screen ([reportCaught]) or by a data provider ([providerObserver]).
abstract final class ErrorReporting {
  static bool get enabled => AppConfig.sentryDsn.trim().isNotEmpty;

  /// Starts Sentry when configured, then runs [appRunner] (the app's set-up and `runApp`), so errors during set-up
  /// are reported too. [app] is the app's role, reported as the `app` tag.
  static Future<void> run(UserRole app, FutureOr<void> Function() appRunner) async {
    if (!enabled) {
      await appRunner();
      return;
    }
    await SentryFlutter.init(
      (options) => options
        ..dsn = AppConfig.sentryDsn.trim()
        ..environment = AppConfig.sentryEnvironment
        ..sendDefaultPii = false
        ..attachScreenshot = false
        ..attachViewHierarchy = false
        ..maxBreadcrumbs = 100,
      appRunner: () async {
        await Sentry.configureScope((scope) async {
          await scope.setTag('app', app.name);
          await scope.setTag('api.host', AppConfig.origin.host);
        });
        await appRunner();
      },
    );
  }

  /// Tags later reports with the signed-in account (ID, login ID, role); cleared on sign-out.
  static void setUser(Me? me) {
    if (!enabled) {
      return;
    }
    unawaited(
      Future.sync(
        () => Sentry.configureScope(
          (scope) => scope.setUser(
            me == null ? null : SentryUser(id: '${me.id}', username: me.loginId, data: {'role': me.role.name}),
          ),
        ),
      ),
    );
  }

  /// Records the screen the person moved to (trail entry and `screen` tag). [location] is the router path.
  static void screen(String location) {
    if (!enabled) {
      return;
    }
    final route = normalizePath(location);
    unawaited(Sentry.addBreadcrumb(Breadcrumb(type: 'navigation', category: 'navigation', data: {'to': location})));
    unawaited(Future.sync(() => Sentry.configureScope((scope) => scope.setTag('screen', route))));
  }

  /// Reports an error a screen caught and showed as a message (printing, sharing, saving, loading a page).
  /// [ApiException]s are skipped: the API client reports them already. A build without Sentry writes the error to the
  /// device log instead (`adb logcat -s flutter`), so it can still be diagnosed on a phone, e.g. push not registering.
  static void reportCaught(Object error, StackTrace stackTrace, {required String action}) {
    if (error is ApiException) {
      return;
    }
    if (!enabled) {
      // ignore: avoid_print
      print('CAUGHT ERROR ($action): $error');
      return;
    }
    unawaited(
      Sentry.captureException(error, stackTrace: stackTrace, withScope: (scope) => scope.setTag('action', action)),
    );
  }

  /// Reports errors thrown while loading data for a screen (Riverpod providers), which the screen shows as an
  /// error state instead of crashing. [ApiException]s are skipped: the API client reports them already.
  static final ProviderObserver providerObserver = _ProviderErrorObserver();

  /// Adds every API call to the trail and reports the failures [shouldReport] selects.
  static Interceptor apiInterceptor() => _ApiReportingInterceptor();

  /// The response could not be read (the app and the API disagree on its shape). Reported, and turned into an
  /// [ApiException] by the caller so the screen shows a normal error.
  static void reportUnreadableResponse(Object error, StackTrace stackTrace, Response<Object?> response) {
    if (!enabled) {
      return;
    }
    final request = response.requestOptions;
    unawaited(
      Sentry.captureException(
        error,
        stackTrace: stackTrace,
        withScope: (scope) async {
          scope.fingerprint = ['api-unreadable', request.method, normalizePath(request.path)];
          await _tagRequest(scope, request, status: response.statusCode, code: 'UNREADABLE_RESPONSE');
        },
      ),
    );
  }

  /// API failures that point to a bug in the app or a problem on the server, rather than an expected answer.
  static SentryLevel? reportLevel(ApiException error) {
    final status = error.status;
    if (status == null) {
      // No answer at all: a timeout is worth knowing (slow server); no network is the phone's problem.
      return error.code == ApiException.networkTimeout ? SentryLevel.warning : null;
    }
    if (status >= 500 || error.code == 'UNEXPECTED_RESPONSE' || _appBugCodes.contains(error.code)) {
      return SentryLevel.error;
    }
    return null;
  }

  static bool shouldReport(ApiException error) => reportLevel(error) != null;

  /// Codes that mean the app sent something the API can't handle, or tried something its role can't do.
  static const Set<String> _appBugCodes = {
    'MALFORMED_REQUEST',
    'METHOD_NOT_ALLOWED',
    'ROUTE_NOT_FOUND',
    'UNSUPPORTED_MEDIA_TYPE',
    'FORBIDDEN',
    'REQUEST_FAILED',
    'ID_SEQUENCE_EXHAUSTED',
    'TOO_MANY_REQUESTS',
  };

  /// `trips/123/end` → `trips/:id/end`, so the same endpoint or screen groups together whatever the record.
  static String normalizePath(String path) =>
      path.split('?').first.split('/').map((part) => RegExp(r'^\d+$').hasMatch(part) ? ':id' : part).join('/');

  static Future<void> _tagRequest(Scope scope, RequestOptions request, {int? status, String? code}) async {
    final endpoint = '${request.method} ${normalizePath(request.path)}';
    await scope.setTag('api.endpoint', endpoint);
    if (status != null) {
      await scope.setTag('api.status', '$status');
    }
    if (code != null) {
      await scope.setTag('api.code', code);
    }
    await scope.setContexts('api_request', {
      'method': request.method,
      'path': request.path,
      // Only the names of query parameters: their values can be searches for people or vehicles.
      'query': request.queryParameters.keys.toList(),
      'duration_ms': _durationMs(request),
    });
  }

  static int? _durationMs(RequestOptions request) {
    final started = request.extra[_startedKey];
    return started is DateTime ? DateTime.now().difference(started).inMilliseconds : null;
  }

  static const String _startedKey = 'errorReportingStartedAt';
}

class _ApiReportingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[ErrorReporting._startedKey] = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _trail(response.requestOptions, response.statusCode, null);
    handler.next(response);
  }

  @override
  void onError(DioException error, ErrorInterceptorHandler handler) {
    if (ErrorReporting.enabled) {
      final exception = ApiException.fromDio(error);
      _trail(error.requestOptions, exception.status, exception.code);
      final level = ErrorReporting.reportLevel(exception);
      if (level != null) {
        _report(exception, error, level);
      }
    }
    handler.next(error);
  }

  void _trail(RequestOptions request, int? status, String? code) {
    if (!ErrorReporting.enabled) {
      return;
    }
    final started = request.extra[ErrorReporting._startedKey];
    unawaited(
      Sentry.addBreadcrumb(
        Breadcrumb.http(
          url: Uri.parse(ErrorReporting.normalizePath(request.path)),
          method: request.method,
          statusCode: status,
          reason: code,
          requestDuration: started is DateTime ? DateTime.now().difference(started) : null,
          level: code == null ? SentryLevel.info : SentryLevel.warning,
        ),
      ),
    );
  }

  void _report(ApiException exception, DioException error, SentryLevel level) {
    final request = error.requestOptions;
    unawaited(
      Sentry.captureException(
        exception,
        stackTrace: error.stackTrace,
        withScope: (scope) async {
          scope
            ..level = level
            ..fingerprint = ['api', request.method, ErrorReporting.normalizePath(request.path), exception.code];
          await ErrorReporting._tagRequest(scope, request, status: exception.status, code: exception.code);
          if (exception.traceId != null) {
            await scope.setTag('api.trace_id', exception.traceId!);
          }
          await scope.setContexts('api_error', {
            'status': exception.status,
            'code': exception.code,
            'title': exception.title,
            'detail': exception.detail,
            'trace_id': exception.traceId,
            'fields': exception.fieldErrors.keys.toList(),
            'dio_type': error.type.name,
            if (error.type == DioExceptionType.unknown) 'cause': '${error.error}',
          });
        },
      ),
    );
  }
}

base class _ProviderErrorObserver extends ProviderObserver {
  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    ErrorReporting.reportCaught(error, stackTrace, action: 'load ${provider.name ?? provider.runtimeType}');
  }
}
