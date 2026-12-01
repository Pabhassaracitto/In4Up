// test/mascot/lipsync/sara_lip_sync_stage_test.dart
//
// LS-P0-5 — Widget + unit test cho `MascotLipSyncSettings`, `WavPcmDecoder`,
// `TtsLipSyncCoordinator`, `SaraLipSyncStage`, và `SaraInlineDockedSlot`
// (PLAN-062 D3/D8):
//   * Cổng cha `mascot_bubble_visible_v1 == false` → ẩn hết ở cả 3 ngữ cảnh.
//   * 3 công tắc mặc định: Reading `false`, Chat `true`, Practice `true` + bền Hive.
//   * `isFocusMode == true` → ẩn khẩu hình.
//   * Tắt hình (kể cả nhấn giữ slot khi đang đọc) KHÔNG dừng luồng âm thanh /
//     positionStream đang phát (tách visual vs audio).
//   * Inline Docked Slot trên thanh TTS: không che rect vùng nội dung bài đọc
//     (0 px giao nhau), giữ nguyên `ScrollController.offset` (reopen position)
//     khi bật/tắt slot.
//   * 0 Ticker chạy khi idle (`hasScheduledFrame == false` sau khi stop/idle).
//   * i18n `vi` + `en/hi/zh/zh_TW/si`: không lộ chữ Việt khi `locale != vi`.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';

Uint8List _makePcm16Wav({
  int sampleRate = 16000,
  required List<int> samples,
}) {
  final dataBytes = samples.length * 2;
  final total = 44 + dataBytes;
  final bd = ByteData(total);
  void writeAscii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      bd.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  writeAscii(0, 'RIFF');
  bd.setUint32(4, total - 8, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little); // PCM fmt chunk size
  bd.setUint16(20, 1, Endian.little); // audioFormat = 1 (PCM)
  bd.setUint16(22, 1, Endian.little); // mono
  bd.setUint32(24, sampleRate, Endian.little);
  bd.setUint32(28, sampleRate * 2, Endian.little); // byteRate
  bd.setUint16(32, 2, Endian.little); // blockAlign
  bd.setUint16(34, 16, Endian.little); // bitsPerSample
  writeAscii(36, 'data');
  bd.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    bd.setInt16(44 + i * 2, samples[i].clamp(-32768, 32767), Endian.little);
  }
  return bd.buffer.asUint8List();
}

