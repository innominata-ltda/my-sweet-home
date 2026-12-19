import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/regionalization/regionalization_models.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';

import '../../fakes/fake_settings_repository.dart';

class _ConfigurableRepo extends FakeSettingsRepository {
  _ConfigurableRepo({
    this.initialEffects = true,
    this.initialOnboarding = false,
    this.initialLocale = AppLocaleRegistry.systemLocaleId,
    this.initialFormat = ReceiptFormatCatalog.autoFormatId,
    this.throwOnWrite = false,
    this.loadCompleter,
    this.writeCompleter,
  });

  final bool initialEffects;
  final bool initialOnboarding;
  final String initialLocale;
  final String initialFormat;
  final bool throwOnWrite;
  final Completer<void>? loadCompleter;
  final Completer<void>? writeCompleter;

  @override
  Future<bool> isVisualEffectsEnabled() async {
    await loadCompleter?.future;
    return initialEffects;
  }

  @override
  Future<void> setVisualEffectsEnabled(bool value) async {
    await writeCompleter?.future;
    if (throwOnWrite) throw StateError('effects write failed');
    await super.setVisualEffectsEnabled(value);
  }

  @override
  Future<bool> isOnboardingCompleted() async {
    await loadCompleter?.future;
    return initialOnboarding;
  }

  @override
  Future<void> setOnboardingCompleted(bool value) async {
    await writeCompleter?.future;
    if (throwOnWrite) throw StateError('onboarding write failed');
    await super.setOnboardingCompleted(value);
  }

  @override
  Future<String> getAppLocale() async {
    await loadCompleter?.future;
    return initialLocale;
  }

  @override
  Future<void> setAppLocale(String localeId) async {
    await writeCompleter?.future;
    if (throwOnWrite) throw StateError('locale write failed');
    await super.setAppLocale(localeId);
  }

  @override
  Future<String> getReceiptFormat() async {
    await loadCompleter?.future;
    return initialFormat;
  }

  @override
  Future<void> setReceiptFormat(String formatId) async {
    await writeCompleter?.future;
    if (throwOnWrite) throw StateError('format write failed');
    await super.setReceiptFormat(formatId);
  }
}

ProviderContainer _container(FakeSettingsRepository repo) {
  return ProviderContainer(
    overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
  );
}

void main() {
  test('all four notifiers roll back and rethrow on write failure', () async {
    final container = _container(_ConfigurableRepo(throwOnWrite: true));
    addTearDown(container.dispose);

    await expectLater(
      container.read(visualEffectsEnabledProvider.notifier).setEnabled(false),
      throwsStateError,
    );
    expect(container.read(visualEffectsEnabledProvider), isTrue);

    await expectLater(
      container.read(onboardingCompletedProvider.notifier).setCompleted(true),
      throwsStateError,
    );
    expect(container.read(onboardingCompletedProvider), isFalse);

    await expectLater(
      container.read(appLocaleProvider.notifier).setLocale('pt_BR'),
      throwsStateError,
    );
    expect(container.read(appLocaleProvider), AppLocaleRegistry.systemLocaleId);

    await expectLater(
      container.read(receiptFormatProvider.notifier).setFormat('br_nfce'),
      throwsStateError,
    );
    expect(
      container.read(receiptFormatProvider),
      ReceiptFormatCatalog.autoFormatId,
    );
  });

  test('late initial load does not overwrite explicit updates', () async {
    final loadCompleter = Completer<void>();
    final repo = _ConfigurableRepo(
      initialEffects: false,
      initialOnboarding: false,
      initialLocale: 'en',
      initialFormat: 'us_receipt',
      loadCompleter: loadCompleter,
    );
    final container = _container(repo);
    addTearDown(container.dispose);

    container.read(visualEffectsEnabledProvider);
    container.read(onboardingCompletedProvider);
    container.read(appLocaleProvider);
    container.read(receiptFormatProvider);

    await container
        .read(visualEffectsEnabledProvider.notifier)
        .setEnabled(true);
    await container
        .read(onboardingCompletedProvider.notifier)
        .setCompleted(true);
    await container.read(appLocaleProvider.notifier).setLocale('pt_BR');
    await container.read(receiptFormatProvider.notifier).setFormat('br_nfce');

    loadCompleter.complete();
    await Future<void>.delayed(Duration.zero);

    expect(container.read(visualEffectsEnabledProvider), isTrue);
    expect(container.read(onboardingCompletedProvider), isTrue);
    expect(container.read(appLocaleProvider), 'pt_BR');
    expect(container.read(receiptFormatProvider), 'br_nfce');
  });

  test(
    'disposing container during async load or write does not throw',
    () async {
      final loadCompleter = Completer<void>();
      final writeCompleter = Completer<void>();
      final repo = _ConfigurableRepo(
        loadCompleter: loadCompleter,
        writeCompleter: writeCompleter,
        throwOnWrite: true,
      );
      final container = _container(repo);

      container.read(visualEffectsEnabledProvider);
      final writeFuture = container
          .read(visualEffectsEnabledProvider.notifier)
          .setEnabled(false);

      container.dispose();
      loadCompleter.complete();
      writeCompleter.complete();

      await expectLater(writeFuture, throwsStateError);
    },
  );

  test('rethrows non-UnimplementedError when reading settings repo', () async {
    final container = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWith(
          (_) => throw StateError('storage unavailable'),
        ),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(visualEffectsEnabledProvider.notifier).setEnabled(false),
      throwsA(isA<ProviderException>()),
    );
    expect(container.read(visualEffectsEnabledProvider), isTrue);
  });
}
