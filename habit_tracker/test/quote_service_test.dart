import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/services/quote_service.dart';

const List<String> _fallbackTexts = [
  'Small steps beat big dreams.',
  'Consistency is the key to success.',
  'Every habit is a brick in building your future.',
  "Today's efforts are tomorrow's results.",
  'Progress is better than perfection.',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads bundled quotes and returns a non-empty quote', () async {
    final service = QuoteService();
    await service.loadQuotes();

    for (var i = 0; i < 10; i++) {
      final quote = service.getRandomQuote();
      expect(quote.text.trim(), isNotEmpty);
    }
  });

  test('returns a fallback quote before quotes are loaded', () {
    final service = QuoteService();

    expect(service.getRandomQuote().text, _fallbackTexts.first);
  });

  test('parses injected JSON and ignores invalid entries', () async {
    final service = QuoteService(
      assetLoader: (_) async =>
          '[{"text":"First","author":"Ada"},{"text":"  "},{"author":"No text"},"bad",{"text":"Second"}]',
      random: Random(1),
    );

    await service.loadQuotes();

    final seen = <String>{};
    for (var i = 0; i < 20; i++) {
      final quote = service.getRandomQuote();
      seen.add(quote.text);
      expect(['First', 'Second'], contains(quote.text));
    }
    expect(seen, {'First', 'Second'});
  });

  test('falls back when the asset contains malformed JSON', () async {
    final service = QuoteService(assetLoader: (_) async => 'not json');

    await service.loadQuotes();

    expect(_fallbackTexts, contains(service.getRandomQuote().text));
  });

  test('falls back when the asset loader throws', () async {
    final service = QuoteService(
      assetLoader: (_) async => throw Exception('missing asset'),
    );

    await service.loadQuotes();

    expect(_fallbackTexts, contains(service.getRandomQuote().text));
  });

  test('falls back when the asset is not a non-empty list', () async {
    for (final payload in ['{}', '[]', '"just a string"']) {
      final service = QuoteService(assetLoader: (_) async => payload);

      await service.loadQuotes();

      expect(
        _fallbackTexts,
        contains(service.getRandomQuote().text),
        reason: payload,
      );
    }
  });

  test('parses an asset entry without an author', () async {
    final service = QuoteService(
      assetLoader: (_) async => '[{"text":"Solo quote"}]',
      random: Random(0),
    );

    await service.loadQuotes();

    final quote = service.getRandomQuote();
    expect(quote.text, 'Solo quote');
    expect(quote.author, isNull);
  });
}
