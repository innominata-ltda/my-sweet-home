import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/data/database/adapters/secure_database_key_store.dart';
import 'package:my_sweet_home/data/database/database_vault.dart';
import 'package:my_sweet_home/data/storage/google_drive_storage_adapter.dart';
import 'package:my_sweet_home/features/backup/data/wipe_all_data_provider.dart';
import 'package:my_sweet_home/features/sync/data/household_repository_provider.dart';
import 'package:my_sweet_home/features/sync/data/secure_household_key_store.dart';
import 'package:my_sweet_home/features/tasks/data/adapters/google_calendar_adapter.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  group('secureStorageProvider wiring', () {
    test('provides FlutterSecureStorage with resetOnError disabled', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final storage = container.read(secureStorageProvider);
      expect(storage.aOptions.toMap()['resetOnError'], 'false');
    });

    test(
      'injects shared secureStorageProvider into all four consumers',
      () async {
        final mockStorage = _MockSecureStorage();
        final mem = <String, String>{};
        when(
          () => mockStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((inv) async {
          mem[inv.namedArguments[#key] as String] =
              inv.namedArguments[#value] as String;
        });
        when(() => mockStorage.read(key: any(named: 'key')))
            .thenAnswer((inv) async => mem[inv.namedArguments[#key] as String]);

        final container = ProviderContainer(
          overrides: [secureStorageProvider.overrideWithValue(mockStorage)],
        );
        addTearDown(container.dispose);

        final drive = container.read(
          cloudStoragePortProvider,
        ) as GoogleDriveStorageAdapter;
        await drive.storeTokens(accessToken: 'drive_tok');
        expect(mem[GoogleDriveStorageAdapter.keyAccessToken], 'drive_tok');

        final calendar =
            container.read(calendarGatewayProvider) as GoogleCalendarAdapter;
        await calendar.storeTokens(accessToken: 'cal_tok');
        expect(mem[GoogleCalendarAdapter.keyAccessToken], 'cal_tok');

        final householdStore = container.read(
          householdKeyStoreProvider,
        ) as SecureHouseholdKeyStore;
        expect(identical(householdStore.storage, mockStorage), isTrue);

        final dbKeyStore = container.read(databaseKeyStoreProvider);
        expect(dbKeyStore, isA<SecureDatabaseKeyStore>());
        final dbVault = container.read(databaseVaultProvider);
        expect(dbVault, isA<DefaultDatabaseVault>());
        await dbKeyStore.read();
        verify(() => mockStorage.read(key: SecureDatabaseKeyStore.keyName))
            .called(1);
      },
    );
  });
}
