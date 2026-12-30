import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/data/settings/drift_settings_repository.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart';

void main() {
  group('DriftSettingsRepository (RN-235, REPO-009, RN-333)', () {
    late AppDatabase db;
    late DriftSettingsRepository repository;

    setUp(() {
      db = AppDatabase.memory();
      repository = DriftSettingsRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('cloud_backup consent is false by default (offline-first)', () async {
      expect(await repository.isCloudBackupAllowed(), isFalse);
    });

    test('setCloudBackupAllowed altera e persiste no banco', () async {
      await repository.setCloudBackupAllowed(true);
      expect(await repository.isCloudBackupAllowed(), isTrue);

      await repository.setCloudBackupAllowed(false);
      expect(await repository.isCloudBackupAllowed(), isFalse);
    });

    test('cloud_ocr consent is false by default', () async {
      expect(await repository.isCloudOcrAllowed(), isFalse);
    });

    test('setCloudOcrAllowed altera e persiste no banco', () async {
      await repository.setCloudOcrAllowed(true);
      expect(await repository.isCloudOcrAllowed(), isTrue);
    });

    test('delete_receipt_photo is true by default', () async {
      expect(await repository.isDeleteReceiptPhotoEnabled(), isTrue);
    });

    test('setDeleteReceiptPhotoEnabled altera e persiste no banco', () async {
      await repository.setDeleteReceiptPhotoEnabled(false);
      expect(await repository.isDeleteReceiptPhotoEnabled(), isFalse);
    });

    test('hide_values is false by default', () async {
      expect(await repository.isHideValuesEnabled(), isFalse);
    });

    test('setHideValuesEnabled altera e persiste no banco', () async {
      await repository.setHideValuesEnabled(true);
      expect(await repository.isHideValuesEnabled(), isTrue);
      await repository.setHideValuesEnabled(false);
      expect(await repository.isHideValuesEnabled(), isFalse);
    });

    test('household_sync consent is false by default', () async {
      expect(await repository.isHouseholdSyncAllowed(), isFalse);
    });

    test('setHouseholdSyncAllowed altera e persiste no banco', () async {
      await repository.setHouseholdSyncAllowed(true);
      expect(await repository.isHouseholdSyncAllowed(), isTrue);
      await repository.setHouseholdSyncAllowed(false);
      expect(await repository.isHouseholdSyncAllowed(), isFalse);
    });

    test('household_sync_remote consent is false by default', () async {
      expect(await repository.isHouseholdSyncRemoteAllowed(), isFalse);
    });

    test('setHouseholdSyncRemoteAllowed altera e persiste no banco', () async {
      await repository.setHouseholdSyncRemoteAllowed(true);
      expect(await repository.isHouseholdSyncRemoteAllowed(), isTrue);
      await repository.setHouseholdSyncRemoteAllowed(false);
      expect(await repository.isHouseholdSyncRemoteAllowed(), isFalse);
    });

    test('visual_effects_enabled is true by default (RF-014)', () async {
      expect(await repository.isVisualEffectsEnabled(), isTrue);
    });

    test('setVisualEffectsEnabled altera e persiste no banco', () async {
      await repository.setVisualEffectsEnabled(false);
      expect(await repository.isVisualEffectsEnabled(), isFalse);
      await repository.setVisualEffectsEnabled(true);
      expect(await repository.isVisualEffectsEnabled(), isTrue);
    });

    test('onboarding_completed is false by default (RF-009)', () async {
      expect(await repository.isOnboardingCompleted(), isFalse);
    });

    test('setOnboardingCompleted altera e persiste no banco', () async {
      await repository.setOnboardingCompleted(true);
      expect(await repository.isOnboardingCompleted(), isTrue);
      await repository.setOnboardingCompleted(false);
      expect(await repository.isOnboardingCompleted(), isFalse);
    });

    test(
      'settingsRepositoryProvider resolves repository with db and clock',
      () async {
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(const SystemClock()),
          ],
        );
        addTearDown(container.dispose);

        final repo = container.read(settingsRepositoryProvider);
        expect(repo, isA<DriftSettingsRepository>());
        expect(await repo.isHouseholdSyncRemoteAllowed(), isFalse);
      },
    );

    test('app_locale defaults to system and persists valid choices', () async {
      expect(await repository.getAppLocale(), 'system');

      await repository.setAppLocale('pt_BR');
      expect(await repository.getAppLocale(), 'pt_BR');

      await repository.setAppLocale('unknown_xx');
      expect(await repository.getAppLocale(), 'system');
    });

    test(
      'receipt_format defaults to auto and persists valid choices',
      () async {
        expect(await repository.getReceiptFormat(), 'auto');

        await repository.setReceiptFormat('br_nfce');
        expect(await repository.getReceiptFormat(), 'br_nfce');

        await repository.setReceiptFormat('unknown_fmt');
        expect(await repository.getReceiptFormat(), 'auto');
      },
    );

    test(
      'retention_notifications_enabled defaults to true and persists',
      () async {
        expect(await repository.isRetentionNotificationsEnabled(), isTrue);

        await repository.setRetentionNotificationsEnabled(false);
        expect(await repository.isRetentionNotificationsEnabled(), isFalse);

        await repository.setRetentionNotificationsEnabled(true);
        expect(await repository.isRetentionNotificationsEnabled(), isTrue);
      },
    );

    test('sync_notifications_enabled defaults to true and persists', () async {
      expect(await repository.isSyncNotificationsEnabled(), isTrue);

      await repository.setSyncNotificationsEnabled(false);
      expect(await repository.isSyncNotificationsEnabled(), isFalse);

      await repository.setSyncNotificationsEnabled(true);
      expect(await repository.isSyncNotificationsEnabled(), isTrue);
    });

    test(
      'last_app_open_timestamp defaults to null and roundtrips ISO 8601',
      () async {
        expect(await repository.getLastAppOpenTimestamp(), isNull);

        final ts = DateTime(2026, 11, 14, 10, 30, 0);
        await repository.setLastAppOpenTimestamp(ts);
        expect(await repository.getLastAppOpenTimestamp(), ts);
      },
    );

    test(
      'calendar_last_sync_at_utc defaults to null, persists UTC, and clears',
      () async {
        expect(await repository.getCalendarLastSyncAt(), isNull);

        final ts = DateTime.utc(2026, 12, 18, 12, 30, 0);
        await repository.setCalendarLastSyncAt(ts);
        expect(await repository.getCalendarLastSyncAt(), ts);

        await repository.setCalendarLastSyncAt(null);
        expect(await repository.getCalendarLastSyncAt(), isNull);
      },
    );

    test(
      'household_member_announced defaults to false and persists changes',
      () async {
        expect(await repository.isMemberAnnounced(), isFalse);

        await repository.setMemberAnnounced(true);
        expect(await repository.isMemberAnnounced(), isTrue);

        await repository.setMemberAnnounced(false);
        expect(await repository.isMemberAnnounced(), isFalse);
      },
    );
    test(
      'revoking consent preserves grantedAt and records UTC revokedAt',
      () async {
        final t1 = DateTime.utc(2026, 1, 10, 8, 0);
        final t2 = DateTime.utc(2026, 1, 11, 9, 30);
        final t3 = DateTime.utc(2026, 1, 12, 10, 45);
        var now = t1;
        final repo = DriftSettingsRepository(
          db,
          clock: _MutableClock(() => now),
        );

        await repo.setCloudOcrAllowed(true);
        var row = await (db.select(
          db.consents,
        )..where((t) => t.key.equals('cloud_ocr'))).getSingle();
        expect(row.granted, isTrue);
        expect(row.grantedAt, t1.toIso8601String());
        expect(row.revokedAt, isNull);

        now = t2;
        await repo.setCloudOcrAllowed(false);
        row = await (db.select(
          db.consents,
        )..where((t) => t.key.equals('cloud_ocr'))).getSingle();
        expect(row.granted, isFalse);
        expect(row.grantedAt, t1.toIso8601String());
        expect(row.revokedAt, t2.toIso8601String());

        now = t3;
        await repo.setCloudOcrAllowed(true);
        row = await (db.select(
          db.consents,
        )..where((t) => t.key.equals('cloud_ocr'))).getSingle();
        expect(row.granted, isTrue);
        expect(row.grantedAt, t3.toIso8601String());
        expect(row.revokedAt, isNull);
      },
    );

    test('revoking an ungranted consent records only UTC revokedAt', () async {
      final t1 = DateTime.utc(2026, 2, 1, 12, 0);
      final repo = DriftSettingsRepository(db, clock: _MutableClock(() => t1));

      await repo.setCloudBackupAllowed(false);
      final row = await (db.select(
        db.consents,
      )..where((t) => t.key.equals('cloud_backup'))).getSingle();
      expect(row.granted, isFalse);
      expect(row.grantedAt, isNull);
      expect(row.revokedAt, t1.toIso8601String());
    });
  });
}

class _MutableClock extends Clock {
  _MutableClock(this._now);

  final DateTime Function() _now;

  @override
  DateTime nowUtc() => _now();

  @override
  DateTime nowLocal() => _now().toLocal();
}
