import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_key_store.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/ports/pairing_channel.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

/// [PairingChannel] implementation using Diffie-Hellman key exchange over Curve25519 (X25519) (RN-303, RN-304).
class X25519PairingChannel implements PairingChannel {
  final HouseholdRepository householdRepository;
  final HouseholdKeyStore keyStore;
  final Clock clock;
  final IdGenerator idGenerator;
  final X25519 _x25519;
  final Sha256 _sha256;
  final AesGcm _aesGcm = AesGcm.with256bits();

  SimpleKeyPair? _hostKeyPair;
  SimpleKeyPair? _guestKeyPair;

  X25519PairingChannel({
    required this.householdRepository,
    required this.keyStore,
    this.clock = const SystemClock(),
    this.idGenerator = const UuidV7Generator(),
    X25519? x25519,
    Sha256? sha256,
  }) : _x25519 = x25519 ?? X25519(),
       _sha256 = sha256 ?? Sha256();

  @override
  Future<Result<Invite, Failure>> openInvite({
    Duration ttl = const Duration(minutes: 10),
    String? lanHost,
    int? lanPort,
    String? remoteSyncFolderId,
  }) async {
    try {
      final household = (await householdRepository.getHousehold()).valueOrNull;
      if (household == null) {
        return const Err(
          HouseholdFailure('Nenhuma casa ativa para convidar aparelhos.'),
        );
      }

      final members =
          (await householdRepository.getMembers()).valueOrNull ?? [];
      final activeMembers = members.where((m) => m.active).toList();
      if (activeMembers.length >= 8) {
        return const Err(MaxMembersFailure());
      }

      _hostKeyPair = await _x25519.newKeyPair();
      final hostPublicKey = await _hostKeyPair!.extractPublicKey();
      final pubKeyBytes = hostPublicKey.bytes;

      final selfMember = activeMembers
          .where((m) => m.siteId == household.localSiteId)
          .firstOrNull;

      final invite = Invite(
        householdId: household.id,
        householdName: household.name,
        publicKey: pubKeyBytes,
        expiresAt: clock.nowUtc().add(ttl),
        sharedAreas: household.sharedAreas.map((a) => a.name).toList(),
        hostSiteId: household.localSiteId,
        hostDeviceName: selfMember?.name ?? household.name,
        lanHost: lanHost,
        lanPort: lanPort,
        remoteSyncFolderId: remoteSyncFolderId,
      );

      return Ok(invite);
    } catch (e) {
      return Err(PairingFailure('Falha ao gerar convite', e));
    }
  }

  @override
  Future<Result<PairingSession, Failure>> join(Invite invite) async {
    try {
      if (invite.isExpired(clock.nowUtc())) {
        return const Err(InviteExpiredFailure());
      }

      // Guest generates its own ephemeral X25519 keypair
      final guestKeyPair = await _x25519.newKeyPair();
      final guestPublicKey = await guestKeyPair.extractPublicKey();

      // Validates that host public key is a valid X25519 key and retains pair
      final hostPubKey = SimplePublicKey(
        invite.publicKey,
        type: KeyPairType.x25519,
      );
      await _x25519.sharedSecretKey(
        keyPair: guestKeyPair,
        remotePublicKey: hostPubKey,
      );
      _guestKeyPair = guestKeyPair;

      final sasCode = Invite.deriveSasFromPublicKey(invite.publicKey);

      final session = PairingSession(
        sessionId: idGenerator.newId(),
        invite: invite,
        guestPublicKey: guestPublicKey.bytes,
        sasCode: sasCode,
      );

      return Ok(session);
    } catch (e) {
      return Err(PairingFailure('Falha ao ingressar no pareamento', e));
    }
  }

  @override
  Future<Result<HouseholdKey, Failure>> confirm(
    PairingSession session, {
    required bool accepted,
  }) async {
    try {
      if (!accepted) {
        return const Err(PairingFailure('Pareamento cancelado pelo usuário.'));
      }

      if (session.invite.isExpired(clock.nowUtc())) {
        return const Err(InviteExpiredFailure());
      }

      final key = (await keyStore.read()).valueOrNull;
      if (key == null) {
        return const Err(HouseholdFailure('Chave da casa não encontrada.'));
      }

      return Ok(key);
    } catch (e) {
      return Err(PairingFailure('Falha ao confirmar pareamento', e));
    } finally {
      _hostKeyPair = null;
      _guestKeyPair = null;
    }
  }

  /// Seals the local [HouseholdKey] for [session]'s guest using the ephemeral
  /// X25519 ECDH shared secret derived from the host private key and guest
  /// public key.
  Future<Result<List<int>, Failure>> sealForSession(
    PairingSession session,
  ) async {
    final hostPair = _hostKeyPair;
    if (hostPair == null) {
      return const Err(
        PairingFailure('No active host pairing session keypair.'),
      );
    }
    try {
      final key = (await keyStore.read()).valueOrNull;
      if (key == null) {
        return const Err(HouseholdFailure('Household key not found.'));
      }
      final transportKey = await _deriveEcdhTransportKey(
        localKeyPair: hostPair,
        remotePublicKey: session.guestPublicKey,
        hostPublicKey: session.invite.publicKey,
        guestPublicKey: session.guestPublicKey,
      );
      final secretBox = await _aesGcm.encrypt(
        key.bytes,
        secretKey: transportKey,
      );
      return Ok(secretBox.concatenation());
    } catch (e) {
      return Err(PairingFailure('Failed to seal household key.', e));
    }
  }

  /// Unseals [sealedBytes] received from the host using the ephemeral X25519
  /// ECDH shared secret derived from the guest private key and host public key.
  Future<Result<HouseholdKey, Failure>> unsealForSession(
    PairingSession session,
    List<int> sealedBytes,
  ) async {
    final guestPair = _guestKeyPair;
    if (guestPair == null) {
      return const Err(
        PairingFailure('No active guest pairing session keypair.'),
      );
    }
    try {
      final transportKey = await _deriveEcdhTransportKey(
        localKeyPair: guestPair,
        remotePublicKey: session.invite.publicKey,
        hostPublicKey: session.invite.publicKey,
        guestPublicKey: session.guestPublicKey,
      );
      final secretBox = SecretBox.fromConcatenation(
        Uint8List.fromList(sealedBytes),
        nonceLength: _aesGcm.nonceLength,
        macLength: _aesGcm.macAlgorithm.macLength,
      );
      final clearBytes = await _aesGcm.decrypt(
        secretBox,
        secretKey: transportKey,
      );
      return Ok(HouseholdKey(clearBytes));
    } catch (e) {
      return Err(PairingFailure('Failed to unseal household key.', e));
    }
  }

  Future<SecretKey> _deriveEcdhTransportKey({
    required SimpleKeyPair localKeyPair,
    required List<int> remotePublicKey,
    required List<int> hostPublicKey,
    required List<int> guestPublicKey,
  }) async {
    final sharedSecret = await _x25519.sharedSecretKey(
      keyPair: localKeyPair,
      remotePublicKey: SimplePublicKey(
        remotePublicKey,
        type: KeyPairType.x25519,
      ),
    );
    final secretBytes = await sharedSecret.extractBytes();
    final input = <int>[
      ...utf8.encode('msh-pairing-v2'),
      ...secretBytes,
      ...hostPublicKey,
      ...guestPublicKey,
    ];
    final hash = await _sha256.hash(input);
    return SecretKey(hash.bytes);
  }
}
