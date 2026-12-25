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
}
