import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/design_system/theme/app_motion.dart';

/// Builds a gentle fade transition page for [GoRouter] that collapses to an
/// instant transition when OS reduced motion is enabled.
CustomTransitionPage<T> buildGentleFadePage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: reduceMotion ? Duration.zero : AppMotion.normal,
    reverseTransitionDuration: reduceMotion ? Duration.zero : AppMotion.fast,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduceMotion) return child;
      final curved = CurvedAnimation(parent: animation, curve: AppMotion.soft);
      return FadeTransition(opacity: curved, child: child);
    },
  );
}
