import 'package:bonsoir/bonsoir.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/features/sync/data/bonsoir_lan_peer_discovery.dart';

void main() {
  group('BonsoirLanPeerDiscovery', () {
    const sharedTag = 'AbCdEf1234567890GhIjKl';

    test('buildService produces distinct names for same-household peers', () {
      final serviceA = BonsoirLanPeerDiscovery.buildService(
        port: 42424,
        advertisedTag: sharedTag,
        instanceId: 'aaaa1111',
      );
      final serviceB = BonsoirLanPeerDiscovery.buildService(
        port: 42424,
        advertisedTag: sharedTag,
        instanceId: 'bbbb2222',
      );

      expect(serviceA.name, isNot(serviceB.name));
      expect(serviceA.attributes['tag'], sharedTag);
      expect(serviceB.attributes['tag'], sharedTag);
      expect(serviceA.attributes['inst'], 'aaaa1111');
      expect(serviceB.attributes['inst'], 'bbbb2222');
      expect(serviceA.name, contains('aaaa1111'));
      expect(serviceB.name, contains('bbbb2222'));
    });

    test('buildService generates random opaque instanceId when omitted', () {
      final serviceA = BonsoirLanPeerDiscovery.buildService(
        port: 42424,
        advertisedTag: sharedTag,
      );
      final serviceB = BonsoirLanPeerDiscovery.buildService(
        port: 42424,
        advertisedTag: sharedTag,
      );

      expect(serviceA.attributes['inst'], matches(RegExp(r'^[0-9a-f]{8}$')));
      expect(serviceB.attributes['inst'], matches(RegExp(r'^[0-9a-f]{8}$')));
      expect(serviceA.name, isNot(serviceB.name));
    });

    test(
      'ignores own broadcast and emits same-tag peers without collision',
      () async {
        final discovery = BonsoirLanPeerDiscovery(instanceId: 'aaaa1111');
        final emitted = <List<dynamic>>[];
        final sub = discovery.watchCandidates().listen(emitted.add);

        final selfService = BonsoirService(
          name: 'MSH-$sharedTag-aaaa1111',
          type: BonsoirLanPeerDiscovery.serviceType,
          port: 42424,
          attributes: const {'tag': sharedTag, 'inst': 'aaaa1111'},
          hostAddresses: const ['192.168.1.10'],
        );
        final peerB = BonsoirService(
          name: 'MSH-$sharedTag-bbbb2222',
          type: BonsoirLanPeerDiscovery.serviceType,
          port: 42424,
          attributes: const {'tag': sharedTag, 'inst': 'bbbb2222'},
          hostAddresses: const ['192.168.1.20'],
        );
        final peerC = BonsoirService(
          name: 'MSH-$sharedTag-cccc3333',
          type: BonsoirLanPeerDiscovery.serviceType,
          port: 42425,
          attributes: const {'tag': sharedTag, 'inst': 'cccc3333'},
          hostAddresses: const ['192.168.1.30'],
        );

        discovery.handleResolvedService(selfService);
        await pumpEventQueue();
        expect(await discovery.watchCandidates().first, isEmpty);

        discovery.handleResolvedService(peerB);
        discovery.handleResolvedService(peerC);
        await pumpEventQueue();

        final candidates = await discovery.watchCandidates().first;
        expect(candidates.length, 2);
        expect(candidates.map((c) => '${c.address}:${c.port}').toSet(), {
          '192.168.1.20:42424',
          '192.168.1.30:42425',
        });
        expect(candidates.every((c) => c.tag == sharedTag), isTrue);

        await sub.cancel();
        await discovery.stop();
      },
    );

    test(
      'skips service with missing tag or matching local service name',
      () async {
        final discovery = BonsoirLanPeerDiscovery(instanceId: 'aaaa1111');
        final noTag = BonsoirService(
          name: 'MSH-unknown-dddd4444',
          type: BonsoirLanPeerDiscovery.serviceType,
          port: 42424,
          attributes: const {'inst': 'dddd4444'},
          hostAddresses: const ['192.168.1.40'],
        );
        final sameNameNoInst = BonsoirService(
          name: 'MSH-$sharedTag-aaaa1111',
          type: BonsoirLanPeerDiscovery.serviceType,
          port: 42424,
          attributes: const {'tag': sharedTag},
          hostAddresses: const ['192.168.1.10'],
        );

        discovery.handleResolvedService(noTag);
        discovery.handleResolvedService(sameNameNoInst);
        await pumpEventQueue();

        expect(await discovery.watchCandidates().first, isEmpty);
        await discovery.stop();
      },
    );
  });
}
