// lib/services/ai_settings_cloud_sync.dart
//
// API-SYNC-001 — đồng bộ "Server & API" (provider + routing + key) lên Firebase.
//
// Owner (2026-10-26): *"thiết lập 1 chỗ sync cấu hình API lên Firebase để sau
// khi đăng nhập ở máy khác/phiên khác là có luôn, không phải nhập lại key"*.
//
// Thiết kế (bám pattern Learn-by-heart / Vocab đã có trong repo):
//   • Doc: `users/{uid}/ai_settings/current`, field `payload` = JSON string
//     của [AiSettingsSnapshot] (cùng quy ước LHB/Vocab ⇒ dễ backup/đọc tay).
//   • Offline-first: user đổi cấu hình → store ghi SharedPreferences ngay;
//     ta đánh dấu dirty rồi push (debounce 3s) khi có mạng + đã đăng nhập.
//   • Hòa giải khi pull: `mergeAiSettings(local:, remote:)` per-provider LWW +
//     bia mộ ⇒ không mất provider vừa thêm, không "sống lại" provider đã xoá.
//   • Linux (không có plugin cloud_firestore) → [FirestoreRestClient] đúng như
//     LHB sync: cùng doc, cùng payload.
//
// BẢO MẬT: payload chứa apiKey (đúng yêu cầu "không phải nhập lại"), nên chỉ
// ghi vào `users/{uid}/...` (rules chặn đọc/ghi chéo user) và KHÔNG log body.

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';
import 'cloud_sync_queue.dart';
import 'firebase_rest_auth.dart';
import 'firestore_rest_client.dart';

/// Trạng thái đồng bộ (cho UI hiện "lần cuối đồng bộ").
enum AiSettingsSyncState { idle, syncing, ok, error, signedOut, otherAccount }

@immutable
class AiSettingsSyncStatus {
  final AiSettingsSyncState state;
  final DateTime? lastSyncedAt;
  final String? message;

  /// Lỗi do mạng — UI chỉ cần gợi ý thử lại, không cần chi tiết kỹ thuật.
  final bool isNetworkError;
  const AiSettingsSyncStatus({
    this.state = AiSettingsSyncState.idle,
    this.lastSyncedAt,
    this.message,
    this.isNetworkError = false,
  });

  AiSettingsSyncStatus copyWith({
    AiSettingsSyncState? state,
    DateTime? lastSyncedAt,
    String? message,
    bool? isNetworkError,
  }) =>
      AiSettingsSyncStatus(
        state: state ?? this.state,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        message: message ?? this.message,
        isNetworkError: isNetworkError ?? this.isNetworkError,
      );

}

/// Đồng bộ cấu hình AI với Firestore. Singleton — gọi được từ UI/main.
class AiSettingsCloudSync extends ChangeNotifier {
  AiSettingsCloudSync._();
  static final AiSettingsCloudSync instance = AiSettingsCloudSync._();

  static const _kLastSyncedMs = 'ai_settings_last_synced_ms_v1';
  static const _kDirty = 'ai_settings_dirty_v1';
  static const _collection = 'ai_settings';
  static const _docId = 'current';

  AiSettingsSyncStatus _status = const AiSettingsSyncStatus();
  AiSettingsSyncStatus get status => _status;

  Timer? _debounce;

  /// Tăng mỗi lần user đổi cấu hình — để một lần đẩy chỉ xoá dấu "chưa đẩy"
  /// khi trong lúc đẩy không có thay đổi mới.
  int _revision = 0;
  late final CloudSyncQueue _cloud = CloudSyncQueue(
    name: 'AiSettingsCloudSync',
    account: () => _uid,
    onPhase: _onPhase,
    onQueuedFlush: () => unawaited(syncNow()),
    onAccountMerged: () => unawaited(syncNow()),
  );
  String? _uid;
  StreamSubscription<AppUser?>? _authSub;
  bool _wired = false;
  FirebaseFirestore? _db;
  bool? _pluginOk;

