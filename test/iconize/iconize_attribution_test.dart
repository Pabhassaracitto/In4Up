// ICONIZE-001 — nghiệm thu HUB #355 vòng 2 mục 5: ghi công phải MỞ ĐƯỢC
// và ĐỌC ĐƯỢC từ UI thật (sheet mật độ → hàng "Nguồn icon & giấy phép"),
// đủ 4 khoản của assets/iconize/ATTRIBUTION.md: Twemoji CC-BY 4.0,
// Lancaster 2020 (CC BY 4.0) + WordNet 3.0, CLDR build-only, ảnh cá nhân on-device.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/iconize/widgets/iconize_attribution.dart';
import 'package:in4up/features/iconize/widgets/iconize_density_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(const {});
  });

  Widget host() => MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => IconizeDensitySheet.show(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

  testWidgets('mở sheet mật độ → hàng ghi công → body đọc được đủ 4 khoản',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Hàng ghi công có mặt trong sheet mật độ.
    final creditRow = find.byIcon(Icons.workspace_premium_outlined);
    expect(creditRow, findsOneWidget);

    // Sheet có thể cao hơn viewport test — kéo hàng vào tầm trước khi tap.
    await tester.ensureVisible(creditRow);
    await tester.pumpAndSettle();
    await tester.tap(creditRow);
    await tester.pumpAndSettle();

    expect(find.byType(IconizeAttributionBody), findsOneWidget);
    // 4 khoản bắt buộc — khớp chuỗi ổn định mọi locale.
    expect(find.textContaining('Twemoji'), findsWidgets);
    expect(find.textContaining('CC-BY 4.0'), findsWidgets);
    expect(find.textContaining('Lancaster'), findsOneWidget);
    expect(find.textContaining('WordNet'), findsOneWidget);
    expect(find.textContaining('CLDR'), findsOneWidget);
    // 2 link chip (trang Twemoji + giấy phép) hiển thị.
    expect(find.byIcon(Icons.open_in_new_rounded), findsNWidgets(2));
  });

  testWidgets('IconizeAttributionBody nhúng độc lập (sẵn cho màn About sau)',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: IconizeAttributionBody(),
      )),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lancaster'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
