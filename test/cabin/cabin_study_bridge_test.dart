import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';
import 'package:in4up/features/cabin/services/cabin_study_bridge.dart';
import 'package:in4up/features/learn_by_heart/models/learn_by_heart_item.dart';
import 'package:in4up/features/learn_by_heart/models/recitation_language.dart';
import 'package:in4up/models/cabin_source_anchor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bridge = CabinStudyBridge();
  late Directory root;
  late CabinSession session;
  const entry = CabinTranscriptEntry(id: 'line-1', offset: Duration(seconds: 12),
      sourceText: 'Hello', translatedText: 'こんにちは', sourceLang: 'en', targetLang: 'ja');
  final store = CabinSessionStore.instance;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cabin_study_');
    store.debugRootOverride = root.path;
    final dir = await store.createSessionDir(DateTime(2026));
    session = CabinSession(id: dir.uri.pathSegments.where((s) => s.isNotEmpty).last,
        dirPath: dir.path, title: 'Session', createdAt: DateTime(2026),
        sourceLang: 'fr', targetLang: 'hi', status: CabinSessionStatus.saved,
        duration: const Duration(seconds: 30), entryCount: 1);
    await store.writeMeta(session);
    await File(session.journalPath).writeAsString('${jsonEncode(entry.toJson())}\n');
  });
  tearDown(() async {
    store.debugRootOverride = null;
    await root.delete(recursive: true);
  });

  test('captures per-line language and text but no audio/path or automatic rating', () {
    final item = bridge.prepare(session: session, entry: entry);
    expect(item.paliText, 'Hello');
    expect(item.vietnameseText, 'こんにちは');
    expect(item.sourceLang, 'en');
    expect(item.targetLang, 'ja');
    expect(item.ttsLanguage, 'en');
    expect(item.memorizeSide, MemorizeSide.source);
    expect(item.audioUrl, isNull);
    expect(item.totalReviews, 0);
    expect(item.nextReviewDate, isNull);
    expect(jsonEncode(item.cabinSource!.toJson()), isNot(contains(root.path)));
    expect(item.cabinSource!.offsetMs, 12000);
  });

  test('snapshot is idempotent and preserves learner edits and scheduling', () {
    final first = bridge.prepare(session: session, entry: entry);
    final due = DateTime(2027);
    final edited = first.copyWith(paliText: 'My correction', totalReviews: 9,
        nextReviewDate: due, isFavorite: true);
    final again = bridge.prepare(session: session, entry: entry, existing: [edited]);
    expect(identical(again, edited), isTrue);
    expect(again.nextReviewDate, due);
    expect(again.totalReviews, 9);
  });

  test('anchor survives item JSON, synchronization-shaped copies and ratings', () {
    final item = bridge.prepare(session: session, entry: entry);
    final loaded = LearnByHeartItem.fromJson(jsonDecode(jsonEncode(item.toJson())));
    expect(loaded.copyWith(totalReviews: 1).cabinSource!.toJson(), item.cabinSource!.toJson());
    final old = item.toJson()..remove('cabinSource');
    expect(LearnByHeartItem.fromJson(old).cabinSource, isNull);
    old['cabinSource'] = {'sessionId': '../elsewhere', 'offsetMs': -1};
    expect(LearnByHeartItem.fromJson(old).cabinSource, isNull);
  });

  test('resolver reopens exact row without requiring an audio file', () async {
    expect((await bridge.resolve(bridge.anchor(session, entry)))?.id, session.id);
  });

  test('deleted row does not fall back to a different row at the same timestamp', () async {
    final anchor = bridge.anchor(session, entry);
    await File(session.journalPath).writeAsString(
      '${jsonEncode(entry.toJson())}\n${jsonEncode({'op':'delete', 'id':entry.id})}\n'
      '${jsonEncode(const CabinTranscriptEntry(id:'other', offset:Duration(seconds:12), sourceText:'Other').toJson())}\n');
    expect(await bridge.resolve(anchor), isNull);
  });

  test('ambiguous legacy timestamps are not silently resolved', () async {
    const legacy = CabinTranscriptEntry(offset: Duration(seconds: 1), sourceText: 'One');
    await File(session.journalPath).writeAsString(
        '${jsonEncode(legacy.toJson())}\n${jsonEncode(legacy.toJson())}\n');
    expect(await bridge.resolve(bridge.anchor(session, legacy)), isNull);
  });

  test('missing local session preserves recall snapshot and reports unresolved', () async {
    final item = bridge.prepare(session: session, entry: entry);
    await Directory(session.dirPath).delete(recursive: true);
    expect(await bridge.resolve(item.cabinSource!), isNull);
    expect(item.paliText, 'Hello');
  });

  test('legacy row resolves by timestamp only to another ID-less row', () {
    const anchor = CabinSourceAnchor(sessionId: 's', offsetMs: 500);
    expect(anchor.matches(id: null, milliseconds: 500), isTrue);
    expect(anchor.matches(id: 'new', milliseconds: 500), isFalse);
    expect(anchor.matches(id: null, milliseconds: 600), isFalse);
  });

  test('invalid portable anchors are ignored instead of breaking old data', () {
    for (final value in [null, [], {}, {'sessionId':'s', 'offsetMs':1.5},
      {'sessionId':'s', 'offsetMs':1, 'entryId':''},
      {'sessionId':'C:\\private', 'offsetMs':1}]) {
      expect(CabinSourceAnchor.tryParse(value), isNull);
    }
  });

  test('source-only rows work and empty rows are rejected', () {
    const sourceOnly = CabinTranscriptEntry(offset: Duration.zero, sourceText: 'Bonjour');
    final item = bridge.prepare(session: session, entry: sourceOnly);
    expect(item.sourceLang, 'fr');
    expect(item.targetLang, 'hi');
    expect(item.vietnameseText, isEmpty);
    expect(() => bridge.prepare(session: session,
        entry: const CabinTranscriptEntry(offset: Duration.zero, sourceText: ' ')), throwsArgumentError);
  });
}