  /// True khi plugin cloud_firestore khả dụng (Android/iOS/macOS/Windows/Web).
  /// Linux: plugin không tồn tại → REST.
  bool get hasPlugin {
    _pluginOk ??= _tryPlugin();
    return _pluginOk!;
  }

  bool _tryPlugin() {
    try {
      _db ??= FirebaseFirestore.instance;
      return true;
    } catch (e) {
      debugPrint('AiSettingsCloudSync: cloud_firestore không khả dụng ($e)');
      return false;
    }
  }

  static String _docPath(String uid) => 'users/$uid/$_collection/$_docId';

  AiSettingsSyncStatus _set(AiSettingsSyncStatus next) {
    _status = next;
    notifyListeners();
    return next;
  }

  /// Gắn vào `AuthService().authStateChanges` + hook `store.onChanged`.
  ///
  /// Gọi 1 lần trong `main.dart` sau `runApp`. Idempotent.
  void attach({AiProviderStore? store}) {
    if (_wired) return;
    _wired = true;
    final s = store ?? AiProviderStore.instance;

    s.onChanged = () => _schedulePush(s);

    _authSub = AuthService().authStateChanges.listen((user) {
      if (user == null) {
        _uid = null;
        _cloud.restart();
        _set(_status.copyWith(state: AiSettingsSyncState.signedOut));
        return;
      }
      if (_uid != user.uid) _cloud.restart();
      _uid = user.uid;
      // Đăng nhập (máy mới/phiên mới) ⇒ pull+merge NGAY, trước đó store vẫn
      // còn dữ liệu local nên UI không bị trống.
      unawaited(syncNow(store: s, pullFirst: true));
    });

    // Khôi phục trạng thái "lần cuối đồng bộ" để UI không hiện trống.
    SharedPreferences.getInstance().then((prefs) {
      final ms = prefs.getInt(_kLastSyncedMs);
      if (ms != null) {
        _set(_status.copyWith(
          lastSyncedAt: DateTime.fromMillisecondsSinceEpoch(ms),
        ));
      }
      if (prefs.getBool(_kDirty) ?? false) _schedulePush(s);
    });
  }

