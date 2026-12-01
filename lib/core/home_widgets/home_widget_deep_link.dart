/// Maps `mshwidget://` deep-link URIs from native widgets to app routes.
abstract final class HomeWidgetDeepLink {
  /// Custom URI scheme reserved for home screen widget navigation and actions.
  static const String scheme = 'mshwidget';

  /// Returns `true` when [uri] uses the [scheme] scheme.
  static bool isWidgetUri(Uri? uri) => uri?.scheme == scheme;

  /// Resolves a widget navigation [uri] to an in-app GoRouter location.
  ///
  /// Returns `null` when [uri] is not a widget URI or targets the `action` host
  /// (which is handled by [HomeWidgetActionDispatcher] instead of navigation).
  /// Unknown `mshwidget://` targets fall back safely to `'/'`.
  static String? resolveRoute(Uri? uri) {
    if (!isWidgetUri(uri)) {
      return null;
    }
    final target = uri!;
    if (target.host == 'action') {
      return null;
    }

    final segments = target.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);

    return switch (target.host) {
      '' || 'dashboard' => '/',
      'quick' => _resolveQuickRoute(segments),
      'expenses' => '/despesas',
      'budget' => '/orcamento',
      'bills' => '/contas',
      'tasks' => '/tarefas',
      'shopping' => '/listas',
      'mascot' => '/mascot/customize',
      'stock' => '/estoque',
      'economy' => '/economia',
      'recipes' => _resolveRecipesRoute(segments),
      'checklist' => '/checklist',
      _ => '/',
    };
  }

  static String _resolveQuickRoute(List<String> segments) {
    if (segments.isEmpty) {
      return '/';
    }
    return switch (segments.first) {
      'expense' => '/despesas/nova',
      'ocr' => '/ocr',
      'shopping' => '/listas',
      'tasks' => '/tarefas',
      _ => '/',
    };
  }

  static String _resolveRecipesRoute(List<String> segments) {
    if (segments.isEmpty) {
      return '/receitas';
    }
    final firstSegment = segments.first;
    if (firstSegment.trim().isEmpty) {
      return '/receitas';
    }
    return '/receitas/${Uri.encodeComponent(firstSegment)}';
  }
}
