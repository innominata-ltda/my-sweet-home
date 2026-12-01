import 'package:flutter/foundation.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';

/// Async handler invoked for interactive widget callbacks in background mode.
typedef HomeWidgetBackgroundHandler = Future<void> Function(Uri? uri);

/// Default dispatcher used by [homeWidgetBackgroundCallback] when no custom
/// handler is configured.
final HomeWidgetActionDispatcher homeWidgetBackgroundDispatcher =
    HomeWidgetActionDispatcher();

Future<void> _defaultBackgroundHandler(Uri? uri) async {
  await homeWidgetBackgroundDispatcher.dispatch(uri);
}

HomeWidgetBackgroundHandler _backgroundHandler = _defaultBackgroundHandler;

/// Active handler delegated to by [homeWidgetBackgroundCallback].
HomeWidgetBackgroundHandler get homeWidgetBackgroundHandler =>
    _backgroundHandler;

/// Replaces [homeWidgetBackgroundHandler] for testing, or restores the default
/// [homeWidgetBackgroundDispatcher] runner when `null` is passed.
@visibleForTesting
void setHomeWidgetBackgroundHandler(HomeWidgetBackgroundHandler? handler) {
  _backgroundHandler = handler ?? _defaultBackgroundHandler;
}

/// Top-level background callback entry point registered with `HomeWidgetPort`.
///
/// Catches all [Object] errors so background isolates never crash on malformed
/// URIs or failing action handlers.
@pragma('vm:entry-point')
Future<void> homeWidgetBackgroundCallback(Uri? uri) async {
  try {
    await _backgroundHandler(uri);
  } on Object {
    // Isolate background callback failures to avoid crashing the isolate.
  }
}
