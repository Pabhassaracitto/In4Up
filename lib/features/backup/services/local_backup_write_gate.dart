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
//   2. [_active] theo dõi TẤT CẢ thao tác đang bay (tập future), nên một lượt
//      nhanh kết thúc trước không bao giờ làm mất dấu một lượt chậm hơn bắt
//      đầu trước đó. [runRestore] chờ toàn bộ snapshot [_active] rồi mới chạy.
//   3. Thao tác khôi phục (`putIfAbsent`, `deleteIfMatches`) đi qua
//      [LocalBackupWriteGate.runRestore]: đồng thời đóng cổng để mọi lượt ghi
//      thường đến sau phải xếp hàng; kiểm tra rồi gọi `Box.put` / `Box.delete`
//      LIỀN NHAU, KHÔNG `await` ở giữa (Hive mở `keystore.beginTransaction`
//      đồng bộ ngay khi gọi), nên không thao tác nào chen vào được.
//   4. Khi KHÔNG có khôi phục giữ cổng, [run] khởi động lượt ghi thường ĐỒNG
//      BỘ (y hệt hành vi Hive gốc) để không trì hoãn lời gọi `unawaited` hiện
//      có; chỉ xếp hàng khi có khôi phục đang chạy/chờ.
//   5. Lỗi của thao tác nào chỉ trả về caller đó; future theo dõi trong cổng
//      luôn kết thúc bình thường ⇒ không làm kẹt cổng hay treo restore sau.
//
// Nếu luồng ghi mới vào 5 kho này bỏ qua cổng, cam kết «chỉ thêm mới, không
// ghi đè / không xoá nhầm» không còn được chứng minh.

library;

import 'package:hive/hive.dart';

class LocalBackupWriteGate {
  LocalBackupWriteGate._();

  static final LocalBackupWriteGate instance = LocalBackupWriteGate._();

  /// Tập TOÀN BỘ thao tác đã bắt đầu nhưng chưa hoàn tất (kể cả lỗi).
  final Set<Future<void>> _active = <Future<void>>{};

  /// Hàng đợi các lượt khôi phục: khác `null` khi có khôi phục đang chạy/chờ.
  Future<void>? _restoreTail;

  Future<T> _call<T>(Future<T> Function() action) async => action();

  /// Bắt đầu [action] NGAY (đồng bộ tới lệnh đầu tiên của action) và theo dõi
  /// đến khi hoàn tất; lỗi vẫn ném cho caller nhưng không làm kẹt cổng.
  Future<T> _begin<T>(Future<T> Function() action) {
    final result = _call(action);
    final done = result.then((_) {}, onError: (_) {});
    _active.add(done);
    done.then((_) => _active.remove(done));
    return result;
  }

  /// Chờ TOÀN BỘ thao tác đang chạy (và mọi lượt khôi phục trước đó), rồi
  /// giữ cổng loại trừ với mọi lượt ghi thường đến sau cho tới khi xong.
  Future<T> runRestore<T>(Future<T> Function() action) {
    final previous = _restoreTail;
    final Future<void> waitAll = previous == null
        ? _waitSnapshot()
        : previous.then((_) => _waitSnapshot());
    final result = waitAll.then((_) => _begin(action));
    final barrier = result.then((_) {}, onError: (_) {});
    _restoreTail = barrier;
    barrier.then((_) {
      if (identical(_restoreTail, barrier)) _restoreTail = null;
    });
    return result;
  }

  Future<void> _waitSnapshot() {
    final pending = List<Future<void>>.of(_active);
    return pending.isEmpty ? Future<void>.value() : Future.wait(pending);
  }

  /// Lượt ghi thường: chạy ngay nếu không có khôi phục, nếu không xếp sau cổng.
  Future<T> run<T>(Future<T> Function() action) {
    final barrier = _restoreTail;
    return barrier == null ? _begin(action) : barrier.then((_) => run(action));
  }

  /// Ghi có kiểm soát, dùng cho mọi luồng ghi ngoài khôi phục.
  Future<void> put(Box<dynamic> box, Object key, Object? value) =>
      run(() => box.put(key, value));

  Future<void> delete(Box<dynamic> box, Object key) =>
      run(() => box.delete(key));

  Future<void> clear(Box<dynamic> box) => run(() => box.clear());
}
