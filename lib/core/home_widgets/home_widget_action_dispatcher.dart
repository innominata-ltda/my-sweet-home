import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';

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

/// Routes `mshwidget://action/<domain>/<verb>` URIs to registered handlers.
class HomeWidgetActionDispatcher {
  final Map<(String, String), HomeWidgetActionHandler> _handlers =
      <(String, String), HomeWidgetActionHandler>{};

  /// Registers or replaces the [handler] for the given [domain] and [verb].
  void register(String domain, String verb, HomeWidgetActionHandler handler) {
    _handlers[(domain, verb)] = handler;
  }

  /// Dispatches [uri] to its registered handler.
  ///
  /// Returns `true` when a handler ran without throwing, or `false` when
  /// [uri] is malformed, has no matching handler, or the handler fails.
  /// Never throws.
  Future<bool> dispatch(Uri? uri) async {
    final action = HomeWidgetAction.tryParse(uri);
    if (action == null) {
      return false;
    }
    final handler = _handlers[(action.domain, action.verb)];
    if (handler == null) {
      return false;
    }
    try {
      await handler(action);
      return true;
    } on Object {
      return false;
    }
  }
}
