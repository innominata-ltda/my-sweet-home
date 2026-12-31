import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';

/// Action entry rendered by [QuickActionFab].
class QuickActionItem {
  const QuickActionItem({
    required this.itemKey,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final Key itemKey;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
}

/// Expandable Home FAB speed dial supporting smooth fade and reduced motion.
/// Host shells should wrap the screen in [PopScope] and render a scrim overlay.
class QuickActionFab extends StatelessWidget {
  const QuickActionFab({
    super.key,
    required this.isOpen,
    required this.onToggle,
    required this.onClose,
    required this.tooltip,
    required this.closeTooltip,
    required this.actions,
    this.disableAnimations = false,
  });

  final bool isOpen;
  final VoidCallback onToggle;
  final VoidCallback onClose;
  final String tooltip;
  final String closeTooltip;
  final List<QuickActionItem> actions;
  final bool disableAnimations;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ExcludeSemantics(
          excluding: !isOpen,
          child: ExcludeFocus(
            excluding: !isOpen,
            child: IgnorePointer(
              ignoring: !isOpen,
              child: AnimatedOpacity(
                duration: duration,
                opacity: isOpen ? 1.0 : 0.0,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.sm),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final action in actions)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Spacing.sm),
                          child: Semantics(
                            button: true,
                            label: action.label,
                            child: Material(
                              color: theme.colorScheme.secondaryContainer,
                              elevation: 2,
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                key: action.itemKey,
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  onClose();
                                  action.onPressed();
                                },
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Spacing.md,
                                      vertical: Spacing.sm,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          action.icon,
                                          size: 20,
                                          color: theme
                                              .colorScheme
                                              .onSecondaryContainer,
                                        ),
                                        const SizedBox(width: Spacing.sm),
                                        Flexible(
                                          child: Text(
                                            action.label,
                                            style: theme.textTheme.labelLarge
                                                ?.copyWith(
                                                  color: theme
                                                      .colorScheme
                                                      .onSecondaryContainer,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        FloatingActionButton(
          key: const Key('home_quick_action_fab'),
          onPressed: () {
            HapticFeedback.lightImpact();
            onToggle();
          },
          tooltip: isOpen ? closeTooltip : tooltip,
          child: AnimatedRotation(
            duration: duration,
            turns: isOpen ? 0.125 : 0.0,
            child: Icon(isOpen ? AppIcons.close : AppIcons.add),
          ),
        ),
      ],
    );
  }
}
