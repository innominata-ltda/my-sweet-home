import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/features/tasks/data/adapters/google_calendar_adapter.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';

import 'calendar_adapter_test_fakes.dart';

void main() {
  group('GoogleCalendarAdapter caching', () {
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
      'authenticates once for 1 pull + 5 pushes and persists 55m expiry',
      () async {
        when(() => googleSignIn.attemptLightweightAuthentication())
            .thenAnswer((_) async => account);
        when(
          () => authClient.authorizationHeaders(
            any(),
            promptIfNecessary: any(named: 'promptIfNecessary'),
          ),
        ).thenAnswer((_) async => {'Authorization': 'Bearer fresh_tok'});

        final adapter = GoogleCalendarAdapter(
          googleSignIn: googleSignIn,
          secureStorage: secureStorage,
          clock: clock,
          httpClientFactory: buildCalendarSuccessClient,
          clientId: 'client-id',
        );

        final pullRes = await adapter.pull(
          DateTimeRange(
            start: clock.nowUtc().subtract(const Duration(days: 1)),
            end: clock.nowUtc().add(const Duration(days: 7)),
          ),
        );
        expect(pullRes.isOk, isTrue);

        for (var i = 0; i < 5; i++) {
          final pushRes = await adapter.push(
            TaskEvent(
              taskId: 't$i',
              title: 'Task $i',
              allDay: false,
              isDeleted: false,
            ),
          );
          expect(pushRes.isOk, isTrue);
        }

        verify(() => googleSignIn.attemptLightweightAuthentication()).called(1);
        verify(
          () => authClient.authorizationHeaders(any(), promptIfNecessary: true),
        ).called(1);
        expect(adapter.cachedCalendarApi, isNotNull);
        expect(
          await adapter.getStoredTokenExpiry(),
          equals(clock.nowUtc().add(const Duration(minutes: 55))),
        );
      },
    );

    test(
      'reuses unexpired stored token without invoking GoogleSignIn',
      () async {
        storage[GoogleCalendarAdapter.keyAccessToken] = 'stored_tok';
        storage[GoogleCalendarAdapter.keyTokenExpiry] = clock
            .nowUtc()
            .add(const Duration(minutes: 30))
            .toIso8601String();
        final seenAuth = <String>[];
        final adapter = GoogleCalendarAdapter(
          googleSignIn: googleSignIn,
          secureStorage: secureStorage,
          clock: clock,
          httpClientFactory: () => buildCalendarSuccessClient(seenAuth),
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
        expect(seenAuth, equals(['Bearer stored_tok']));
        verifyNever(() => googleSignIn.attemptLightweightAuthentication());
      },
    );

    test('refreshes when in-memory cached token expires', () async {
      when(() => googleSignIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => account);
      var n = 0;
      when(
        () => authClient.authorizationHeaders(
          any(),
          promptIfNecessary: any(named: 'promptIfNecessary'),
        ),
      ).thenAnswer((_) async => {'Authorization': 'Bearer tok_${++n}'});

      final seenAuth = <String>[];
      final adapter = GoogleCalendarAdapter(
        googleSignIn: googleSignIn,
        secureStorage: secureStorage,
        clock: clock,
        httpClientFactory: () => buildCalendarSuccessClient(seenAuth),
        clientId: 'client-id',
      );
      final window = DateTimeRange(
        start: clock.nowUtc(),
        end: clock.nowUtc().add(const Duration(days: 1)),
      );
      await adapter.pull(window);
      clock.advance(const Duration(minutes: 56));
      await adapter.pull(window);

      expect(seenAuth, equals(['Bearer tok_1', 'Bearer tok_2']));
      verify(() => googleSignIn.attemptLightweightAuthentication()).called(2);
    });
  });
}
