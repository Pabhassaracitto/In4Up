import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/models/tipitaka_source_anchor.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/locale_provider.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/memory_mode/models/memory_context_audio_logic.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_stage.dart';
import 'package:in4up/screens/memory_mode/models/memory_vocab_sync_logic.dart';
import 'package:in4up/screens/memory_mode/services/memory_source_launcher.dart';
import 'package:in4up/screens/memory_mode/services/memory_vocab_audio.dart';
import 'package:in4up/screens/memory_mode/sheets/word_detail_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MemoryController> _loadedController({WidgetTester? tester}) async {
  final controller = MemoryController();
  var waited = Duration.zero;
  while (!controller.isLoaded) {
    const delay = Duration(milliseconds: 5);
    waited += delay;
    if (waited > const Duration(seconds: 5)) {
      fail('MemoryController did not finish loading within 5s');
    }
    if (tester != null) {
      await tester.runAsync(() => Future<void>.delayed(delay));
    } else {
      await Future<void>.delayed(delay);
    }
  }
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MemoryVocabAudio.playClipTestOverride = null;
    MemoryVocabAudio.speakTestOverride = null;
    MemorySourceLauncher.openOverride = null;
  });

  group('ADR-0069 · PLAN-063 (P2.2) — VocabContext audio clip & BCP-47 logic', () {
    test('VocabContext.fromAudioClip serializes and restores clip bounds cleanly', () {
      final ctx = VocabContext.fromAudioClip(
        audioPath: '/storage/lessons/dhamma_talk.mp3',
        sourceTitle: 'Dhamma Talk 01',
        start: const Duration(seconds: 12, milliseconds: 400),
        end: const Duration(seconds: 16, milliseconds: 800),
        surroundingText: 'Mindfulness brings serene clarity.',
        lineIndex: 4,
        anchorText: 'serene',
      );

      expect(ctx.hasAudioClip, isTrue);
      expect(ctx.resolvedAudioPath, '/storage/lessons/dhamma_talk.mp3');
      expect(ctx.audioStartDuration, const Duration(milliseconds: 12400));
      expect(ctx.audioEndDuration, const Duration(milliseconds: 16800));
      expect(ctx.reopenActionLabel, 'Mở đoạn nghe');

      final restored = VocabContext.fromJson(ctx.toJson());
      expect(restored.hasAudioClip, isTrue);
      expect(restored.resolvedAudioPath, '/storage/lessons/dhamma_talk.mp3');
      expect(restored.audioStartMs, 12400);
      expect(restored.audioEndMs, 16800);
      expect(restored.lineIndexHint, 4);
      expect(restored.anchorText, 'serene');
    });

    test('resolveMemoryAudioClip prioritizes MemoryItem clip, falls back to WordEntry, and rejects degenerate end<=start', () {
      expect(
        isValidAudioClipRange(
          audioPath: '/audio/lesson.mp3',
          start: const Duration(seconds: 10),
          end: const Duration(seconds: 10),
        ),
        isFalse,
      );

      final fromEntryOnly = MemoryItem(
        id: 'm1',
        word: 'clarity',
        stage: MemoryStage.seed,
        createdAt: DateTime(2026, 12, 2),
        nextReviewAt: DateTime(2026, 12, 3),
      );
      final linked = WordEntry(
        id: 'w1',
        word: 'clarity',
        meaning: 'Sự sáng rõ',
        contexts: [
          VocabContext.fromAudioClip(
            audioPath: '/audio/lesson.mp3',
            sourceTitle: 'Morning Lesson',
            start: const Duration(seconds: 10),
            end: const Duration(seconds: 13),
            surroundingText: 'Clarity arises from stillness.',
          ),
        ],
      );

      final resolved = resolveMemoryAudioClip(fromEntryOnly, entry: linked);
      expect(resolved, isNotNull);
      expect(resolved!.audioPath, '/audio/lesson.mp3');
      expect(resolved.start, const Duration(seconds: 10));
      expect(resolved.end, const Duration(seconds: 13));
      expect(resolved.formattedRange, '00:10 – 00:13');
      expect(resolved.sourceLabel, 'Morning Lesson');

      final ownClip = fromEntryOnly.withEnrichedContext(
        audioPath: '/audio/direct.mp3',
        audioStart: const Duration(seconds: 25),
        audioEnd: const Duration(seconds: 29),
      );
      final directResolved = resolveMemoryAudioClip(ownClip, entry: linked);
      expect(directResolved!.audioPath, '/audio/direct.mp3');
      expect(directResolved.formattedRange, '00:25 – 00:29');
    });

    test('resolveBcp47LanguageTag maps ISO codes and preserves explicit BCP-47 tags', () {
      expect(resolveBcp47LanguageTag(null), 'auto');
      expect(resolveBcp47LanguageTag('en'), 'en-US');
      expect(resolveBcp47LanguageTag('en-GB'), 'en-GB');
      expect(resolveBcp47LanguageTag('vi'), 'vi-VN');
      expect(resolveBcp47LanguageTag('ja'), 'ja-JP');
      expect(resolveBcp47LanguageTag('zh'), 'zh-CN');
      expect(resolveBcp47LanguageTag('zh_TW'), 'zh-TW');
      expect(resolveBcp47LanguageTag('si'), 'si-LK');
      expect(resolveBcp47LanguageTag('my'), 'my-MM');
      expect(resolveBcp47LanguageTag('th'), 'th-TH');
      expect(resolveBcp47LanguageTag('hi'), 'hi-IN');
      expect(resolveBcp47LanguageTag('pali'), 'auto');
    });

    test('resolveMemorySourceDescriptor resolves Golden Rule #3 across audioClip, pdf, web, cabin, and tipitaka', () {
      final baseCard = MemoryItem(
        id: 'card-1',
        word: 'dhamma',
        stage: MemoryStage.sprout,
        createdAt: DateTime(2026, 12, 2),
        nextReviewAt: DateTime(2026, 12, 5),
      );

      // 1. Audio clip
      final audioCard = baseCard.withEnrichedContext(
        audioPath: '/media/talk.mp3',
        audioStart: const Duration(seconds: 42),
        audioEnd: const Duration(seconds: 47),
        sourceFile: 'Morning Talk',
      );
      final audioDesc = resolveMemorySourceDescriptor(audioCard);
      expect(audioDesc?.kind, MemorySourceKind.audioClip);
      expect(audioDesc?.actionLabel, 'Mở đoạn nghe');

      // 2. PDF page
      final pdfEntry = WordEntry(
        id: 'w-pdf',
        word: 'dhamma',
        meaning: 'Pháp',
        contexts: [
          VocabContext.fromPdf(
            fileName: 'Visuddhimagga.pdf',
            page: 18,
            surroundingText: 'Virtue is the foundation.',
            pdfPath: '/books/Visuddhimagga.pdf',
          ),
        ],
      );
      final pdfDesc = resolveMemorySourceDescriptor(baseCard, entry: pdfEntry);
      expect(pdfDesc?.kind, MemorySourceKind.pdf);
      expect(pdfDesc?.pageIndexHint, 17);
      expect(pdfDesc?.actionLabel, 'Mở PDF');

      // 3. Web URL
      final webEntry = WordEntry(
        id: 'w-web',
        word: 'dhamma',
        meaning: 'Pháp',
        contexts: [
          VocabContext.fromWeb(
            pageTitle: 'Access to Insight',
            url: 'https://www.accesstoinsight.org/ptf/dhamma.html',
            surroundingText: 'Dhamma means truth.',
          ),
        ],
      );
      final webDesc = resolveMemorySourceDescriptor(baseCard, entry: webEntry);
      expect(webDesc?.kind, MemorySourceKind.web);
      expect(
        webDesc?.sourceRef,
        'https://www.accesstoinsight.org/ptf/dhamma.html',
      );

      // 4. Cabin segment
      final cabinEntry = WordEntry(
        id: 'w-cabin',
        word: 'dhamma',
        meaning: 'Pháp',
        contexts: [
          VocabContext(
            id: 'cab-1',
            sourceType: 'cabin',
            sourceName: 'Session 09',
            surroundingText: 'Live cabin interpretation.',
            encounteredAt: DateTime(2026, 12, 2),
            sourceRef: 'cabin://session/s9?seg=3',
            sourceRefType: 'cabinSession',
          ),
        ],
      );
      final cabinDesc =
          resolveMemorySourceDescriptor(baseCard, entry: cabinEntry);
      expect(cabinDesc?.kind, MemorySourceKind.cabin);
      expect(cabinDesc?.actionLabel, 'Về câu nguồn Cabin');

      // 5. Tipitaka anchor
      final tipitakaEntry = WordEntry(
        id: 'w-tipi',
        word: 'dhamma',
        meaning: 'Pháp',
        tipitakaAnchors: const [
          TipitakaSourceAnchor(
            sourceDatabaseId: 'db1',
            bookId: 1,
            bookCode: 'dn1',
            segmentId: 12,
            reference: 'DN 1 · Brahmajāla Sutta',
            paragraphNo: 12,
            startOffset: 0,
            endOffset: 6,
            selectedText: 'dhamma',
          ),
        ],
      );
      final tipiDesc =
          resolveMemorySourceDescriptor(baseCard, entry: tipitakaEntry);
      expect(tipiDesc?.kind, MemorySourceKind.tipitaka);
      expect(tipiDesc?.displayTitle, 'DN 1 · Brahmajāla Sutta');
      expect(tipiDesc?.actionLabel, 'Mở nguồn Tipiṭaka');
    });

    test('buildMemoryItemFromWordEntry and syncMemoryItemWithWordEntry propagate audio clip metadata idempotently', () {
      final now = DateTime(2026, 12, 2, 15, 0);
      final entry = WordEntry(
        id: 'w-clip',
        word: 'equanimity',
        meaning: 'Tâm xả',
        contexts: [
          VocabContext.fromAudioClip(
            audioPath: '/audio/retreat_day3.mp3',
            sourceTitle: 'Retreat Day 3',
            start: const Duration(seconds: 65),
            end: const Duration(seconds: 71),
            surroundingText: 'Equanimity steadies the heart.',
            lineIndex: 9,
          ),
        ],
      );

      final built = buildMemoryItemFromWordEntry(entry, now: now);
      expect(built.hasAudioClip, isTrue);
      expect(built.audioPath, '/audio/retreat_day3.mp3');
      expect(built.audioStart, const Duration(seconds: 65));
      expect(built.audioEnd, const Duration(seconds: 71));
      expect(built.sourceLine, 9);

      final bareExisting = MemoryItem(
        id: 'bare-1',
        word: 'equanimity',
        meaning: 'Ghi chú riêng',
        stage: MemoryStage.tree,
        createdAt: now,
        nextReviewAt: now.add(const Duration(days: 4)),
      );
      final synced = syncMemoryItemWithWordEntry(bareExisting, entry, now: now);
      expect(synced, isNotNull);
      expect(synced!.meaning, 'Ghi chú riêng');
      expect(synced.audioPath, '/audio/retreat_day3.mp3');
      expect(synced.audioStart, const Duration(seconds: 65));
      expect(synced.audioEnd, const Duration(seconds: 71));
      expect(syncMemoryItemWithWordEntry(synced, entry, now: now), isNull);
    });

    test('MemoryVocabAudio.speakItem plays native clip first and falls back to BCP-47 TTS when clip fails', () async {
      final playedClips = <String>[];
      final spokenWords = <String>[];
      var clipAvailable = true;

      final audio = MemoryVocabAudio.test(
        readPreference: () async => true,
        writePreference: (_) async {},
        stopPlayback: () async {},
        speakWord: (w) async => spokenWords.add('$w@default'),
        speakWordWithLanguage: (w, {language = 'en-US'}) async {
          spokenWords.add('$w@$language');
        },
        playClip: (path, {start, end}) async {
          if (!clipAvailable) return false;
          playedClips.add('$path:${start?.inSeconds}-${end?.inSeconds}');
          return true;
        },
      );

      final card = MemoryItem(
        id: 'j1',
        word: 'こころ',
        audioPath: '/audio/jp_lesson.mp3',
        audioStart: const Duration(seconds: 8),
        audioEnd: const Duration(seconds: 12),
        stage: MemoryStage.seed,
        createdAt: DateTime(2026, 12, 2),
        nextReviewAt: DateTime(2026, 12, 2),
      );
      final jpEntry = WordEntry(
        id: 'wj1',
        word: 'こころ',
        meaning: 'Tâm',
        language: 'ja',
      );

      // Khi tệp âm thanh gốc tồn tại → phát đoạn cắt [8..12], KHÔNG đọc TTS.
      final usedNative = await audio.speakItem(card, entry: jpEntry);
      expect(usedNative, isTrue);
      expect(playedClips, ['/audio/jp_lesson.mp3:8-12']);
      expect(spokenWords, isEmpty);

      // Khi tệp âm thanh gốc bị xoá / lỗi → tự động fallback sang TTS ja-JP.
      clipAvailable = false;
      final usedFallback = await audio.speakItem(card, entry: jpEntry);
      expect(usedFallback, isFalse);
      expect(spokenWords, ['こころ@ja-JP']);
    });

    test('MemoryController.plantOrEnrichWord plants and enriches without duplicating + forwards VocabContext to VocabularyProvider', () async {
      SharedPreferences.setMockInitialValues({'ipa_save_source': 'off'});
      final vocabProvider = VocabularyProvider();
      VocabularyBridge.init(vocabProvider);

      final controller = await _loadedController();

      final clipCtx = VocabContext.fromAudioClip(
        audioPath: '/audio/podcast.mp3',
        sourceTitle: 'Podcast Ep 4',
        start: const Duration(seconds: 20),
        end: const Duration(seconds: 24),
        surroundingText: 'Resilience grows through patience.',
      );

      final planted = controller.plantOrEnrichWord(
        word: 'resilience',
        phonetic: '/rɪˈzɪl.jəns/',
        context: 'Resilience grows through patience.',
        audioPath: '/audio/podcast.mp3',
        audioStart: const Duration(seconds: 20),
        audioEnd: const Duration(seconds: 24),
        vocabContext: clipCtx,
      );
      expect(controller.allItems.length, 1);
      expect(planted, isNotNull);
      expect(planted!.hasAudioClip, isTrue);
      expect(vocabProvider.findByWord('resilience')?.contexts.first.hasAudioClip, isTrue);

      // Gieo lần 2 cho cùng từ bổ sung nghĩa & IPA mà không nhân bản thẻ.
      final enriched = controller.plantOrEnrichWord(
        word: 'Resilience',
        meaning: 'Khả năng phục hồi bền bỉ',
        phonetic: '/rɪˈzɪl.jəns/',
      );
      expect(controller.allItems.length, 1);
      expect(enriched!.id, planted.id);
      expect(enriched.meaning, 'Khả năng phục hồi bền bỉ');
      expect(enriched.phonetic, '/rɪˈzɪl.jəns/');
      expect(enriched.audioPath, '/audio/podcast.mp3');

      controller.dispose();
      vocabProvider.dispose();
    });
  });

  group('ADR-0069 · PLAN-063 (P2.2) — WordDetailSheet native clip & 1-tap reopen widget test', () {
    testWidgets('WordDetailSheet plays native clip, speaks TTS with BCP-47 tag, and reopens original lesson source in 1 tap', (tester) async {
      SharedPreferences.setMockInitialValues({'ipa_save_source': 'off'});
      final locale = LocaleProvider(
        await tester.runAsync(() => SharedPreferences.getInstance()) ??
            (throw StateError('prefs')),
      );
      final vocab = VocabularyProvider();
      vocab.addWord(
        WordEntry(
          id: 'w-ser',
          word: 'serenity',
          meaning: 'Sự thanh tịnh',
          phonetic: '/səˈren.ə.ti/',
          language: 'en',
        ),
      );
      final controller = await _loadedController(tester: tester);

      final card = controller.plantOrEnrichWord(
        word: 'serenity',
        meaning: 'Sự thanh tịnh',
        phonetic: '/səˈren.ə.ti/',
        context: 'Serenity blossoms in a quiet mind.',
        audioPath: '/audio/serenity_talk.mp3',
        audioStart: const Duration(seconds: 14),
        audioEnd: const Duration(seconds: 19),
        sourceFile: 'Evening Discourse',
        sourceLine: 3,
      )!;

      MemoryResolvedAudioClip? playedClip;
      String? spokenTts;
      MemorySourceDescriptor? reopenedSource;

      MemoryVocabAudio.playClipTestOverride = (clip) async {
        playedClip = clip;
        return true;
      };
      MemoryVocabAudio.speakTestOverride = (word, lang) async {
        spokenTts = '$word@$lang';
      };
      MemorySourceLauncher.openOverride = (context, descriptor, item) async {
        reopenedSource = descriptor;
        return true;
      };

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LocaleProvider>.value(value: locale),
            ChangeNotifierProvider<VocabularyProvider>.value(value: vocab),
            ChangeNotifierProvider<MemoryController>.value(value: controller),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    key: const Key('open-detail-sheet'),
                    onPressed: () => WordDetailSheet.show(ctx, item: card),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open-detail-sheet')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Serenity blossoms in a quiet mind.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('memory-detail-play-clip')), findsOneWidget);
      expect(find.byKey(const Key('memory-detail-play-tts')), findsOneWidget);
      expect(
        find.byKey(const Key('memory-detail-open-source')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('memory-detail-play-clip')),
      );
      await tester.tap(find.byKey(const Key('memory-detail-play-clip')));
      await tester.pump();
      expect(playedClip?.audioPath, '/audio/serenity_talk.mp3');
      expect(playedClip?.start, const Duration(seconds: 14));
      expect(playedClip?.end, const Duration(seconds: 19));

      await tester.ensureVisible(
        find.byKey(const Key('memory-detail-play-tts')),
      );
      await tester.tap(find.byKey(const Key('memory-detail-play-tts')));
      await tester.pump();
      expect(spokenTts, 'serenity@en-US');

      await tester.ensureVisible(
        find.byKey(const Key('memory-detail-open-source')),
      );
      // popSheetFirst: true tự động đóng WordDetailSheet khi nhấn mở nguồn.
      await tester.tap(find.byKey(const Key('memory-detail-open-source')));
      await tester.pumpAndSettle();
      expect(reopenedSource?.kind, MemorySourceKind.audioClip);
      expect(reopenedSource?.audioStart, const Duration(seconds: 14));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      controller.dispose();
      vocab.dispose();
      locale.dispose();
    });
  });

  group('Quy tắc vàng #5 — độ phủ 8 ngôn ngữ cho Gói P2', () {
    const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];
    const p2Keys = [
      'Nghe câu gốc',
      'Đọc TTS',
      'Mở đoạn nghe',
      'Mở nguồn Tipiṭaka',
      'Giải phẫu câu',
      'Từ & Cụm',
      'Ngữ pháp',
      'Hỏi Sara',
      'Gieo vào Vườn Nhớ',
      'Gieo cả câu',
      'Đã gieo vào Vườn Nhớ kèm ngữ cảnh câu',
      'Giải thích tại chỗ',
      'Mở hội thoại đầy đủ',
    ];

    test('tất cả chuỗi UI mới của Gói P2 có đủ bản dịch ở 8 ngôn ngữ', () {
      for (final key in p2Keys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: 'Thiếu key "$key" trong pack');
        for (final loc in locales) {
          expect(
            (entry![loc] ?? '').trim().isNotEmpty,
            isTrue,
            reason: 'Thiếu locale "$loc" cho "$key"',
          );
        }
      }
      expect(
        AppUITranslations.translate('Giải phẫu câu', 'en'),
        'Sentence Inspector',
      );
      expect(
        AppUITranslations.translate('Nghe câu gốc', 'ja'),
        '元の音声クリップを再生',
      );
    });
  });
}
