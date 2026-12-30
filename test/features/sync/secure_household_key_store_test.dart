import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/features/sync/data/secure_household_key_store.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

final class _FailingSecureStorage extends FlutterSecureStorage {
  bool failWrite = false;
  bool failDelete = false;
  final Map<String, String> values = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failWrite) throw StateError('write failed');
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failDelete) throw StateError('delete failed');
    values.remove(key);
  }
}

void main() {
  test(
    'SecureHouseholdKeyStore updates cache only after storage succeeds',
    () async {
      final storage = _FailingSecureStorage()..failWrite = true;
      final store = SecureHouseholdKeyStore(storage: storage);
      final key = HouseholdKey(Uint8List.fromList(List.filled(32, 7)));

      final writeErr = await store.write(key);
      expect(writeErr.isErr, isTrue);
      expect(store.hasCachedKey, isFalse);

      storage.failWrite = false;
      final writeOk = await store.write(key);
      expect(writeOk.isOk, isTrue);
      expect(store.hasCachedKey, isTrue);

      storage.failDelete = true;
      final wipeErr = await store.wipe();
      expect(wipeErr.isErr, isTrue);
      expect(store.hasCachedKey, isTrue);

      storage.failDelete = false;
      final wipeOk = await store.wipe();
      expect(wipeOk.isOk, isTrue);
      expect(store.hasCachedKey, isFalse);
    },
  );
}
