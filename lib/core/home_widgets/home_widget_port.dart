/// Pure-Dart port abstracting native OS home screen widget data and updates.
abstract interface class HomeWidgetPort {
  /// Persists a primitive [value] under [key]; passing `null` clears it.
  Future<bool> saveWidgetData<T>(String key, T? value);

  /// Reads [key], returning [defaultValue] when absent or type-incompatible.
  Future<T?> getWidgetData<T>(String key, {T? defaultValue});

  /// Requests an OS refresh for the given Android provider or iOS kind.
  Future<bool> updateWidget({String? androidName, String? iOSName});

  /// Configures the shared App Group identifier required on Apple platforms.
  Future<void> setAppGroupId(String appGroupId);

  /// Returns the URI that cold-launched the app from a home widget, if any.
  Future<Uri?> initiallyLaunchedFromHomeWidget();

  /// Emits URIs delivered when the user taps an active home widget.
  Stream<Uri?> get widgetClicked;

  /// Registers the background callback invoked on interactive widget actions.
  Future<void> registerInteractivityCallback(
    Future<void> Function(Uri? uri) callback,
  );
}