  void _schedulePush(AiProviderStore store) {
    _revision++;
    // Đánh dấu NGAY: app bị tắt trong lúc chờ debounce thì lần mở sau vẫn đẩy.
    unawaited(SharedPreferences.getInstance()
        .then((prefs) => prefs.setBool(_kDirty, true)));
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), () {
      if (_uid == null) return;
      if (_cloud.isBusy) {
        _cloud.queueFlush();
        return;
      }
      unawaited(syncNow(store: store));
    });
  }

  void _onPhase(CloudSyncPhase phase) {
    switch (phase) {
      case CloudSyncPhase.idle:
        break; // phiên mới/đăng xuất: nơi gọi tự đặt trạng thái
      case CloudSyncPhase.syncing:
        _set(_status.copyWith(state: AiSettingsSyncState.syncing));
      case CloudSyncPhase.success:
        _set(AiSettingsSyncStatus(
          state: AiSettingsSyncState.ok,
          lastSyncedAt: DateTime.now(),
        ));
      case CloudSyncPhase.otherAccount:
        _set(_status.copyWith(state: AiSettingsSyncState.otherAccount));
      case CloudSyncPhase.error:
        final error = _cloud.lastError;
        _set(AiSettingsSyncStatus(
          state: AiSettingsSyncState.error,
          lastSyncedAt: _status.lastSyncedAt,
          // Chi tiết kỹ thuật (không dịch) — UI ghép câu.
          message: error == null ? null : '$error',
          isNetworkError: isCloudNetworkError(error),
        ));
    }
  }

  /// Push (mặc định) hoặc pull-then-push. Luôn kết thúc: mất mạng thì trả
  /// trạng thái `error`, cấu hình trên máy và dấu "chưa đẩy" còn nguyên.
  Future<AiSettingsSyncStatus> syncNow({
    AiProviderStore? store,
    bool pullFirst = false,
  }) async {
    final s = store ?? AiProviderStore.instance;
    final uid = _uid;
    if (uid == null) {
      // Chuỗi hiển thị do UI dựng (rule vàng #5) — service chỉ trả trạng thái.
      return _set(_status.copyWith(state: AiSettingsSyncState.signedOut));
    }

    // Đăng nhập lúc mất mạng: chưa đọc được bản trên cloud thì lần đẩy đầu
    // tiên vẫn phải hòa giải trước, nếu không sẽ đè mất cấu hình máy khác.
    final pull = pullFirst || _cloud.needsPull;
    await _cloud.run(isPull: pull, (attempt) async {
      await s.ensureLoaded();
      if (hasPlugin) await attempt.settlePrevious();

      if (pull) {
        final remote = await attempt.wait(_read(uid));
        if (remote != null) {
          final merged = mergeAiSettings(
            local: s.snapshot(),
            remote: remote,
          );
          if (merged.changedLocally) {
            // touch:false — giữ nguyên mốc của bên mới hơn.
            await s.applySnapshot(merged.merged);
          }
        }
      }

      // Luôn push bản local (đã merge nếu pullFirst) ⇒ 2 máy hội tụ.
      final revision = _revision;
      final snapshot = s.snapshot();
      if (hasPlugin) {
        await attempt.commit(
          () => _write(uid, snapshot),
          onAcknowledged: () => _markPushed(revision),
        );
      } else {
        await attempt.wait(_write(uid, snapshot),
            limit: kCloudCollectionTimeout);
        await _markPushed(revision);
      }
      return CloudSyncPhase.success;
    });
    return _status;
  }

  Future<void> _markPushed(int revision) async {
    final prefs = await SharedPreferences.getInstance();
    if (revision == _revision) await prefs.setBool(_kDirty, false);
    await prefs.setInt(_kLastSyncedMs, DateTime.now().millisecondsSinceEpoch);
  }

  /// Pull thủ công (nút "Tải từ Firebase"): merge remote vào local rồi áp.
  Future<AiSettingsSyncStatus> pullNow({AiProviderStore? store}) =>
      syncNow(store: store, pullFirst: true);

  // ── Firestore I/O ───────────────────────────────────────────────────────

  Future<AiSettingsSnapshot?> _read(String uid) async {
    final path = _docPath(uid);
    Map<String, dynamic>? raw;
    if (hasPlugin) {
      final snap = await _db!.doc(path).get(kFromServer);
      raw = _stringKeyed(snap.data());
    } else {
      raw = await FirestoreRestClient().getDocument(path);
      if (raw != null) raw = _stringKeyed(raw);
    }
    final payload = raw?['payload'];
    if (payload is! String || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return null;
      return AiSettingsSnapshot.fromJson(decoded);
    } catch (e) {
      debugPrint('AiSettingsCloudSync: payload hỏng ($e) — coi như không có');
      return null;
    }
  }

  Future<void> _write(String uid, AiSettingsSnapshot snapshot) async {
    final path = _docPath(uid);
    final payload = jsonEncode(snapshot.toJson());
    final data = <String, dynamic>{
      'payload': payload,
      'updatedAtMs': snapshot.updatedAtMs,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    if (hasPlugin) {
      await _db!.doc(path).set(data, SetOptions(merge: true));
      return;
    }
    await FirestoreRestClient().commitWrites([
      FirestoreRestClient().updateWrite(path, data),
    ]);
  }

  /// `DocumentSnapshot.data()` trả `Map<String, dynamic>` nhưng một số bản
  /// plugin trả kiểu lồng — chuẩn hóa để `payload` đọc được.
  Map<String, dynamic>? _stringKeyed(Map<String, dynamic>? raw) {
    if (raw == null) return null;
    return {
      for (final e in raw.entries) e.key: e.value,
    };
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _authSub?.cancel();
    super.dispose();
  }
}
