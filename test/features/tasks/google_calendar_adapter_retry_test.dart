import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/features/tasks/data/adapters/google_calendar_adapter.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';

import 'calendar_adapter_test_fakes.dart';

void main() {
  group('GoogleCalendarAdapter silent auth & 401 retry', () {
    late MockGoogleSignIn googleSignIn;
    late MockSecureStorage secureStorage;
    late MockGoogleSignInAccount account;
    late MockAuthClient authClient;
    late Map<String, String> storage;
    late MutableTestClock clock;

    setUp(() {
      googleSignIn = MockGoogleSignIn();
      secureStorage = MockSecureStorage();
      account = MockGoogleSignInAccount();
      authClient = MockAuthClient();
      storage = {};
      clock = MutableTestClock(DateTime.utc(2026, 12, 18, 12, 0));
      stubGoogleSignInDefaults(googleSignIn, account, authClient);
      stubInMemoryStorage(secureStorage, storage);
    });

    test(
      'interactive: false fails silently without calling authenticate()',
      () async {
        when(() => googleSignIn.attemptLightweightAuthentication())
            .thenAnswer((_) async => null);
        final adapter = GoogleCalendarAdapter(
          googleSignIn: googleSignIn,
          secureStorage: secureStorage,
          clock: clock,
          clientId: 'client-id',
        );

        final res = await adapter.pull(
          DateTimeRange(
            start: clock.nowUtc(),
            end: clock.nowUtc().add(const Duration(days: 1)),
          ),
          interactive: false,
        );

        expect(res.isErr, isTrue);
        expect(res.failureOrNull, isA<CalendarFailure>());
        verifyNever(
          () => googleSignIn.authenticate(scopeHint: any(named: 'scopeHint')),
        );
      },
    );

    test('interactive: false passes promptIfNecessary: false', () async {
      storage[GoogleCalendarAdapter.keyAccessToken] = 'expired_tok';
      storage[GoogleCalendarAdapter.keyTokenExpiry] = clock
          .nowUtc()
          .subtract(const Duration(minutes: 5))
          .toIso8601String();
      when(() => googleSignIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => account);
      when(
        () => authClient.authorizationHeaders(any(), promptIfNecessary: false),
      ).thenAnswer((_) async => {'Authorization': 'Bearer silent_tok'});

      final adapter = GoogleCalendarAdapter(
        googleSignIn: googleSignIn,
        secureStorage: secureStorage,
        clock: clock,
        httpClientFactory: buildCalendarSuccessClient,
        clientId: 'client-id',
      );

      final res = await adapter.pull(
        DateTimeRange(
          start: clock.nowUtc(),
          end: clock.nowUtc().add(const Duration(days: 1)),
        ),
        interactive: false,
      );

      expect(res.isOk, isTrue);
      verify(
        () => authClient.authorizationHeaders(any(), promptIfNecessary: false),
      ).called(1);
    });

    test('retries once with forceRefresh on 401 and succeeds', () async {
      storage[GoogleCalendarAdapter.keyAccessToken] = 'stale_tok';
      storage[GoogleCalendarAdapter.keyTokenExpiry] = clock
          .nowUtc()
          .add(const Duration(minutes: 30))
          .toIso8601String();
      when(() => googleSignIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => account);
      when(
        () => authClient.authorizationHeaders(any(), promptIfNecessary: false),
      ).thenAnswer((_) async => {'Authorization': 'Bearer refreshed_tok'});

      var attempts = 0;
      final adapter = GoogleCalendarAdapter(
        googleSignIn: googleSignIn,
        secureStorage: secureStorage,
        clock: clock,
        clientId: 'client-id',
        httpClientFactory: () => MockClient((_) async {
          attempts++;
          if (attempts == 1) {
            return http.Response(
              jsonEncode({
                'error': {'code': 401, 'message': 'Invalid Credentials'},
              }),
              401,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'kind': 'calendar#events', 'items': <Object>[]}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final res = await adapter.pull(
        DateTimeRange(
          start: clock.nowUtc(),
          end: clock.nowUtc().add(const Duration(days: 1)),
        ),
        interactive: false,
      );

      expect(res.isOk, isTrue);
      expect(attempts, equals(2));
      expect(
        storage[GoogleCalendarAdapter.keyAccessToken],
        equals('refreshed_tok'),
      );
    });

    test('clears tokens and returns Err when 401 retry also fails', () async {
      storage[GoogleCalendarAdapter.keyAccessToken] = 'stale_tok';
      storage[GoogleCalendarAdapter.keyTokenExpiry] = clock
          .nowUtc()
          .add(const Duration(minutes: 30))
          .toIso8601String();
      when(() => googleSignIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => account);
      when(
        () => authClient.authorizationHeaders(any(), promptIfNecessary: false),
      ).thenAnswer((_) async => {'Authorization': 'Bearer still_bad'});

      final adapter = GoogleCalendarAdapter(
        googleSignIn: googleSignIn,
        secureStorage: secureStorage,
        clock: clock,
        clientId: 'client-id',
        httpClientFactory: () => MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'code': 401, 'message': 'Unauthorized'},
            }),
            401,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      final res = await adapter.pull(
        DateTimeRange(
          start: clock.nowUtc(),
          end: clock.nowUtc().add(const Duration(days: 1)),
        ),
        interactive: false,
      );

      expect(res.isErr, isTrue);
      expect(adapter.cachedCalendarApi, isNull);
      expect(
        storage.containsKey(GoogleCalendarAdapter.keyAccessToken),
        isFalse,
      );
    });
  });
}
