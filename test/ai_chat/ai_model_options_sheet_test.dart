// AI-MODEL-002 — bảng tuỳ chọn model AI local (`ai_model_options_sheet.dart`).
//
// Phủ widget thật qua `showAiModelOptionsSheet` (không gọi plugin thật:
// `SharedPreferences.setMockInitialValues` + seam `OcrNativeBridge.invoke`):
//  * Hiện ĐỦ 8 model trong `AiLocalModelCatalog` ở mọi mức RAM — không ẩn
//    model vượt RAM.
//  * Mỗi dòng có `"≈ X.X GB RAM đỉnh (ước tính) · Y MB tải"` lấy từ
//    `AiModelFitVerdict.estimatedPeakBytes` + `spec.approxFileMB`.
//  * RAM thấp: `tooLarge` vẫn hiển thị, ghi rõ lý do + nhóm khuyến nghị, nút
//    nguồn bị khoá (`onPressed == null`), chạm dòng không chọn profile.
//  * RAM cao: 7B là `needsConfirmation` với đỉnh ~5.5 / ~5.8 GB.
//  * Sheet đang mở tự rebuild khi `facade.setMeasuredTotalRamBytes` về sau;
//    probe trả null KHÔNG xoá số RAM đã đo trước đó.
//  * Không tự tải: sheet không gọi `downloadModel` / `importModelFromUser`.
//
// Đăng ký qua `registerAiModelOptionsSheetTests()` để chạy độc lập lẫn từ
// `test/ai_chat/model_copy_cancel_test.dart` trong CI mà không sửa workflow.
//
// Chạy: flutter test test/ai_chat/ai_model_options_sheet_test.dart

import 'dart:io';

import 'package:flutter/material.dart' as material;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/features/ocr/ocr_native_bridge.dart';
import 'package:in4up/screens/ai_chat/ai_model_options_sheet.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

const int _mib = 1024 * 1024;
const _sheetPath = 'lib/screens/ai_chat/ai_model_options_sheet.dart';
const _listKey = material.Key('ai-model-options-sheet');
const _openKey = material.Key('test-open-ai-model-sheet');

/// Seam thuần Dart cho `launchUrl`: trên runner Linux, `url_launcher_linux`
/// tự đăng ký qua Dart plugin registrant và có thể gọi `xdg-open` thật (treo
/// chờ process hoặc trả `true` ngoài ý muốn). Thay `UrlLauncherPlatform.instance`
/// để test ngoại vi tuyệt đối không mở trình duyệt thật trên host.
class _FakeUrlLauncherPlatform extends UrlLauncherPlatform {
  _FakeUrlLauncherPlatform({required this.result});

  final bool result;
  final List<({String url, PreferredLaunchMode mode})> calls = [];

  // `LinkDelegate` không được export bởi barrel platform-interface; `Null` là
  // subtype hợp lệ của `LinkDelegate?` nên không cần import nội bộ `link.dart`.
  @override
  Null get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    calls.add((url: url, mode: options.mode));
    return result;
  }
}

final RegExp _viOnly = RegExp(
  r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậ]|[ẻẽẹềếểễệ]|[ỉĩị]|[ỏọồốổỗộờớởỡợ]'
  r'|[ủũụừứửữự]|[ỳỷỹỵ]',
);

/// Đọc chuỗi thực tế hiển thị dù node giữ Key là shim `localized_material.Text`
/// (bọc `material.Text`) hay `material.Text` trực tiếp — không dùng `dynamic`.
String _renderedText(WidgetTester tester, material.Key key) {
  final host = find.byKey(key);
  expect(host, findsOneWidget, reason: 'Thiếu node $key');
  final root = tester.widget(host);
  if (root is material.Text) return root.data ?? '';
  final inner = find.descendant(
    of: host,
    matching: find.byType(material.Text),
  );
  expect(inner, findsWidgets, reason: '$key không có material.Text con');
  return tester.widget<material.Text>(inner.first).data ?? '';
}

material.IconButton _sourceButton(WidgetTester tester, String id) {
  final finder = find.byKey(material.Key('ai-model-source-$id'));
  expect(finder, findsOneWidget, reason: 'Thiếu nút nguồn của $id');
  return tester.widget<material.IconButton>(finder);
}

