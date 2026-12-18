import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/data/auth/google_auth_session_manager.dart';

import '../../fakes/fake_clock.dart';

class _MockGoogleSignIn extends Mock implements GoogleSignIn {}

class _MockAccount extends Mock implements GoogleSignInAccount {}

class _MockAuthClient extends Mock implements GoogleSignInAuthorizationClient {}

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

class _MockHttpClient extends Mock implements http.Client {}

class _FakeBaseRequest extends Fake implements http.BaseRequest {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeBaseRequest());
  });

  group('GoogleBearerAuthClient', () {
    test('attaches auth headers and closes inner client', () async {
      final inner = _MockHttpClient();
      final streamed = http.StreamedResponse(const Stream.empty(), 200);
      when(() => inner.send(any())).thenAnswer((_) async => streamed);
      when(inner.close).thenReturn(null);

      final client = GoogleBearerAuthClient(const {
        'Authorization': 'Bearer tok_1',
      }, inner);
      final req = http.Request('GET', Uri.parse('https://example.com'));
      await client.send(req);

      expect(req.headers['Authorization'], 'Bearer tok_1');
      client.close();
      verify(inner.close).called(1);
    });
  });

  group('GoogleAuthSessionManager', () {
    late _MockGoogleSignIn signIn;
    late _MockAccount account;
    late _MockAuthClient authClient;
    late _MockSecureStorage storage;
    late Map<String, String> mem;
    late FakeClock clock;
    late GoogleAuthSessionManager manager;

    GoogleAuthSessionManager buildManager({
      String prefix = 'google_drive_',
      List<String> scopes = const ['scope_a'],
      String? clientId = 'client-123',
      Object Function()? permissionFailureBuilder,
      Object Function(GoogleSignInException)? signInExceptionBuilder,
    }) {
      return GoogleAuthSessionManager(
        scopes: scopes,
        tokenKeyPrefix: prefix,
        googleSignIn: signIn,
        secureStorage: storage,
        clock: clock,
        clientId: clientId,
        permissionFailureBuilder: permissionFailureBuilder,
        signInExceptionBuilder: signInExceptionBuilder,
      );
    }

    setUp(() {
      signIn = _MockGoogleSignIn();
      account = _MockAccount();
      authClient = _MockAuthClient();
      storage = _MockSecureStorage();
      mem = {};
      clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));

      when(() => account.authorizationClient).thenReturn(authClient);
      when(
        () => signIn.initialize(serverClientId: any(named: 'serverClientId')),
      ).thenAnswer((_) async {});
      when(
        () => storage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((inv) async {
        mem[inv.namedArguments[#key] as String] =
            inv.namedArguments[#value] as String;
      });
      when(() => storage.read(key: any(named: 'key')))
          .thenAnswer((inv) async => mem[inv.namedArguments[#key] as String]);
      when(() => storage.delete(key: any(named: 'key'))).thenAnswer(
        (inv) async => mem.remove(inv.namedArguments[#key] as String),
      );

      manager = buildManager();
    });

    test('uses tokenKeyPrefix for storage keys and preserves clientId', () {
      expect(manager.keyAccessToken, 'google_drive_access_token');
      expect(manager.keyRefreshToken, 'google_drive_refresh_token');
      expect(manager.keyTokenExpiry, 'google_drive_token_expiry');
      expect(manager.clientId, 'client-123');
      expect(GoogleAuthSessionManager.resolveClientId(), isNull);
    });

    test('caches token in memory and expires after 55 minutes', () async {
      var count = 0;
      when(() => signIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => account);
      when(
        () => authClient.authorizationHeaders(
          any(),
          promptIfNecessary: any(named: 'promptIfNecessary'),
        ),
      ).thenAnswer((_) async => {'Authorization': 'Bearer tok_${++count}'});

      final first = await manager.getAuthHeaders();
      expect(first['Authorization'], 'Bearer tok_1');
      expect(manager.hasValidCachedToken, isTrue);

      clock.advance(const Duration(minutes: 54));
      final cached = await manager.getAuthHeaders();
      expect(cached['Authorization'], 'Bearer tok_1');
      verify(() => signIn.attemptLightweightAuthentication()).called(1);

      clock.advance(const Duration(minutes: 1));
      expect(manager.hasValidCachedToken, isFalse);
      final refreshed = await manager.getAuthHeaders();
      expect(refreshed['Authorization'], 'Bearer tok_2');
      verify(() => signIn.attemptLightweightAuthentication()).called(1);
    });

    test(
      'reuses unexpired stored token without invoking GoogleSignIn',
      () async {
        mem['google_drive_access_token'] = 'persisted_tok';
        mem['google_drive_token_expiry'] = clock
            .nowUtc()
            .add(const Duration(minutes: 20))
            .toIso8601String();

        final headers = await manager.getAuthHeaders(interactive: false);
        expect(headers['Authorization'], 'Bearer persisted_tok');
        verifyNever(() => signIn.attemptLightweightAuthentication());
      },
    );

    test('forceRefresh bypasses memory cache and stored token', () async {
      await manager.storeTokens(
        accessToken: 'cached_tok',
        refreshToken: 'ref_1',
      );
      expect(await manager.getStoredRefreshToken(), 'ref_1');

      when(() => signIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => account);
      when(
        () => authClient.authorizationHeaders(any(), promptIfNecessary: true),
      ).thenAnswer((_) async => {'Authorization': 'Bearer fresh_tok'});

      final headers = await manager.getAuthHeaders(forceRefresh: true);
      expect(headers['Authorization'], 'Bearer fresh_tok');
      expect(await manager.getStoredAccessToken(), 'fresh_tok');
    });

    test(
      'silent interactive: false fails without calling authenticate',
      () async {
        when(() => signIn.attemptLightweightAuthentication())
            .thenAnswer((_) async => null);

        await expectLater(
          () => manager.getAuthHeaders(interactive: false),
          throwsA(isA<PermissionFailure>()),
        );
        verifyNever(
          () => signIn.authenticate(scopeHint: any(named: 'scopeHint')),
        );
      },
    );

    test(
      'interactive: true falls back to authenticate() and handles null headers',
      () async {
        when(() => signIn.attemptLightweightAuthentication())
            .thenAnswer((_) async => null);
        when(() => signIn.authenticate(scopeHint: any(named: 'scopeHint')))
            .thenAnswer((_) async => account);
        when(
          () => authClient.authorizationHeaders(any(), promptIfNecessary: true),
        ).thenAnswer((_) async => null);

        await expectLater(
          () => manager.getAuthHeaders(),
          throwsA(isA<GoogleAuthUnavailableException>()),
        );
        verify(() => signIn.authenticate(scopeHint: ['scope_a'])).called(1);
      },
    );

    test('maps GoogleSignInException with default or custom builder', () async {
      when(() => signIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => account);
      when(
        () => authClient.authorizationHeaders(
          any(),
          promptIfNecessary: any(named: 'promptIfNecessary'),
        ),
      ).thenThrow(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: 'user canceled',
        ),
      );

      await expectLater(
        manager.getAuthHeaders,
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('user canceled'),
          ),
        ),
      );

      final custom = buildManager(
        signInExceptionBuilder: (e) => StateError('mapped:${e.code.name}'),
      );
      await expectLater(
        custom.getAuthHeaders,
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'mapped:canceled',
          ),
        ),
      );
    });

    test(
      'clearTokens wipes storage and memory, disconnect falls back to signOut',
      () async {
        await manager.storeTokens(accessToken: 'tok_x', refreshToken: 'ref_x');
        expect(manager.hasValidCachedToken, isTrue);

        await manager.clearTokens();
        expect(manager.hasValidCachedToken, isFalse);
        expect(await manager.getStoredAccessToken(), isNull);
        expect(await manager.getStoredRefreshToken(), isNull);
        expect(await manager.getStoredTokenExpiry(), isNull);

        when(() => signIn.disconnect()).thenThrow(Exception('offline'));
        when(() => signIn.signOut()).thenAnswer((_) async {});
        await manager.disconnect();
        verify(() => signIn.disconnect()).called(1);
        verify(() => signIn.signOut()).called(1);
      },
    );
  });
}
