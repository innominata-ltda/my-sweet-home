import 'dart:async';

/// Optional callback invoked when a lifecycle participant throws synchronously
/// or returns a failing [Future].
typedef AppLifecycleErrorHandler = void Function(
  Object error,
  StackTrace stackTrace,
);

/// Registers optional callbacks for application lifecycle events.
class AppLifecycleParticipant {
  const AppLifecycleParticipant({
    this.onInit,
    this.onResume,
    this.onInactive,
    this.onPause,
    this.onDispose,
  });

  /// Called once after the root widget renders its first frame.
  final FutureOr<void> Function()? onInit;

  /// Called when the application returns to the foreground.
  final FutureOr<void> Function()? onResume;

  /// Called when the application enters an inactive state.
  final FutureOr<void> Function()? onInactive;

  /// Called when the application enters the paused state.
  final FutureOr<void> Function()? onPause;

  /// Called when the root widget is disposed.
  final FutureOr<void> Function()? onDispose;
}

/// Dispatches application lifecycle events across [AppLifecycleParticipant]s
/// with per-participant error isolation so one failing hook never blocks others.
class AppLifecycleCoordinator {
  AppLifecycleCoordinator({
    List<AppLifecycleParticipant> participants = const [],
    this._onError,
  }) : _participants = List<AppLifecycleParticipant>.unmodifiable(participants);

  final List<AppLifecycleParticipant> _participants;
  final AppLifecycleErrorHandler? _onError;

  /// Dispatches [AppLifecycleParticipant.onInit] to all participants.
  Future<void> init() => _dispatch((p) => p.onInit);

  /// Dispatches [AppLifecycleParticipant.onResume] to all participants.
  Future<void> onResume() => _dispatch((p) => p.onResume);

  /// Dispatches [AppLifecycleParticipant.onInactive] to all participants.
  Future<void> onInactive() => _dispatch((p) => p.onInactive);

  /// Dispatches [AppLifecycleParticipant.onPause] to all participants.
  Future<void> onPause() => _dispatch((p) => p.onPause);

  /// Dispatches [AppLifecycleParticipant.onDispose] to all participants.
  Future<void> dispose() => _dispatch((p) => p.onDispose);

  Future<void> _dispatch(
    FutureOr<void> Function()? Function(AppLifecycleParticipant participant)
    select,
  ) {
    final pending = <Future<void>>[];
    for (final participant in _participants) {
      final callback = select(participant);
      if (callback == null) continue;
      try {
        final result = callback();
        if (result is Future) {
          pending.add(
            result.then<void>(
              (_) {},
              onError: (Object error, StackTrace stackTrace) {
                _onError?.call(error, stackTrace);
              },
            ),
          );
        }
      } catch (error, stackTrace) {
        _onError?.call(error, stackTrace);
      }
    }
    if (pending.isEmpty) {
      return Future<void>.value();
    }
    return Future.wait<void>(pending).then<void>((_) {});
  }
}
