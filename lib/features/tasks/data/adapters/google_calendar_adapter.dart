import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:http/http.dart' as http;
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/auth/google_auth_session_manager.dart';
import 'package:my_sweet_home/features/tasks/domain/calendar_gateway_port.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

/// Adapter implementing [CalendarGatewayPort] with Google Calendar API v3
/// and encrypted token persistence via [GoogleAuthSessionManager] (RN-160).
class GoogleCalendarAdapter implements CalendarGatewayPort {
  final GoogleAuthSessionManager _authSession;
  final calendar.CalendarApi? _injectedCalendarApi;
  final http.Client Function()? _httpClientFactory;
  calendar.CalendarApi? _cachedCalendarApi;
  GoogleBearerAuthClient? _ownedAuthClient;

  static const String keyAccessToken = 'google_calendar_access_token';
  static const String keyRefreshToken = 'google_calendar_refresh_token';
  static const String keyTokenExpiry = 'google_calendar_token_expiry';

  GoogleCalendarAdapter({
    GoogleSignIn? googleSignIn,
    FlutterSecureStorage? secureStorage,
    Clock clock = const SystemClock(),
    calendar.CalendarApi? calendarApi,
    http.Client Function()? httpClientFactory,
    String? clientId,
  }) : _injectedCalendarApi = calendarApi,
       // ignore: prefer_initializing_formals
       _httpClientFactory = httpClientFactory,
       _authSession = GoogleAuthSessionManager(
         scopes: const [calendar.CalendarApi.calendarEventsScope],
         tokenKeyPrefix: 'google_calendar_',
         googleSignIn: googleSignIn,
         secureStorage: secureStorage,
         clock: clock,
         clientId: clientId,
         permissionFailureBuilder: () => const FormatException(
           'Silent Google authentication unavailable; reconnect required',
         ),
         signInExceptionBuilder: (e) {
           if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
             return FormatException(
               'Google Sign-In client configuration error: '
               '${e.description ?? e.code.name}',
             );
           }
           return const GoogleAuthUnavailableException();
         },
       );

  /// Clock used for token expiration checks.
  Clock get clock => _authSession.clock;

  /// Returns the configured OAuth Client ID.
  String? get clientId => _authSession.clientId;

  /// Returns the cached [calendar.CalendarApi] instance, if authenticated.
  calendar.CalendarApi? get cachedCalendarApi => _cachedCalendarApi;

  void _resetCachedApi() {
    _cachedCalendarApi = null;
    _ownedAuthClient?.close();
    _ownedAuthClient = null;
  }

  /// Stores tokens in [FlutterSecureStorage] without plain text (RN-160).
  Future<void> storeTokens({
    required String accessToken,
    String? refreshToken,
    DateTime? expiry,
  }) {
    _resetCachedApi();
    return _authSession.storeTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiry: expiry,
    );
  }

  /// Reads securely stored access token.
  Future<String?> getStoredAccessToken() => _authSession.getStoredAccessToken();

  /// Reads securely stored refresh token.
  Future<String?> getStoredRefreshToken() =>
      _authSession.getStoredRefreshToken();

  /// Reads stored token expiration.
  Future<DateTime?> getStoredTokenExpiry() =>
      _authSession.getStoredTokenExpiry();

  /// Clears all tokens from secure storage and in-memory caches (RN-158).
  Future<void> clearTokens() {
    _resetCachedApi();
    return _authSession.clearTokens();
  }

  /// Releases the cached HTTP client held by this adapter.
  void close() => _resetCachedApi();

  /// Returns a functional instance of Google Calendar API.
  Future<calendar.CalendarApi> _getCalendarApi({
    bool forceRefresh = false,
    bool interactive = true,
  }) async {
    if (_injectedCalendarApi != null) {
      return _injectedCalendarApi;
    }

    if (!forceRefresh &&
        _cachedCalendarApi != null &&
        _authSession.hasValidCachedToken) {
      return _cachedCalendarApi!;
    }
    _resetCachedApi();

    final Map<String, String> authHeaders;
    try {
      authHeaders = await _authSession.getAuthHeaders(
        forceRefresh: forceRefresh,
        interactive: interactive,
      );
    } on GoogleAuthUnavailableException {
      throw const FormatException(
        'Autenticação com Google cancelada ou indisponível',
      );
    }

    final authClient = GoogleBearerAuthClient(
      authHeaders,
      _httpClientFactory?.call(),
    );
    _ownedAuthClient = authClient;
    _cachedCalendarApi = calendar.CalendarApi(authClient);
    return _cachedCalendarApi!;
  }

  CalendarFailure _mapDetailedError(calendar.DetailedApiRequestError e) {
    final isAuth = e.status == 401 || e.status == 403;
    return CalendarFailure(
      isAuth
          ? 'Erro de autenticação no Google Calendar (${e.status}): ${e.message}'
          : 'Erro na API do Google Calendar (${e.status}): ${e.message}',
    );
  }

  /// Executes an API action handling authentication, expiration and network errors.
  Future<Result<T, CalendarFailure>> _execute<T>(
    Future<T> Function(calendar.CalendarApi api) action, {
    bool interactive = true,
  }) async {
    try {
      final api = await _getCalendarApi(interactive: interactive);
      final result = await action(api);
      return Ok(result);
    } on calendar.DetailedApiRequestError catch (e) {
      final isAuth = e.status == 401 || e.status == 403;
      if (isAuth) {
        await clearTokens();
        if (_injectedCalendarApi == null) {
          try {
            final refreshedApi = await _getCalendarApi(
              forceRefresh: true,
              interactive: interactive,
            );
            final result = await action(refreshedApi);
            return Ok(result);
          } on calendar.DetailedApiRequestError catch (retryError) {
            if (retryError.status == 401 || retryError.status == 403) {
              await clearTokens();
            }
            return Err(_mapDetailedError(retryError));
          } catch (retryError) {
            return Err(_mapGenericError(retryError));
          }
        }
      }
      return Err(_mapDetailedError(e));
    } on SocketException catch (e) {
      return Err(
        CalendarFailure(
          'Erro de rede ao comunicar com Google Calendar: ${e.message}',
          isNetworkError: true,
        ),
      );
    } on http.ClientException catch (e) {
      return Err(
        CalendarFailure(
          'Erro de rede na requisição HTTP: ${e.message}',
          isNetworkError: true,
        ),
      );
    } on TimeoutException catch (e) {
      return Err(
        CalendarFailure(
          'Tempo limite excedido na comunicação com Google Calendar: ${e.message}',
          isNetworkError: true,
        ),
      );
    } catch (e) {
      return Err(_mapGenericError(e));
    }
  }

  CalendarFailure _mapGenericError(Object e) {
    final msg = e.toString();
    final isNetwork =
        msg.contains('SocketException') ||
        msg.contains('ClientException') ||
        msg.contains('Network') ||
        msg.contains('Failed host lookup');
    return CalendarFailure(
      'Falha no Google Calendar: $e',
      isNetworkError: isNetwork,
    );
  }

  @override
  Future<Result<RemoteSnapshot, CalendarFailure>> pull(
    DateTimeRange window, {
    DateTime? updatedMin,
    bool interactive = true,
  }) async {
    return _execute((api) async {
      final items = <calendar.Event>[];
      final seenPageTokens = <String>{};
      String? pageToken;
      do {
        final response = await api.events.list(
          'primary',
          timeMin: window.start.toUtc(),
          timeMax: window.end.toUtc(),
          updatedMin: updatedMin?.toUtc(),
          singleEvents: true,
          showDeleted: true,
          pageToken: pageToken,
        );
        if (response.items != null) {
          items.addAll(response.items!);
        }
        final next = response.nextPageToken;
        if (next == null || next.isEmpty || !seenPageTokens.add(next)) {
          pageToken = null;
        } else {
          pageToken = next;
        }
      } while (pageToken != null);
      final remoteEvents = items.map((e) {
        final isCancelled = e.status == 'cancelled';
        DateTime? startDt;
        bool isAllDay = false;

        if (e.start != null) {
          if (e.start!.dateTime != null) {
            startDt = e.start!.dateTime!.toUtc();
            isAllDay = false;
          } else if (e.start!.date != null) {
            startDt = e.start!.date!;
            isAllDay = true;
          }
        }

        final updated = e.updated?.toUtc() ?? clock.nowUtc();

        return RemoteEvent(
          id: e.id ?? '',
          etag: e.etag ?? '',
          updatedAt: updated,
          summary: e.summary,
          description: e.description,
          start: startDt,
          allDay: isAllDay,
          status: isCancelled ? 'cancelled' : (e.status ?? 'confirmed'),
        );
      }).toList();

      return RemoteSnapshot(events: remoteEvents, snapshotAt: clock.nowUtc());
    }, interactive: interactive);
  }

  @override
  Future<Result<RemoteEvent, CalendarFailure>> push(
    TaskEvent e, {
    bool interactive = true,
  }) async {
    return _execute((api) async {
      final googleEvent = calendar.Event(
        summary: e.title,
        description: e.description,
        status: e.isDeleted ? 'cancelled' : 'confirmed',
      );

      if (e.start != null) {
        if (e.allDay) {
          final dateOnly = DateTime.utc(
            e.start!.year,
            e.start!.month,
            e.start!.day,
          );
          googleEvent.start = calendar.EventDateTime(date: dateOnly);
          googleEvent.end = calendar.EventDateTime(
            date: dateOnly.add(const Duration(days: 1)),
          );
        } else {
          final startUtc = e.start!.toUtc();
          final endUtc = startUtc.add(const Duration(hours: 1));
          googleEvent.start = calendar.EventDateTime(dateTime: startUtc);
          googleEvent.end = calendar.EventDateTime(dateTime: endUtc);
        }
      }

      calendar.Event resultEvent;
      if (e.remoteEventId != null && e.remoteEventId!.isNotEmpty) {
        resultEvent = await api.events.update(
          googleEvent,
          'primary',
          e.remoteEventId!,
        );
      } else {
        resultEvent = await api.events.insert(googleEvent, 'primary');
      }

      DateTime? startDt;
      bool isAllDay = false;

      if (resultEvent.start != null) {
        if (resultEvent.start!.dateTime != null) {
          startDt = resultEvent.start!.dateTime!.toUtc();
          isAllDay = false;
        } else if (resultEvent.start!.date != null) {
          startDt = resultEvent.start!.date!;
          isAllDay = true;
        }
      }

      return RemoteEvent(
        id: resultEvent.id ?? e.remoteEventId ?? '',
        etag: resultEvent.etag ?? '',
        updatedAt: resultEvent.updated?.toUtc() ?? clock.nowUtc(),
        summary: resultEvent.summary,
        description: resultEvent.description,
        start: startDt,
        allDay: isAllDay,
        status: resultEvent.status ?? 'confirmed',
      );
    }, interactive: interactive);
  }

  @override
  Future<Result<void, CalendarFailure>> deleteRemote(
    String eventId,
    String etag, {
    bool interactive = true,
  }) async {
    return _execute((api) async {
      try {
        await api.events.delete('primary', eventId);
      } on calendar.DetailedApiRequestError catch (e) {
        if (e.status != 404 && e.status != 410) {
          rethrow;
        }
      }
    }, interactive: interactive);
  }

  /// Desconecta a conta do Google, revogando acesso, removendo tokens salvos do
  /// `flutter_secure_storage` and clears authentication state in `google_sign_in` (RN-158, CA-5.1).
  ///
  /// Opcionalmente recebe [repository] para desvincular metadados remotos (`remoteEventId`, `remoteEtag`)
  /// of tasks saved in repository keeping 100% of data and local task states intact.
  /// Optionally accepts [settingsRepository] to revoke cloud backup authorization.
  @override
  Future<Result<void, CalendarFailure>> disconnect({
    TaskRepository? repository,
    SettingsRepository? settingsRepository,
    bool clearRemoteLinks = true,
  }) async {
    try {
      // 1-2. Clear saved tokens and GoogleSignIn session (RN-158, CA-5.1)
      _resetCachedApi();
      await _authSession.disconnect();

      // 3. Preserves all local tasks in repository unlinking remoteEventId/remoteEtag
      if (repository != null && clearRemoteLinks) {
        final tasksRes = await repository.allTasksForSync();
        if (tasksRes.isOk) {
          final tasks = tasksRes.valueOrNull!;
          for (final task in tasks) {
            if (task.remoteEventId != null || task.remoteEtag != null) {
              final unlinked = Task(
                id: task.id,
                title: task.title,
                notes: task.notes,
                category: task.category,
                dueAt: task.dueAt,
                allDay: task.allDay,
                isCompleted: task.isCompleted,
                completedAt: task.completedAt,
                recurringRuleId: task.recurringRuleId,
                sourcePresetId: task.sourcePresetId,
                syncState: SyncState.synced,
                createdAt: task.createdAt,
                updatedAt: task.updatedAt,
                deletedAt: task.deletedAt,
              );
              await repository.saveSyncedTask(unlinked);
            }
          }
        }
      }

      // 4. Revokes consent in settings if provided
      if (settingsRepository != null) {
        await settingsRepository.setCloudBackupAllowed(false);
        await settingsRepository.setCalendarLastSyncAt(null);
      }

      return const Ok(null);
    } catch (e) {
      return Err(CalendarFailure('Falha ao desconectar conta do Google: $e'));
    }
  }

  /// Alias para [disconnect] (RN-158).
  Future<Result<void, CalendarFailure>> signOut({
    TaskRepository? repository,
    SettingsRepository? settingsRepository,
    bool clearRemoteLinks = true,
  }) => disconnect(
    repository: repository,
    settingsRepository: settingsRepository,
    clearRemoteLinks: clearRemoteLinks,
  );
}
