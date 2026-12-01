import 'dart:io';

import 'package:home_widget/home_widget.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_port.dart';

/// Function signature matching `HomeWidget.saveWidgetData`.
typedef HomeWidgetSaveDataFn = Future<bool?> Function<T>(String key, T? value);

/// Function signature matching `HomeWidget.getWidgetData`.
typedef HomeWidgetGetDataFn = Future<T?> Function<T>(
  String key, {
  T? defaultValue,
});

/// Function signature matching `HomeWidget.updateWidget`.
typedef HomeWidgetUpdateFn = Future<bool?> Function({
  String? name,
  String? androidName,
  String? iOSName,
  String? qualifiedAndroidName,
});

/// Function signature matching `HomeWidget.setAppGroupId`.
typedef HomeWidgetSetAppGroupIdFn = Future<bool?> Function(String groupId);

/// Function signature matching `HomeWidget.initiallyLaunchedFromHomeWidget`.
typedef HomeWidgetInitialLaunchFn = Future<Uri?> Function();

/// Function signature returning the widget click stream.
typedef HomeWidgetClickStreamFn = Stream<Uri?> Function();

/// Function signature matching `HomeWidget.registerInteractivityCallback`.
typedef HomeWidgetRegisterInteractivityFn = Future<bool?> Function(
  Future<void> Function(Uri? uri) callback,
);

/// Adapter implementing [HomeWidgetPort] over `package:home_widget`.
class HomeWidgetAdapter implements HomeWidgetPort {
  /// Creates a [HomeWidgetAdapter] with optional test-time seam overrides.
  HomeWidgetAdapter({
    HomeWidgetSaveDataFn? saveWidgetData,
    HomeWidgetGetDataFn? getWidgetData,
    HomeWidgetUpdateFn? updateWidget,
    HomeWidgetSetAppGroupIdFn? setAppGroupId,
    HomeWidgetInitialLaunchFn? initiallyLaunchedFromHomeWidget,
    HomeWidgetClickStreamFn? widgetClickedStream,
    HomeWidgetRegisterInteractivityFn? registerInteractivityCallback,
    this.isSupportedOverride,
    this.androidPackagePrefix = 'widgets.',
  }) : _saveWidgetData = saveWidgetData ?? HomeWidget.saveWidgetData,
       _getWidgetData = getWidgetData ?? HomeWidget.getWidgetData,
       _updateWidget = updateWidget ?? HomeWidget.updateWidget,
       _setAppGroupId = setAppGroupId ?? HomeWidget.setAppGroupId,
       _initiallyLaunchedFromHomeWidget =
           initiallyLaunchedFromHomeWidget ??
           HomeWidget.initiallyLaunchedFromHomeWidget,
       _widgetClickedStream =
           widgetClickedStream ?? _defaultWidgetClickedStream,
       _registerInteractivityCallback =
           registerInteractivityCallback ??
           HomeWidget.registerInteractivityCallback;

  final HomeWidgetSaveDataFn _saveWidgetData;
  final HomeWidgetGetDataFn _getWidgetData;
  final HomeWidgetUpdateFn _updateWidget;
  final HomeWidgetSetAppGroupIdFn _setAppGroupId;
  final HomeWidgetInitialLaunchFn _initiallyLaunchedFromHomeWidget;
  final HomeWidgetClickStreamFn _widgetClickedStream;
  final HomeWidgetRegisterInteractivityFn _registerInteractivityCallback;

  /// Optional platform-support override used in tests.
  final bool? isSupportedOverride;

  /// Sub-package prefix prepended to unqualified Android provider names.
  final String androidPackagePrefix;

  static Stream<Uri?> _defaultWidgetClickedStream() => HomeWidget.widgetClicked;

  bool get _isSupported =>
      isSupportedOverride ?? (Platform.isAndroid || Platform.isIOS);

  @override
  Future<bool> saveWidgetData<T>(String key, T? value) async {
    if (!_isSupported) return false;
    try {
      final saved = await _saveWidgetData<T>(key, value);
      return saved ?? false;
    } on Object {
      return false;
    }
  }

  @override
  Future<T?> getWidgetData<T>(String key, {T? defaultValue}) async {
    if (!_isSupported) return defaultValue;
    try {
      final value = await _getWidgetData<T>(key, defaultValue: defaultValue);
      return value ?? defaultValue;
    } on Object {
      return defaultValue;
    }
  }

  @override
  Future<bool> updateWidget({String? androidName, String? iOSName}) async {
    if (!_isSupported) return false;
    try {
      final String? resolvedAndroidName;
      final String? resolvedQualifiedAndroidName;
      if (androidName == null) {
        resolvedAndroidName = null;
        resolvedQualifiedAndroidName = null;
      } else if (androidName.contains('.')) {
        resolvedAndroidName = null;
        resolvedQualifiedAndroidName = androidName;
      } else {
        resolvedAndroidName = '$androidPackagePrefix$androidName';
        resolvedQualifiedAndroidName = null;
      }

      final updated = await _updateWidget(
        androidName: resolvedAndroidName,
        iOSName: iOSName,
        qualifiedAndroidName: resolvedQualifiedAndroidName,
      );
      return updated ?? false;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> setAppGroupId(String appGroupId) async {
    if (!_isSupported) return;
    try {
      await _setAppGroupId(appGroupId);
    } on Object {
      // Ignore platform failures so callers degrade gracefully.
    }
  }

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() async {
    if (!_isSupported) return null;
    try {
      return await _initiallyLaunchedFromHomeWidget();
    } on Object {
      return null;
    }
  }

  @override
  Stream<Uri?> get widgetClicked {
    if (!_isSupported) {
      return const Stream<Uri?>.empty();
    }
    try {
      return _widgetClickedStream();
    } on Object {
      return const Stream<Uri?>.empty();
    }
  }

  @override
  Future<void> registerInteractivityCallback(
    Future<void> Function(Uri? uri) callback,
  ) async {
    if (!_isSupported) return;
    try {
      await _registerInteractivityCallback(callback);
    } on Object {
      // Ignore platform failures so background setup never crashes callers.
    }
  }
}
