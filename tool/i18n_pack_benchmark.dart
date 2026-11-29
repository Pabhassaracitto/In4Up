// tool/i18n_pack_benchmark.dart
//
// P1-3 (OPT-001) — benchmarkpack bản địa i18n. Mục tiêu: có dữ liệu thực tế
// để quyết định (qua ADR) có nên chuyển `generated_priority_native_pack.dart`
// (40,1K dòng) + `generated_ui_translations.dart` (27,5K dòng) sang asset JSON
// tải lazy theo locale, hay giữ nguyên compiled-in.
//
// Chạy trên máy có Flutter (sandbox CI/máy chủ):
//   flutter pub get
//   dart run tool/i18n_pack_benchmark.dart
//
// Kết quả in bảng: từng locale, thời gian translate N lần, và tổng kích thước
// tĩnh của các pack Dart (ước lượng bộ nhớ khi nạp).

import 'dart:io';

import 'package:in4up/core/language/app_ui_translations.dart';

const int _sampleSize = 2000;

/// Mẫu key chrome — lấy từ ARB app_en (nếu không có dùng source text).
final List<String> _samples = const [
  'settings', 'settings_title', 'library', 'listen', 'read', 'understand',
  'write', 'remember', 'home', 'search', 'cancel', 'confirm', 'save',
  'delete', 'edit', 'add', 'import', 'export', 'share', 'play', 'pause',
  'stop', 'next', 'previous', 'speed', 'voice', 'model', 'download',
];

Future<void> main() async {
  final dir = Directory('lib/l10n');
  final locales = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.arb') && f.uri.pathSegments.last.startsWith('app_'))
      .map((f) => f.uri.pathSegments.last.replaceAll('app_', '').replaceAll('.arb', ''))
      .toList()
      ..sort();

  print('=== I4U i18n pack benchmark (${DateTime.now()}) ===');
  print('locales: ${locales.length}');

  // Kích thước tĩnh: tổng độ dài string literal trong các pack Dart.
  final packFiles = <String>[
    'lib/core/language/generated_priority_native_pack.dart',
    'lib/core/language/generated_ui_translations.dart',
    'lib/core/language/generated_legacy_ui_fallbacks.dart',
    'lib/core/language/priority_ui_overrides.dart',
  ];
  var totalChars = 0;
  for (final f in packFiles) {
    final exists = File(f).existsSync();
    if (!exists) continue;
    final text = File(f).readAsStringSync();
    final chars = text.length;
    totalChars += chars;
    print('  $f: $chars chars (${(chars / 1024 / 1024).toStringAsFixed(1)} MB source)');
  }
  print('  tổng source pack Dart: $totalChars chars');

  // 预热 (JIT) — không tính vào kết quả.
  for (var i = 0; i < 100; i++) {
    AppUITranslations.translate(_samples[i % _samples.length], 'en');
  }

  print('\nlocale   translate(${_sampleSize})  per-call  verdict');
  print('------------------------------------------------');
  for (final locale in locales) {
    final sw = Stopwatch()..start();
    for (var i = 0; i < _sampleSize; i++) {
      AppUITranslations.translate(
        _samples[i % _samples.length],
        locale,
      );
    }
    sw.stop();
    final perCallUs = (sw.elapsedMicroseconds / _sampleSize).round();
    // Đánh giá sơ: >50µs/call ⇒ đáng xem lazy; <10µs ⇒ giữ compiled-in.
    final verdict = perCallUs > 50
        ? 'CANDIDATE lazy'
        : (perCallUs > 10 ? 'watch' : 'keep compiled-in');
    print('$locale  ${sw.elapsedMilliseconds.toString().padLeft(5)} ms  '
        '${perCallUs.toString().padLeft(5)} µs  $verdict');
  }

  print('\nKết luận đề xuất (quyết định chính thức qua ADR):');
  print('  - Nếu đa số locale < 10µs/call: giữ compiled-in (không đổi).');
  print('  - Nếu locale nặng > 50µs/call: đề xuất chuyển pack sang asset JSON');
  print('    tải lazy theo locale, giữ contract AppUITranslations phía trên.');
}
