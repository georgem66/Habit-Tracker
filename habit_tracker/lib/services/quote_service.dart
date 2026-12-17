import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:habit_tracker/models/quote.dart';

/// Loads a string asset such as the bundled quotes JSON file.
typedef AssetStringLoader = Future<String> Function(String key);

class QuoteService {
  QuoteService({AssetStringLoader? assetLoader, Random? random})
    : _assetLoader = assetLoader ?? rootBundle.loadString,
      _random = random ?? Random();

  static const List<Quote> _fallbackQuotes = [
    Quote(text: 'Small steps beat big dreams.'),
    Quote(text: 'Consistency is the key to success.', author: 'Anonymous'),
    Quote(text: 'Every habit is a brick in building your future.'),
    Quote(text: "Today's efforts are tomorrow's results."),
    Quote(text: 'Progress is better than perfection.'),
  ];

  final AssetStringLoader _assetLoader;
  final Random _random;
  List<Quote> _quotes = [];

  // Load quotes from the bundled JSON asset, falling back to built-in quotes.
  Future<void> loadQuotes() async {
    try {
      final String data = await _assetLoader('assets/quotes.json');
      final dynamic decoded = json.decode(data);
      if (decoded is List<dynamic>) {
        _quotes = decoded
            .whereType<Map<String, dynamic>>()
            .map(Quote.fromMap)
            .where((quote) => quote.text.trim().isNotEmpty)
            .toList();
      } else {
        _quotes = [];
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Could not load quotes asset: $error');
      }
      _quotes = [];
    }
    if (_quotes.isEmpty) {
      _quotes = List<Quote>.from(_fallbackQuotes);
    }
  }

  // Get a random quote
  Quote getRandomQuote() {
    if (_quotes.isEmpty) {
      return _fallbackQuotes.first;
    }
    return _quotes[_random.nextInt(_quotes.length)];
  }
}
