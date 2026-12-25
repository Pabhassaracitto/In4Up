// lib/features/backup/services/local_backup_write_gate.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Cổng loại trừ ghi đồng thời giữa khôi phục
// cục bộ và MỌI luồng ghi khác vào 5 kho Hive được phép (`vocabulary_v2`,
// `concept_nodes_v1`, `saved_words`, `vocabulary_meta`, `settings`).
//
// Hive 2.2.3 không có `putIfAbsent` nguyên tử và không chia sẻ box giữa các
// isolate. Trong một isolate, tính nguyên tử được bảo đảm bằng:
//   1. Mọi luồng ghi vào 5 kho này (VocabProvider / StorageService /
//      VocabSyncService) đi qua [LocalBackupWriteGate.run].
//   2. Thao tác khôi phục (`putIfAbsent`, `deleteIfMatches`) đi qua
//      [LocalBackupWriteGate.runRestore]: chờ mọi lượt ghi đã bắt đầu xong,
//      đồng thời đóng cổng để mọi lượt ghi đến sau phải xếp hàng.
//   3. Bên trong vùng khoá, kiểm tra rồi gọi `Box.put` / `Box.delete` LIỀN NHAU,
//      KHÔNG `await` ở giữa: Hive mở `keystore.beginTransaction` đồng bộ ngay
//      khi gọi, nên không thao tác nào chen được vào giữa hai bước.
//   4. Khi KHÔNG có khôi phục nào đang giữ cổng, [run] khởi động lượt ghi thường
//      ĐỒNG BỘ (y hệt hành vi Hive gốc) để không trì hoãn các lời gọi
//      `unawaited` hiện có; chỉ xếp hàng khi có khôi phục đang chạy/chờ.
//
// Nếu luồng ghi mới vào 5 kho này bỏ qua cổng, cam kết «chỉ thêm mới, không
// ghi đè / không xoá nhầm» không còn được chứng minh.

library;

import 'package:hive/hive.dart';

class LocalBackupWriteGate {
  LocalBackupWriteGate._();

  static final LocalBackupWriteGate instance = LocalBackupWriteGate._();

  /// Hoàn tất của mọi lượt ghi đã bắt đầu hoặc đang xếp hàng.
  Future<void> _inFlight = Future<void>.value();

  /// Khác `null` khi có thao tác khôi phục đang chạy/chờ: mọi lượt ghi thường
  /// đến sau phải chờ cổng này.
  Future<void>? _restoreBarrier;

  Future<T> _call<T>(Future<T> Function() action) async => action();

  /// Thao tác nguyên tử của khôi phục: chờ mọi lượt ghi trước đó, rồi giữ cổng
  /// loại trừ với mọi lượt ghi đến sau cho tới khi hoàn tất.
  Future<T> runRestore<T>(Future<T> Function() action) {
    final result = _inFlight.then((_) => _call(action));
    final tail = result.then((_) {}, onError: (_) {});
    _inFlight = tail;
    _restoreBarrier = tail;
    tail.whenComplete(() {
      if (identical(_restoreBarrier, tail)) _restoreBarrier = null;
    });
    return result;
  }

  /// Lượt ghi thường: chạy ngay nếu không có khôi phục, nếu không xếp sau cổng.
  Future<T> run<T>(Future<T> Function() action) {
    final barrier = _restoreBarrier;
    final Future<T> result =
        barrier == null ? _call(action) : barrier.then((_) => run(action));
    _inFlight = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Ghi có kiểm soát, dùng cho mọi luồng ghi ngoài khôi phục.
  Future<void> put(Box<dynamic> box, Object key, Object? value) =>
      run(() => box.put(key, value));

  Future<void> delete(Box<dynamic> box, Object key) =>
      run(() => box.delete(key));

  Future<void> clear(Box<dynamic> box) => run(() => box.clear());
}
