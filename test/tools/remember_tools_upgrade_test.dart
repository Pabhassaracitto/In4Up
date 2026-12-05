import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/knowledge/integration/vocabulary_mastery_projection.dart';
import 'package:in4up/knowledge/integration/vocabulary_output_store.dart';
import 'package:in4up/knowledge/models/learning_state.dart' show SkillDimension;
import 'package:in4up/knowledge/models/use_sub_test.dart' show UseSubTestType;
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/memory_mode/models/garden_rating.dart';
import 'package:in4up/screens/memory_mode/models/memory_vocab_sync_logic.dart';
import 'package:in4up/screens/tools/triangle_tab.dart';
import 'package:in4up/screens/tools/vocab_mastery_atlas_screen.dart';
import 'package:in4up/screens/tools/vocabulary_six_skill_view.dart';
import 'package:in4up/screens/tools/widgets/six_skill_output_practice_sheet.dart';
import 'package:in4up/widgets/skill_triangle.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestVocabularyProvider extends VocabularyProvider {
  void changed() => notifyListeners();
}

WordEntry _entry(
  String id, {
  String? word,
  String meaning = 'nghĩa thử nghiệm',
  String? example,
  List<String> surfaceForms = const [],
  String language = 'en',
  double understand = 0.0,
  double listen = 0.0,
  double read = 0.0,
}) {
  return WordEntry(
    id: id,
    word: word ?? id,
    meaning: meaning,
    example: example,
    surfaceForms: surfaceForms,
    language: language,
    understand: understand,
    listen: listen,
    read: read,
  );
}

