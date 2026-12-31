import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';

class _MockSettingsRepository extends Mock implements SettingsRepository {}

void main() {
  test('PersistedSettingNotifier serializes writes and avoids stale rollback', () async {
    final repo = _MockSettingsRepository();
    final firstWrite = Completer<void>();

    when(() => repo.isVisualEffectsEnabled()).thenAnswer((_) async => true);
    when(() => repo.setVisualEffectsEnabled(false)).thenAnswer((_) async {
      await firstWrite.future;
      throw StateError('disk full');
    });
    when(() => repo.setVisualEffectsEnabled(true)).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);

    // Hydrate initial state.
    container.read(visualEffectsEnabledProvider);
    await Future<void>.delayed(Duration.zero);

    final notifier = container.read(visualEffectsEnabledProvider.notifier);

    final f1 = notifier.setEnabled(false);
    final f2 = notifier.setEnabled(true);

    firstWrite.complete();

    await expectLater(f1, throwsA(isA<StateError>()));
    await f2;

    // Second write succeeded with true; failed first write must not corrupt it.
    expect(container.read(visualEffectsEnabledProvider), isTrue);
  });
}
