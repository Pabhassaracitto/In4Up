import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/features/tipitaka/models/book.dart';
import 'package:in4up/features/tipitaka/models/word_difficulty.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_word_difficulty_store.dart';
import 'package:in4up/features/tipitaka/widgets/vocabulary_difficulty_rail.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const legacyKey = 'tipitaka.word_difficulty.v1';

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('legacy ratings stay global until explicitly rated in a book', () async {
    SharedPreferences.setMockInitialValues({legacyKey: jsonEncode({'dhamma': 'easy'})});
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();
    expect(store.levelFor('dhamma'), TipitakaWordLevel.easy);
    expect(store.profileForBook('book-a'), isEmpty);
    await store.setLevel('dhamma', TipitakaWordLevel.hard, bookKey: 'book-a');
    expect(store.profileForBook('book-a'), {TipitakaWordLevel.hard: 1});
    expect(store.profileForBook('book-b'), isEmpty);
    store.dispose();
  });

  test('unique words, global re-rating, removal, and reload', () async {
    final store = TipitakaWordDifficultyStore.forTesting();
    await Future.wait([
      store.setLevel('dhamma', TipitakaWordLevel.easy, bookKey: 'a'),
      store.setLevel('buddha', TipitakaWordLevel.medium, bookKey: 'a'),
      store.setLevel('dhamma', TipitakaWordLevel.hard, bookKey: 'b'),
    ]);
    expect(store.profileForBook('a'), {
      TipitakaWordLevel.hard: 1, TipitakaWordLevel.medium: 1,
    });
    await store.setLevel('dhamma', TipitakaWordLevel.hard, bookKey: 'a');
    expect(store.profileForBook('a')[TipitakaWordLevel.hard], 1);
    final restored = TipitakaWordDifficultyStore.forTesting();
    await restored.ensureLoaded();
    expect(restored.profileForBook('a'), store.profileForBook('a'));
    expect(restored.profileForBook('b'), {TipitakaWordLevel.hard: 1});
    await restored.removeLevel('dhamma');
    expect(restored.profileForBook('a'), {TipitakaWordLevel.medium: 1});
    expect(restored.profileForBook('b'), isEmpty);
    store.dispose();
    restored.dispose();
  });

  test('book identity does not rely on numeric id alone', () {
    TipitakaBook book(String code) => TipitakaBook(
      id: 1, collectionId: 1, code: code, namePali: '', nameEn: '',
      nameVi: '', orderIndex: 0,
    );
    expect(tipitakaVocabularyBookKey(book('DN')),
        isNot(tipitakaVocabularyBookKey(book('MN'))));
  });

  testWidgets('rail appears and updates only for the rated book', (tester) async {
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
      VocabularyDifficultyRail(store: store, bookKey: 'a'),
      VocabularyDifficultyRail(store: store, bookKey: 'b'),
    ]))));
    expect(find.text('Words rated in this book'), findsNothing);
    await store.setLevel('sutta', TipitakaWordLevel.easy, bookKey: 'a');
    await tester.pump();
    expect(find.text('Words rated in this book'), findsOneWidget);
    expect(find.textContaining('1'), findsOneWidget);
    await store.removeLevel('sutta');
    await tester.pump();
    expect(find.text('Words rated in this book'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });
}
