class Quote {
  final String text;
  final String? author;

  const Quote({required this.text, this.author});

  factory Quote.fromMap(Map<String, dynamic> data) {
    return Quote(
      text: (data['text'] as String?) ?? '',
      author: data['author'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {'text': text, 'author': author};
  }

  @override
  String toString() {
    if (author != null && author!.isNotEmpty) {
      return '"$text" - $author';
    }
    return '"$text"';
  }
}
