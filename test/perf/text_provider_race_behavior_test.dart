// test/perf/text_provider_race_behavior_test.dart
//
// PERF-001-D — **TEST HÀNH VI** cho race "nạp tài liệu chồng nhau"
// (HUB rà PR #422 yêu cầu: test bằng `Completer`/đảo thứ tự trên provider
// thật, không chỉ source-scan hay bộ đếm độc lập).
//
// Kịch bản được kiểm ở đây là đúng ca HUB nêu:
//   A = `loadTextFile()` đang chờ I/O/isolate (chậm)
//   B = người dùng thay tài liệu qua CỬA KHÁC (`loadFromString`, file khác,
//       `clearText`, đổi cấu hình tách dòng) — xảy ra TRƯỚC khi A xong
//   ⇒ sau khi A hoàn tất, tài liệu phải là **B**, A trả `false` và KHÔNG ghi
//   đè `fullText` / `currentTextPath`.
//
// Vì sao tất định: `loadTextFile()` dừng ở `await` ĐẦU TIÊN (exists/đọc file),
// nên mọi lệnh B dưới đây chạy xong trước khi A kịp chạm state — không phụ
// thuộc tốc độ máy, không `sleep`, không đo thời gian.
//
// Chạy:  flutter test test/perf/text_provider_race_behavior_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/providers/text_provider.dart';

void main() {
  // TextProvider → StorageService (Hive) ghi `last_text_path` sau khi commit.
  // Mở box trong thư mục tạm để không cần plugin và không đụng dữ liệu thật.
  late Directory hiveDir;
  late Directory workDir;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('in4up_perf_hive');
    Hive.init(hiveDir.path);
    await Hive.openBox('settings');
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) hiveDir.deleteSync(recursive: true);
  });

  setUp(() async {
    workDir = await Directory.systemTemp.createTemp('in4up_perf_doc');
  });

  tearDown(() {
    if (workDir.existsSync()) workDir.deleteSync(recursive: true);
  });

  File writeFile(String name, String content) {
    final file = File('${workDir.path}/$name');
    file.writeAsStringSync(content);
    return file;
  }

  test('file A (chậm) → `loadFromString` B TRƯỚC khi A xong ⇒ B thắng', () async {
    final provider = TextProvider();
    final fileA = writeFile('a.txt', 'NỘI DUNG A\nDòng 2 của A');

    final pending = provider.loadTextFile(fileA.path); // dừng ở await đầu
    provider.loadFromString('NỘI DUNG B'); // thay tài liệu ngay sau đó

    expect(await pending, isFalse, reason: 'lượt nạp cũ phải bị bỏ, không commit');
    expect(provider.fullText.trim(), 'NỘI DUNG B');
    expect(provider.currentTextPath, isNull,
        reason: 'path của A không được ghi đè metadata của B');
  });

  test('file A (.txt) → file B (.md) khác loại ⇒ B thắng, path là của B',
      () async {
    final provider = TextProvider();
    final fileA = writeFile('a.txt', 'A');
    final fileB = writeFile('b.md', '# Tiêu đề B\n\nNội dung B');

    final pendingA = provider.loadTextFile(fileA.path);
    final pendingB = provider.loadTextFile(fileB.path);

    expect(await pendingA, isFalse, reason: 'A đã bị vượt ⇒ không commit');
    expect(await pendingB, isTrue, reason: 'B là lượt mới nhất ⇒ commit');
    expect(provider.fullText, contains('Nội dung B'));
    expect(provider.currentTextPath, fileB.path,
        reason: 'metadata phải là của B, không bị A ghi đè');
  });

  test('file A (chậm) → `clearText()` ⇒ tài liệu vẫn RỖNG sau khi A xong',
      () async {
    final provider = TextProvider();
    final fileA = writeFile('a.txt', 'A sống lại?');

    final pending = provider.loadTextFile(fileA.path);
    provider.clearText();

    expect(await pending, isFalse);
    expect(provider.fullText.trim(), isEmpty,
        reason: 'file cũ không được "sống lại" sau khi người dùng đã xoá');
    expect(provider.currentTextPath, isNull);
  });

  test('đổi cấu hình tách dòng GIỮA lúc nạp ⇒ vẫn đúng nội dung, không lỗi',
      () async {
    final provider = TextProvider();
    final fileA = writeFile('a.txt', 'Câu một. Câu hai. Câu ba.');

    expect(provider.useAutoSplit, isTrue, reason: 'mặc định đang bật');
    final pending = provider.loadTextFile(fileA.path);
    provider.toggleAutoSplit(false); // người dùng đổi cấu hình giữa chừng

    expect(await pending, isTrue, reason: 'đổi cấu hình không làm hỏng lượt nạp');
    expect(provider.useAutoSplit, isFalse);
    expect(provider.fullText, contains('Câu một'));
  });

  test('khoẻ mạnh: nạp file MỘT mình vẫn commit như trước (không hồi quy)',
      () async {
    // Chống "sửa quá tay": cổng thế hệ không được chặn lượt nạp bình thường.
    final provider = TextProvider();
    final file = writeFile('ok.txt', 'Dòng 1\nDòng 2');

    expect(await provider.loadTextFile(file.path), isTrue);
    expect(provider.fullText, contains('Dòng 1'));
    expect(provider.currentTextPath, file.path);
    expect(provider.lines.length, greaterThanOrEqualTo(2));
  });
}
