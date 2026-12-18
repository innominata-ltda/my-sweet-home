import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/time/clock.dart';

class MockGoogleSignIn extends Mock implements GoogleSignIn {}

class MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}

class MockAuthClient extends Mock implements GoogleSignInAuthorizationClient {}

class MockSecureStorage extends Mock implements FlutterSecureStorage {}

class MutableTestClock extends Clock {
  DateTime _nowUtc;
  MutableTestClock(this._nowUtc);
  void advance(Duration d) => _nowUtc = _nowUtc.add(d);
  @override
  DateTime nowUtc() => _nowUtc;
  @override
  DateTime nowLocal() => _nowUtc.toLocal();
}

void stubGoogleSignInDefaults(
  MockGoogleSignIn googleSignIn,
  MockGoogleSignInAccount account,
  MockAuthClient authClient,
) {
  when(() => account.authorizationClient).thenReturn(authClient);
  when(
    () => googleSignIn.initialize(serverClientId: any(named: 'serverClientId')),
  ).thenAnswer((_) async {});
}

void stubInMemoryStorage(
  MockSecureStorage secureStorage,
  Map<String, String> storage,
) {
  when(
    () => secureStorage.write(
      key: any(named: 'key'),
      value: any(named: 'value'),
    ),
  ).thenAnswer((inv) async {
    final k = inv.namedArguments[#key] as String;
    final v = inv.namedArguments[#value] as String?;
    v != null ? storage[k] = v : storage.remove(k);
  });
  when(() => secureStorage.read(key: any(named: 'key')))
      .thenAnswer((inv) async => storage[inv.namedArguments[#key] as String]);
  when(() => secureStorage.delete(key: any(named: 'key'))).thenAnswer(
    (inv) async => storage.remove(inv.namedArguments[#key] as String),
  );
}

MockClient buildCalendarSuccessClient([List<String>? seenAuth]) =>
    MockClient((req) async {
      seenAuth?.add(req.headers['Authorization'] ?? '');
      if (req.method == 'GET') {
        return http.Response(
          jsonEncode({'kind': 'calendar#events', 'items': <Object>[]}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({'id': 'ev_1', 'etag': '"e1"', 'status': 'confirmed'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
