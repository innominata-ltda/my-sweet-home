import 'package:flutter/widgets.dart';

/// Returns `true` when motion should be reduced or skipped.
///
/// Combines the explicit widget override, the in-app visual effects preference,
/// and the OS reduced-motion setting (`MediaQuery.maybeDisableAnimationsOf`).
/// Neither a `false` override nor an enabled in-app toggle can bypass OS
/// reduced motion.
bool shouldReduceMotion(
  BuildContext context, {
  bool? disableAnimationsOverride,
  bool visualEffectsEnabled = true,
}) {
  if (disableAnimationsOverride == true) return true;
  if (!visualEffectsEnabled) return true;
  return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}
