import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/active_localizations_provider.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';

void main() {
  test('activeAppLocalizationsProvider tracks overridden app locale', () {
    final enContainer = ProviderContainer(
      overrides: [
        activeAppLocalizationsProvider.overrideWithValue(
          resolveNotificationLocalizations('en'),
        ),
      ],
    );
    addTearDown(enContainer.dispose);
    expect(enContainer.read(activeAppLocalizationsProvider).localeName, 'en');

    final ptContainer = ProviderContainer(
      overrides: [
        activeAppLocalizationsProvider.overrideWithValue(
          resolveNotificationLocalizations('pt_BR'),
        ),
      ],
    );
    addTearDown(ptContainer.dispose);
    expect(
      ptContainer.read(activeAppLocalizationsProvider).localeName,
      startsWith('pt'),
    );
  });
}
