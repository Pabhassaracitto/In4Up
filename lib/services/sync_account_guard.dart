// lib/services/sync_account_guard.dart
//
// SYNC-OFFLINE-AUDIT-001 / issue #391 — dữ liệu học trên máy thuộc tài khoản nào.
//
// Từ vựng, Thuộc Lòng và cấu hình AI (gồm khoá API) nằm CHUNG một chỗ trên máy,
// không tách theo tài khoản. A đăng xuất rồi B đăng nhập thì phần A đang chờ
// đẩy, và cả khoá API của A, sẽ lên cloud của B. Lớp này ghi nhớ chủ của dữ
// liệu; tài khoản khác thì đồng bộ TẠM DỪNG cả hai chiều. Không xoá gì: chủ cũ
// đăng nhập lại là đồng bộ tiếp, hoặc người dùng tự xác nhận gộp.

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SyncAccountGuard extends ChangeNotifier {
  SyncAccountGuard._();
  static final SyncAccountGuard instance = SyncAccountGuard._();

  static const _kOwner = 'cloud_sync_owner_uid_v1';
  static const _kOwnerUnknown = 'cloud_sync_owner_unknown_v1';
  static const _kPostponed = 'cloud_sync_owner_postponed_uid_v1';

  /// UI hỏi người dùng ngay lần đầu một tài khoản bị chặn — đồng bộ dừng mà
  /// không ai biết thì cũng tệ như treo.
  VoidCallback? onFirstBlocked;

  /// Đã hỏi trong lần mở app này: ba dịch vụ cùng bị chặn thì chỉ hỏi một lần.
  String? _askedUid;

  /// [uid] có được gửi/nhận dữ liệu trên máy này không. Máy chưa từng đăng nhập
  /// thì gắn luôn cho [uid] — dữ liệu tạo lúc chưa đăng nhập đi theo lần đăng
  /// nhập đầu tiên, như trước nay.
  Future<bool> allows(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    // Từ đây tới lúc ghi chủ KHÔNG được có `await`: hai tài khoản hỏi cùng lúc
    // thì chỉ một được nhận.
    final owner = prefs.getString(_kOwner);
    if (owner == uid) return true;
    if (owner == null && !_wasSignedInBefore(prefs)) {
      return prefs.setString(_kOwner, uid);
    }
    final ask = onFirstBlocked;
    if (ask != null &&
        _askedUid != uid &&
        prefs.getString(_kPostponed) != uid) {
      _askedUid = uid;
      ask();
    }
    return false;
  }

  /// Người dùng chọn "Để sau": các lần mở app tới không tự hỏi [uid] nữa. Đồng
  /// bộ vẫn dừng, nhãn trạng thái vẫn mở được lời hỏi.
  Future<void> postpone(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPostponed, uid);
  }

  /// Bản app cũ không ghi chủ. Những dấu vết này chỉ có khi máy TỪNG đăng nhập,
  /// nhưng không cho biết là tài khoản nào ⇒ phải hỏi, không được đoán.
  bool _wasSignedInBefore(SharedPreferences prefs) =>
      (prefs.getBool(_kOwnerUnknown) ?? false) ||
      prefs.containsKey('ai_settings_last_synced_ms_v1') ||
      (Hive.isBoxOpen('vocab_sync_pending') &&
          Hive.box<String>('vocab_sync_pending').isNotEmpty);

  /// Gọi lúc mở app, trước khi đồng bộ chạy. Còn phiên đăng nhập [uid] mà chưa
  /// ghi chủ tức là vừa nâng cấp từ bản cũ. Phiên đó KHÔNG chứng minh dữ liệu
  /// là của [uid]: bản cũ có thể đã đổi từ A sang B khi còn hàng đợi của A.
  Future<void> noteRestoredSession(String? uid) async {
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_kOwner) == null) {
      await prefs.setBool(_kOwnerUnknown, true);
    }
  }

  /// Người dùng đã xác nhận gộp: từ nay dữ liệu trên máy thuộc [uid]. Quy tắc
  /// hoà giải vẫn như khi đồng bộ hai máy của cùng một tài khoản.
  Future<void> moveDataTo(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kOwner, uid);
    notifyListeners();
  }
}
