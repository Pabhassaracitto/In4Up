// test/mascot/lipsync/bilingual_articulatory_test.dart
//
// ADR-0100 D1–D4 — Regression tests for Gemini Audits A & B at the pure-Dart
// layer: brand `In4Up` (never `IN4UV`), uninitialized EN lexicon & stress,
// diphthong trajectories, IPA-conditioned rig refinement, Northern VI phonetics
// (`d→[z]`, `đ→[ɗ]`, `nh→[ɲ]`, `-ch/-nh→[c]/[ɲ]`, `kh→[x]`, `ư→[ɯ]`, `ă/â`
// short vs `a/ơ` long, labialized velar codas, glides), per-token EN/VI routing,
// backward-compatible `i4u.viseme.v1` index/stress fields & safe Coarticulator
// neighbor floors.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_prompts.dart';
import 'package:in4up/features/shadowing/services/phoneme_analyzer.dart';

void main() {
  group('SpeechBrandLexicon — In4Up never becomes IN4UV', () {
    test('expands EN & VI speech copy, idempotent, keeps other words', () {
      expect(
        SpeechBrandLexicon.expandForSpeech(
          'Open In4Up worklist.',
          vietnamese: false,
        ),
        'Open In four Up work list.',
      );
      expect(
        SpeechBrandLexicon.expandForSpeech(
          'Mở In4Up trong ứng dụng.',
          vietnamese: true,
        ),
        'Mở In bốn áp trong ứng dụng.',
      );
      const en = 'In four Up';
      expect(
        SpeechBrandLexicon.expandForSpeech(en, vietnamese: false),
        en,
      );
      expect(
        SpeechBrandLexicon.expandForSpeech(
          'xpin4upx In4Up.com IN4UP',
          vietnamese: false,
        ),
        'xpin4upx In four Up.com In four Up',
      );
    });


    test('expandForLocale follows explicit vi/en and auto VI detection', () {
      expect(
        SpeechBrandLexicon.expandForLocale('Mở In4Up', locale: 'auto'),
        'Mở In bốn áp',
      );
      expect(
        SpeechBrandLexicon.expandForLocale('Open In4Up', locale: 'auto'),
        'Open In four Up',
      );
      expect(
        SpeechBrandLexicon.expandForLocale('Mở In4Up', locale: 'en-US'),
        'Mở In four Up',
      );
      expect(
        SpeechBrandLexicon.expandForLocale('Open In4Up', locale: 'vi-VN'),
        'Open In bốn áp',
      );
      expect(
        SpeechBrandLexicon.expandForLocale('Plain **text**', locale: 'auto'),
        'Plain **text**',
      );
    });

    test('mascot system prompt pins In4Up spelling against IN4UV', () {
      final prompt = buildMascotDefaultSystemPrompt();
      expect(prompt, contains('"In4Up"'));
      expect(prompt, contains('IN4UV'));
      expect(prompt, contains('worklist'));
    });

    test('folds ASR IN4UV / in-4-up / in 4 u back to canonical In4Up', () {
      expect(
        SpeechBrandLexicon.normalizeRecognizedBrand('mở IN4UV cho tôi'),
        'mở In4Up cho tôi',
      );
      expect(
        SpeechBrandLexicon.normalizeRecognizedBrand('open in-4-up or in 4 u'),
        'open In4Up or In4Up',
      );
      expect(SpeechBrandLexicon.isBrandToken('"In4Up",'), isTrue);
      expect(SpeechBrandLexicon.isBrandToken('in4uv'), isTrue);
      expect(SpeechBrandLexicon.isBrandToken('spin4upx'), isFalse);
    });
  });

  group('English mapping without CMU init (core + stress + diphthongs)', () {
    test('keeps V6 uninitialized G2P locks for think/thank/see/say', () {
      expect(TextPhonemeMapper.mapWord('think').map((e) => e.viseme),
          [VisemeId.th, VisemeId.ih, VisemeId.nn, VisemeId.kk]);
      expect(TextPhonemeMapper.mapWord('thank').map((e) => e.viseme),
          [VisemeId.th, VisemeId.e, VisemeId.nn, VisemeId.kk]);
      expect(TextPhonemeMapper.mapWord('see').map((e) => e.viseme),
          [VisemeId.ss, VisemeId.ih]);
      expect(TextPhonemeMapper.mapWord('say').map((e) => e.viseme),
          [VisemeId.ss, VisemeId.e]);
    });

    test('audit words map to natural IPA with zero intra-word sil', () {
      final have = TextPhonemeMapper.mapWord('have', expandDiphthongs: true);
      expect(have.first.viseme, VisemeId.e);
      expect(have.last.viseme, VisemeId.ff);

      final of = TextPhonemeMapper.mapWord('of', expandDiphthongs: true);
      expect(of.last.viseme, VisemeId.ff);

      final view = TextPhonemeMapper.mapWord('view', expandDiphthongs: true);
      expect(view.first.viseme, VisemeId.ff);
      expect(view.last.viseme, VisemeId.ou);
      expect(view.map((e) => e.ipa), containsAll(['v', 'j', 'u']));

      final point = TextPhonemeMapper.mapWord('point', expandDiphthongs: true);
      expect(point.first.viseme, VisemeId.pp);
      expect(point.map((e) => e.ipa), ['p', 'ɔ', 'ɪ', 'n', 't']);
      expect(point[2].meta?.glide, isTrue);
      expect(point[1].meta?.stress, ProsodicStress.primary);

      final cause = TextPhonemeMapper.mapWord('cause', expandDiphthongs: true);
      expect(cause.map((e) => e.viseme),
          [VisemeId.kk, VisemeId.oh, VisemeId.ss]);

      final creator =
          TextPhonemeMapper.mapWord('creator', expandDiphthongs: true);
      expect(creator.map((e) => e.ipa), ['k', 'r', 'i', 'e', 'ɪ', 't', 'ɚ']);
      expect(creator[3].meta?.stress, ProsodicStress.primary);

      final suffering =
          TextPhonemeMapper.mapWord('suffering', expandDiphthongs: true);
      expect(suffering.map((e) => e.ipa),
          ['s', 'ʌ', 'f', 'ɚ', 'ɪ', 'ŋ']);
      expect(suffering.any((e) => e.meta?.stress == ProsodicStress.primary),
          isTrue);
      expect(suffering.any((e) => e.viseme == VisemeId.ff), isTrue);

      for (final w in const [
        'god', 'not', 'will', 'be', 'you', 'four', 'up', 'have', 'point',
        'view', 'cause', 'suffering', 'creator', 'worklist',
      ]) {
        final pvs = TextPhonemeMapper.mapWord(w, expandDiphthongs: true);
        expect(pvs, isNotEmpty, reason: w);
        expect(pvs.any((e) => e.viseme == VisemeId.sil), isFalse, reason: w);
      }
    });

    test('worklist → work + list, brand In4Up → In four Up', () {
      final wl = TextPhonemeMapper.mapWord('worklist', expandDiphthongs: true);
      expect(wl.first.viseme, isNot(VisemeId.ch));
      expect(wl.map((e) => e.viseme),
          containsAllInOrder([VisemeId.kk, VisemeId.nn, VisemeId.ss, VisemeId.dd]));

      final brand = TextPhonemeMapper.mapWord('In4Up', expandDiphthongs: true);
      expect(brand.map((e) => e.viseme), [
        VisemeId.ih, VisemeId.nn, // In
        VisemeId.ff, VisemeId.oh, VisemeId.rr, // four
        VisemeId.aa, VisemeId.pp, // Up
      ]);
    });

    test('CMU stress marks survive phonemeVisemeForIpa', () {
      final p = phonemeVisemeForIpa('ˈɪ');
      expect(p.viseme, VisemeId.ih);
      expect(p.ipa, 'ɪ');
      expect(p.meta?.stress, ProsodicStress.primary);
      expect(phonemeVisemeForIpa('ˌæ').meta?.stress, ProsodicStress.secondary);
      expect(phonemeVisemeForIpa('???').viseme, VisemeId.sil);
    });
  });

  group('refineRigForPhoneme separates merged allophones', () {
    ArticulatoryRig7 rigOf(String ipa) =>
        rigForArticulation(kIpaToViseme[stripStress(ipa)]!, metaForIpa(ipa));

    test('null meta returns base table untouched', () {
      for (final id in VisemeId.values) {
        expect(refineRigForPhoneme(rigForViseme(id), null), rigForViseme(id));
      }
      expect(rigForViseme(VisemeId.aa).jawOpen, 0.95);
      expect(rigForViseme(VisemeId.ou).lipRound, 1.0);
    });

    test('/æ/ > /ɛ/ > /e/ > /ə/ in jaw opening; /h/ is low-dominance', () {
      final ae = rigOf('æ');
      final eh = rigOf('ɛ');
      final e = rigOf('e');
      final schwa = rigOf('ə');
      final h = rigOf('h');
      expect(ae.jawOpen, greaterThan(eh.jawOpen));
      expect(eh.jawOpen, greaterThan(e.jawOpen));
      expect(e.jawOpen, greaterThan(schwa.jawOpen));
      expect(h.jawOpen, lessThan(schwa.jawOpen));
      expect(e.lipSpread, greaterThan(schwa.lipSpread));
    });

    test('tense vs lax: /i/≠/ɪ/, /u/≠/ʊ/, /ɑ/≠/ʌ/, /o/≠/ɔ/', () {
      expect(rigOf('i').lipSpread, greaterThan(rigOf('ɪ').lipSpread));
      expect(rigOf('i').jawOpen, lessThan(rigOf('ɪ').jawOpen));
      expect(rigOf('u').lipRound, greaterThan(rigOf('ʊ').lipRound));
      expect(rigOf('u').jawOpen, lessThan(rigOf('ʊ').jawOpen));
      expect(rigOf('ɑ').jawOpen, greaterThan(rigOf('ʌ').jawOpen));
      expect(rigOf('o').jawOpen, lessThan(rigOf('ɔ').jawOpen));
      expect(rigOf('o').lipRound, greaterThan(rigOf('ɔ').lipRound));
    });

    test('primary stress strengthens vowel target, unstressed relaxes it', () {
      final base = rigOf('ʌ');
      final primary = rigOf('ˈʌ');
      expect(primary.jawOpen, greaterThan(base.jawOpen));
      final unstressed = refineRigForPhoneme(
        rigForViseme(VisemeId.aa),
        const ArticulatoryMeta(
          ipa: 'ʌ',
          stress: ProsodicStress.unstressed,
          voiced: true,
        ),
      );
      expect(unstressed.jawOpen, lessThan(base.jawOpen));
    });
  });

  group('Northern Vietnamese phonetics (ADR-0100 D3 + V6 Q9)', () {
    test('d→[z] SS vs đ→[ɗ] DD; gi→[z]', () {
      final da = ViSyllablePhonemeMapper.mapSyllable('da');
      expect(da.first.viseme, VisemeId.ss);
      expect(da.first.ipa, 'z');
      final daImplosive = ViSyllablePhonemeMapper.mapSyllable('đa');
      expect(daImplosive.first.viseme, VisemeId.dd);
      expect(daImplosive.first.ipa, 'ɗ');
      expect(ViSyllablePhonemeMapper.mapSyllable('gia').first.viseme,
          VisemeId.ss);
    });

    test('nh onset & -nh/-ch codas are palatal, kh is velar fricative [x]', () {
      final nha = ViSyllablePhonemeMapper.mapSyllable('nha');
      expect(nha.first.viseme, VisemeId.nn);
      expect(nha.first.ipa, 'ɲ');
      expect(nha.first.meta?.tonguePlace, TonguePlace.palatal);

      final kha = ViSyllablePhonemeMapper.mapSyllable('kha');
      expect(kha.first.ipa, 'x');
      expect(kha.first.meta?.aspirated, isFalse);

      final bach = ViSyllablePhonemeMapper.mapSyllable('bách');
      expect(bach.last.viseme, VisemeId.kk); // V6 Q9 viseme lock
      expect(bach.last.ipa, 'c');
      expect(bach.last.meta?.tonguePlace, TonguePlace.palatal);

      final hanh = ViSyllablePhonemeMapper.mapSyllable('hanh');
      expect(hanh.last.viseme, VisemeId.kk);
      expect(hanh.last.ipa, 'ɲ');
      expect(hanh.last.meta?.tonguePlace, TonguePlace.palatal);
    });

    test('ư [ɯ] is high-back unrounded (not spread like /i/)', () {
      final bu = ViSyllablePhonemeMapper.mapSyllable('bư');
      expect(bu.map((e) => e.viseme), [VisemeId.pp, VisemeId.ih]);
      final nuc = bu.last;
      expect(nuc.ipa, 'ɯ');
      final rig = rigForArticulation(nuc.viseme, nuc.meta);
      expect(rig.lipRound, 0.0);
      expect(rig.lipSpread, lessThan(0.40));
      expect(rig.tongueBack, greaterThan(0.50));
    });

    test('short ă/â vs long a/ơ; ê vs e; ô vs o', () {
      double jawOf(String syl) {
        final nuc = ViSyllablePhonemeMapper.mapSyllable(syl).last;
        return rigForArticulation(nuc.viseme, nuc.meta).jawOpen;
      }

      expect(jawOf('bă'), lessThan(jawOf('ba')));
      expect(jawOf('bâ'), lessThan(jawOf('bơ')));
      expect(jawOf('bê'), lessThan(jawOf('be')));

      final bo = ViSyllablePhonemeMapper.mapSyllable('bo').last;
      final boClose = ViSyllablePhonemeMapper.mapSyllable('bô').last;
      final rOpen = rigForArticulation(bo.viseme, bo.meta);
      final rClose = rigForArticulation(boClose.viseme, boClose.meta);
      expect(rClose.jawOpen, lessThan(rOpen.jawOpen));
      expect(rClose.lipRound, greaterThan(rOpen.lipRound));
    });

    test('labialized -ng/-c after u/ô/o', () {
      for (final syl in const ['dụng', 'tổng', 'ong', 'học', 'úc', 'mộc']) {
        final out = ViSyllablePhonemeMapper.mapSyllable(syl, expandGlides: true);
        expect(out.last.viseme, VisemeId.kk, reason: syl);
        expect(out.last.meta?.labialized, isTrue, reason: syl);
        expect(rigForArticulation(out.last.viseme, out.last.meta).lipRound,
            greaterThanOrEqualTo(0.55),
            reason: syl);
      }
      expect(
        ViSyllablePhonemeMapper.mapSyllable('ban').last.meta?.labialized ?? false,
        isFalse,
      );
    });

    test('expandGlides: tạo, bài, một, dụng, tiếng, hoa', () {
      expect(
        ViSyllablePhonemeMapper.mapSyllable('tạo', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.dd, VisemeId.aa, VisemeId.ou],
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('bài', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.pp, VisemeId.aa, VisemeId.ih],
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('một', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.pp, VisemeId.oh, VisemeId.dd],
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('dụng', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.ss, VisemeId.ou, VisemeId.kk],
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('tiếng', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.dd, VisemeId.ih, VisemeId.e, VisemeId.kk],
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('hoa', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.e, VisemeId.ou, VisemeId.aa],
      );
      // Default V6 Q9 mode still locked.
      expect(
        ViSyllablePhonemeMapper.mapSyllable('tiếng').map((e) => e.viseme),
        [VisemeId.dd, VisemeId.ih, VisemeId.kk],
      );
    });

    test('orthographic validity rejects English words from VI splitter', () {
      for (final en in const [
        'have', 'god', 'will', 'point', 'view', 'cause', 'suffering',
        'creator', 'worklist', 'this',
      ]) {
        expect(ViSyllablePhonemeMapper.isOrthographicallyValidViSyllable(en),
            isFalse,
            reason: en);
      }
      for (final vi in const ['tạo', 'tiếng', 'dụng', 'ban', 'xin', 'một']) {
        expect(ViSyllablePhonemeMapper.isOrthographicallyValidViSyllable(vi),
            isTrue,
            reason: vi);
      }
    });
  });

  group('BilingualLipSyncMapper — per-token EN/VI routing', () {
    test('audit mixed VI + worklist + In4Up keeps display & natural phones', () {
      const src = 'tạo một giáo viên tổng quát worklist trong ứng dụng In4Up';
      final res = BilingualLipSyncMapper.mapText(
        src,
        hintLocale: 'vi-VN',
        speechText: SpeechBrandLexicon.expandForSpeech(src, vietnamese: true),
      );
      expect(res.locale, 'vi-VN');
      expect(res.phonemes.any((e) => e.viseme == VisemeId.sil), isFalse);

      final tao = res.words.firstWhere((w) => w.cleanWord == 'tạo');
      expect(tao.lang, LipSyncTokenLang.vietnamese);
      expect(tao.phonemes.map((e) => e.viseme),
          [VisemeId.dd, VisemeId.aa, VisemeId.ou]);

      final wl = res.words.firstWhere((w) => w.cleanWord == 'worklist');
      expect(wl.lang, LipSyncTokenLang.english);
      expect(wl.languageSwitchBefore, isTrue);
      expect(wl.phonemes.first.viseme, isNot(VisemeId.ch));
      expect(wl.phonemes.any((e) => e.viseme == VisemeId.sil), isFalse);

      final brand = res.words.last;
      expect(brand.displayWord, 'In4Up');
      expect(brand.isBrand, isTrue);
      expect(brand.lang, LipSyncTokenLang.vietnamese);
      expect(brand.languageSwitchBefore, isFalse); // dụng (VI) → In bốn áp (VI)
      expect(
        res.words.firstWhere((w) => w.cleanWord == 'trong').languageSwitchBefore,
        isTrue, // worklist (EN) → trong (VI)
      );
      expect(brand.phonemes.last.viseme, VisemeId.pp);
      expect(brand.phonemes.any((e) => e.viseme == VisemeId.sil), isFalse);
      // `bốn` & `áp` nuclei present (oh + aa), `m/p` closures present.
      expect(brand.phonemes.map((e) => e.viseme),
          containsAll([VisemeId.pp, VisemeId.oh, VisemeId.aa]));
    });

    test('English sentence with In4Up uses In four Up & unstressed function words', () {
      final res = BilingualLipSyncMapper.mapText(
        'In4Up will not cause suffering.',
        hintLocale: 'en-US',
      );
      expect(res.locale, 'en-US');
      final brand = res.words.first;
      expect(brand.lang, LipSyncTokenLang.english);
      expect(brand.phonemes.map((e) => e.viseme), [
        VisemeId.ih, VisemeId.nn, VisemeId.ff, VisemeId.oh,
        VisemeId.rr, VisemeId.aa, VisemeId.pp,
      ]);
      expect(res.words.firstWhere((w) => w.cleanWord == 'will').stress,
          ProsodicStress.unstressed);
      expect(res.words.firstWhere((w) => w.cleanWord == 'not').stress,
          ProsodicStress.primary);
      expect(res.words.last.punctuationPauseMs, greaterThanOrEqualTo(250));
    });

    test('1–2 token utterances are not wiped by brand-phrase collapse aliasing', () {
      final one = BilingualLipSyncMapper.mapText('các', hintLocale: 'vi-VN');
      expect(one.words.map((w) => w.displayWord), ['các']);
      expect(one.phonemes.map((e) => e.viseme),
          [VisemeId.kk, VisemeId.aa, VisemeId.kk]);
      final two = BilingualLipSyncMapper.mapText('xin chào', hintLocale: 'auto');
      expect(two.words.map((w) => w.displayWord), ['xin', 'chào']);
      expect(two.phonemes, isNotEmpty);
      final twoEn = BilingualLipSyncMapper.mapText('hello world', hintLocale: 'en-US');
      expect(twoEn.words.map((w) => w.displayWord), ['hello', 'world']);
      expect(twoEn.phonemes, isNotEmpty);
    });

    test('Audit B VI clause muốn tìm hiểu cách tạo dụng has exact per-word phones', () {
      final res = BilingualLipSyncMapper.mapText(
        'muốn tìm hiểu cách tạo, dụng',
        hintLocale: 'vi-VN',
      );
      for (final w in res.words) {
        expect(w.lang, LipSyncTokenLang.vietnamese, reason: w.cleanWord);
      }
      expect(res.words[1].phonemes.map((e) => e.viseme),
          [VisemeId.dd, VisemeId.ih, VisemeId.pp]); // tìm
      expect(res.words[3].phonemes.last.meta?.tonguePlace,
          TonguePlace.palatal); // cách [-c]
      expect(res.words[4].punctuationPauseMs, greaterThanOrEqualTo(150));
      expect(res.words[5].phonemes.map((e) => e.viseme),
          [VisemeId.ss, VisemeId.ou, VisemeId.kk]); // dụng [z u ŋ͡m]
    });
  });


    test('collapses TTS-expanded In four Up / In bốn áp back to In4Up label with spoken offsets',
        () {
      const viSpoken = 'Mở In bốn áp ngay.';
      final vi = BilingualLipSyncMapper.mapText(viSpoken, hintLocale: 'vi-VN');
      expect(vi.words.map((w) => w.displayWord), ['Mở', 'In4Up', 'ngay']);
      final brandVi = vi.words[1];
      expect(brandVi.lang, LipSyncTokenLang.vietnamese);
      expect(
        viSpoken.substring(brandVi.charStart, brandVi.charEnd),
        'In bốn áp',
      );

      const enSpoken = 'Open In four Up now.';
      final en = BilingualLipSyncMapper.mapText(enSpoken, hintLocale: 'en-US');
      expect(en.words.map((w) => w.displayWord), ['Open', 'In4Up', 'now']);
      final brandEn = en.words[1];
      expect(brandEn.lang, LipSyncTokenLang.english);
      expect(enSpoken.substring(brandEn.charStart, brandEn.charEnd), 'In four Up');
      expect(brandEn.phonemes.map((e) => e.viseme), [
        VisemeId.ih, VisemeId.nn, VisemeId.ff, VisemeId.oh,
        VisemeId.rr, VisemeId.aa, VisemeId.pp,
      ]);
    });

    test('PhonemeAnalyzer keeps contractions, folds café, rejects VI instead of deleting letters',
        () {
      expect(PhonemeAnalyzer.normalizeEnglishToken("“Don’t!”"), "don't");
      expect(PhonemeAnalyzer.normalizeEnglishToken('café'), 'cafe');
      expect(PhonemeAnalyzer.normalizeEnglishToken('tạo'), '');
      expect(PhonemeAnalyzer.normalizeEnglishToken('một'), '');
      expect(PhonemeAnalyzer.normalizeEnglishToken('bài'), '');
      expect(PhonemeAnalyzer.normalizeEnglishToken('mẹ'), '');
      expect(PhonemeAnalyzer.normalizeEnglishToken('tòa'), '');
      expect(PhonemeAnalyzer.normalizeEnglishToken('naïve'), 'naive');
      expect(PhonemeAnalyzer.getPhonemes('tạo').phonemes, isEmpty);
    });

  group('i4u.viseme.v1 additive fields & Coarticulator floors (ADR-0100 D1/D4)', () {
    test('JSON round-trip preserves indices, stress, labialized, glide, voiced', () {
      const tl = VisemeTimeline(
        locale: 'vi-VN',
        audioId: 'adr100',
        durationMs: 300,
        provenance: LipSyncProvenance.pcmAnchored,
        events: [
          VisemeEvent(
            startMs: 0,
            endMs: 80,
            viseme: VisemeId.ou,
            weight: 0.95,
            phonemeIndex: 0,
            wordIndex: 0,
            stress: ProsodicStress.primary,
            meta: ArticulatoryMeta(
              ipa: 'u',
              vowelLength: VowelLength.long,
              voiced: true,
            ),
          ),
          VisemeEvent(
            startMs: 80,
            endMs: 300,
            viseme: VisemeId.kk,
            phonemeIndex: 1,
            wordIndex: 0,
            meta: ArticulatoryMeta(
              ipa: 'ŋ',
              tonguePlace: TonguePlace.velar,
              labialized: true,
              glide: false,
              voiced: true,
            ),
          ),
        ],
      );
      expect(tl.isValid, isTrue);
      final restored = VisemeTimeline.fromJson(
        jsonDecode(jsonEncode(tl.toJson())) as Map<String, dynamic>,
      );
      expect(restored.events, tl.events);
      expect(restored.events.last.effectiveStress, ProsodicStress.none);
      expect(restored.events.first.effectiveStress, ProsodicStress.primary);
    });

    test('legacy JSON without new keys parses with null indices & none stress', () {
      final restored = VisemeTimeline.fromJson({
        'schema': 'i4u.viseme.v1',
        'locale': 'en-US',
        'audioId': 'legacy',
        'durationMs': 100,
        'provenance': 'clause_illustrative',
        'events': [
          {'startMs': 0, 'endMs': 100, 'viseme': 'aa', 'weight': 1.0},
        ],
      });
      final e = restored.events.single;
      expect(e.phonemeIndex, isNull);
      expect(e.wordIndex, isNull);
      expect(e.stress, ProsodicStress.none);
      expect(e.toJson().containsKey('phonemeIndex'), isFalse);
    });

    test('eventIndexAt binary search & nearestEventIndexAt on gaps', () {
      const tl = VisemeTimeline(
        locale: 'en-US',
        audioId: 'bs',
        durationMs: 300,
        provenance: LipSyncProvenance.wordBoundary,
        events: [
          VisemeEvent(startMs: 0, endMs: 50, viseme: VisemeId.pp),
          VisemeEvent(startMs: 50, endMs: 120, viseme: VisemeId.aa),
          // gap 120..140
          VisemeEvent(startMs: 140, endMs: 300, viseme: VisemeId.ff),
        ],
      );
      expect(tl.eventIndexAt(0), 0);
      expect(tl.eventIndexAt(119), 1);
      expect(tl.eventIndexAt(120), -1);
      expect(tl.nearestEventIndexAt(129), 1);
      expect(tl.nearestEventIndexAt(131), 2);
      expect(tl.eventIndexAt(300), -1);
    });

    test('Coarticulator preserves indices & never eats pause below 80 ms', () {
      const input = [
        VisemeEvent(startMs: 0, endMs: 110, viseme: VisemeId.sil),
        VisemeEvent(
          startMs: 110,
          endMs: 135,
          viseme: VisemeId.pp,
          phonemeIndex: 0,
          wordIndex: 0,
        ),
        VisemeEvent(
          startMs: 135,
          endMs: 180,
          viseme: VisemeId.aa,
          phonemeIndex: 1,
          wordIndex: 0,
        ),
      ];
      final out = Coarticulator.apply(input);
      expect(out[1].phonemeIndex, 0);
      expect(out[1].wordIndex, 0);
      // Vowel has only 45 ms (its safe floor) and pause keeps ≥80 ms.
      expect(out.first.durationMs, greaterThanOrEqualTo(80));
      expect(out.last.durationMs, greaterThanOrEqualTo(45));
      expect(out.last.endMs - out.first.startMs, 180);
    });
  });
}
