// test/read_mode/apple_hig_voice_engine_studio_test.dart — ADR-0062 / PLAN-058
//
// Kiểm chứng kiến trúc trang «Giọng đọc & engine» chuẩn Apple HIG Spoken Content:
//   1. Bố cục 5 tầng Inset-Grouped (`_ActiveRoutingSummaryCard`, `_PrioritySelector`,
//      `_EngineOrderSection`, 3 ngăn gập bộ máy `Edge` / `VieNeu` / `Piper`,
//      ngăn `ReaderVoiceTile` × 4 trình đọc, và khu vực `ServerApiSyncSection` +
//      `_CacheSection` + `_EngineStatusSection` + `_LicenseSection`).
//   2. Progressive Disclosure chuẩn Apple: không dùng `SimpleDialog` trong
//      `ReaderVoiceTile`, không dùng `AnimatedSize` / `AnimatedCrossFade` ngoài
//      khung (tránh lỗi GPU Mali/Adreno), giữ `_VieneuVoicePicker` đứng trước
//      `_VieneuModelImportSection`, và không vi phạm ADR-0021 D1 (`speakLine`,
//      `speakAll`, `setTtsSpeed`).
//   3. Widget test: mở trang, kiểm tra thẻ nguồn phát ưu tiên #1, chuyển chế độ
//      phát, đóng/mở các ngăn gập bộ máy và mở Bottom Sheet chọn nguồn phát riêng
//      trên `ReaderVoiceTile`.
//   4. Độ phủ đủ 8 ngôn ngữ ưu tiên (Rule #5) trong `priority_native_pack.json`.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/features/tts/tts_service.dart';
import 'package:in4up/features/tts/tts_settings.dart';
import 'package:in4up/features/tts/widgets/reader_voice_tile.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/screens/read_mode/sheets/read_voice_settings_page.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _read(String path) => File(path).readAsStringSync();

String _codeOnly(String src) => src
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

const List<String> _adr0062Strings = <String>[
  'Giọng Việt neural, ngoại tuyến (audio.cpp GGUF, on-device)',
  'Tiếng Việt tự nhiên, nhiều giọng',
  'Thứ tự nguồn phát & dự phòng',
  'Giọng đọc & mô hình theo bộ máy',
  'Đa ngôn ngữ tự nhiên · Chọn giọng riêng hoặc ghim giọng',
  'Giọng Việt neural ngoại tuyến · Nghe thử, model .gguf & tạo giọng',
  'Mô hình .gguf & Từ điển phát âm',
  'Import Q8_0 / bf16, tải sea_g2p.bin & nạp giọng mẫu',
  'Tạo giọng cá nhân (Voice Clone)',
  'Thu âm hoặc nhập WAV để nhân bản giọng đọc tiếng Việt',
  'Giọng đọc ngoại tuyến đa ngôn ngữ đã import trong máy',
  'Đang ghi đè {value0} / {value1} trình đọc',
  'Máy chủ API, Bộ nhớ đệm & Chẩn đoán',
  'Kiểm tra trạng thái nguồn phát',
  'Xác minh kết nối mạng, giọng máy và mô hình offline',
  'Chưa bật nguồn phát nào',
  'Nguồn phát ưu tiên #1',
  '{value0}/{value1} bật',
  'Ngoại tuyến (On-device)',
  'Trực tuyến',
  'Nhấn giữ & kéo để đổi thứ tự',
  'Bộ nhớ đệm âm thanh',
  'Cache: {value0} files ({value1} MB)',
  'Chọn nguồn phát riêng cho trình đọc này hoặc kế thừa cấu hình chung.',
  'Tự động đi theo chế độ phát và thứ tự nguồn phát chung',
  'Đang tắt',
];

