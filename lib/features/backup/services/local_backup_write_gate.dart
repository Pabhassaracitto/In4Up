// lib/features/backup/services/local_backup_write_gate.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Cổng tuần tự hoá MỌI lượt ghi vào 5 kho Hive
// mà khôi phục cục bộ được phép chạm tới (`vocabulary_v2`, `concept_nodes_v1`,
// `saved_words`, `vocabulary_meta`, `settings`).
//
// Vì Hive 2.2.3 không có `putIfAbsent` nguyên tử và không chia sẻ box giữa các
// isolate, tính loại trừ ghi đồng thời được bảo đảm bằng:
//   1. Mọi luồng ghi vào 5 kho này (kể cả VocabProvider / StorageService /
//      VocabSyncService) đi qua một hàng đợi khoá DUY NHẤT trong isolate.
//   2. Bên trong vùng khoá, `putIfAbsent` / `deleteIfMatches` kiểm tra rồi gọi
//      `Box.put` / `Box.delete` LIỀN NHAU, KHÔNG `await` ở giữa: Hive bắt đầu
//      `keystore.beginTransaction` đồng bộ ngay khi gọi, nên không tác vụ nào
//      có thể chen vào giữa hai bước.
//
// Nếu một luồng ghi mới được thêm vào mã nguồn mà bỏ qua cổng này, cam kết
// «chỉ thêm mới, không ghi đè / không xoá nhầm» không còn được chứng minh.

library;

import 'dart:async';

import 'package:hive/hive.dart';

class LocalBackupWriteGate {
  LocalBackupWriteGate._();

  static final LocalBackupWriteGate instance = LocalBackupWriteGate._();

  Future<void> _tail = Future<void>.value();

  /// Chạy [action] loại trừ với mọi lượt ghi khác đi qua cổng này (FIFO).
  /// Lỗi của lượt trước KHÔNG làm lỗi lượt sau; cổng luôn nhả khoá ở `finally`.
  Future<T> run<T>(Future<T> Function() action) {
    final release = Completer<void>();
    final previous = _tail;
    _tail = release.future;
    return previous.then((_) async {
      try {
        return await action();
      } finally {
        if (!release.isCompleted) release.complete();
      }
    });
  }

  /// Ghi có kiểm soát, dùng cho mọi luồng ghi ngoài khôi phục.
  Future<void> put(Box<dynamic> box, Object key, Object? value) =>
      run(() => box.put(key, value));

  Future<void> delete(Box<dynamic> box, Object key) =>
      run(() => box.delete(key));

  Future<void> clear(Box<dynamic> box) => run(() => box.clear());
}
