import 'dart:async';

import 'package:my_sweet_home/core/home_widgets/home_widget_port.dart';

/// In-memory fake implementation of [HomeWidgetPort] with fault-injection flags
/// for testing widget snapshot publishing, deep links, and action callbacks.
class FakeHomeWidgetPort implements HomeWidgetPort {
  /// Creates a fake port optionally seeded with an [initialUri].
  FakeHomeWidgetPort({this.initialUri});

  /// Shared key-value storage backing [saveWidgetData] and [getWidgetData].
  final Map<String, Object?> data = <String, Object?>{};

  /// Android widget provider names passed to [updateWidget].
  final List<String> updatedAndroidNames = <String>[];

  /// iOS WidgetKit kind names passed to [updateWidget].
  final List<String> updatedIOSNames = <String>[];

  /// Most recent App Group identifier configured via [setAppGroupId].
  String? configuredAppGroupId;

  /// URI returned by [initiallyLaunchedFromHomeWidget].
  Uri? initialUri;

  /// Most recent callback registered via [registerInteractivityCallback].
  Future<void> Function(Uri? uri)? registeredCallback;

  /// Total number of successful [updateWidget] calls.
  int updateCallCount = 0;

  /// Return value for [saveWidgetData] when [throwOnSave] is false.
  bool saveResult = true;

  /// Return value for [updateWidget] when [throwOnUpdate] is false.
  bool updateResult = true;

  /// Fault-injection flag forcing [saveWidgetData] to throw.
  bool throwOnSave = false;

  /// Fault-injection flag forcing [getWidgetData] to throw.
  bool throwOnGet = false;

  /// Fault-injection flag forcing [updateWidget] to throw.
  bool throwOnUpdate = false;

  /// Fault-injection flag forcing [registerInteractivityCallback] to throw.
  bool throwOnRegister = false;

  /// Fault-injection flag forcing [setAppGroupId] to throw.
  bool throwOnSetAppGroup = false;

  final StreamController<Uri?> _clickController =
      StreamController<Uri?>.broadcast();

  @override
  Future<bool> saveWidgetData<T>(String key, T? value) async {
    if (throwOnSave) {
      throw Exception('Simulated failure in saveWidgetData');
    }
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
    return saveResult;
  }

  @override
  Future<T?> getWidgetData<T>(String key, {T? defaultValue}) async {
    if (throwOnGet) {
      throw Exception('Simulated failure in getWidgetData');
    }
    if (!data.containsKey(key)) {
      return defaultValue;
    }
    final value = data[key];
    if (value is T) {
      return value;
    }
    return defaultValue;
  }

  @override
  Future<bool> updateWidget({String? androidName, String? iOSName}) async {
    if (throwOnUpdate) {
      throw Exception('Simulated failure in updateWidget');
    }
    updateCallCount++;
    if (androidName != null) {
      updatedAndroidNames.add(androidName);
    }
    if (iOSName != null) {
      updatedIOSNames.add(iOSName);
    }
    return updateResult;
  }

  @override
  Future<void> setAppGroupId(String appGroupId) async {
    if (throwOnSetAppGroup) {
      throw Exception('Simulated failure in setAppGroupId');
    }
    configuredAppGroupId = appGroupId;
  }

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() async => initialUri;

  @override
  Stream<Uri?> get widgetClicked => _clickController.stream;

  @override
  Future<void> registerInteractivityCallback(
    Future<void> Function(Uri? uri) callback,
  ) async {
    if (throwOnRegister) {
      throw Exception('Simulated failure in registerInteractivityCallback');
    }
    registeredCallback = callback;
  }

  /// Emits [uri] on [widgetClicked] if the stream has not been disposed.
  void emitClick(Uri? uri) {
    if (!_clickController.isClosed) {
      _clickController.add(uri);
    }
  }

  /// Closes the internal broadcast stream controller.
  Future<void> dispose() => _clickController.close();
}
