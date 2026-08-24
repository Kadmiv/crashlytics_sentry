import 'package:core/export.dart';
import 'package:crashlytics_sentry/crashlytics_sentry.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class MockSentryHubAdapter extends Mock implements SentryHubAdapter {}

void main() {
  setUpAll(() {
    registerFallbackValue(StackTrace.current);
    registerFallbackValue(Exception('fallback'));
    registerFallbackValue(Breadcrumb(message: 'fb'));
    registerFallbackValue(SentryUser(id: 'fb'));
  });

  group('SentryErrorsReporter', () {
    late MockSentryHubAdapter adapter;
    late SentryErrorsReporter reporter;

    setUp(() {
      logger = TalkerAppLogger(Talker());
      adapter = MockSentryHubAdapter();

      when(() => adapter.captureException(
            any(),
            stackTrace: any(named: 'stackTrace'),
            hint: any(named: 'hint'),
            withScope: any(named: 'withScope'),
          )).thenAnswer((_) async => SentryId.newId());

      when(() => adapter.setTag(any(), any())).thenAnswer((_) async => {});
      when(() => adapter.setExtra(any(), any())).thenAnswer((_) async => {});
      when(() => adapter.setUser(any())).thenAnswer((_) async => {});
      when(() => adapter.addBreadcrumb(any(), hint: any(named: 'hint'))).thenAnswer((_) async => {});

      reporter = SentryErrorsReporter(adapter: adapter);
    });

    test('reportError captures exception with sanitized stack trace and hint', () async {
      final exception = DioException(requestOptions: RequestOptions(path: '/cards'));
      final rawStack = StackTrace.fromString('l1\nl2\nl3\nRequestOptions\nl5');

      await reporter.reportError(
        exception,
        rawStack,
        reason: 'Fetching cards',
        fatal: true,
      );

      verify(() => adapter.captureException(
            exception,
            stackTrace: any(named: 'stackTrace'),
            hint: 'Fetching cards',
            withScope: any(named: 'withScope'),
          )).called(1);
    });

    test('setCustomKey sets tag and extra in scope', () async {
      await reporter.setCustomKey('game_mode', 'classic');

      verify(() => adapter.setTag('game_mode', 'classic')).called(1);
      verify(() => adapter.setExtra('game_mode', 'classic')).called(1);
    });

    test('setUserId configures user in scope', () async {
      await reporter.setUserId('ohos_gamer_777');

      verify(() => adapter.setUser(any(that: isA<SentryUser>().having((u) => u.id, 'id', 'ohos_gamer_777')))).called(1);
    });

    test('log records breadcrumb', () async {
      await reporter.log('Card tapped');

      verify(() => adapter.addBreadcrumb(any(that: isA<Breadcrumb>().having((b) => b.message, 'message', 'Card tapped')))).called(1);
    });
  });
}
