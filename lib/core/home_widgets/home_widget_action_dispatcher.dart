import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';

/// Parsed interactive action triggered from a native home screen widget.
final class HomeWidgetAction {
  /// Creates an interactive action with optional query [params].
  HomeWidgetAction({
    required this.domain,
    required this.verb,
    Map<String, String> params = const <String, String>{},
  }) : params = Map<String, String>.unmodifiable(params);

  /// Feature or domain identifier (for example, `'tasks'` or `'shopping'`).
  final String domain;

  /// Action verb within [domain] (for example, `'complete'` or `'toggle'`).
  final String verb;

  /// Query parameters parsed from the widget action URI.
  final Map<String, String> params;

  /// Parses an interactive URI matching `mshwidget://action/<domain>/<verb>?...`.
  ///
  /// Returns `null` when [uri] is null, uses another scheme, does not target
  /// the `action` host, or does not contain exactly two non-empty path
  /// segments.
  static HomeWidgetAction? tryParse(Uri? uri) {
    if (!HomeWidgetDeepLink.isWidgetUri(uri)) {
      return null;
    }
    final target = uri!;
    if (target.host != 'action') {
      return null;
    }

    final segments = target.pathSegments
        .where((segment) => segment.trim().isNotEmpty)
        .toList(growable: false);
    if (segments.length != 2) {
      return null;
    }

    return HomeWidgetAction(
      domain: segments[0].trim(),
      verb: segments[1].trim(),
      params: target.queryParameters,
    );
  }
}

/// Asynchronous handler invoked when a matching [HomeWidgetAction] arrives.
typedef HomeWidgetActionHandler = Future<void> Function(
  HomeWidgetAction action,
);

/// Callback invoked after a successful action to refresh the target widget.
typedef HomeWidgetRefreshCallback = Future<void> Function(HomeWidgetKind kind);

final class _ActionEntry {
  const _ActionEntry(this.handler, this.refreshKind);

  final HomeWidgetActionHandler handler;
  final HomeWidgetKind? refreshKind;
}

/// Routes `mshwidget://action/<domain>/<verb>` URIs to registered handlers.
class HomeWidgetActionDispatcher {
  /// Creates an action dispatcher with an optional post-action [onRefreshWidget]
  /// callback.
  HomeWidgetActionDispatcher({this.onRefreshWidget});

  /// Optional callback invoked after an action succeeds for a registered
  /// `refreshKind`.
  final HomeWidgetRefreshCallback? onRefreshWidget;
  final Map<(String, String), _ActionEntry> _handlers =
      <(String, String), _ActionEntry>{};

  /// Registers or replaces the [handler] for the given [domain] and [verb].
  ///
  /// When [refreshKind] is provided and `onRefreshWidget` was configured,
  /// [dispatch] triggers a best-effort refresh of [refreshKind] after [handler]
  /// completes.
  void register(
    String domain,
    String verb,
    HomeWidgetActionHandler handler, {
    HomeWidgetKind? refreshKind,
  }) {
    _handlers[(domain, verb)] = _ActionEntry(handler, refreshKind);
  }

  /// Removes any handler registered for [domain] and [verb].
  void unregister(String domain, String verb) {
    _handlers.remove((domain, verb));
  }

  /// Removes all registered action handlers.
  void clear() {
    _handlers.clear();
  }

  /// Dispatches [uri] to its registered handler.
  ///
  /// Returns `true` when a handler ran without throwing, or `false` when
  /// [uri] is malformed, has no matching handler, or the handler fails.
  /// Post-action refresh failures are isolated so action execution stays
  /// successful. Never throws.
  Future<bool> dispatch(Uri? uri) async {
    final action = HomeWidgetAction.tryParse(uri);
    if (action == null) {
      return false;
    }
    final entry = _handlers[(action.domain, action.verb)];
    if (entry == null) {
      return false;
    }
    try {
      await entry.handler(action);
    } on Object {
      return false;
    }
    final refreshKind = entry.refreshKind;
    final refreshCallback = onRefreshWidget;
    if (refreshKind != null && refreshCallback != null) {
      try {
        await refreshCallback(refreshKind);
      } on Object {
        // Isolate post-action refresh failures from action execution result.
      }
    }
    return true;
  }
}
