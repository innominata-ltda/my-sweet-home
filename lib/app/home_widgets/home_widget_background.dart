import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/database/database_vault.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

/// Async handler invoked for interactive widget callbacks in background mode.
typedef HomeWidgetBackgroundHandler = Future<void> Function(Uri? uri);

/// Function that opens the application [DatabaseVault] for a background
/// widget action invocation.
typedef BackgroundVaultOpener = Future<VaultOpening> Function();

/// Default dispatcher used by [homeWidgetBackgroundCallback] when custom
/// in-memory handlers are registered (primarily in tests).
final HomeWidgetActionDispatcher homeWidgetBackgroundDispatcher =
    HomeWidgetActionDispatcher();

Future<VaultOpening> _defaultVaultOpener() => DefaultDatabaseVault().open();

BackgroundVaultOpener _vaultOpener = _defaultVaultOpener;
List<Override> _extraOverrides = const <Override>[];
Future<void> _serialQueue = Future<void>.value();

/// Replaces the vault opener and optional Riverpod [overrides] used by cold
/// background widget execution. Passing `null` restores production defaults.
void setHomeWidgetBackgroundBootstrap({
  BackgroundVaultOpener? vaultOpener,
  List<Override>? overrides,
}) {
  _vaultOpener = vaultOpener ?? _defaultVaultOpener;
  _extraOverrides = overrides ?? const <Override>[];
}

Future<void> _defaultBackgroundHandler(Uri? uri) async {
  if (HomeWidgetAction.tryParse(uri) == null) {
    return;
  }
  if (await homeWidgetBackgroundDispatcher.dispatch(uri)) {
    return;
  }

  final next = _serialQueue.then((_) => _runColdBackgroundAction(uri!));
  _serialQueue = next.catchError((Object _) {});
  await next;
}

Future<void> _runColdBackgroundAction(Uri uri) async {
  WidgetsFlutterBinding.ensureInitialized();
  final opening = await _vaultOpener();
  final AppDatabase? db = switch (opening) {
    VaultReady(:final db) => db,
    VaultConversionFailed(:final plaintextDb) => plaintextDb,
    VaultKeyUnavailable() => null,
  };
  if (db == null) {
    return;
  }

  final container = ProviderContainer(
    overrides: <Override>[
      databaseProvider.overrideWithValue(db),
      homeWidgetSnapshotBuildersProvider.overrideWith(
        buildAppHomeWidgetSnapshotBuilders,
      ),
      homeWidgetActionDispatcherProvider.overrideWith(
        buildAppHomeWidgetActionDispatcher,
      ),
      ..._extraOverrides,
    ],
  );
  try {
    await container.read(homeWidgetActionDispatcherProvider).dispatch(uri);
  } finally {
    container.dispose();
    await db.close();
  }
}

HomeWidgetBackgroundHandler _backgroundHandler = _defaultBackgroundHandler;

/// Active handler delegated to by [homeWidgetBackgroundCallback].
HomeWidgetBackgroundHandler get homeWidgetBackgroundHandler =>
    _backgroundHandler;

/// Replaces [homeWidgetBackgroundHandler], or restores the default
/// [_defaultBackgroundHandler] runner when `null` is passed.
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
