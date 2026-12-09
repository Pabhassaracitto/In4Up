import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/settings/stt_model_settings_screen.dart';
import 'package:in4up_stt/sherpa_model_manager.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Documents extends PathProviderPlatform {
  _Documents(this.path);
  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  testWidgets('JA+EN 438MB: xác nhận trước khi tải, Huỷ không tải',
      (tester) async {
    final dir = await Directory.systemTemp.createTemp('zipformer_confirm_');
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Documents(dir.path);
    addTearDown(() async {
      PathProviderPlatform.instance = previous;
      await dir.delete(recursive: true);
    });
    final manager = SherpaModelManager();
    await manager.initialize();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: SingleChildScrollView(
          child: sherpaAsrCardForTesting(['asr-ja-en']),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(manager.asrInfo.stateFor('asr-ja-en').isDownloading, isFalse);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Tải về'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('438MB'), findsWidgets);
    expect(find.textContaining('Model lớn:'), findsOneWidget);
    expect(manager.asrInfo.stateFor('asr-ja-en').isDownloading, isFalse);
    await tester.tap(find.widgetWithText(TextButton, 'Huỷ'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(manager.asrInfo.stateFor('asr-ja-en').isDownloading, isFalse);

    // ZH is CTC, which the current transducer-only engine cannot load.
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: SingleChildScrollView(
          child: sherpaAsrCardForTesting(['asr-zh-small-int8']),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    // Thẻ ZH: mọi nút tải/import phải BỊ KHOÁ vì archive là CTC mà engine
    // hiện chỉ nhận bộ transducer (encoder+decoder+joiner).
    final zhDownload = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Tải về'),
    );
    expect(zhDownload.onPressed, isNull);
    await tester.scrollUntilVisible(
      find.text('Định dạng này chưa được hỗ trợ'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Định dạng này chưa được hỗ trợ'), findsOneWidget);
  });

  // HỒI QUY THẬT (2026-12-09): `sherpa-onnx-zipformer-ru-int8-2025-04-20`
  // chứa token `ru` — một ngôn ngữ châu Âu — nên nhánh nhận diện Parakeet
  // (heuristic theo token ngôn ngữ) từng nhận nhầm bundle này thành Parakeet.
  // Nay khớp TÊN BUNDLE đứng trước mọi heuristic. Không có test này thì lỗi
  // quay lại mà không ai thấy.
  test('RU bundle khớp đúng asr-ru-int8, KHÔNG bị nhận nhầm Parakeet', () {
    const bundleStem = 'sherpa-onnx-zipformer-ru-int8-2025-04-20';
    final matched = SherpaModelManager.matchAsrProfile(
      isStreaming: false,
      encoderPath: '/models/$bundleStem/encoder.int8.onnx',
      folderName: bundleStem,
      bundleDir: '/models/$bundleStem',
    );
    expect(matched, isNotNull);
    expect(matched!.id, 'asr-ru-int8',
        reason: 'bundle RU bị nhận nhầm thành ${matched.id} — kiểm thứ tự '
            'khớp tên bundle so với heuristic Parakeet trong matchAsrProfile');
    expect(matched.family, isNot(SherpaAsrFamily.parakeet));
  });

  test('ZH bundle khớp asr-zh-small-int8 (CTC — UI sẽ khoá tải)', () {
    const stem = 'sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16';
    final matched = SherpaModelManager.matchAsrProfile(
      isStreaming: false,
      encoderPath: '/models/$stem/model.int8.onnx',
      folderName: stem,
      bundleDir: '/models/$stem',
    );
    expect(matched?.id, 'asr-zh-small-int8');
  });

  test('JA+EN bundle khớp asr-ja-en và tự bật cờ model lớn', () {
    const stem = 'sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17';
    final matched = SherpaModelManager.matchAsrProfile(
      isStreaming: false,
      encoderPath: '/models/$stem/encoder.int8.onnx',
      folderName: stem,
      bundleDir: '/models/$stem',
    );
    expect(matched?.id, 'asr-ja-en');
    expect(matched!.approxSizeMB, greaterThanOrEqualTo(300));
    expect(matched.isLargeDownload, isTrue,
        reason: 'JA+EN 438MB phải hỏi xác nhận trước khi tải');
  });
}
