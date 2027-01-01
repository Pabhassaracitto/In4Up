// lib/features/epub_reader/services/epub_position_store.dart
//
// READER-EPUB-001 — Vị trí đọc EPUB, giữ qua đóng/mở app.
//
// Khoá theo dấu vân tay nội dung chứ không theo đường dẫn: đổi tên tệp, chép
// sang chỗ khác hay nhập lại cùng cuốn sách vẫn quay về đúng chỗ. Chỉ lưu số và
// đường dẫn chương bên trong gói, không lưu chữ của sách.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class EpubReadingPosition {
  const EpubReadingPosition({
    required this.chapterIndex,
    required this.chapterPath,
    required this.block,
    required this.alignment,
    this.updatedAt = 0,
  });

  final int chapterIndex;

  /// Dùng để tìm lại chương nếu thứ tự spine đổi.
  final String chapterPath;

  /// Khối đầu tiên còn thấy trên màn hình.
  final int block;

  /// Mép trên của khối đó, tính theo tỉ lệ chiều cao vùng đọc (âm khi đã cuộn
  /// qua một phần khối).
  final double alignment;

  final int updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'chapter': chapterIndex,
        'path': chapterPath,
        'block': block,
        'align': alignment,
        'at': updatedAt,
      };

  static EpubReadingPosition? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final chapter = raw['chapter'];
    final block = raw['block'];
    if (chapter is! num || block is! num || chapter < 0 || block < 0) {
      return null;
    }
    final alignment = raw['align'];
    final updatedAt = raw['at'];
    final path = raw['path'];
    return EpubReadingPosition(
      chapterIndex: chapter.toInt(),
      chapterPath: path is String ? path : '',
      block: block.toInt(),
      alignment: alignment is num && alignment.isFinite
          ? alignment.toDouble().clamp(-20.0, 1.0).toDouble()
          : 0,
      updatedAt: updatedAt is num ? updatedAt.toInt() : 0,
    );
  }
}

class EpubPositionStore {
  const EpubPositionStore();

  static const String _key = 'epub_reader.positions.v1';
  static const int _maxBooks = 200;

  Future<EpubReadingPosition?> load(String fingerprint) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return EpubReadingPosition.fromJson(
        _decode(prefs.getString(_key))[fingerprint],
      );
    } catch (_) {
      return null; // Vị trí là phụ trợ: lỗi thì mở từ đầu, không chặn đọc.
    }
  }

  Future<void> save(String fingerprint, EpubReadingPosition position) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final all = _decode(prefs.getString(_key))
        ..remove(fingerprint)
        ..[fingerprint] = position.toJson();
      while (all.length > _maxBooks) {
        all.remove(all.keys.first); // Map giữ thứ tự: phần tử đầu là cũ nhất.
      }
      await prefs.setString(_key, jsonEncode(all));
    } catch (_) {
      // Không ghi được vị trí thì vẫn đọc tiếp bình thường.
    }
  }

  static Map<String, Object?> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return <String, Object?>{};
    final decoded = jsonDecode(raw);
    return decoded is Map
        ? Map<String, Object?>.from(decoded)
        : <String, Object?>{};
  }
}
