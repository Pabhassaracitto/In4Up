// test/tipitaka_karaoke_test.dart
//
// TPI-LEARN-002 F3 — chữ karaoke K1 cho trình đọc Tipiṭaka:
//   * chia chunk TTS thành cụm từ (thuần Dart, CI không cần widget);
//   * khớp chỉ số token ↔ cụm để highlight nhảy đúng thứ tự;
//   * Pāli giữ chữ gốc để khớp hiển thị, vẫn chuẩn hoá cho giọng Hindi;
//   * wiring auto-follow (chính sách READ-UI-121, nhường tay 5s) trong
//     `reader_screen.dart`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/models/reader_appearance.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_karaoke.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_tts.dart';

void main() {
  group('splitKaraokeClusters — chia cụm theo thứ tự đọc', () {
    test('gộp tối đa 4 từ/cụm, cụm cuối ngắn hơn', () {
      final clusters = splitKaraokeClusters(
        'evaṃ me sutaṃ ekaṃ samayaṃ bhagavā sāvathiyā viharati',
      );
      expect(clusters, [
        'evaṃ me sutaṃ ekaṃ',
        'samayaṃ bhagavā sāvathiyā',
        'viharati',
      ]);
    });

    test('khoảng trắng thừa và xuống dòng không tạo token rỗng', () {
      final clusters = splitKaraokeClusters('  ādi\n\n  kalo  ');
      expect(clusters, ['ādi kalo']);
      expect(karaokeTokens('a \n b\t c'), ['a', 'b', 'c']);
    });

    test('văn bản rỗng ⇒ không cụm (không có gì để highlight)', () {
      expect(splitKaraokeClusters(''), isEmpty);
      expect(splitKaraokeClusters('   \n  '), isEmpty);
    });

    test('token ghép lại bằng đúng chữ gốc — không mất/không thêm từ', () {
      const text = 'Buddhaṃ dhammaṃ saṅghaṃ saranam gacchāmi';
      final tokens = karaokeTokens(text);
      final clusters = splitKaraokeClusters(text);
      expect(clusters.join(' '), tokens.join(' '));
    });
  });

  group('karaokeClusterOfToken — khớp chỉ số token ↔ cụm', () {
    test('nhóm [0,4) là cụm 0, [4,8) là cụm 1, …', () {
      expect(karaokeClusterOfToken(0), 0);
      expect(karaokeClusterOfToken(3), 0);
      expect(karaokeClusterOfToken(4), 1);
      expect(karaokeClusterOfToken(9), 2);
      expect(karaokeClusterOfToken(-1), 0);
    });

    test('mọi token trong một cụm do splitKaraokeClusters tạo đều trúng', () {
      const text =
          'câu một hai ba bốn năm sáu bảy tám chín mười mười một mười hai';
      final tokens = karaokeTokens(text);
      final clusters = splitKaraokeClusters(text);
      for (var i = 0; i < tokens.length; i++) {
        final cluster = karaokeClusterOfToken(i);
        expect(cluster, lessThan(clusters.length),
            reason: 'token $i phải rơi vào cụm hợp lệ');
        expect(
          clusters[cluster],
          contains(tokens[i]),
          reason: 'cụm $cluster phải chứa token "$tokens[i]"',
        );
      }
    });
  });

  group('TipitakaKaraoke.isTokenSpoken — highlight nhảy đúng thứ tự', () {
    const clusters = ['a b c d', 'e f g h', 'i j'];

    test('activeIndex -1 ⇒ chưa token nào được đọc', () {
      const state = TipitakaKaraoke(
        clusters: clusters,
        activeIndex: -1,
        isPali: true,
        languageCode: 'hi',
      );
      expect(state.isActive, isFalse);
      expect(state.isTokenSpoken(0), isFalse);
    });

    test('cụm 0 phát ⇒ 4 token đầu; cụm 1 ⇒ 8 token đầu; …', () {
      const first = TipitakaKaraoke(
        clusters: clusters,
        activeIndex: 0,
        isPali: true,
        languageCode: 'hi',
      );
      expect(first.isActive, isTrue);
      expect([0, 1, 2, 3].map(first.isTokenSpoken), everyElement(isTrue));
      expect(first.isTokenSpoken(4), isFalse);

      const second = TipitakaKaraoke(
        clusters: clusters,
        activeIndex: 1,
        isPali: true,
        languageCode: 'hi',
      );
      expect([0, 4, 7].map(second.isTokenSpoken), everyElement(isTrue));
      expect(second.isTokenSpoken(8), isFalse);

      const last = TipitakaKaraoke(
        clusters: clusters,
        activeIndex: 2,
        isPali: true,
        languageCode: 'hi',
      );
      expect(last.isTokenSpoken(9), isTrue);
      expect(last.isTokenSpoken(99), isFalse);
    });
  });

  group('tipitakaSpeechChunks — chữ hiển thị vs chữ nói (F3)', () {
    const segment = TipitakaSegment(
      id: 1,
      bookId: 1,
      reference: 'DN 1',
      paliText: 'Ānanda, ñāṇaṃ ṭhitaṃ.',
      translationVi: 'Bản dịch tiếng Việt.',
      orderIndex: 0,
    );

    test('chunk Pāli: displayText = chữ gốc, text = dạng cho giọng Hindi', () {
      final chunks = tipitakaSpeechChunks(
        segment: segment,
        mode: TipitakaDisplayMode.bilingual,
        translationLanguage: 'vi',
      );
      final pali = chunks.first;
      expect(pali.isPali, isTrue);
      expect(pali.displayText, 'Ānanda, ñāṇaṃ ṭhitaṃ.');
      expect(pali.text, isNot(equals(pali.displayText)));
      // Chuẩn hoá lại displayText phải ra đúng chữ nói (idempotent).
      expect(preparePaliForTts(pali.displayText), pali.text);
    });

    test('chunk bản dịch: displayText = text, isPali = false', () {
      final chunks = tipitakaSpeechChunks(
        segment: segment,
        mode: TipitakaDisplayMode.bilingual,
        translationLanguage: 'vi',
      );
      final translation = chunks[1];
      expect(translation.isPali, isFalse);
      expect(identical(translation.displayText, translation.text), isTrue);
      expect(translation.displayText, 'Bản dịch tiếng Việt.');
    });
  });

  group('reader_screen wiring (source pins)', () {
    late String source;

    setUp(() {
      source = File('lib/features/tipitaka/screens/reader_screen.dart')
          .readAsStringSync();
    });

    test('F9 (#21): karaoke bật TRƯỚC speak trọn chunk, highlight theo tiến trình', () {
      expect(source, contains('splitKaraokeClusters(chunk.displayText)'));
      expect(source, contains('_karaoke = TipitakaKaraoke('));
      // Cụm được bật TRƯỚC khi speak — không được speak trước rồi mới tô.
      final speakAt = source.indexOf('await _tts.speak(chunk.text');
      expect(speakAt, greaterThan(0));
      final setStateAt = source.lastIndexOf('setState(() {', speakAt);
      expect(setStateAt, greaterThan(0));
      expect(
        source.substring(setStateAt, speakAt),
        contains('_karaoke = TipitakaKaraoke('),
        reason: 'phải setState karaoke trước khi speak trọn chunk',
      );
      // F9 (#21) — KHÔNG còn speak từng cụm (nghẽn/ngắt): một lệnh speak
      // cho cả chunk, highlight nhảy theo vị trí phát qua progress stream.
      expect(source, isNot(contains('await _tts.speak(spoken')));
      expect(source, contains('_tts.playbackProgress.listen('));
      expect(source, contains('karaokeClusterForProgress(progress, clusters)'));
      expect(source, contains('_tts.playbackHasTimeline'));
      expect(source, contains('await _tts.awaitLineFinished()'));
    });

    test('F9.1: progress poll Timer + không await cancel chặn chuyển đoạn', () {
      // F9.1 — playbackProgress poll getter `.position` bằng Timer, KHÔNG
      // bám positionStream (BehaviorSubject của just_audio recreate + cancel
      // async* có thể không thoát kịp → reader treo ở cuối đoạn).
      final tts = File('lib/features/tts/tts_service.dart').readAsStringSync();
      expect(
        tts,
        isNot(contains('await for (final position in _audioPlayer.positionStream)')),
        reason: 'không được await for trên positionStream của just_audio',
      );
      expect(
        tts,
        contains('await Future.delayed(const Duration(milliseconds: 120))'),
      );
      expect(tts, contains('_audioPlayer.position'));
      // Reader: không BAO GIỜ await cancel (chỉ unawaited), nuốt lỗi stream,
      // và có chốt tiến trình ≥0.995 race với awaitLineFinished.
      expect(source, contains('unawaited(progressSub?.cancel())'));
      expect(source, isNot(contains('await progressSub?.cancel()')));
      expect(source, contains('onError: (Object _) {}'));
      expect(source, contains('if (progress >= 0.995'));
      expect(source, contains('await Future.any(waits)'));
      expect(source, contains('await _tts.awaitLineFinished()'));
    });

    test('F9 (#21): Pāli đã chuẩn hoá trong chunk.text — một lệnh speak', () {
      // chunk.text đã qua `preparePaliForTts` (pinned ở nhóm tipitaka_tts)
      // nên speak cả chunk là đúng giọng — không cần tách cụm để chuẩn hoá.
      expect(
        source,
        contains('await _tts.speak(chunk.text, reader: TtsReader.tipitaka'),
      );
      expect(source, isNot(contains('await _tts.speak(spoken')));
    });

    test('F9 (#21): karaokeClusterForProgress map tiến trình → index cụm', () {
      const clusters = ['evaṃ me', 'sutaṃ', 'dhammā satthā'];
      expect(karaokeClusterForProgress(0.0, clusters), 0);
      expect(karaokeClusterForProgress(0.05, clusters), 0);
      // Trọng số: 7 + 6 + 14 = 27 ký tự; progress 0.4 ⇒ 10.8 ⇒ cụm 1.
      expect(karaokeClusterForProgress(0.4, clusters), 1);
      expect(karaokeClusterForProgress(0.99, clusters), 2);
      expect(karaokeClusterForProgress(1.0, clusters), 2);
      // Clamp hai đầu + rỗng/total=0 không ném.
      expect(karaokeClusterForProgress(-1, clusters), 0);
      expect(karaokeClusterForProgress(2, clusters), 2);
      expect(karaokeClusterForProgress(0.5, const []), 0);
    });

    test('auto-follow dùng chính sách READ-UI-121 + nhường tay 5s', () {
      expect(source, contains('shouldAutoFollowPlayback('));
      expect(source, contains('readAutoScrollManualPause'));
      expect(source, contains('_followSpeakingSegment()'));
      expect(source, contains('_speakingSegmentKey.currentContext'));
      expect(source, contains('Scrollable.ensureVisible('));
      expect(
        source,
        contains('notification is ScrollUpdateNotification'),
        reason: 'dragDetails chỉ có trên ScrollUpdateNotification',
      );
      expect(
        source,
        contains('notification.dragDetails != null'),
        reason: 'chỉ kéo tay thật mới tạm dừng auto-follow',
      );
    });

    test('phiên TTS kết thúc thì tắt karaoke', () {
      expect(source, contains('_karaoke = null;'));
    });
  });
}