Widget _wrapApp(
  Widget home, {
  Locale locale = const Locale('vi'),
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AiProviderStore.instance.applySnapshot(const AiSettingsSnapshot());
  });

  group('ADR-0062 — Kiến trúc 5 tầng Apple HIG Spoken Content', () {
    final pageSrc =
        _codeOnly(_read('lib/screens/read_mode/sheets/read_voice_settings_page.dart'));
    final sectionSrc =
        _codeOnly(_read('lib/features/tts/widgets/tts_settings_section.dart'));
    final tileSrc =
        _codeOnly(_read('lib/features/tts/widgets/reader_voice_tile.dart'));

    test('ReadVoiceSettingsPage dùng bảng màu Midnight Read & khung đọc chuẩn', () {
      // Từ GLASS-TAB-003, nền có hai nguồn hợp lệ: AppColors.* (hằng, cho
      // chỗ const) và AppSurfaceTone.* (động, theo mức nền người dùng chọn).
      // Pin ý định "đi qua hệ token", không pin một chuỗi cụ thể.
      expect(
          pageSrc.contains('AppColors.bgBase') ||
              pageSrc.contains('AppSurfaceTone.base'),
          isTrue,
          reason: 'trang phải lấy nền canvas từ hệ token');
      expect(
          pageSrc.contains('AppColors.surfaceElevated') ||
              pageSrc.contains('AppSurfaceTone.elevated'),
          isTrue,
          reason: 'trang phải lấy nền elevated từ hệ token');
      expect(pageSrc, contains('primaryColor: AppColors.accentRead'));
      expect(pageSrc, contains("Key('read-voice-settings-scroll')"));
      expect(pageSrc, contains('maxWidth: 680'));
      for (final banned in ['speakLine(', 'speakAll(', 'setTtsSpeed(']) {
        expect(pageSrc, isNot(contains(banned)));
        expect(sectionSrc, isNot(contains(banned)));
      }
    });

    test('TtsSettingsSection phân tầng từ trên xuống và không dùng AnimatedSize', () {
      final idxHero = sectionSrc.indexOf('_ActiveRoutingSummaryCard(');
      final idxPriority = sectionSrc.indexOf('_PrioritySelector(');
      final idxOrder = sectionSrc.indexOf('_EngineOrderSection(');
      final idxEdge = sectionSrc.indexOf("Key('tts-group-edge')");
      final idxVieneu = sectionSrc.indexOf("Key('tts-group-vieneu')");
      final idxPiper = sectionSrc.indexOf("Key('tts-group-piper')");
      final idxOverrides = sectionSrc.indexOf("Key('tts-group-reader-overrides')");
      final idxApi = sectionSrc.indexOf('ServerApiSyncSection(');

      expect(idxHero, greaterThan(-1));
      expect(idxPriority, greaterThan(idxHero));
      expect(idxOrder, greaterThan(idxPriority),
          reason: 'Thứ tự nguồn phát phải nằm ngay dưới chế độ phát');
      expect(idxEdge, greaterThan(idxOrder));
      expect(idxVieneu, greaterThan(idxEdge));
      expect(idxPiper, greaterThan(idxVieneu));
      expect(idxOverrides, greaterThan(idxPiper));
      expect(idxApi, greaterThan(idxOverrides));

      // Không còn tiêu đề cứng 'Text-to-Speech' lặp lại bên dưới AppBar.
      expect(sectionSrc, isNot(contains("title: 'Text-to-Speech'")));
      expect(sectionSrc, isNot(contains('AnimatedSize(')));
      expect(sectionSrc, isNot(contains('AnimatedCrossFade(')));

      // Bất biến VieNeu: bộ chọn giọng vẫn đứng trước mục nạp model .gguf.
      expect(
        sectionSrc.indexOf('const _VieneuVoicePicker(),'),
        lessThan(sectionSrc.indexOf('_VieneuModelImportSection(')),
      );
    });

    test('ReaderVoiceTile thay SimpleDialog bằng Apple HIG Modal Bottom Sheet', () {
      expect(tileSrc, isNot(contains('SimpleDialog')));
      // GLASS-SYNC-001: sheet đi qua khung kính Sara dùng chung
      // (`showAppGlassModalSheet`) thay vì API thô của Flutter.
      expect(tileSrc, contains('showAppGlassModalSheet<String>('));
      expect(
          tileSrc.contains('AppColors.surfaceModal') ||
              tileSrc.contains('AppSurfaceTone.modal'),
          isTrue,
          reason: 'sheet phải lấy nền modal từ hệ token');
      expect(tileSrc, contains("Key('reader-voice-tile-\${reader.name}')"));
      expect(tileSrc, contains('minWidth: 44'));
    });
  });

  group('ADR-0062 — Widget behavior', () {
    testWidgets(
      'ReadVoiceSettingsPage hiện thẻ tổng quan #1, đổi chế độ phát & đóng/mở nhóm',
      (tester) async {
        await tester.pumpWidget(_wrapApp(const ReadVoiceSettingsPage()));
        await tester.pump();

        expect(find.byKey(const Key('tts-active-routing-card')), findsOneWidget);
        expect(find.text('Nguồn phát ưu tiên #1'), findsOneWidget);

        // Chuyển chế độ phát sang Tự động theo mạng.
        final autoChip = find.byKey(const Key('tts-priority-auto'));
        expect(autoChip, findsOneWidget);
        await tester.ensureVisible(autoChip);
        await tester.tap(autoChip);
        await tester.pump();
        expect(TtsService().priority, TtsPriority.auto);

        // Mặc định nhóm Edge mở sẵn, nhóm Ghi đè theo nơi đọc đóng gọn.
        expect(find.byKey(const Key('edge-voice-pin-switch')), findsOneWidget);
        expect(find.byKey(const Key('reader-voice-tile-read')), findsNothing);

        // Bung nhóm Ghi đè theo nơi đọc → thấy đủ 4 trình đọc.
        final overridesHeader =
            find.byKey(const Key('tts-group-reader-overrides'));
        await tester.ensureVisible(overridesHeader);
        await tester.tap(overridesHeader);
        await tester.pump();

        for (final reader in TtsReader.values) {
          expect(
            find.byKey(Key('reader-voice-tile-${reader.name}')),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'ReaderVoiceTile mở Bottom Sheet chọn nguồn phát riêng và cập nhật trạng thái',
      (tester) async {
        await tester.pumpWidget(
          _wrapApp(
            const Scaffold(
              backgroundColor: AppColors.bgBase,
              body: ReaderVoiceTile(TtsReader.pdf),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(TtsService().preferenceFor(TtsReader.pdf), isNull);

        await tester.tap(find.byKey(const Key('reader-voice-tile-pdf')));
        await tester.pumpAndSettle();

        // Bottom sheet hiển thị hướng dẫn và danh sách nguồn phát.
        expect(
          find.text(
            'Chọn nguồn phát riêng cho trình đọc này hoặc kế thừa cấu hình chung.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Microsoft Edge TTS'));
        await tester.pumpAndSettle();

        expect(TtsService().preferenceFor(TtsReader.pdf)?.engine, 'edge_tts');
        expect(find.byKey(const Key('reader-voice-pick-pdf')), findsOneWidget);
      },
    );
  });

  group('Rule #5 — Độ phủ 8 ngôn ngữ ưu tiên cho toàn bộ chuỗi mới', () {
    const locales = ['en', 'zh', 'zh_TW', 'hi', 'si', 'my', 'th', 'ja'];
    final viOnly = RegExp(
      r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậẻẽẹềếểễệỉĩịỏọồốổỗộờớởỡợủũụừứửữựỳỷỹỵ]',
    );

    test('priority_native_pack.json & generated file phủ đủ 8 locale', () {
      final pack = jsonDecode(_read('tool/priority_native_pack.json'))
          as Map<String, dynamic>;
      for (final key in _adr0062Strings) {
        final jsonEntry = pack[key] as Map<String, dynamic>?;
        final genEntry = generatedPriorityNativePack[key];
        expect(jsonEntry, isNotNull, reason: 'Thiếu JSON key: $key');
        expect(genEntry, isNotNull, reason: 'Thiếu generated key: $key');
        for (final locale in locales) {
          final val = (genEntry![locale] ?? '').trim();
          expect(val, isNotEmpty, reason: '$key [$locale] rỗng');
          expect(viOnly.hasMatch(val), isFalse,
              reason: '$key [$locale] còn sót ký tự tiếng Việt: $val');
        }
      }
    });
  });
}
