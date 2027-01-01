// lib/features/sheets/services/xlsx_grid_opener.dart
//
// PLAN-065 Phase 2 lát S4 — cổng mở file `.xlsx` cho lưới chỉ-đọc.
//
// Tách riêng khỏi `xlsx_document.dart` để reader thuần (không dart:io) test
// được trên mọi nền tảng; file này là chỗ duy nhất chạm đĩa.
//
// Kỷ luật: path phải TUYỆT ĐỐI. Engine từ chối path tương đối
// (`MobileSession.open`) và cả app đã theo quy ước đó (INV-2 của PLAN-065);
// lưới Dart cũng chặn ở cổng vào thay vì âm thầm mở file sai chỗ.

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'xlsx_document.dart';

/// Cổng mở workbook của màn lưới — test giả lập được, không cần đĩa.
typedef SheetsGridOpener = Future<XlsxDocument?> Function(String path);

/// Đọc và phân tích workbook tại [path] (tuyệt đối).
///
/// Trả null khi file không tồn tại, rỗng, hoặc không phải workbook đọc được
/// ⇒ tầng gọi hiện trạng thái "không đọc được". Ném [ArgumentError] khi
/// [path] tương đối — kỷ luật path tuyệt đối, không tự suy thư mục hiện hành.
Future<XlsxDocument?> openXlsxGridDocument(String path) async {
  if (!p.isAbsolute(path)) {
    throw ArgumentError.value(path, 'path', 'Đường dẫn xuống engine phải tuyệt đối');
  }
  final file = File(path);
  if (!await file.exists()) return null;
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) return null;
  return XlsxDocument.decode(Uint8List.fromList(bytes), path: path);
}