Future<void> _scrollToTop(WidgetTester tester) async {
  // KHÔNG lặp `tester.drag(list, Offset(0, +900))`: khi ListView đã chạm đỉnh
  // (pixels == 0), các cú kéo XUỐNG tiếp theo bị `showModalBottomSheet`
  // (`enableDrag: true`) nhận thành cử chỉ đóng sheet ⇒ pop route, lần drag sau
  // báo `Found 0 widgets with key ai-model-options-sheet` (run 48219573798).
  // `ListView(controller: controller)` nối với DraggableScrollableSheet nên
  // `jumpTo(0)` về đúng đầu danh sách mà không tạo cử chỉ đóng modal.
  final scrollable = find.descendant(
    of: find.byKey(_listKey),
    matching: find.byType(material.Scrollable),
  );
  expect(scrollable, findsOneWidget);
  tester.state<material.ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pump();
  await tester.pumpAndSettle();
}

/// Đưa một dòng model trong `ListView` lazy vào viewport (từ trên xuống).
Future<void> _revealModel(
  WidgetTester tester,
  String id, {
  bool fromTop = false,
}) async {
  final tile = find.byKey(material.Key('ai-local-model-$id'));
  if (fromTop) await _scrollToTop(tester);
  await tester.dragUntilVisible(
    tile,
    find.byKey(_listKey),
    const material.Offset(0, -260),
    maxIteration: 60,
  );
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  expect(tile, findsOneWidget, reason: 'Dòng $id phải tồn tại, không bị ẩn');
}

