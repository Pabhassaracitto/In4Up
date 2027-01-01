import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';
import 'package:in4up/features/cabin/services/cabin_study_bridge.dart';
import 'package:in4up/features/cabin/services/cabin_vocab_bridge.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bridge = CabinVocabBridge();
  final session = CabinSession(id: 's1', dirPath: '/private/local', title: 'My session',
      createdAt: DateTime(2026), sourceLang: 'fr', targetLang: 'hi');
  const entry = CabinTranscriptEntry(id: 'e1', offset: Duration(seconds: 12),
      sourceText: 'Hello world, hello again.', translatedText: 'こんにちは',
      sourceLang: 'en', targetLang: 'ja');
  late Directory root;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('cabin_vocab_');
    Hive.init(root.path);
    await VocabularyProvider.ensureBoxOpen();
    final settings = await Hive.openBox('settings');
    await settings.put('ipa_save_source', 'off');
  });
  tearDownAll(() async {
    await Hive.close();
    await root.delete(recursive: true);
  });

  test('captures only source text with portable sentence and word anchors', () {
    final capture = bridge.capture(session: session, entry: entry, selectedText: ' world ');
    expect(capture.text, 'world');
    expect(capture.language, 'en');
    expect(capture.context.surroundingText, entry.sourceText);
    expect(capture.context.textStartOffset, 6);
    expect(capture.context.textEndOffset, 11);
    expect(capture.context.pageOrPosition, '0:12');
    expect(capture.context.canReopenSource, isTrue);
    final source = CabinVocabBridge.source(capture.context)!;
    expect(source.sessionId, 's1');
    expect(source.entryId, 'e1');
    expect(source.offsetMs, 12000);
    expect(capture.context.sourceRef, isNot(contains('/private')));
  });

  test('context survives existing vocab JSON, sync-shaped merge and copyWith', () {
    final capture = bridge.capture(session: session, entry: entry, selectedText: 'world');
    final context = VocabContext.fromJson(jsonDecode(jsonEncode(capture.context.toJson())));
    // DATE-BOMB (sửa ở PERF-001/SIZE-001, 2026-11): trước đây dùng mốc cứng
    // `DateTime(2027)` để làm "mốc mới hơn". `mergeWith` giữ mốc MUỘN HƠN
    // (vocab_context.dart:371) nên từ 2027-01-01 trở đi `DateTime.now()`
    // (lúc capture) đã muộn hơn mốc đó ⇒ test đỏ dù code đúng, và đỏ mãi mãi.
    // Nay lấy mốc tương lai TÍNH TỪ hiện tại ⇒ không bao giờ hết hạn.
    final newer = DateTime.now().add(const Duration(days: 1));
    final merged = context.mergeWith(context.copyWith(encounteredAt: newer));
    expect(CabinVocabBridge.source(merged)!.toJson(), CabinVocabBridge.source(context)!.toJson());
    expect(merged.textStartOffset, 6);
    expect(merged.encounteredAt, newer);
  });

  test('invalid or unrelated references are never resolved as file paths', () {
    final context = bridge.capture(session: session, entry: entry, selectedText: 'world').context;
    for (final value in ['/private/file.wav', '{}', '{', '{"sessionId":"../s","offsetMs":1}']) {
      expect(CabinVocabBridge.source(context.copyWith(sourceRef: value)), isNull);
    }
    expect(CabinVocabBridge.source(context.copyWith(sourceRefType: 'webUrl')), isNull);
  });

  test('CJK and RTL selections preserve original UTF-16 ranges and language', () {
    for (final (text, word, lang) in [('你好世界', '世', 'zh'), ('مرحبا بالعالم', 'بالعالم', 'ar')]) {
      final row = CabinTranscriptEntry(offset: Duration.zero, sourceText: text, sourceLang: lang);
      final capture = bridge.capture(session: session, entry: row, selectedText: word);
      expect(capture.language, lang);
      expect(text.substring(capture.context.textStartOffset!, capture.context.textEndOffset!), word);
    }
  });

  test('unrelated, empty and overlong selections cannot create contexts', () {
    for (final text in ['', '  ', 'こんにちは', 'absent', List.filled(121, 'a').join()]) {
      expect(() => bridge.capture(session: session, entry: entry, selectedText: text), throwsArgumentError);
    }
  });

  test('saving is additive and preserves all three skills, meanings and examples', () async {
    final provider = VocabularyProvider();
    final existing = WordEntry(id: 'old', word: 'world', meaning: 'My definition',
        phonetic: '/user/', example: 'My example', understand: .2, listen: .4, read: .8);
    provider.allWords.add(existing);
    final capture = bridge.capture(session: session, entry: entry, selectedText: 'world');
    final skills = [existing.understand, existing.listen, existing.read];
    final result = bridge.save(provider: provider, capture: capture,
        meaning: 'Replacement', phonetic: '/new/', example: 'New example');
    bridge.save(provider: provider, capture: capture);
    expect(identical(result, existing), isTrue);
    expect(provider.allWords, hasLength(1));
    expect(existing.meaning, 'My definition');
    expect(existing.phonetic, '/user/');
    expect(existing.example, 'My example');
    expect([existing.understand, existing.listen, existing.read], skills);
    expect(existing.contexts, hasLength(1));
    await Hive.box<String>('vocabulary_v2').flush();
    final loaded = WordEntry.fromJson(jsonDecode(Hive.box<String>('vocabulary_v2').get(existing.id)!));
    expect(CabinVocabBridge.source(loaded.contexts.single)!.offsetMs, 12000);
    provider.dispose();
  });

  test('new words keep selected language and never inherit a sentence translation as meaning', () {
    final provider = VocabularyProvider();
    final capture = bridge.capture(session: session, entry: entry, selectedText: 'Hello');
    final word = bridge.save(provider: provider, capture: capture, example: entry.sourceText);
    expect(word.word, 'Hello');
    expect(word.meaning, isEmpty);
    expect(word.language, 'en');
    expect(word.example, entry.sourceText);
    expect(word.understand, 0);
    expect(word.listen, 0);
    expect(word.read, 0);
    provider.dispose();
  });

  test('saved word survives deleting source while source resolver reports unavailable', () async {
    final store = CabinSessionStore.instance;
    store.debugRootOverride = '${root.path}/sessions';
    try {
      final dir = await Directory('${root.path}/sessions/${session.id}').create(recursive: true);
      final localSession = CabinSession(id: session.id, dirPath: dir.path, title: session.title,
          createdAt: session.createdAt, sourceLang: 'en', targetLang: 'ja',
          status: CabinSessionStatus.saved, entryCount: 1);
      await store.writeMeta(localSession);
      await File(localSession.journalPath).writeAsString('${jsonEncode(entry.toJson())}\n');
      final capture = bridge.capture(session: localSession, entry: entry, selectedText: 'world');
      final provider = VocabularyProvider();
      final word = bridge.save(provider: provider, capture: capture, meaning: 'Definition');
      final anchor = CabinVocabBridge.source(capture.context)!;
      expect((await const CabinStudyBridge().resolve(anchor))?.id, session.id);
      await dir.delete(recursive: true);
      expect(await const CabinStudyBridge().resolve(anchor), isNull);
      expect(word.meaning, 'Definition');
      expect(word.contexts.single.surroundingText, entry.sourceText);
      provider.dispose();
    } finally {
      store.debugRootOverride = null;
    }
  });
}