Widget _wrapWithProviders(
  VocabularyProvider vocab,
  Widget child, {
  Locale locale = const Locale('vi'),
}) {
  return ChangeNotifierProvider<VocabularyProvider>.value(
    value: vocab,
    child: MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData.dark(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('in4up_remember_upgrade');
    Hive.init(tempDir.path);
    await VocabularyProvider.ensureBoxOpen();
    await VocabularyOutputStore.ensureBoxOpen();
    await Hive.openBox('settings');
  });

  tearDownAll(() {
    VocabularyBridge.init(null);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('VocabularyOutputStore & ADR-0018 / ADR-0025 invariants', () {
    test('untouched WordEntry stays null on output axes and clean in JSON', () {
      final store = VocabularyOutputStore();
      final word = _entry('untouched_1', word: 'serene');
      final beforeJson = jsonEncode(word.toJson());

      expect(store.vectorFor(word.id), isNull);
      final proj = VocabularyMasteryProjection.fromWord(
        word,
        output: store.vectorFor(word.id),
      );
      final values = proj.values;
      expect(values[SkillDimension.use], isNull);
      expect(values[SkillDimension.speak], isNull);
      expect(values[SkillDimension.write], isNull);
      expect(proj.useIsPartial, isFalse);
      expect(jsonEncode(word.toJson()), beforeJson);
    });

    test('cloze alone marks useIsPartial=true; inflection completes Use axis',
        () async {
      final store = VocabularyOutputStore();
      await store.ensureLoaded();
      const wordId = 'partial_to_complete';

      await store.recordUse(
        unitId: wordId,
        subTest: UseSubTestType.clozeSentence,
        scoreNor: 0.9,
      );
      final partialVec = store.vectorFor(wordId)!;
      expect(partialVec.useIsPartial, isTrue);
      expect(partialVec.useDisplay, closeTo(0.9, 1e-6));

      await store.recordUse(
        unitId: wordId,
        subTest: UseSubTestType.inflection,
        scoreNor: 0.7,
      );
      final fullVec = store.vectorFor(wordId)!;
      expect(fullVec.useIsPartial, isFalse);
      expect(fullVec.useDisplay, closeTo(0.8, 1e-6));

      await store.recordWrite(unitId: wordId, scoreNor: 1.0);
      await store.recordSpeak(unitId: wordId, scoreNor: 0.85);

      await Hive.box<String>(VocabularyOutputStore.boxName).flush();
      final reloaded = VocabularyOutputStore();
      await reloaded.ensureLoaded();
      final restored = reloaded.vectorFor(wordId);
      expect(restored, isNotNull);
      expect(restored!.hasWrite, isTrue);
      expect(restored.hasSpeak, isTrue);
      expect(restored.useIsPartial, isFalse);
    });
  });

  group('TriangleTab central Balance Spine & interactive SkillTriangle', () {
    test(
        'computeTriangleMapOffset separates 0% blindSpot from 100% mastered while clustering identical scores',
        () {
      const center = Offset(140, 150);
      const radius = 110.0;
      const vertices = <Offset>[
        Offset(140, 40),
        Offset(45, 205),
        Offset(235, 205),
      ];
      final blind = _entry(
        'blind',
        understand: 0.0,
        listen: 0.0,
        read: 0.0,
      );
      final mastered = _entry(
        'mastered',
        understand: 1.0,
        listen: 1.0,
        read: 1.0,
      );
      final twinA = _entry(
        'twin_a',
        understand: 0.2,
        listen: 0.2,
        read: 0.2,
      );
      final twinB = _entry(
        'twin_b',
        understand: 0.2,
        listen: 0.2,
        read: 0.2,
      );

      final blindPos = computeTriangleMapOffset(
        word: blind,
        vertices: vertices,
        center: center,
        radius: radius,
      );
      final masteredPos = computeTriangleMapOffset(
        word: mastered,
        vertices: vertices,
        center: center,
        radius: radius,
      );
      final twinAPos = computeTriangleMapOffset(
        word: twinA,
        vertices: vertices,
        center: center,
        radius: radius,
      );
      final twinBPos = computeTriangleMapOffset(
        word: twinB,
        vertices: vertices,
        center: center,
        radius: radius,
      );

      // Mastered sits significantly higher on the central spine than 0% blindSpot.
      expect((blindPos.dy - masteredPos.dy), greaterThan(30.0));
      expect((blindPos.dx - masteredPos.dx).abs(), lessThan(1.0));
      // Identical scores still map to the exact same coordinate for clustering.
      expect(twinAPos, equals(twinBPos));
    });

    testWidgets('SkillTriangle(interactive: true) projects tap onto top Hiểu axis',
        (tester) async {
      final word = _entry(
        'drag_me',
        understand: 0.1,
        listen: 0.4,
        read: 0.4,
      );
      double? updatedU;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SkillTriangle(
                word: word,
                size: 160,
                interactive: true,
                onScoreChanged: (skill, value) {
                  if (skill == Skill.understand) {
                    updatedU = value;
                  }
                },
              ),
            ),
          ),
        ),
      );

      final rect = tester.getRect(find.byType(SkillTriangle));
      // Tap near top-center vertex (Hiểu axis at -90 degrees).
      await tester.tapAt(Offset(rect.center.dx, rect.top + 20));
      await tester.pump();

      expect(updatedU, isNotNull);
      expect(updatedU!, greaterThan(0.5));
    });
  });

  group('Vườn Nhớ -> VocabularyProvider reverse sync (Golden Rule #2)', () {
    test(
        'rateGardenWord updates understandData without touching listenData or triggering sync loop',
        () async {
      final vocab = _TestVocabularyProvider();
      final entry = _entry('w_sync_1', word: 'resilient', meaning: 'kiên cường');
      vocab.allWords.add(entry);
      vocab.changed();
      VocabularyBridge.init(vocab);

      final controller = MemoryController();
      while (!controller.isLoaded) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      await controller.syncWithVocabulary([entry]);
      final syncedId = 'vocab_${entry.id}';
      expect(controller.allItems.any((i) => i.id == syncedId), isTrue);

      final updatedItem = await controller.rateGardenWord(
        syncedId,
        GardenRating.good,
      );
      expect(updatedItem, isNotNull);
      expect(entry.understandData.totalReviews, 1);
      expect(entry.listenData.totalReviews, 0);
      expect(entry.readData.totalReviews, 0);
      expect(entry.lastReviewed, equals(updatedItem!.lastReviewedAt));

      // Verify zero ping-pong on next sync cycle.
      final bounce = syncMemoryItemWithWordEntry(
        updatedItem,
        entry,
      );
      expect(bounce, isNull);
    });

    test('ambiguous homographs require vocab_<id> and refuse blind word match',
        () {
      final vocab = _TestVocabularyProvider();
      final senseA = _entry('bank_1', word: 'bank', meaning: 'bờ sông');
      final senseB = _entry('bank_2', word: 'bank', meaning: 'ngân hàng');
      vocab.allWords.addAll([senseA, senseB]);
      vocab.changed();
      VocabularyBridge.init(vocab);

      // Bare word without vocab_<id> must not guess between two homographs.
      final guessed = VocabularyBridge.syncMemoryReview(
        memoryItemId: 'manual_card_99',
        word: 'bank',
        quality: 5,
      );
      expect(guessed, isFalse);
      expect(senseA.understandData.totalReviews, 0);
      expect(senseB.understandData.totalReviews, 0);

      // Explicit vocab_<id> updates only that exact sense.
      final exact = VocabularyBridge.syncMemoryReview(
        memoryItemId: 'vocab_bank_2',
        word: 'bank',
        quality: 5,
      );
      expect(exact, isTrue);
      expect(senseA.understandData.totalReviews, 0);
      expect(senseB.understandData.totalReviews, 1);
    });
  });

  group('SixSkillOutputPracticeSheet & VocabularySixSkillView live flow', () {
    testWidgets(
        'practicing Dùng, Nói, Viết updates 6-skill view, Archetype badge, and Collection scatter',
        (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final vocab = _TestVocabularyProvider();
      final store = VocabularyOutputStore();
      final word = _entry(
        'live_6_skill',
        word: 'anchor',
        meaning: 'mỏ neo',
        example: 'Drop the anchor near the harbor.',
        surfaceForms: const ['anchors'],
        understand: 0.85,
        listen: 0.80,
        read: 0.82,
      );
      vocab.allWords.add(word);

      await tester.pumpWidget(
        _wrapWithProviders(
          vocab,
          VocabularySixSkillView(
            words: vocab.allWords,
            outputStore: store,
            recognizeSpeech: (_, __) async => 'anchor',
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('mastery_output_unavailable')), findsOneWidget);
      expect(find.byKey(const Key('mastery_archetype_badge')), findsOneWidget);

      // Open Output Lab.
      await tester.tap(find.byKey(const Key('mastery_open_output_lab')));
      await tester.pumpAndSettle();

      // 1. Dùng (cloze sentence)
      await tester.enterText(find.byKey(const Key('output_use_input')), 'anchor');
      await tester.tap(find.byKey(const Key('output_use_submit')));
      await tester.pump();
      expect(find.byKey(const Key('output_use_feedback')), findsOneWidget);

      // 2. Nói (speech recognition seam)
      await tester.tap(find.byKey(const Key('output_tab_speak')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('output_speak_record')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('output_speak_save')));
      await tester.pump();

      // 3. Viết (spelling check)
      await tester.tap(find.byKey(const Key('output_tab_write')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('output_write_input')),
        'anchor',
      );
      await tester.tap(find.byKey(const Key('output_write_submit')));
      await tester.pump();
      expect(find.byKey(const Key('output_write_feedback')), findsOneWidget);

      // Close modal sheet and verify live 6-skill view & scatter!
      Navigator.of(tester.element(find.byType(SixSkillOutputPracticeSheet))).pop();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('mastery_output_unavailable')), findsNothing);
      final writeText = tester.widget<Text>(
        find.byKey(const Key('mastery_value_write')),
      );
      expect(writeText.data, isNot('—'));

      // Switch to Kho từ (collection scatter) and confirm word is plotted!
      await tester.tap(find.byKey(const Key('mastery_collection_mode')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mastery_scatter_empty')), findsNothing);
      expect(find.byKey(const Key('mastery_scatter_count')), findsOneWidget);
    });

    testWidgets('Unicode non-Latin script does not false-positive in Dùng/Viết',
        (tester) async {
      final store = VocabularyOutputStore();
      final cjkWord = _entry(
        'cjk_1',
        word: '正念',
        meaning: 'chánh niệm',
        example: '每天练习正念。',
        language: 'zh',
        understand: 0.7,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SixSkillOutputPracticeSheet(
              word: cjkWord,
              store: store,
            ),
          ),
        ),
      );

      // Wrong CJK characters must score 0, NOT match empty-stripped ASCII!
      await tester.enterText(find.byKey(const Key('output_use_input')), '完全不同');
      await tester.tap(find.byKey(const Key('output_use_submit')));
      await tester.pump();
      expect(store.vectorFor('cjk_1')!.useSentence, lessThan(0.1));

      // Exact CJK characters raise the EMA score.
      await tester.enterText(find.byKey(const Key('output_use_input')), '正念');
      await tester.tap(find.byKey(const Key('output_use_submit')));
      await tester.pump();
      expect(store.vectorFor('cjk_1')!.useSentence, greaterThan(0.1));
    });
  });

  group('VocabMasteryAtlasScreen & Priority Native Pack', () {
    testWidgets('switches across all 5 atlas modes cleanly on compact screen',
        (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final vocab = _TestVocabularyProvider();
      vocab.allWords.addAll([
        _entry('a1', word: 'mindful', understand: 0.8, listen: 0.6, read: 0.7),
        _entry('a2', word: 'calm', understand: 0.3, listen: 0.3, read: 0.3),
      ]);

      await tester.pumpWidget(
        _wrapWithProviders(
          vocab,
          const VocabMasteryAtlasScreen(initialMode: VocabAtlasMode.venn),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('atlas_view_venn')), findsOneWidget);

      for (final mode in VocabAtlasMode.values) {
        final pill = find.byKey(ValueKey('atlas_mode_${mode.name}'));
        await tester.ensureVisible(pill);
        await tester.tap(pill);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.byKey(const ValueKey('atlas_view_graph')), findsOneWidget);
    });

    test('all newly introduced UI strings resolve in 8 priority locales', () {
      for (final locale in ['en', 'zh', 'zh_TW', 'hi', 'si', 'my', 'th', 'ja']) {
        for (final source in [
          'Đánh giá kỹ năng đầu ra',
          'Luyện đầu ra',
          'Sáu kỹ năng',
          'Nhận được, chưa dùng',
          'Chấm chính tả',
        ]) {
          final translated = AppUITranslations.translate(source, locale);
          expect(
            translated,
            isNot(equals(source)),
            reason: 'Expected $locale translation for "$source"',
          );
        }
      }
    });
  });
}