Future<AiServiceFacade> _openSheet(
  WidgetTester tester, {
  int? ramBytes,
  material.Locale locale = const material.Locale('vi'),
}) async {
  SharedPreferences.setMockInitialValues({});
  final previousInvoke = OcrNativeBridge.invoke;
  // Kênh native cũ / không có số liệu: trả null ngay, không chạm MethodChannel.
  OcrNativeBridge.invoke = (method, arguments) async => null;
  final previousGlass = AppGlassSettings.enabled.value;
  // Tắt blur trong test để khung sheet thuần Material, ổn định khi pump.
  AppGlassSettings.enabled.value = false;

  tester.view.physicalSize = const material.Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;

  final facade = AiServiceFacade();
  facade.selectLocalProfile(null);
  facade.setMeasuredTotalRamBytes(ramBytes);

  // tearDown chạy LIFO: gỡ cây widget TRƯỚC khi dispose singleton facade.
  addTearDown(() {
    OcrNativeBridge.invoke = previousInvoke;
    AppGlassSettings.enabled.value = previousGlass;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  addTearDown(() {
    facade.selectLocalProfile(null);
    facade.setMeasuredTotalRamBytes(null);
    facade.dispose();
  });
  addTearDown(() async {
    // `facade.initializeAsync()` → `AiConnectivityRouter.instance.ensureStarted`
    // → `checkConnectivity().timeout(5s)`: trên host test, future plugin có thể
    // chưa hoàn tất và `Future.timeout` giữ 1 one-shot Timer 5s trong
    // `fake_async`. Test chạy nhanh (<5s fake-time) kết thúc khi timer chưa
    // cháy ⇒ `_verifyInvariants` báo "A Timer is still pending even after the
    // widget tree was disposed" (run 48220900620 — chỉ test đầu gặp vì router
    // là singleton `_started`). Cho quá 5s TRƯỚC khi gỡ cây & dispose facade,
    // rồi trả singleton router về trạng thái sạch cho test kế tiếp.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    AiConnectivityRouter.instance.dispose();
    await tester.pumpWidget(const material.SizedBox.shrink());
    await tester.pump();
  });

  await tester.pumpWidget(
    material.MaterialApp(
      locale: locale,
      // Phải khai ĐỦ CẶP (giống `test/home_quick_capture_test.dart`):
      //  * Thiếu `supportedLocales`: mặc định chỉ `[en_US]` ⇒ `vi` rơi về `en`,
      //    `context.uiText` trả chữ Anh (run 48216312848).
      //  * Có `supportedLocales: [vi, ...]` mà thiếu Global delegates:
      //    `showModalBottomSheet` ném `No MaterialLocalizations found` vì
      //    delegate mặc định chỉ hỗ trợ `en_US` (run 48218216860).
      supportedLocales: const [
        material.Locale('vi'),
        material.Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: material.Scaffold(
        body: material.Builder(
          builder: (context) => material.Center(
            child: material.ElevatedButton(
              key: _openKey,
              onPressed: () => showAiModelOptionsSheet(context, facade),
              child: const material.Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(_openKey));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
  expect(find.byKey(_listKey), findsOneWidget);
  final sheetContext = tester.element(find.byKey(_listKey));
  expect(
    material.Localizations.localeOf(sheetContext).languageCode,
    locale.languageCode,
    reason: 'Harness phải resolve đúng locale ${locale.languageCode}',
  );
  return facade;
}

String _expectedViSizeLine(AiLocalModelSpec spec) {
  final peak = spec.assessFit().estimatedPeakBytes!;
  return '≈ ${formatAiEstimatedPeakGb(peak)} GB RAM đỉnh (ước tính) '
      '· ${spec.approxFileMB} MB tải';
}

void registerAiModelOptionsSheetTests() {
  group('AI-MODEL-002 — ai_model_options_sheet widget', () {
    testWidgets('chưa đo RAM: hiện đủ 8 model, đúng dòng RAM đỉnh · MB tải',
        (tester) async {
      final facade = await _openSheet(tester);
      expect(facade.measuredTotalRamBytes, isNull);

      for (final spec in AiLocalModelCatalog.models) {
        await _revealModel(tester, spec.id);
        expect(
          _renderedText(tester, material.Key('ai-model-size-${spec.id}')),
          _expectedViSizeLine(spec),
          reason: spec.id,
        );
        final expected = spec.assessFit();
        final verdictText = _renderedText(
          tester,
          material.Key('ai-model-verdict-${spec.id}'),
        );
        if (expected.status == AiModelFitStatus.fit) {
          expect(verdictText, 'Chưa có số liệu RAM — xếp tạm theo mức nhẹ');
        } else {
          expect(verdictText, 'Chưa đo được RAM — cần xác nhận trước khi nạp');
        }
        expect(
          find.byKey(material.Key('ai-model-block-reason-${spec.id}')),
          findsNothing,
        );
        expect(_sourceButton(tester, spec.id).onPressed, isNotNull,
            reason: spec.id);
      }

      // Model mặc định hiện tại được đánh dấu rõ, không nhầm với "đang nạp".
      await _revealModel(tester, 'gemma-2-2b-it-q4-k-m', fromTop: true);
      expect(find.text('(Mặc định)'), findsOneWidget);
      expect(facade.importStage, AiImportStage.idle);
      expect(facade.hasModelFile, isFalse);
    });

    testWidgets(
        'RAM thấp (2048 MiB): tooLarge vẫn hiện, nêu lý do, khoá nguồn & chọn',
        (tester) async {
      const ram = 2048 * _mib;
      final facade = await _openSheet(tester, ramBytes: ram);
      var blockedCount = 0;

      for (final spec in AiLocalModelCatalog.models) {
        await _revealModel(tester, spec.id);
        expect(
          _renderedText(tester, material.Key('ai-model-size-${spec.id}')),
          _expectedViSizeLine(spec),
          reason: spec.id,
        );
        final expected = spec.assessFit(totalRamBytes: ram);
        final verdictText = _renderedText(
          tester,
          material.Key('ai-model-verdict-${spec.id}'),
        );
        if (expected.isBlocked) {
          blockedCount++;
          expect(verdictText, 'Vượt ngưỡng RAM đo được — đã chặn tải',
              reason: spec.id);
          final reason = _renderedText(
            tester,
            material.Key('ai-model-block-reason-${spec.id}'),
          );
          expect(reason, contains('RAM đo được 2048 MB'), reason: spec.id);
          expect(reason, contains('file ~${spec.approxFileMB} MB'),
              reason: spec.id);
          expect(reason, contains('Khuyến nghị nhóm Nhẹ.'), reason: spec.id);
          expect(_sourceButton(tester, spec.id).onPressed, isNull,
              reason: '${spec.id} phải khoá nút nguồn khi tooLarge');
        } else {
          expect(verdictText, 'Nằm trong ngưỡng gợi ý', reason: spec.id);
          expect(
            find.byKey(material.Key('ai-model-block-reason-${spec.id}')),
            findsNothing,
          );
          expect(_sourceButton(tester, spec.id).onPressed, isNotNull);
        }
      }
      expect(blockedCount, greaterThanOrEqualTo(3));

      // Chạm dòng bị chặn: KHÔNG đổi sang profile full, KHÔNG tải model; hiện
      // snackbar giải thích lý do.
      const bigId = 'qwen2.5-7b-instruct-q4-k-m';
      await _revealModel(tester, bigId, fromTop: true);
      await tester.tap(find.byKey(material.Key('ai-local-model-$bigId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(facade.selectedLocalProfile, isNull);
      expect(facade.importStage, AiImportStage.idle);
      expect(facade.hasModelFile, isFalse);
      expect(find.byType(material.SnackBar), findsOneWidget);

      // Dòng Lite đủ ngưỡng: chạm chỉ chọn ưu tiên profile, vẫn KHÔNG tải.
      const liteId = 'llama-3.2-1b-instruct-q4-k-m';
      await _revealModel(tester, liteId, fromTop: true);
      await tester.tap(find.byKey(material.Key('ai-local-model-$liteId')));
      await tester.pumpAndSettle();
      expect(facade.selectedLocalProfile, AiLocalProfile.lite);
      expect(facade.importStage, AiImportStage.idle);
      expect(facade.hasModelFile, isFalse);
    });

    testWidgets('RAM trung (3072 MiB): cả hai 7B vẫn hiện ở trạng thái tooLarge',
        (tester) async {
      const ram = 3072 * _mib;
      await _openSheet(tester, ramBytes: ram);
      for (final spec in AiLocalModelCatalog.forProfile(AiLocalProfile.full)) {
        await _revealModel(tester, spec.id);
        expect(
          _renderedText(tester, material.Key('ai-model-verdict-${spec.id}')),
          'Vượt ngưỡng RAM đo được — đã chặn tải',
        );
        expect(
          _renderedText(
            tester,
            material.Key('ai-model-block-reason-${spec.id}'),
          ),
          contains('Khuyến nghị nhóm Cân bằng.'),
        );
        expect(_sourceButton(tester, spec.id).onPressed, isNull);
      }
      await _revealModel(tester, 'phi-3.5-mini-instruct-q4-k-m', fromTop: true);
      expect(
        _renderedText(
          tester,
          const material.Key(
            'ai-model-verdict-phi-3.5-mini-instruct-q4-k-m',
          ),
        ),
        'Nằm trong ngưỡng gợi ý',
      );
    });

    testWidgets('RAM cao (6144 MiB): 7B cần xác nhận, hiện đỉnh 5.8 / 5.5 GB',
        (tester) async {
      const ram = 6144 * _mib;
      await _openSheet(tester, ramBytes: ram);
      const peaks = {
        'qwen2.5-7b-instruct-q4-k-m':
            '≈ 5.8 GB RAM đỉnh (ước tính) · 4466 MB tải',
        'mistral-7b-instruct-v0.3-q4-k-m':
            '≈ 5.5 GB RAM đỉnh (ước tính) · 4170 MB tải',
      };
      for (final e in peaks.entries) {
        await _revealModel(tester, e.key);
        expect(
          _renderedText(tester, material.Key('ai-model-size-${e.key}')),
          e.value,
        );
        expect(
          _renderedText(tester, material.Key('ai-model-verdict-${e.key}')),
          'Lớn hơn ngưỡng gợi ý — cần xác nhận trước khi nạp',
        );
        expect(
          find.byKey(material.Key('ai-model-block-reason-${e.key}')),
          findsNothing,
        );
        expect(_sourceButton(tester, e.key).onPressed, isNotNull);
      }
    });

    testWidgets('sheet đang mở rebuild khi RAM đo về sau; probe null không xoá',
        (tester) async {
      final facade = await _openSheet(tester);
      const bigId = 'qwen2.5-7b-instruct-q4-k-m';
      await _revealModel(tester, bigId);
      expect(
        _renderedText(tester, const material.Key('ai-model-verdict-$bigId')),
        'Chưa đo được RAM — cần xác nhận trước khi nạp',
      );
      expect(_sourceButton(tester, bigId).onPressed, isNotNull);

      // Số RAM đo được tới muộn (sau khi sheet đã mở) ⇒ đổi verdict ngay.
      facade.setMeasuredTotalRamBytes(2048 * _mib);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        _renderedText(tester, const material.Key('ai-model-verdict-$bigId')),
        'Vượt ngưỡng RAM đo được — đã chặn tải',
      );
      // `_MeasuredFacts` ở đầu danh sách có thể đã ra khỏi cache khi cuộn tới
      // 7B; kiểm tra RAM đo ngay trong lý do chặn đang nằm trong viewport.
      expect(
        _renderedText(
          tester,
          const material.Key('ai-model-block-reason-$bigId'),
        ),
        contains('RAM đo được 2048 MB'),
      );
      expect(_sourceButton(tester, bigId).onPressed, isNull);
    });

    testWidgets('probe trả null không ghi đè RAM đã đo trước khi mở sheet',
        (tester) async {
      // `_openSheet` gán `OcrNativeBridge.invoke` trả null; RAM đã có sẵn từ
      // lần probe trước trong phiên phải được giữ nguyên.
      final facade = await _openSheet(tester, ramBytes: 2048 * _mib);
      await tester.pumpAndSettle();
      expect(facade.measuredTotalRamBytes, 2048 * _mib);
      await _revealModel(tester, 'qwen2.5-7b-instruct-q4-k-m');
      expect(
        _sourceButton(tester, 'qwen2.5-7b-instruct-q4-k-m').onPressed,
        isNull,
      );
    });

    testWidgets('không mở được trình duyệt ⇒ snackbar kèm URL nguồn đã kiểm',
        (tester) async {
      final previousLauncher = UrlLauncherPlatform.instance;
      final launcher = _FakeUrlLauncherPlatform(result: false);
      UrlLauncherPlatform.instance = launcher;
      // Đăng ký TRƯỚC `_openSheet` để chạy SAU cùng (LIFO), khi cây đã gỡ.
      addTearDown(() {
        UrlLauncherPlatform.instance = previousLauncher;
      });

      await _openSheet(tester, ramBytes: 6144 * _mib);
      const id = 'qwen2.5-7b-instruct-q4-k-m';
      final spec = AiLocalModelCatalog.byId(id)!;
      await _revealModel(tester, id);
      await tester.tap(find.byKey(material.Key('ai-model-source-$id')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(launcher.calls, hasLength(1));
      expect(launcher.calls.single.url, spec.verifiedSourceUrl);
      expect(
        launcher.calls.single.mode,
        PreferredLaunchMode.externalApplication,
      );
      expect(find.byType(material.SnackBar), findsOneWidget);
      final snackText = tester
          .widgetList<material.Text>(
            find.descendant(
              of: find.byType(material.SnackBar),
              matching: find.byType(material.Text),
            ),
          )
          .map((t) => t.data ?? '')
          .join('\n');
      expect(snackText, contains(spec.verifiedSourceUrl));
    });

    testWidgets('locale en: dòng RAM đỉnh + lý do chặn là English, không chữ Việt',
        (tester) async {
      await _openSheet(
        tester,
        ramBytes: 2048 * _mib,
        locale: const material.Locale('en'),
      );
      const id = 'qwen2.5-7b-instruct-q4-k-m';
      await _revealModel(tester, id);
      final size = _renderedText(tester, const material.Key('ai-model-size-$id'));
      final verdict =
          _renderedText(tester, const material.Key('ai-model-verdict-$id'));
      final reason = _renderedText(
        tester,
        const material.Key('ai-model-block-reason-$id'),
      );
      expect(
        size,
        '≈ 5.8 GB peak RAM (estimated) · 4466 MB download',
      );
      expect(verdict, 'Above the measured RAM limit — download blocked');
      expect(reason, contains('Measured RAM: 2048 MB'));
      expect(reason, contains('Recommended tier: Light.'));
      for (final line in [size, verdict, reason]) {
        expect(_viOnly.hasMatch(line), isFalse, reason: line);
      }
    });
  });

  group('AI-MODEL-002 — i18n & ràng buộc nguồn của sheet', () {
    const newPackKeys = <String>[
      '≈ {value0} GB RAM đỉnh (ước tính) · {value1} MB tải',
      'Vượt ngưỡng RAM đo được — đã chặn tải',
      'Chưa đo được RAM — cần xác nhận trước khi nạp',
      'Lớn hơn ngưỡng gợi ý — cần xác nhận trước khi nạp',
      'Chưa có số liệu RAM — xếp tạm theo mức nhẹ',
      'RAM đo được {value0}; file ~{value1} MB vượt trần máy này (đỉnh ước tính ~{value2} GB). Khuyến nghị nhóm {value3}.',
      'Đã chặn tải: vượt ngưỡng RAM đo được',
      'Nguồn model chưa xác minh',
      'Mở trang nguồn để tự tải .gguf',
      'File cần tải: {value0}',
      'URL nguồn: chưa xác minh',
      'Model cụ thể theo nhóm',
      'App không tự tải: mở trang nguồn, tải đúng file Q4_K_M về máy rồi import .gguf.',
      'Nơi import: nút model trên màn AI Chat hoặc mục Quản lý Model AI trên Trang chủ.',
      'Nhóm Nhẹ',
      'Nhóm Cân bằng',
      'Nhóm Đầy đủ',
      'Nhẹ',
      'Cân bằng',
      'Đầy đủ',
      'File ~770–1629 MB · RAM đỉnh ước tính ~1.3–2.4 GB',
      'File ~1926–2282 MB · RAM đỉnh ước tính ~2.7–3.2 GB',
      'File ~4170–4466 MB · RAM đỉnh ước tính ~5.5–5.8 GB',
      'Xác nhận rủi ro chỉ nới mức cần xác nhận; model vượt trần RAM đo được (tooLarge) vẫn bị chặn.',
      'Không mở được trình duyệt — hãy tự mở đường dẫn này: {value0}',
    ];
    const nativeLocales = ['hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];

    test('mọi key mới đủ en + 7 locale bản địa, giữ placeholder, không chữ Việt',
        () {
      final placeholder = RegExp(r'\{([A-Za-z_][A-Za-z0-9_]*)\}');
      Set<String> names(String s) => placeholder
          .allMatches(s)
          .map((m) => m.group(1)!)
          .toSet();

      for (final key in newPackKeys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: 'Thiếu key pack: $key');
        final en = entry!['en']!;
        expect(en.trim(), isNotEmpty);
        expect(_viOnly.hasMatch(en), isFalse, reason: '$key [en]');
        final expectedPlaceholders = names(key);
        expect(names(en), containsAll(expectedPlaceholders), reason: key);
        for (final locale in nativeLocales) {
          final resolved = AppUITranslations.translate(key, locale);
          expect(resolved, entry[locale], reason: '$key [$locale]');
          expect(resolved, isNot(en), reason: '$key [$locale] rơi về English');
          expect(_viOnly.hasMatch(resolved), isFalse,
              reason: '$key [$locale]');
          expect(names(resolved), containsAll(expectedPlaceholders),
              reason: '$key [$locale] mất placeholder');
        }
        // Locale ngoài pack rơi về en, không bao giờ về vi (rule #5).
        expect(AppUITranslations.translate(key, 'fr'), en);
        expect(AppUITranslations.translate(key, 'vi'), key);
      }
    });

    test('template {valueN} nội suy đúng qua AppUITranslations', () {
      expect(
        AppUITranslations.translate(
          '≈ 5.8 GB RAM đỉnh (ước tính) · 4466 MB tải',
          'zh',
        ),
        '≈ 5.8 GB 峰值内存（估算）· 4466 MB 下载',
      );
      expect(
        AppUITranslations.translate(
          '≈ 5.8 GB RAM đỉnh (ước tính) · 4466 MB tải',
          'en',
        ),
        '≈ 5.8 GB peak RAM (estimated) · 4466 MB download',
      );
      expect(
        AppUITranslations.translate('File cần tải: a.gguf', 'ja'),
        'ダウンロード対象: a.gguf',
      );
    });

    test('không tự tải, không ẩn tooLarge, giữ SafeArea(top: false)', () {
      final src = File(_sheetPath).readAsStringSync();
      expect(src, contains('top: false,'));
      expect(src, contains('AiLocalModelCatalog.forProfile(profile)'));
      expect(src, contains('ListenableBuilder('));
      expect(src, contains('listenable: facade,'));
      expect(src, contains('if (bytes != null && bytes > 0)'));
      expect(src, contains('LaunchMode.externalApplication'));
      expect(src, contains('spec.verifiedSourceUrl'));
      expect(src, contains('blocked || sourceUrl == null'));
      expect(src, contains('URL nguồn: chưa xác minh'));

      // PSRC-253: app KHÔNG tự tải / tự import từ bảng chọn model.
      expect(src, isNot(contains('downloadModel(')));
      expect(src, isNot(contains('probeModelDownloadFit')));
      expect(src, isNot(contains('importModelFromUser')));
      expect(src, isNot(contains('defaultDownloadUrl')));
      expect(src, isNot(contains('/resolve/main/')));
      expect(src, isNot(contains('guaranteedSafe: true')));
      // Không lọc bỏ model bị chặn khỏi danh sách render.
      expect(src, isNot(contains('.where(')));
      expect(src, isNot(contains('if (!blocked)')));
      expect(src, isNot(contains('if (!verdict.isBlocked)')));
    });
  });
}

void main() {
  registerAiModelOptionsSheetTests();
}
