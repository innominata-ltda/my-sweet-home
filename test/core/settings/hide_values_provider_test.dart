import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';

import '../../fakes/fake_settings_repository.dart';

class _ThrowingSettingsRepository extends FakeSettingsRepository {
  @override
  Future<bool> isHideValuesEnabled() =>
      Future<bool>.error(StateError('read failed'));

  @override
  Future<void> setHideValuesEnabled(bool value) =>
      Future<void>.error(StateError('write failed'));
}

class _DelayedInitialSettingsRepository extends FakeSettingsRepository {
  _DelayedInitialSettingsRepository(this._initialCompleter);

  final Completer<bool> _initialCompleter;

  @override
  Future<bool> isHideValuesEnabled() => _initialCompleter.future;
}

void main() {
  group('HideValuesNotifier', () {
    test('defaults to false and stays false when repo returns false', () async {
      final repo = FakeSettingsRepository(hideValuesEnabled: false);
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      expect(container.read(hideValuesEnabledProvider), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(hideValuesEnabledProvider), isFalse);
    });

    test('loads persisted true value from SettingsRepository', () async {
      final repo = FakeSettingsRepository(hideValuesEnabled: true);
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      // Optimistic initial value is false before async load completes.
      expect(container.read(hideValuesEnabledProvider), isFalse);

      await Future<void>.delayed(Duration.zero);
      expect(container.read(hideValuesEnabledProvider), isTrue);
    });

    test(
      'setEnabled updates state and persists to SettingsRepository',
      () async {
        final repo = FakeSettingsRepository(hideValuesEnabled: false);
        final container = ProviderContainer(
          overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(hideValuesEnabledProvider.notifier);
        await notifier.setEnabled(true);
        expect(container.read(hideValuesEnabledProvider), isTrue);
        expect(await repo.isHideValuesEnabled(), isTrue);

        await notifier.setEnabled(false);
        expect(container.read(hideValuesEnabledProvider), isFalse);
        expect(await repo.isHideValuesEnabled(), isFalse);
      },
    );

    test('late initial load does not overwrite explicit setEnabled', () async {
      final completer = Completer<bool>();
      final repo = _DelayedInitialSettingsRepository(completer);
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      container.read(hideValuesEnabledProvider);
      await container.read(hideValuesEnabledProvider.notifier).setEnabled(true);
      expect(container.read(hideValuesEnabledProvider), isTrue);

      completer.complete(false);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(hideValuesEnabledProvider), isTrue);
    });

    test('isolates missing databaseProvider during load and update', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(hideValuesEnabledProvider), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(hideValuesEnabledProvider), isFalse);

      await expectLater(
        container.read(hideValuesEnabledProvider.notifier).setEnabled(true),
        completes,
      );
      expect(container.read(hideValuesEnabledProvider), isTrue);
    });

    test(
      'rolls back and rethrows when SettingsRepository fails on update',
      () async {
        final container = ProviderContainer(
          overrides: [
            settingsRepositoryProvider.overrideWithValue(
              _ThrowingSettingsRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(hideValuesEnabledProvider), isFalse);
        await Future<void>.delayed(Duration.zero);
        expect(container.read(hideValuesEnabledProvider), isFalse);

        await expectLater(
          container.read(hideValuesEnabledProvider.notifier).setEnabled(true),
          throwsStateError,
        );
        expect(container.read(hideValuesEnabledProvider), isFalse);
      },
    );
  });
}
