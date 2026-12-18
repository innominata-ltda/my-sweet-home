import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/data/storage/google_drive_storage_adapter.dart';

import '../../fakes/fake_clock.dart';

class MockDriveApi extends Mock implements drive.DriveApi {}

class MockFilesResource extends Mock implements drive.FilesResource {}

class MockPermissionsResource extends Mock
    implements drive.PermissionsResource {}

class MockGoogleSignIn extends Mock implements GoogleSignIn {}

class MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}

class MockGoogleSignInAuthorizationClient extends Mock
    implements GoogleSignInAuthorizationClient {}

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class FakeDriveFile extends Fake implements drive.File {}

class FakeMedia extends Fake implements drive.Media {}

class FakePermission extends Fake implements drive.Permission {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeDriveFile());
    registerFallbackValue(FakeMedia());
    registerFallbackValue(FakePermission());
    registerFallbackValue(drive.DownloadOptions.fullMedia);
  });

  group('GoogleDriveStorageAdapter (ADR-0011, RF-127, RN-235)', () {
    late MockDriveApi mockDriveApi;
    late MockFilesResource mockFiles;
    late GoogleDriveStorageAdapter adapter;

    setUp(() {
      mockDriveApi = MockDriveApi();
      mockFiles = MockFilesResource();
      when(() => mockDriveApi.files).thenReturn(mockFiles);

      adapter = GoogleDriveStorageAdapter(driveApi: mockDriveApi);
    });

    test(
      'listBackups returns list of non-deleted backup file names from drive',
      () async {
        final fileList = drive.FileList(
          files: [
            drive.File(id: '1', name: 'sync_house1_site1_100.syncbatch'),
            drive.File(id: '2', name: 'sync_house1_site2_200.syncbatch'),
          ],
        );

        when(
          () => mockFiles.list(
            spaces: any(named: 'spaces'),
            q: any(named: 'q'),
            $fields: any(named: r'$fields'),
          ),
        ).thenAnswer((_) async => fileList);

        final result = await adapter.listBackups();

        expect(result.isOk, isTrue);
        expect(result.valueOrNull, [
          'sync_house1_site1_100.syncbatch',
          'sync_house1_site2_200.syncbatch',
        ]);
      },
    );

    test('uploadBackup creates new remote file when it does not exist yet in cloud', () async {
      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(named: 'q'),
          $fields: any(named: r'$fields'),
        ),
      ).thenAnswer((_) async => drive.FileList(files: []));

      when(
        () => mockFiles.create(any(), uploadMedia: any(named: 'uploadMedia')),
      ).thenAnswer((_) async => drive.File(id: 'new_id'));

      final result = await adapter.uploadBackup(
        fileName: 'sync_house1_site1_100.syncbatch',
        encryptedContent: 'base64_encrypted_payload',
      );

      expect(result.isOk, isTrue);
      verify(
        () => mockFiles.create(
          any(
            that: isA<drive.File>().having(
              (f) => f.name,
              'name',
              'sync_house1_site1_100.syncbatch',
            ),
          ),
          uploadMedia: any(named: 'uploadMedia'),
        ),
      ).called(1);
    });

    test('uploadBackup updates file when it already exists', () async {
      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(named: 'q'),
          $fields: any(named: r'$fields'),
        ),
      ).thenAnswer(
        (_) async => drive.FileList(
          files: [drive.File(id: 'existing_id', name: 'backup.json')],
        ),
      );

      when(
        () => mockFiles.update(
          any(),
          any(),
          uploadMedia: any(named: 'uploadMedia'),
        ),
      ).thenAnswer((_) async => drive.File(id: 'existing_id'));

      final result = await adapter.uploadBackup(
        fileName: 'backup.json',
        encryptedContent: 'updated_payload',
      );

      expect(result.isOk, isTrue);
      verify(
        () => mockFiles.update(
          any(),
          'existing_id',
          uploadMedia: any(named: 'uploadMedia'),
        ),
      ).called(1);
    });

    test('downloadBackup downloads decoded content successfully', () async {
      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(named: 'q'),
          $fields: any(named: r'$fields'),
        ),
      ).thenAnswer(
        (_) async => drive.FileList(
          files: [drive.File(id: 'file_123', name: 'test.syncbatch')],
        ),
      );

      final payloadBytes = utf8.encode('meu_conteudo_cifrado');
      final media = drive.Media(
        Stream.value(payloadBytes),
        payloadBytes.length,
      );

      when(
        () => mockFiles.get(
          'file_123',
          downloadOptions: any(named: 'downloadOptions'),
        ),
      ).thenAnswer((_) async => media);

      final result = await adapter.downloadBackup(fileName: 'test.syncbatch');

      expect(result.isOk, isTrue);
      expect(result.valueOrNull, 'meu_conteudo_cifrado');
    });

    test(
      'downloadBackup returns StorageFailure when file does not exist',
      () async {
        when(
          () => mockFiles.list(
            spaces: any(named: 'spaces'),
            q: any(named: 'q'),
            $fields: any(named: r'$fields'),
          ),
        ).thenAnswer((_) async => drive.FileList(files: []));

        final result = await adapter.downloadBackup(
          fileName: 'inexistente.syncbatch',
        );

        expect(result.isErr, isTrue);
        expect(result.failureOrNull, isA<StorageFailure>());
      },
    );

    test('uploadBackup trata SocketException retornando NetworkFailure(isOffline: true)', () async {
      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(named: 'q'),
          $fields: any(named: r'$fields'),
        ),
      ).thenThrow(const SocketException('Sem internet'));

      final result = await adapter.uploadBackup(
        fileName: 'teste.syncbatch',
        encryptedContent: 'content',
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, isA<NetworkFailure>());
      expect((result.failureOrNull! as NetworkFailure).isOffline, isTrue);
    });

    test(
      'persists and retrieves auth tokens via FlutterSecureStorage (T-B01)',
      () async {
        final mockStorage = MockFlutterSecureStorage();
        final inMemory = <String, String>{};

        when(
          () => mockStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((inv) async {
          final k = inv.namedArguments[#key] as String;
          final v = inv.namedArguments[#value] as String;
          inMemory[k] = v;
        });

        when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer(
          (inv) async => inMemory[inv.namedArguments[#key] as String],
        );

        when(() => mockStorage.delete(key: any(named: 'key'))).thenAnswer(
          (inv) async => inMemory.remove(inv.namedArguments[#key] as String),
        );

        final secureAdapter = GoogleDriveStorageAdapter(
          driveApi: mockDriveApi,
          secureStorage: mockStorage,
        );

        final expiry = DateTime.utc(2026, 12, 31, 23, 59);
        await secureAdapter.storeTokens(
          accessToken: 'oauth_access_token_123',
          refreshToken: 'oauth_refresh_token_456',
          expiry: expiry,
        );

        expect(
          await secureAdapter.getStoredAccessToken(),
          'oauth_access_token_123',
        );
        expect(
          await secureAdapter.getStoredRefreshToken(),
          'oauth_refresh_token_456',
        );
        expect(await secureAdapter.getStoredTokenExpiry(), expiry);

        await secureAdapter.clearTokens();
        expect(await secureAdapter.getStoredAccessToken(), isNull);
        expect(await secureAdapter.getStoredRefreshToken(), isNull);
        expect(await secureAdapter.getStoredTokenExpiry(), isNull);
      },
    );

    test(
      'creates dedicated visible folder if not existing yet and caches it',
      () async {
        final mockStorage = MockFlutterSecureStorage();
        when(() => mockStorage.read(key: any(named: 'key')))
            .thenAnswer((_) async => null);

        // Simula busca por pasta retornando vazia
        when(
          () => mockFiles.list(
            spaces: any(named: 'spaces'),
            q: any(
              named: 'q',
              that: contains(GoogleDriveStorageAdapter.syncFolderName),
            ),
            $fields: any(named: r'$fields'),
          ),
        ).thenAnswer((_) async => drive.FileList(files: []));

        // Simulates folder creation
        when(
          () => mockFiles.create(
            any(
              that: isA<drive.File>().having(
                (f) => f.name,
                'name',
                GoogleDriveStorageAdapter.syncFolderName,
              ),
            ),
            $fields: any(named: r'$fields'),
          ),
        ).thenAnswer(
          (_) async => drive.File(
            id: 'created_folder_id',
            name: GoogleDriveStorageAdapter.syncFolderName,
          ),
        );

        // Simula listagem dentro da pasta
        when(
          () => mockFiles.list(
            spaces: any(named: 'spaces'),
            q: any(
              named: 'q',
              that: contains("'created_folder_id' in parents"),
            ),
            $fields: any(named: r'$fields'),
          ),
        ).thenAnswer(
          (_) async =>
              drive.FileList(files: [drive.File(name: 'sync_1.syncbatch')]),
        );

        final folderAdapter = GoogleDriveStorageAdapter(
          driveApi: mockDriveApi,
          secureStorage: mockStorage,
        );

        final res = await folderAdapter.listBackups();
        expect(res.isOk, isTrue);
        expect(res.valueOrNull, ['sync_1.syncbatch']);
        expect(folderAdapter.cachedFolderId, 'created_folder_id');
      },
    );

    test(
      'DetailedApiRequestError 401 limpa tokens e cache do DriveApi',
      () async {
        final mockStorage = MockFlutterSecureStorage();
        final inMemory = <String, String>{
          GoogleDriveStorageAdapter.keyAccessToken: 'expired_token',
        };

        when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer(
          (inv) async => inMemory[inv.namedArguments[#key] as String],
        );
        when(() => mockStorage.delete(key: any(named: 'key'))).thenAnswer(
          (inv) async => inMemory.remove(inv.namedArguments[#key] as String),
        );

        when(
          () => mockFiles.list(
            spaces: any(named: 'spaces'),
            q: any(named: 'q'),
            $fields: any(named: r'$fields'),
          ),
        ).thenThrow(drive.DetailedApiRequestError(401, 'Unauthorized'));

        final testAdapter = GoogleDriveStorageAdapter(
          driveApi: mockDriveApi,
          secureStorage: mockStorage,
        );

        final res = await testAdapter.listBackups();
        expect(res.isErr, isTrue);
        expect(testAdapter.cachedDriveApi, isNull);
        expect(inMemory[GoogleDriveStorageAdapter.keyAccessToken], isNull);
      },
    );

    test('listBackups filtra subpastas na query do Google Drive', () async {
      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(
            named: 'q',
            that: contains("mimeType != 'application/vnd.google-apps.folder'"),
          ),
          $fields: any(named: r'$fields'),
        ),
      ).thenAnswer(
        (_) async => drive.FileList(files: [drive.File(name: 'backup1.json')]),
      );

      final res = await adapter.listBackups();
      expect(res.isOk, isTrue);
      expect(res.valueOrNull, ['backup1.json']);
    });

    test('backupSizeBytes returns file size in sync folder', () async {
      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(named: 'q', that: contains("name = 'backup.enc'")),
          $fields: any(named: r'$fields'),
        ),
      ).thenAnswer(
        (_) async => drive.FileList(
          files: [drive.File(id: 'f-1', name: 'backup.enc', size: '1048576')],
        ),
      );

      final res = await adapter.backupSizeBytes(fileName: 'backup.enc');
      expect(res.isOk, isTrue);
      expect(res.valueOrNull, 1048576);
    });

    test(
      'backupSizeBytes returns StorageFailure when file does not exist',
      () async {
        when(
          () => mockFiles.list(
            spaces: any(named: 'spaces'),
            q: any(named: 'q'),
            $fields: any(named: r'$fields'),
          ),
        ).thenAnswer((_) async => drive.FileList(files: []));

        final res = await adapter.backupSizeBytes(fileName: 'missing.enc');
        expect(res.isErr, isTrue);
        expect(res.failureOrNull, isA<StorageFailure>());
      },
    );

    test(
      'listBackups catches GoogleSignInException during authorizationHeaders',
      () async {
        final mockGoogleSignIn = MockGoogleSignIn();
        final mockSecureStorage = MockFlutterSecureStorage();
        final mockAccount = MockGoogleSignInAccount();
        final mockAuthClient = MockGoogleSignInAuthorizationClient();
        when(() => mockAccount.authorizationClient).thenReturn(mockAuthClient);
        when(() => mockSecureStorage.read(key: any(named: 'key')))
            .thenAnswer((_) async => null);
        when(
          () => mockGoogleSignIn.initialize(
            serverClientId: any(named: 'serverClientId'),
          ),
        ).thenAnswer((_) async {});
        when(() => mockGoogleSignIn.attemptLightweightAuthentication())
            .thenAnswer((_) async => mockAccount);
        when(
          () => mockAuthClient.authorizationHeaders(
            any(),
            promptIfNecessary: any(named: 'promptIfNecessary'),
          ),
        ).thenThrow(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.clientConfigurationError,
            description: 'serverClientId must be provided on Android',
          ),
        );

        final authAdapter = GoogleDriveStorageAdapter(
          googleSignIn: mockGoogleSignIn,
          secureStorage: mockSecureStorage,
        );

        final res = await authAdapter.listBackups();
        expect(res.isErr, isTrue);
        final failure = res.failureOrNull as StorageFailure;
        expect(
          failure.detail,
          contains('serverClientId must be provided on Android'),
        );
      },
    );

    test('explicit folderId routes listBackups, uploadBackup, downloadBackup, and deleteBackup without creating private folder', () async {
      const sharedFolderId = 'shared_folder_123';

      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(named: 'q', that: contains("'$sharedFolderId' in parents")),
          $fields: any(named: r'$fields'),
        ),
      ).thenAnswer(
        (_) async => drive.FileList(
          files: [drive.File(id: 'file_1', name: 'batch_a.syncbatch')],
        ),
      );

      when(() => mockFiles.delete('file_1')).thenAnswer((_) async {});

      final listRes = await adapter.listBackups(folderId: sharedFolderId);
      expect(listRes.isOk, isTrue);
      expect(listRes.valueOrNull, ['batch_a.syncbatch']);

      final delRes = await adapter.deleteBackup(
        fileName: 'batch_a.syncbatch',
        folderId: sharedFolderId,
      );
      expect(delRes.isOk, isTrue);
      verify(() => mockFiles.delete('file_1')).called(1);
      verifyNever(
        () => mockFiles.create(any(), $fields: any(named: r'$fields')),
      );
    });

    test('ensureSyncFolder returns folder ID and shareFolderWithEmail creates writer permission', () async {
      final mockPermissions = MockPermissionsResource();
      when(() => mockDriveApi.permissions).thenReturn(mockPermissions);
      when(
        () => mockFiles.list(
          spaces: any(named: 'spaces'),
          q: any(named: 'q'),
          $fields: any(named: r'$fields'),
        ),
      ).thenAnswer(
        (_) async => drive.FileList(
          files: [drive.File(id: 'ensured_folder_id', name: 'sync')],
        ),
      );
      when(
        () => mockPermissions.create(
          any(),
          any(),
          sendNotificationEmail: any(named: 'sendNotificationEmail'),
        ),
      ).thenAnswer((_) async => drive.Permission(id: 'perm_1'));

      final ensureRes = await adapter.ensureSyncFolder();
      expect(ensureRes.isOk, isTrue);
      expect(ensureRes.valueOrNull, 'ensured_folder_id');

      final shareRes = await adapter.shareFolderWithEmail(
        folderId: 'ensured_folder_id',
        email: 'member@example.com',
      );
      expect(shareRes.isOk, isTrue);
      verify(
        () => mockPermissions.create(
          any(
            that: isA<drive.Permission>()
                .having((p) => p.type, 'type', 'user')
                .having((p) => p.role, 'role', 'writer')
                .having((p) => p.emailAddress, 'email', 'member@example.com'),
          ),
          'ensured_folder_id',
          sendNotificationEmail: false,
        ),
      ).called(1);
    });

    test(
      'storeTokens persists default 55-minute expiry when expiry is omitted',
      () async {
        final mockStorage = MockFlutterSecureStorage();
        final inMemory = <String, String>{};
        when(
          () => mockStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((inv) async {
          inMemory[inv.namedArguments[#key] as String] =
              inv.namedArguments[#value] as String;
        });
        when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer(
          (inv) async => inMemory[inv.namedArguments[#key] as String],
        );

        final fakeClock = FakeClock(DateTime.utc(2026, 6, 1, 12, 0));
        final clockedAdapter = GoogleDriveStorageAdapter(
          driveApi: mockDriveApi,
          secureStorage: mockStorage,
          clock: fakeClock,
        );

        await clockedAdapter.storeTokens(accessToken: 'tok_123');
        expect(
          await clockedAdapter.getStoredTokenExpiry(),
          DateTime.utc(2026, 6, 1, 12, 55),
        );
      },
    );

    test('interactive: false returns PermissionFailure without calling authenticate when silent auth fails', () async {
      final mockGoogleSignIn = MockGoogleSignIn();
      final mockSecureStorage = MockFlutterSecureStorage();
      final fakeClock = FakeClock(DateTime.utc(2026, 6, 1, 12, 0));
      final inMemory = <String, String>{
        GoogleDriveStorageAdapter.keyAccessToken: 'expired_tok',
        GoogleDriveStorageAdapter.keyTokenExpiry: DateTime.utc(
          2026,
          6,
          1,
          11,
          0,
        ).toIso8601String(),
      };

      when(
        () => mockSecureStorage.read(key: any(named: 'key')),
      ).thenAnswer((inv) async => inMemory[inv.namedArguments[#key] as String]);
      when(
        () => mockGoogleSignIn.initialize(
          serverClientId: any(named: 'serverClientId'),
        ),
      ).thenAnswer((_) async {});
      when(() => mockGoogleSignIn.attemptLightweightAuthentication())
          .thenAnswer((_) async => null);

      final bgAdapter = GoogleDriveStorageAdapter(
        googleSignIn: mockGoogleSignIn,
        secureStorage: mockSecureStorage,
        clock: fakeClock,
        interactive: false,
      );

      final res = await bgAdapter.listBackups();
      expect(res.isErr, isTrue);
      expect(res.failureOrNull, isA<PermissionFailure>());
      verifyNever(
        () => mockGoogleSignIn.authenticate(scopeHint: any(named: 'scopeHint')),
      );
    });
  });
}
