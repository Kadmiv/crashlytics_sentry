import 'dart:async';
import 'package:core_utils/export.dart';
import 'package:crashlytics_core/crashlytics_core.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Delegate or runner for Sentry SDK operations, enabling unit test isolation.
abstract class SentryHubAdapter {
  Future<SentryId> captureException(
    dynamic throwable, {
    dynamic stackTrace,
    dynamic hint,
    ScopeCallback? withScope,
  });

  Future<void> setTag(String key, String value);

  Future<void> setExtra(String key, dynamic value);

  Future<void> setUser(SentryUser? user);

  Future<void> addBreadcrumb(Breadcrumb breadcrumb, {dynamic hint});
}

class DefaultSentryHubAdapter implements SentryHubAdapter {
  const DefaultSentryHubAdapter();

  @override
  Future<SentryId> captureException(
    dynamic throwable, {
    dynamic stackTrace,
    dynamic hint,
    ScopeCallback? withScope,
  }) async {
    if (!Sentry.isEnabled) return SentryId.empty();
    return await Sentry.captureException(
      throwable,
      stackTrace: stackTrace,
      hint: hint,
      withScope: withScope,
    );
  }

  @override
  Future<void> setTag(String key, String value) async {
    if (!Sentry.isEnabled) return;
    await Sentry.configureScope((scope) => scope.setTag(key, value));
  }

  @override
  Future<void> setExtra(String key, dynamic value) async {
    if (!Sentry.isEnabled) return;
    await Sentry.configureScope((scope) => scope.setExtra(key, value));
  }

  @override
  Future<void> setUser(SentryUser? user) async {
    if (!Sentry.isEnabled) return;
    await Sentry.configureScope((scope) => scope.setUser(user));
  }

  @override
  Future<void> addBreadcrumb(Breadcrumb breadcrumb, {dynamic hint}) async {
    if (!Sentry.isEnabled) return;
    await Sentry.addBreadcrumb(breadcrumb, hint: hint);
  }
}

/// Sentry (sentry_flutter) implementation of [ErrorsReporter].
///
/// Designed for cross-platform crash reporting (including OpenHarmony / HarmonyOS NEXT,
/// Android, iOS, and Web).
class SentryErrorsReporter extends ErrorsReporter {
  SentryErrorsReporter({
    SentryHubAdapter? adapter,
    AppLogger? appLogger,
  })  : _adapter = adapter ?? const DefaultSentryHubAdapter(),
        _logger = appLogger ?? logger;

  final SentryHubAdapter _adapter;
  final AppLogger _logger;

  @override
  Future<void> reportError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool fatal = false,
  }) async {
    final sanitizedStack = StackTraceSanitizer.sanitize(exception, stack);

    try {
      await _adapter.captureException(
        exception,
        stackTrace: sanitizedStack,
        hint: reason,
        withScope: (scope) {
          if (fatal) {
            scope.level = SentryLevel.fatal;
          }
          if (reason != null) {
            scope.setExtra('reason', reason);
          }
          if (information.isNotEmpty) {
            scope.setExtra('information', information.toList());
          }
        },
      );
    } catch (e) {
      _logger.w('SentryErrorsReporter: captureException failed: $e');
    }

    _logger.e(reason ?? exception, error: exception, stackTrace: stack);
  }

  @override
  Future<void> setCustomKey(String key, Object value) async {
    try {
      await _adapter.setTag(key, value.toString());
      await _adapter.setExtra(key, value);
    } catch (e) {
      _logger.w('SentryErrorsReporter: setCustomKey failed: $e');
    }
  }

  @override
  Future<void> setUserId(String userId) async {
    try {
      await _adapter.setUser(SentryUser(id: userId));
    } catch (e) {
      _logger.w('SentryErrorsReporter: setUserId failed: $e');
    }
  }

  @override
  Future<void> log(String message) async {
    try {
      await _adapter.addBreadcrumb(
        Breadcrumb(
          message: message,
          timestamp: DateTime.now().toUtc(),
          level: SentryLevel.info,
        ),
      );
    } catch (e) {
      _logger.w('SentryErrorsReporter: addBreadcrumb failed: $e');
    }
  }
}
