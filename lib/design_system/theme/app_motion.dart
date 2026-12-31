import 'package:flutter/widgets.dart';

/// Shared motion tokens for cozy, consistent animations across the app.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration gentle = Duration(milliseconds: 340);
  static const Duration pulse = Duration(milliseconds: 1100);

  static const Curve soft = Curves.easeOutCubic;
  static const Curve bouncy = Curves.easeOutBack;
  static const Curve standard = Curves.easeInOut;
}
