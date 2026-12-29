import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/time/clock.dart';

/// Pure application clock provider overridable in tests.
final clockProvider = Provider<Clock>((ref) => const SystemClock());

/// Pure UUIDv7 ID generator provider overridable in tests.
final idGeneratorProvider = Provider<IdGenerator>(
  (ref) => const UuidV7Generator(),
);
