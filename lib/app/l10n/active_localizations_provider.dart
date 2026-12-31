import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';

/// Active in-app [AppLocalizations] for non-widget Riverpod providers.
///
/// Overridden at the root [ProviderScope] to track the selected app locale
/// instead of reading `PlatformDispatcher.instance.locale` directly.
final activeAppLocalizationsProvider = Provider<AppLocalizations>(
  (ref) => lookupAppLocalizations(const Locale('en')),
);
