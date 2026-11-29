// test/read_mode/unified_library_import_hub_test.dart
//
// PLAN-056 · ADR-0054 (`READ-IMPORT-001` · `LISTEN-LIB-UNIFY-001` · `MEDIA-HUB-003`):
// Kiểm thử đơn vị, widget và hợp đồng kiến trúc cho:
//   1. `UnifiedReadImportService` & `PdfImportPreferenceStore` + `PdfImportIntentSheet`
//   2. `UnifiedAudioImportService` (phát hiện `.lrc/.srt` đi kèm + chuyển đổi SRT→LRC)
//   3. Điều hướng thư viện không phá hủy (không `clearText()` / `clearCurrentSong()`)
//   4. Độ phủ 8 ngôn ngữ Rule #5 trong `priority_native_pack.json`

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/features/mascot/mascot_intent_registry.dart';
import 'package:in4up/features/pdf_reader/services/pdf_text_layer_probe.dart';
import 'package:in4up/screens/listen_mode/services/unified_audio_import_service.dart';
import 'package:in4up/screens/read_mode/services/unified_read_import_service.dart';
import 'package:in4up/screens/read_mode/widgets/pdf_import_intent_sheet.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

String _read(String path) => File(path).readAsStringSync();

String _stripComments(String src) => src
    .split('\n')
    .where((l) => !l.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 1 — UnifiedReadImportService & Smart PDF Intent', () {
    late Directory tempDir;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tempDir = await Directory.systemTemp.createTemp('unified_read_import_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('kUnifiedReadExtensions gộp đầy đủ cả pdf lẫn văn bản học sâu', () {
      expect(kUnifiedReadExtensions, contains('pdf'));
      expect(
        kUnifiedReadExtensions,
        containsAll(<String>[
          'txt',
          'docx',
          'md',
          'markdown',
          'srt',
          'lrc',
          'json',
        ]),
      );
    });

    test('persistImportedFile lưu PDF vào in4up_pdfs và văn bản vào in4up_texts',
        () async {
      final svc = UnifiedReadImportService(
        appDocumentsDirOverride: () async => tempDir,
      );

      final srcTxt = File(p.join(tempDir.path, 'cache_note.txt'))
        ..writeAsStringSync('Hello world\nSecond line');
      final persistedTxt = await svc.persistImportedFile(
        srcTxt.path,
        preferredName: 'Bai_hoc_1.txt',
      );
      expect(persistedTxt, contains('in4up_texts'));
      expect(p.basename(persistedTxt), 'Bai_hoc_1.txt');
      expect(File(persistedTxt).existsSync(), isTrue);

      final pdfBytes = <int>[
        ...utf8.encode('%PDF-1.7\n'),
        ...List<int>.filled(200, 0x20),
      ];
      final srcPdf = File(p.join(tempDir.path, 'tmp_picker_123'))
        ..writeAsBytesSync(pdfBytes);
      final persistedPdf = await svc.persistImportedFile(
        srcPdf.path,
        preferredName: 'Grammar_Guide.pdf',
      );
      expect(persistedPdf, contains('in4up_pdfs'));
      expect(p.basename(persistedPdf), 'Grammar_Guide.pdf');
      expect(File(persistedPdf).existsSync(), isTrue);
    });

    test('saveExtractedPdfText tạo file .txt bền vững để mở lại tức thì', () async {
      final svc = UnifiedReadImportService(
        appDocumentsDirOverride: () async => tempDir,
      );
      final saved = await svc.saveExtractedPdfText(
        pdfPath: '/tmp/Sutta_Study.pdf',
        text: 'Line 1\nLine 2',
        preferredTitle: 'Sutta Study',
      );
      expect(saved, contains('in4up_texts'));
      expect(p.basename(saved), 'Sutta Study.txt');
      expect(File(saved).readAsStringSync(), 'Line 1\nLine 2');
    });

    test('PdfImportPreferenceStore lưu, đặt lại và chặn auto-extract trên PDF scan',
        () async {
      expect(
        await PdfImportPreferenceStore.load(),
        PdfDefaultOpenIntent.askEveryTime,
      );

      await PdfImportPreferenceStore.save(
        PdfDefaultOpenIntent.extractToReadMode,
      );
      expect(
        await PdfImportPreferenceStore.load(),
        PdfDefaultOpenIntent.extractToReadMode,
      );

      // Có lớp chữ -> tự trích xuất theo sở thích đã nhớ.
      expect(
        PdfImportPreferenceStore.resolveAutoAction(
          savedIntent: PdfDefaultOpenIntent.extractToReadMode,
          textLayerKind: PdfTextLayerKind.textLayer,
        ),
        PdfChosenAction.extractToReadMode,
      );

      // PDF scan không có lớp chữ -> trả null để hiện sheet xác nhận OCR.
      expect(
        PdfImportPreferenceStore.resolveAutoAction(
          savedIntent: PdfDefaultOpenIntent.extractToReadMode,
          textLayerKind: PdfTextLayerKind.scanned,
        ),
        isNull,
      );

      // Đặt lại về askEveryTime xóa khóa lưu trữ.
      await PdfImportPreferenceStore.save(PdfDefaultOpenIntent.askEveryTime);
      expect(
        await PdfImportPreferenceStore.load(),
        PdfDefaultOpenIntent.askEveryTime,
      );
    });

    testWidgets(
      'PdfImportIntentSheet hiện rõ 2 lựa chọn và trả quyết định + nhớ lựa chọn',
      (tester) async {
        PdfIntentDecision? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await PdfImportIntentSheet.show(
                      context,
                      title: 'Dhammapada_Bilingual',
                      probe: const PdfImportProbeSummary(
                        pageCount: 42,
                        textLayerKind: PdfTextLayerKind.textLayer,
                      ),
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pdf-import-intent-sheet')), findsOneWidget);
        expect(find.text('Dhammapada_Bilingual'), findsOneWidget);
        expect(find.byKey(const Key('pdf-intent-open-viewer')), findsOneWidget);
        expect(find.byKey(const Key('pdf-intent-extract-read')), findsOneWidget);

        await tester.tap(find.byKey(const Key('pdf-intent-remember-toggle')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('pdf-intent-extract-read')));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result!.action, PdfChosenAction.extractToReadMode);
        expect(result!.rememberChoice, isTrue);
      },
    );
  });

  group('Phase 2 — UnifiedAudioImportService & Non-destructive Navigation', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('unified_audio_import_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('findCompanionSubtitleFile ưu tiên .lrc rồi đến .srt cùng tên', () {
      final mp3 = File(p.join(tempDir.path, 'lesson_01.mp3'))
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);
      expect(
        UnifiedAudioImportService.findCompanionSubtitleFile(mp3.path),
        isNull,
      );

      final srt = File(p.join(tempDir.path, 'Lesson_01.srt'))
        ..writeAsStringSync(
          '1\n00:00:01,250 --> 00:00:03,000\nXin chào các bạn\n',
        );
      expect(
        p.basename(
          UnifiedAudioImportService.findCompanionSubtitleFile(mp3.path)!,
        ),
        p.basename(srt.path),
      );

      final lrc = File(p.join(tempDir.path, 'lesson_01.lrc'))
        ..writeAsStringSync('[00:01.25]Xin chào các bạn\n');
      expect(
        p.basename(
          UnifiedAudioImportService.findCompanionSubtitleFile(mp3.path)!,
        ),
        p.basename(lrc.path),
      );
    });

    test('convertSrtToLrc chuyển mốc thời gian SRT sang LRC chuẩn', () {
      const srt = '''
1
00:01:05,400 --> 00:01:08,900
<i>First</i> subtitle line

2
01:02:03.050 --> 01:02:06.000
Long lecture line
''';
      final lrc = UnifiedAudioImportService.convertSrtToLrc(srt);
      expect(lrc, contains('[01:05.40]First subtitle line'));
      expect(lrc, contains('[62:03.05]Long lecture line'));
    });

    test('QuickLibrarySheet và QuickAudioSheet mở thư viện KHÔNG xóa phiên đang học',
        () {
      final quickRead =
          _stripComments(_read('lib/screens/read_mode/widgets/quick_library_sheet.dart'));
      final quickAudio =
          _stripComments(_read('lib/screens/listen_mode/widgets/quick_audio_sheet.dart'));
      final readLib =
          _stripComments(_read('lib/screens/read_mode/widgets/library_screen.dart'));
      final listenLib = _stripComments(
          _read('lib/screens/listen_mode/widgets/listen_library_screen.dart'));

      expect(quickRead.contains('clearText()'), isFalse,
          reason: 'Mở thư viện đọc không được xóa văn bản đang đọc');
      expect(quickRead.contains('ReadLibraryScreen(showBackButton: true)'), isTrue);

      expect(quickAudio.contains('clearCurrentSong()'), isFalse,
          reason: 'Mở thư viện nghe không được cắt bài âm thanh đang phát');
      expect(
        quickAudio.contains('ListenLibraryScreen(showBackButton: true)'),
        isTrue,
      );

      expect(readLib.contains("Key('read-library-resume-banner')"), isTrue);
      expect(listenLib.contains("Key('listen-library-resume-banner')"), isTrue);
    });
  });

  group('Phase 3 — Mascot Registry & Rule #5 8-Locale Coverage', () {
    test('Sara MascotIntentRegistry tra được read_library và listen_library', () {
      expect(MascotIntentRegistry.byId('read_library'), isNotNull);
      expect(MascotIntentRegistry.byId('listen_library'), isNotNull);
      expect(
        MascotIntentRegistry.matchCommands('thu vien doc').first.action.id,
        'read_library',
      );
      expect(
        MascotIntentRegistry.matchCommands('thu vien nghe').first.action.id,
        'listen_library',
      );
    });

    test('Mọi nhãn UI mới đều đủ 8 locale trong priority_native_pack', () {
      const locales = <String>[
        'en',
        'hi',
        'zh',
        'zh_TW',
        'si',
        'my',
        'th',
        'ja',
      ];
      const requiredKeys = <String>[
        'Chọn cách mở tài liệu PDF',
        '{value0} trang',
        'Có sẵn lớp chữ',
        'Bản chụp scan (chưa có lớp chữ)',
        'Mở nguyên bản trang PDF',
        'Trích xuất sang Văn bản học sâu',
        'Quét OCR sang Văn bản học sâu',
        'Nhớ lựa chọn này cho lần sau',
        'Đặt lại về luôn hỏi mỗi lần mở PDF',
        'Chọn tệp từ thiết bị',
        'Đang đọc · Chạm để đọc tiếp',
        'Đang phát · Chạm để quay lại trình phát',
        'Mở Thư viện đọc đầy đủ',
        'Mở Thư viện nghe',
        'Khi mở tệp PDF mới',
        'Luôn hỏi khi mở tệp PDF',
        'Luôn mở nguyên bản trang PDF',
        'Tự trích xuất sang Văn bản học sâu',
      ];

      final sourcePack = jsonDecode(
        _read('tool/priority_native_pack.json'),
      ) as Map<String, dynamic>;

      for (final key in requiredKeys) {
        final jsonEntry = sourcePack[key] as Map<String, dynamic>?;
        final genEntry = generatedPriorityNativePack[key];
        expect(jsonEntry, isNotNull, reason: 'Thiếu key JSON: $key');
        expect(genEntry, isNotNull, reason: 'Chưa sinh Dart pack cho: $key');
        for (final locale in locales) {
          expect(
            (jsonEntry![locale] as String?)?.trim().isNotEmpty,
            isTrue,
            reason: '$key thiếu locale $locale',
          );
          expect(genEntry![locale], jsonEntry[locale], reason: '$key [$locale]');
        }
      }
    });
  });
}
