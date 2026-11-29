import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_practice_deck.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';

void main() {
  const first = CabinTranscriptEntry(id: 'a', offset: Duration(seconds: 3),
      sourceText: 'hello', translatedText: 'xin chào', sourceLang: 'en', targetLang: 'vi');
  const second = CabinTranscriptEntry(id: 'b', offset: Duration(seconds: 7),
      sourceText: 'bye', translatedText: 'tạm biệt', sourceLang: 'en', targetLang: 'vi');
  const missing = CabinTranscriptEntry(offset: Duration.zero, sourceText: 'unfinished');

  test('practice keeps source timestamp and direction without touching SRS', () {
    final deck = CabinPracticeDeck([missing, first, second]);
    expect(deck.entries, hasLength(2));
    expect(deck.current, first);
    expect(deck.current!.offset, const Duration(seconds: 3));
    expect(deck.current!.targetLang, 'vi');
    expect(deck.revealed, isFalse);
    deck.toggleAnswer();
    expect(deck.revealed, isTrue);
    deck.next();
    expect(deck.current, second);
    expect(deck.revealed, isFalse);
    deck.next();
    expect(deck.current, second);
    deck.previous();
    expect(deck.current, first);
    expect(deck.revealed, isFalse);
  });

  test('empty deck and boundary operations are safe', () {
    final deck = CabinPracticeDeck([missing]);
    expect(deck.current, isNull);
    expect(deck.canGoBack, isFalse);
    expect(deck.canGoForward, isFalse);
    deck.next();
    deck.previous();
    expect(deck.current, isNull);
  });
}
