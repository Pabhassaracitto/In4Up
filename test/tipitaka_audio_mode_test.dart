// test/tipitaka_audio_mode_test.dart
//
// TPI-LEARN-002 F4 — «Ngôn ngữ phát âm» độc lập hiển thị (mục E plan):
//   * tipitakaSpeechChunks(audioMode: …) lọc/đảo chunk đúng hợp đồng;
//   * Pāli-only KHÔNG phát dịch, bilingual phát cả hai dù đang paliOnly;
//   * appearance persist `tipitaka.reader.audio_mode` + migrate `?? default`;
//   * wiring UI trong reader settings sheet (source pins).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/models/reader_appearance.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const segment = TipitakaSegment(
    id: 1,
    bookId: 1,
    reference: 'DN 1',
    paliText: 'Evaṃ me sutaṃ.',
    translationVi: 'Tôi nghe như vầy.',
    translationEn: 'Thus have I heard.',
    orderIndex: 0,
  );

  group('tipitakaSpeechChunks × audioMode', () {
    List<String> langs({
      required TipitakaDisplayMode mode,
      TipitakaAudioMode audioMode = TipitakaAudioMode.followDisplay,
      bool includeEnglish = false,
    }) =>
        tipitakaSpeechChunks(
          segment: segment,
          mode: mode,
          translationLanguage: 'vi',
          includeEnglish: includeEnglish,
          audioMode: audioMode,
        ).map((c) => c.languageCode).toList();

    test('followDisplay (mặc định) giữ nguyên hành vi bám displayMode', () {
      expect(langs(mode: TipitakaDisplayMode.bilingual), ['hi', 'vi']);
      expect(langs(mode: TipitakaDisplayMode.paliOnly), ['hi']);
      expect(langs(mode: TipitakaDisplayMode.translationOnly), ['vi']);
    });

    test('paliOnly: chỉ Pāli — dù hiển thị song ngữ (không phát dịch)', () {
      expect(
        langs(
          mode: TipitakaDisplayMode.bilingual,
          audioMode: TipitakaAudioMode.paliOnly,
        ),
        ['hi'],
      );
      expect(
        langs(
          mode: TipitakaDisplayMode.translationOnly,
          audioMode: TipitakaAudioMode.paliOnly,
        ),
        ['hi'],
      );
    });

    test('translationOnly: chỉ bản dịch — không đọc Pāli', () {
      expect(
        langs(
          mode: TipitakaDisplayMode.bilingual,
          audioMode: TipitakaAudioMode.translationOnly,
        ),
        ['vi'],
      );
      expect(
        langs(
          mode: TipitakaDisplayMode.paliOnly,
          audioMode: TipitakaAudioMode.translationOnly,
        ),
        ['vi'],
      );
    });

    test('bilingual: Pāli RỒI dịch — bất kể hiển thị đang là gì', () {
      expect(
        langs(
          mode: TipitakaDisplayMode.paliOnly,
          audioMode: TipitakaAudioMode.bilingual,
        ),
        ['hi', 'vi'],
      );
      expect(
        langs(
          mode: TipitakaDisplayMode.translationOnly,
          audioMode: TipitakaAudioMode.bilingual,
        ),
        ['hi', 'vi'],
      );
    });

    test('includeEnglish vẫn có hiệu lực khi audioMode != followDisplay', () {
      expect(
        langs(
          mode: TipitakaDisplayMode.paliOnly,
          audioMode: TipitakaAudioMode.bilingual,
          includeEnglish: true,
        ),
        ['hi', 'vi', 'en'],
      );
    });

    test('chunk Pāli giữ nguyên hợp đồng displayText/isPali khi lọc', () {
      final chunks = tipitakaSpeechChunks(
        segment: segment,
        mode: TipitakaDisplayMode.translationOnly,
        translationLanguage: 'vi',
        audioMode: TipitakaAudioMode.paliOnly,
      );
      expect(chunks, hasLength(1));
      expect(chunks.single.isPali, isTrue);
      expect(chunks.single.displayText, 'Evaṃ me sutaṃ.');
    });
  });

  group('TipitakaReaderAppearance — audio_mode persist', () {
    // LƯU Ý: `instance` là singleton có cờ `_loaded` — test đọc prefs phải
    // chạy TRƯỚC mọi ensureLoaded khác trong file (mỗi file = 1 isolate).

    test('prefs index99 (hỏng) clamp về followDisplay', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'tipitaka.reader.audio_mode': 99,
      });
      final appearance = TipitakaReaderAppearance.instance;
      await appearance.ensureLoaded();
      expect(appearance.audioMode, TipitakaAudioMode.followDisplay);
    });

    test('set audioMode persist cùng key và notify', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final appearance = TipitakaReaderAppearance.instance;
      await appearance.ensureLoaded();
      var notified = 0;
      appearance.addListener(() => notified++);
      appearance.audioMode = TipitakaAudioMode.paliOnly;
      expect(appearance.audioMode, TipitakaAudioMode.paliOnly);
      expect(notified, 1);
      // _persist là async — đợi frame để setInt chạy.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getInt('tipitaka.reader.audio_mode'),
        TipitakaAudioMode.paliOnly.index,
      );
    });

    test('reset() trả về followDisplay', () async {
      final appearance = TipitakaReaderAppearance.instance;
      await appearance.ensureLoaded();
      appearance.audioMode = TipitakaAudioMode.bilingual;
      appearance.reset();
      expect(appearance.audioMode, TipitakaAudioMode.followDisplay);
    });
  });

  group('reader wiring (source pins)', () {
    late String reader;
    late String appearance;

    setUp(() {
      reader = File('lib/features/tipitaka/screens/reader_screen.dart')
          .readAsStringSync();
      appearance =
          File('lib/features/tipitaka/models/reader_appearance.dart')
              .readAsStringSync();
    });

    test('_speechChunks truyền audioMode từ appearance', () {
      expect(reader, contains('audioMode: _appearance.audioMode'));
    });

    test('sheet cài đặt có hàng «Ngôn ngữ phát âm» trên ReaderVoiceTile', () {
      expect(reader, contains("uiText('Ngôn ngữ phát âm')"));
      expect(reader, contains('SegmentedButton<TipitakaAudioMode>('));
      final labelAt = reader.indexOf("uiText('Ngôn ngữ phát âm')");
      final voiceAt = reader.indexOf('const ReaderVoiceTile(TtsReader.tipitaka)');
      expect(labelAt, greaterThan(0));
      expect(voiceAt, greaterThan(labelAt),
          reason: 'hàng phát âm phải nằm TRÊN tile giọng đọc');
    });

    test('appearance lưu key tipitaka.reader.audio_mode', () {
      expect(appearance, contains("'tipitaka.reader.audio_mode'"));
      expect(appearance, contains('prefs.setInt(_kAudioMode, _audioMode.index)'));
      expect(appearance, contains('_audioMode = TipitakaAudioMode.followDisplay'));
    });
  });
}