bool _isSaraPaint(Widget w) =>
    w is CustomPaint && w.painter is SaraArticulatoryPainter;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('sara_lipsync_p05_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  setUp(() {
    MascotBubbleVisibility.instance.debugReset(visible: true);
    MascotLipSyncSettings.instance.debugReset(
      reading: false,
      chat: true,
      practice: true,
      focusMode: false,
    );
  });

  group('MascotLipSyncSettings — cổng cha + 3 công tắc + focus mode', () {
    test('mặc định: Reading=false, Chat=true, Practice=true', () {
      final s = MascotLipSyncSettings.instance;
      expect(s.shouldShow(MascotLipSyncSurface.reading), isFalse);
      expect(s.shouldShow(MascotLipSyncSurface.chat), isTrue);
      expect(s.shouldShow(MascotLipSyncSurface.practice), isTrue);
    });

    test('cổng cha visible==false → ẩn toàn bộ ở cả 3 ngữ cảnh', () async {
      final s = MascotLipSyncSettings.instance;
      await s.setReadingEnabled(true);
      expect(s.shouldShow(MascotLipSyncSurface.reading), isTrue);

      await MascotBubbleVisibility.instance.setVisible(false);
      expect(s.shouldShow(MascotLipSyncSurface.reading), isFalse);
      expect(s.shouldShow(MascotLipSyncSurface.chat), isFalse);
      expect(s.shouldShow(MascotLipSyncSurface.practice), isFalse);
    });

    test('focusMode==true → ẩn toàn bộ khẩu hình, tắt focus → khôi phục', () {
      final s = MascotLipSyncSettings.instance;
      s.setFocusMode(true);
      expect(s.shouldShow(MascotLipSyncSurface.chat), isFalse);
      expect(s.shouldShow(MascotLipSyncSurface.practice), isFalse);

      s.setFocusMode(false);
      expect(s.shouldShow(MascotLipSyncSurface.chat), isTrue);
      expect(s.shouldShow(MascotLipSyncSurface.practice), isTrue);
    });

    test('lưu và đọc lại bền từ Hive', () async {
      final box = await Hive.openBox<dynamic>('settings');
      try {
        final s = MascotLipSyncSettings.instance;
        await s.setReadingEnabled(true);
        await s.setChatEnabled(false);
        await s.setPracticeEnabled(false);

        s.debugReset(reading: false, chat: true, practice: true);
        s.load();
        expect(s.readingEnabled, isTrue);
        expect(s.chatEnabled, isFalse);
        expect(s.practiceEnabled, isFalse);
      } finally {
        await box.close();
      }
    });
  });

  group('WavPcmDecoder', () {
    test('giải mã PCM16 WAV chuẩn và trả null với dữ liệu không phải WAV', () {
      final wav = _makePcm16Wav(
        sampleRate: 16000,
        samples: List<int>.filled(1600, 16384), // 100 ms @ ~0.5 biên độ
      );
      final decoded = decodeWavPcmBytes(wav);
      expect(decoded, isNotNull);
      expect(decoded!.sampleRate, 16000);
      expect(decoded.durationMs, 100);
      expect(decoded.samples.first, closeTo(0.5, 0.01));

      // Giả lập MP3 / rác → null, không throw.
      expect(
        decodeWavPcmBytes(Uint8List.fromList([0x49, 0x44, 0x33, 0x04, 0x00])),
        isNull,
      );
    });
  });

  group('SaraLipSyncStage & SaraInlineDockedSlot — UX / Audio / Geometry', () {
    testWidgets('0 Ticker khi idle; bật/dừng câu trả về sil và tắt Ticker',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaraLipSyncStage(
              surface: MascotLipSyncSurface.chat,
              coordinator: coord,
              allowModeToggle: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final stageState =
          tester.state<SaraLipSyncStageState>(find.byType(SaraLipSyncStage));
      expect(find.byWidgetPredicate(_isSaraPaint), findsOneWidget);
      expect(stageState.debugHasActiveTicker, isFalse,
          reason: 'Idle phải có 0 Ticker đang chạy');

      // Phát câu giả lập qua timeline
      coord.debugInjectTimeline(
        const VisemeTimeline(
          locale: 'en-US',
          audioId: 'stage-test-1',
          durationMs: 300,
          provenance: LipSyncProvenance.clauseIllustrative,
          events: [
            VisemeEvent(startMs: 0, endMs: 150, viseme: VisemeId.aa),
            VisemeEvent(startMs: 150, endMs: 300, viseme: VisemeId.sil),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(stageState.debugHasActiveTicker, isTrue);
      expect(tester.binding.hasScheduledFrame, isTrue);

      // Dừng đồng bộ (barge-in) → đóng miệng và dừng Ticker sau khi khép về sil.
      coord.onStopped();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pump();
      expect(stageState.debugHasActiveTicker, isFalse,
          reason: 'Sau khi về sil phải dừng hoàn toàn Ticker');
    });

    testWidgets(
        'Tắt hình (công tắc hoặc cổng cha) KHÔNG dừng luồng âm thanh đang phát',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);

      final posCtrl = StreamController<Duration>.broadcast();
      addTearDown(posCtrl.close);
      var audioStopped = false;

      await coord.startMediaUtterance(
        text: 'xin chào bạn',
        language: 'vi',
        epoch: 1,
        isEpochValid: () => !audioStopped,
        positionStream: posCtrl.stream,
        mediaDurationMs: 600,
      );

      await MascotLipSyncSettings.instance.setReadingEnabled(true);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaraInlineDockedSlot(coordinator: coord),
          ),
        ),
      );
      expect(find.byWidgetPredicate(_isSaraPaint), findsOneWidget);

      // Nhấn giữ slot → tắt khẩu hình khi đọc, nhưng audio vẫn phát bình thường.
      await tester.longPress(find.byType(SaraInlineDockedSlot));
      await tester.pump();

      expect(MascotLipSyncSettings.instance.readingEnabled, isFalse);
      expect(find.byWidgetPredicate(_isSaraPaint), findsNothing);
      expect(audioStopped, isFalse,
          reason: 'Tắt hình tuyệt đối không được chạm luồng âm thanh');
      expect(coord.isActive, isTrue,
          reason: 'Luồng TTS vẫn tiếp tục cho tới khi audio hoàn tất');

      // Cổng cha ẩn linh vật cũng ẩn hết ngay lập tức
      await MascotLipSyncSettings.instance.setChatEnabled(true);
      await MascotBubbleVisibility.instance.setVisible(false);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaraLipSyncStage(
              surface: MascotLipSyncSurface.chat,
              coordinator: coord,
            ),
          ),
        ),
      );
      expect(find.byWidgetPredicate(_isSaraPaint), findsNothing);
    });

    testWidgets(
        'Inline Docked Slot không che rect bài đọc (0 px occlusion) và giữ nguyên vị trí cuộn reopen',
        (tester) async {
      final scrollCtrl = ScrollController(initialScrollOffset: 240.0);
      addTearDown(scrollCtrl.dispose);

      const contentKey = Key('reader-content-viewport');
      const ttsBarKey = Key('reader-tts-bar');

      Widget buildReaderShell() {
        return MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    key: contentKey,
                    controller: scrollCtrl,
                    itemCount: 60,
                    itemExtent: 48,
                    itemBuilder: (_, i) => Text('Line $i'),
                  ),
                ),
                Container(
                  key: ttsBarKey,
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: const Row(
                    children: [
                      SaraInlineDockedSlot(),
                      Expanded(child: Text('TTS Bar')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }

      await tester.pumpWidget(buildReaderShell());
      await tester.pump();
      expect(scrollCtrl.offset, 240.0);
      expect(find.byWidgetPredicate(_isSaraPaint), findsNothing,
          reason: 'Reading mặc định tắt');

      // Bật khẩu hình khi đọc
      await MascotLipSyncSettings.instance.setReadingEnabled(true);
      await tester.pump();

      expect(find.byWidgetPredicate(_isSaraPaint), findsOneWidget);
      expect(scrollCtrl.offset, 240.0,
          reason: 'Bật slot không làm nhảy vị trí đọc / reopen offset');

      final contentRect = tester.getRect(find.byKey(contentKey));
      final slotRect = tester.getRect(find.byType(SaraInlineDockedSlot));
      final overlap = contentRect.intersect(slotRect);
      final overlapArea =
          (overlap.width <= 0 || overlap.height <= 0) ? 0.0 : overlap.width * overlap.height;
      expect(overlapArea, 0.0,
          reason: 'Inline Docked Slot không được che bất kỳ px nào của bài đọc');
      expect(slotRect.width, greaterThanOrEqualTo(44.0));
      expect(slotRect.height, greaterThanOrEqualTo(44.0));

      // Tắt lại slot → vị trí cuộn vẫn nguyên vẹn 240.0
      await MascotLipSyncSettings.instance.setReadingEnabled(false);
      await tester.pump();
      expect(scrollCtrl.offset, 240.0);
    });
  });

  group('LS-P0-5 i18n — vi + en/hi/zh/zh_TW/si không lộ chữ Việt', () {
    final viOnly = RegExp(
      r'[đĐơƠưƯ]'
      r'|[ảạằắẳẵặầấẩẫậ]'
      r'|[ẻẽẹềếểễệ]'
      r'|[ỉĩị]'
      r'|[ỏọồốổỗộờớởỡợ]'
      r'|[ủũụừứửữự]'
      r'|[ỳỷỹỵ]',
    );

    const keys = [
      'Âm trước',
      'Âm sau',
      'Xem mặt cắt lưỡi – răng',
      'Xem chính diện',
      'Bật khẩu hình Sara',
      'Tắt khẩu hình Sara',
      'Hiện khẩu hình Sara khi đọc',
      'Khẩu hình Sara trong trò chuyện',
      'Hiển thị miệng Sara khớp giọng nói trong bảng chat. Tắt hình vẫn phát tiếng bình thường.',
      'Khẩu hình Sara khi luyện phát âm',
      'Xem khẩu hình và mặt cắt lưỡi – răng từng âm khi luyện từ và Shadowing.',
      'Gắn ô khẩu hình gọn trên thanh đọc PDF, Web và Tipiṭaka (mặc định tắt để không phân tâm).',
    ];

    for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'fr']) {
      test('locale=$locale dịch đủ không còn chữ Việt', () {
        for (final k in keys) {
          final out = AppUITranslations.translate(k, locale);
          expect(out, isNot(equals(k)), reason: '$k chưa dịch ở $locale');
          expect(viOnly.hasMatch(out), isFalse,
              reason: '$k [$locale] còn ký tự Việt: $out');
        }
      });
    }
  });
}
