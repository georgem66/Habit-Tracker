import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:habit_tracker/models/quote.dart';

class QuoteService {
  static const List<Quote> _fallbackQuotes = [
    Quote(text: 'Small steps beat big dreams.'),
    Quote(text: 'Consistency is the key to success.', author: 'Anonymous'),
    Quote(text: 'Every habit is a brick in building your future.'),
    Quote(text: "Today's efforts are tomorrow's results."),
    Quote(text: 'Progress is better than perfection.'),
  ];

  List<Quote> _quotes = [];
  final Random _random = Random();

  // Load quotes from the bundled JSON asset, falling back to built-in quotes.
  Future<void> loadQuotes() async {
    try {
      final String data = await rootBundle.loadString('assets/quotes.json');
      final dynamic decoded = json.decode(data);
      if (decoded is List) {
        _quotes = decoded
            .whereType<Map<String, dynamic>>()
            .map(Quote.fromMap)
            .where((quote) => quote.text.isNotEmpty)
            .toList();
      }
    } catch (_) {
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
