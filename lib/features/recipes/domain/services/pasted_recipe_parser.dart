/// Result of pasted recipe import.
final class RecipeDraft {
  const RecipeDraft({
    this.title = '',
    this.ingredients = const [],
    this.prepText = '',
  });

  final String title;
  final List<String> ingredients;
  final String prepText;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RecipeDraft) return false;
    if (title != other.title) return false;
    if (prepText != other.prepText) return false;
    if (ingredients.length != other.ingredients.length) return false;
    for (int i = 0; i < ingredients.length; i++) {
      if (ingredients[i] != other.ingredients[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(title, prepText, Object.hashAll(ingredients));
}

/// PURE. Import heuristic; always opens in edit mode, never saves directly (RN-176).
abstract interface class PastedRecipeParser {
  RecipeDraft parse(String pasted);
}

final class PastedRecipeParserImpl implements PastedRecipeParser {
  static final RegExp _quantityRegex = RegExp(
    r'^[\-\*\u2022\s]*('
    r'\d+|'
    r'[\u00BD\u00BC\u00BE\u2153\u2154\u2155-\u215E]|'
    r'um\b|uma\b|dois\b|duas\b|tr\u00EAs\b|tres\b|quatro\b|cinco\b|seis\b|'
    r'sete\b|oito\b|nove\b|dez\b|meio\b|meia\b|'
    r'x\u00EDcara|xicara|colher|copo|pitada|punhado|pacote|lata|caixa|'
    r'dente|fatia|peda\u00E7o|pedaco|ramo|folha|fio\b|'
    r'sal\b|pimenta\b|azeite\b|\u00E1gua\b|agua\b|\u00F3leo\b|oleo\b|'
    r'suco\b|raspas\b|'
    r'one\b|two\b|three\b|four\b|five\b|half\b|'
    r'cups?\b|tbsp\.?\b|tsp\.?\b|tablespoons?\b|teaspoons?\b|'
    r'oz\.?\b|ounces?\b|lbs?\.?\b|pounds?\b|cloves?\b|slices?\b|pinch\b|'
    r'can\b|cans\b|package\b|packages\b|bunch\b|sprig\b'
    r')',
    caseSensitive: false,
  );

  static final RegExp _bulletPrefixRegex = RegExp(r'^[\-\*\u2022\s]+');

  static const Set<String> _sectionHeaders = {
    'ingredientes',
    'ingredientes:',
    'modo de preparo',
    'modo de preparo:',
    'preparo',
    'preparo:',
    'instru\u00E7\u00F5es',
    'instru\u00E7\u00F5es:',
    'instrucoes',
    'instrucoes:',
    'ingredients',
    'ingredients:',
    'instructions',
    'instructions:',
    'directions',
    'directions:',
    'method',
    'method:',
  };

  @override
  RecipeDraft parse(String pasted) {
    if (pasted.trim().isEmpty) {
      return const RecipeDraft();
    }

    final lines = pasted.split('\n').map((l) => l.trim()).toList();

    String title = '';
    final ingredients = <String>[];
    final prepLines = <String>[];

    bool isFirstNonEmpty = true;

    for (final line in lines) {
      if (line.isEmpty) continue;

      final lowerLine = line.toLowerCase();

      if (isFirstNonEmpty) {
        if (!_quantityRegex.hasMatch(line) &&
            !lowerLine.contains('a gosto') &&
            !lowerLine.contains('to taste') &&
            line.length < 80) {
          title = line;
          isFirstNonEmpty = false;
          continue;
        }
        isFirstNonEmpty = false;
      }

      bool isIngredient = false;
      if (line.length <= 120) {
        if (_quantityRegex.hasMatch(line)) {
          isIngredient = true;
        } else if (lowerLine.contains('a gosto') ||
            lowerLine.contains('q.b.') ||
            lowerLine.contains('to taste')) {
          isIngredient = true;
        } else if (line.startsWith('-') ||
            line.startsWith('*') ||
            line.startsWith('\u2022')) {
          if (line.length <= 80) isIngredient = true;
        }
      }

      if (isIngredient) {
        ingredients.add(line.replaceFirst(_bulletPrefixRegex, ''));
      } else {
        if (_sectionHeaders.contains(lowerLine)) {
          continue;
        }
        prepLines.add(line);
      }
    }

    return RecipeDraft(
      title: title,
      ingredients: ingredients,
      prepText: prepLines.join('\n\n'),
    );
  }
}
