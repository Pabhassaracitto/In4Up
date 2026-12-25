// test/vocabulary/vocab_image_url_wiring_test.dart — VOCAB-IMG-002
//
// Vì sao test này tồn tại (vá lỗi thật, 2026-12-09):
//
//   Nhánh `arena/2950fe23-in4up` thêm `VocabImagePicker` vào HAI sheet lưu từ và
//   thêm field `imageUrl` vào `VocabQuickSaveData`. Nhưng **4/5 call site không
//   đọc field đó** (Cabin · PDF · Web · Đọc từ): người dùng chọn ảnh, bấm Lưu,
//   ảnh bị bỏ im lặng — không exception, không log, CI xanh.
//
//   Test này khoá đúng hợp đồng đó bằng phân tích tĩnh trên MÃ NGUỒN, vì:
//     · chạy được ở nơi không có Flutter SDK (cùng cách `design_lint` làm),
//     · không cần dựng provider/Firestore giả cho 4 màn khác nhau,
//     · bắt được chính xác lỗi "thêm field nhưng quên nối" — lỗi mà test widget
//       đơn lẻ không thấy vì mỗi màn có test riêng.
//
//   Nếu sau này ai thêm call site `VocabQuickSaveSheet.show` thứ 6 mà quên nối
//   ảnh, test này đỏ ngay.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Mọi call site gọi `VocabQuickSaveSheet.show` phải nằm trong danh sách này,
/// kèm lý do hợp lệ nếu KHÔNG nối ảnh. Thêm call site mới ⇒ cập nhật danh sách.
const Map<String, String> _expectedCallSites = <String, String>{
  'lib/features/cabin/widgets/cabin_vocab_action.dart': 'nối qua savedWord.id',
  'lib/features/pdf_reader/widgets/pdf_word_tap_sheet.dart': 'nối qua entry.id',
  'lib/features/web_reader/widgets/web_word_tap_sheet.dart':
      'nối qua imageUrl: trong controller',
  'lib/screens/read_mode/sheets/word_actions_sheet.dart':
      'nối qua savedEntry.id',
  'lib/widgets/selection_save_sheet.dart': 'nối ngay sau khi lưu',
};

/// Các file nguồn có thể chứa call site.
List<File> _dartFilesUnder(String root) {
  final dir = Directory(root);
  if (!dir.existsSync()) return const <File>[];
  return dir
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
}

void main() {
  group('VOCAB-IMG-002 — ảnh chọn trong sheet phải thật sự được lưu', () {
    test('mọi call site VocabQuickSaveSheet.show đều nối ảnh', () {
      final files = <File>[
        ..._dartFilesUnder('lib/features'),
        ..._dartFilesUnder('lib/screens'),
        ..._dartFilesUnder('lib/widgets'),
      ];
      expect(files, isNotEmpty,
          reason: 'không quét được lib/ — chạy test từ gốc repo');

      final offenders = <String>[];
      final found = <String>{};

      for (final f in files) {
        final src = f.readAsStringSync();
        if (!src.contains('VocabQuickSaveSheet.show')) continue;
        final rel = f.path.replaceAll('\\', '/');
        found.add(rel);

        // Call site hợp lệ khi file có tham chiếu tới imageUrl trong cùng file
        // (đọc từ details.imageUrl, hoặc truyền imageUrl: xuống tầng dưới).
        if (!src.contains('imageUrl')) {
          offenders.add('$rel — gọi VocabQuickSaveSheet.show nhưng KHÔNG '
              'tham chiếu imageUrl ⇒ ảnh người dùng chọn sẽ bị bỏ im lặng');
        }
      }

      expect(offenders, isEmpty,
          reason: 'Các call site quên nối ảnh:\n${offenders.join('\n')}');

      // Không cho call site biến mất âm thầm (bị xoá hoặc đổi tên hàm).
      expect(found.containsAll(_expectedCallSites.keys), isTrue,
          reason: 'Thiếu call site đã biết: '
              '${_expectedCallSites.keys.where((k) => !found.contains(k)).join(', ')}');
    });

    test('VocabQuickSaveData mang ảnh ra khỏi sheet', () {
      final src =
          File('lib/widgets/vocab_quick_save_sheet.dart').readAsStringSync();
      // Field phải tồn tại trên lớp dữ liệu trả về…
      expect(src.contains('final String? imageUrl;'), isTrue,
          reason: 'VocabQuickSaveData mất field imageUrl');
      // …và phải được GÁN, không chỉ khai báo suông.
      expect(RegExp(r'imageUrl:\s*_imageUrl').hasMatch(src), isTrue,
          reason: 'VocabQuickSaveData không được gán imageUrl: _imageUrl ⇒ '
              'ảnh chọn trong sheet không bao giờ ra tới call site');
    });

    test('picker ảnh thật sự có mặt trong cả hai sheet lưu từ', () {
      for (final path in const <String>[
        'lib/widgets/vocab_quick_save_sheet.dart',
        'lib/widgets/selection_save_sheet.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src.contains('VocabImagePicker('), isTrue,
            reason: '$path thiếu VocabImagePicker');
        expect(src.contains('updateImageUrl') || src.contains('onImageChanged'),
            isTrue,
            reason: '$path có picker nhưng không có đường ghi ảnh');
      }
    });

    test('test cũ dựng sheet ở khung cao hơn trước khi tìm TextField', () {
      final src = File('test/vocabulary/vocab_quick_save_forms_test.dart')
          .readAsStringSync();
      // Bài học từ job đỏ vocabulary-form-regressions (2 lần liên tiếp):
      //   · lần 1 — tưởng chỉ cần ensureVisible. SAI.
      //   · nguyên nhân thật — sheet dựng field trong `ListView(children:)`,
      //     ListView chỉ dựng phần tử TRONG viewport. Picker ảnh 120px chèn
      //     lên đầu danh sách đẩy TextField ra ngoài ⇒ widget không tồn tại ⇒
      //     `find.byType(TextField).first` ném StateError.
      // ⇒ phải nâng surface size. Test này khoá lại để không ai gỡ ra.
      final matches =
          RegExp(r'setSurfaceSize\(const Size\(800, 1400\)\)').allMatches(src);
      expect(matches.length, greaterThanOrEqualTo(2),
          reason: 'thiếu setSurfaceSize cho cả hai test — ListView sẽ không '
              'dựng TextField nằm ngoài viewport 800x600');
    });
  });
}
