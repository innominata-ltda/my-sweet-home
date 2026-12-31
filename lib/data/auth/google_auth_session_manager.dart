import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';

/// HTTP client attaching OAuth bearer headers to outgoing requests.
class GoogleBearerAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client;

  /// Creates a client wrapping [client] and injecting [_headers].
  GoogleBearerAuthClient(this._headers, [http.Client? client])
    : _client = client ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _client.send(request);
  }

  @override
  void close() {
    _client.close();
    super.close();
  }
}

/// Exception thrown when Google authentication is canceled or unavailable.
final class GoogleAuthUnavailableException implements FormatException {
  const GoogleAuthUnavailableException([
    this.message = 'Google authentication canceled or unavailable',
  ]);
  @override
  final String message;
  @override
  int? get offset => null;
  @override
  Object? get source => null;
  @override
  String toString() => 'FormatException: $message';
}

/// Coordinates Google Sign-In auth, token caching, and secure persistence.
class GoogleAuthSessionManager {
  /// Creates a session manager for [scopes] and [tokenKeyPrefix].
  GoogleAuthSessionManager({
    required this.scopes,
    required this.tokenKeyPrefix,
    GoogleSignIn? googleSignIn,
    FlutterSecureStorage? secureStorage,
    this.clock = const SystemClock(),
    String? clientId,
    this.defaultTokenTtl = const Duration(minutes: 55),
    this.permissionFailureBuilder,
    this.signInExceptionBuilder,
  }) : _signIn = googleSignIn ?? GoogleSignIn.instance,
       _store =
           secureStorage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(resetOnError: false),
           ),
       _clientId = clientId ?? resolveClientId();

  final List<String> scopes;
  final String tokenKeyPrefix;
  final GoogleSignIn _signIn;
  final FlutterSecureStorage _store;
  final Clock clock;
  final String? _clientId;
  final Duration defaultTokenTtl;
  final Object Function()? permissionFailureBuilder;
  final Object Function(GoogleSignInException error)? signInExceptionBuilder;

  Future<void>? _initFuture;
  Map<String, String>? _headers;
  DateTime? _expiry;

  String get keyAccessToken => '${tokenKeyPrefix}access_token';
  String get keyRefreshToken => '${tokenKeyPrefix}refresh_token';
  String get keyTokenExpiry => '${tokenKeyPrefix}token_expiry';
  String? get clientId => _clientId;

  /// Resolves the OAuth Client ID from runtime or compile-time env vars.
  static String? resolveClientId() {
    final envVal = Platform.environment['GOOGLE_OAUTH_CLIENT_ID_ANDROID'];
    if (envVal != null && envVal.isNotEmpty) return envVal;
    const fromEnv = String.fromEnvironment('GOOGLE_OAUTH_CLIENT_ID_ANDROID');
    return fromEnv.isNotEmpty ? fromEnv : null;
  }

  /// Whether an unexpired token is currently cached in memory.
  bool get hasValidCachedToken => _headers != null && !_isExpired(_expiry);

  bool _isExpired(DateTime? exp) => exp != null && !exp.isAfter(clock.nowUtc());

  /// Persists OAuth tokens in [FlutterSecureStorage] and updates memory cache.
  Future<void> storeTokens({
    required String accessToken,
    String? refreshToken,
    DateTime? expiry,
  }) async {
    final exp = (expiry ?? clock.nowUtc().add(defaultTokenTtl)).toUtc();
    await _store.write(key: keyAccessToken, value: accessToken);
    if (refreshToken != null) {
      await _store.write(key: keyRefreshToken, value: refreshToken);
    }
    await _store.write(key: keyTokenExpiry, value: exp.toIso8601String());
    final valid = accessToken.isNotEmpty;
    _headers = valid ? {'Authorization': 'Bearer $accessToken'} : null;
    _expiry = valid ? exp : null;
  }

  /// Reads the stored access token.
  Future<String?> getStoredAccessToken() => _store.read(key: keyAccessToken);

  /// Reads the stored refresh token.
  Future<String?> getStoredRefreshToken() => _store.read(key: keyRefreshToken);

  /// Reads the stored token expiration timestamp in UTC.
  Future<DateTime?> getStoredTokenExpiry() async =>
      DateTime.tryParse((await _store.read(key: keyTokenExpiry)) ?? '')
          ?.toUtc();

  /// Clears stored tokens and in-memory cached headers.
  Future<void> clearTokens() async {
    _headers = null;
    _expiry = null;
    await _store.delete(key: keyAccessToken);
    await _store.delete(key: keyRefreshToken);
    await _store.delete(key: keyTokenExpiry);
  }

  /// Clears tokens and disconnects or signs out from [GoogleSignIn].
  Future<void> disconnect() async {
    await clearTokens();
    try {
      await _signIn.disconnect();
    } catch (_) {
      await Future<void>.sync(_signIn.signOut).catchError((Object _) {});
    }
  }

  Object _permissionFailure() =>
      permissionFailureBuilder?.call() ??
      const PermissionFailure(permission: 'google_auth');

  /// Returns OAuth headers, reusing valid cached or stored tokens unless [forceRefresh].
  Future<Map<String, String>> getAuthHeaders({
    bool forceRefresh = false,
    bool interactive = true,
  }) async {
    if (!forceRefresh && hasValidCachedToken) return Map.of(_headers!);
    _headers = null;
    _expiry = null;
    final storedToken = await getStoredAccessToken();
    if (!forceRefresh) {
      final expiry = await getStoredTokenExpiry();
      if (storedToken != null &&
          storedToken.isNotEmpty &&
          !_isExpired(expiry)) {
        _headers = {'Authorization': 'Bearer $storedToken'};
        _expiry = expiry;
        return Map.of(_headers!);
      }
    }
    final hasPriorSession = storedToken != null && storedToken.isNotEmpty;
    if (!interactive && !forceRefresh && !hasPriorSession) {
      throw _permissionFailure();
    }
    await (_initFuture ??= _signIn.initialize(serverClientId: _clientId));
    final Map<String, String>? headers;
    try {
      final lw = _signIn.attemptLightweightAuthentication();
      final existing = lw != null ? await lw : null;
      if (existing == null && !interactive) throw _permissionFailure();
      final account = existing ?? await _signIn.authenticate(scopeHint: scopes);
      headers = await account.authorizationClient.authorizationHeaders(
        scopes,
        promptIfNecessary: interactive,
      );
    } on GoogleSignInException catch (e) {
      if (signInExceptionBuilder != null) throw signInExceptionBuilder!(e);
      throw GoogleAuthUnavailableException(
        'Google authentication canceled or unavailable: '
        '${e.description ?? e.code.name}',
      );
    }
    if (headers == null) {
      if (!interactive) throw _permissionFailure();
      throw const GoogleAuthUnavailableException();
    }
    final token = headers['Authorization']?.replaceFirst('Bearer ', '');
    final expiry = clock.nowUtc().add(defaultTokenTtl).toUtc();
    if (token != null && token.isNotEmpty) {
      await storeTokens(accessToken: token, expiry: expiry);
    }
    _headers = Map.of(headers);
    _expiry = expiry;
    return Map.of(headers);
  }
}
