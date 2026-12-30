import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/features/mascot/data/repositories/drift_mascot_repository.dart';
import 'package:my_sweet_home/features/mascot/data/resolvers/mascot_asset_resolver_impl.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';
import 'package:my_sweet_home/features/mascot/domain/ports/mascot_asset_resolver.dart';
import 'package:my_sweet_home/features/mascot/domain/ports/mascot_repository.dart';

/// Mascot repository port provider.
final mascotRepositoryProvider = Provider<MascotRepository>((ref) {
  return DriftMascotRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  );
});

/// Loads bundled asset keys once from [AssetManifest] to avoid repeated failed loads.
final mascotKnownAssetsProvider = FutureProvider<Set<String>>((ref) async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest.listAssets().toSet();
  } catch (_) {
    return const <String>{};
  }
});

/// Mascot asset resolver backed by the loaded [AssetManifest].
final mascotAssetResolverProvider = Provider<MascotAssetResolver>((ref) {
  final knownAssets =
      ref.watch(mascotKnownAssetsProvider).asData?.value ?? const <String>{};
  return MascotAssetResolverImpl(knownAssets: knownAssets);
});

/// Stream provider reacting in real time to mascot changes (CA-110.3).
final mascotConfigStreamProvider = StreamProvider<MascotConfig>((ref) {
  final repository = ref.watch(mascotRepositoryProvider);
  return repository.watchConfig();
});
