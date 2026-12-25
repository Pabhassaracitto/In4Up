// lib/services/cloud_sync_queue.dart
//
// SYNC-OFFLINE-AUDIT-001 — vòng đời chung cho các lượt đồng bộ Firestore.
//
// `commit()/set()/delete()` của plugin Firestore chỉ xong khi SERVER xác nhận:
// mất mạng thì future đó không xong mà cũng không ném lỗi. Service nào `await`
// thẳng sẽ kẹt cờ "đang đồng bộ" vĩnh viễn — spinner quay mãi, bấm thử lại
// không có tác dụng. Lớp này bảo đảm:
//   • mỗi lượt đều kết thúc: xong, hoặc báo lỗi sau hạn chờ;
//   • mỗi lúc chỉ MỘT lượt chạy, kể cả khi mạng/đồng hồ/người dùng cùng gọi;
//   • lệnh ghi quá hạn vẫn nằm trong hàng đợi của SDK (không huỷ được) ⇒ lượt
//     sau CHỜ lệnh đó thay vì xếp thêm một bản sao;
//   • đăng xuất/đổi tài khoản giữa chừng: kết quả về muộn của phiên cũ bị bỏ;
//   • dữ liệu trên máy thuộc tài khoản khác: không gửi, không nhận
//     ([SyncAccountGuard]).
// Lớp này KHÔNG tự thử lại và không quyết định bản nào thắng — hai việc đó
// vẫn thuộc về service gọi nó.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;

import 'sync_account_guard.dart';

enum CloudSyncPhase { idle, syncing, success, error, otherAccount }

/// Hạn chờ một yêu cầu — bằng timeout sẵn có của `FirestoreRestClient`.
const Duration kCloudRequestTimeout = Duration(seconds: 30);

/// Hạn chờ khi tải cả collection: máy mới có thể kéo hàng nghìn bản ghi.
const Duration kCloudCollectionTimeout = Duration(minutes: 2);

/// Đọc thẳng từ server. Mặc định của Firestore là rơi về bản lưu đệm khi mất
/// mạng, khiến một lượt đồng bộ offline trông như đã thành công.
const GetOptions kFromServer = GetOptions(source: Source.server);

/// Máy đang không có kết nối nào.
class CloudOffline implements Exception {
  const CloudOffline();
  @override
  String toString() => 'CloudOffline';
}

/// Dữ liệu trên máy thuộc tài khoản khác.
class CloudOtherAccount implements Exception {
  const CloudOtherAccount();
  @override
  String toString() => 'CloudOtherAccount';
}

class _SessionEnded implements Exception {
  const _SessionEnded();
}

/// Máy có kết nối nào không. Plugin không có trên nền này (Linux) thì coi như
/// có: yêu cầu tự lỗi hoặc hết hạn chờ, hàng đợi vẫn còn nguyên.
Future<bool> hasCloudNetwork() async {
  try {
    return hasAnyNetwork(await Connectivity().checkConnectivity());
  } catch (_) {
    return true;
  }
}

bool hasAnyNetwork(List<ConnectivityResult> results) =>
    results.any((result) => result != ConnectivityResult.none);

/// Lỗi do mạng (người dùng chỉ cần thử lại) hay lỗi khác.
bool isCloudNetworkError(Object? error) =>
    error is CloudOffline ||
    error is TimeoutException ||
    error is ClientException ||
    (error is FirebaseException &&
        (error.code == 'unavailable' || error.code == 'deadline-exceeded'));

class CloudSyncQueue {
  CloudSyncQueue({
    required this.name,
    required this.account,
    required this.onPhase,
    required this.onQueuedFlush,
    required this.onAccountMerged,
  }) {
    SyncAccountGuard.instance.addListener(() {
      if (_lastError is CloudOtherAccount) onAccountMerged();
    });
  }

  /// Tên hiện trong log.
  final String name;

  /// uid đang đăng nhập; null khi đã đăng xuất.
  final String? Function() account;
  final ValueChanged<CloudSyncPhase> onPhase;

  /// Gọi khi lượt vừa xong mà trong lúc chạy đã có yêu cầu đẩy khác.
  final VoidCallback onQueuedFlush;

  /// Gọi khi người dùng vừa gộp dữ liệu trên máy vào tài khoản đang bị chặn.
  final VoidCallback onAccountMerged;

  int _session = 0;
  Completer<void>? _turn;
  Future<void>? _unacknowledged;
  bool _flushQueued = false;
  bool _needsPull = true;
  Object? _lastError;

  /// Đổi mỗi lần đăng nhập/đăng xuất.
  int get session => _session;
  bool get isBusy => _turn != null;

  /// Phiên này chưa kéo được lần nào, hoặc lần kéo gần nhất hỏng. Khi đó phải
  /// kéo trước rồi mới đẩy: máy chưa biết cloud có bản mới hơn hay không.
  bool get needsPull => _needsPull;
  Object? get lastError => _lastError;

  /// Bắt đầu phiên mới (đăng nhập, đổi tài khoản) hoặc kết thúc phiên cũ.
  void restart() {
    _session++;
    _turn = null;
    _unacknowledged = null;
    _flushQueued = false;
    _needsPull = true;
    _lastError = null;
    onPhase(CloudSyncPhase.idle);
  }

  /// Đang bận: đẩy tiếp ngay sau lượt này — nhưng chỉ khi lượt này thành công,
  /// để mạng chết không biến thành vòng lặp thử lại.
  void queueFlush() => _flushQueued = true;

  /// Hàng đợi rỗng. Chưa kéo được thì vẫn giữ nguyên trạng thái lỗi.
  void nothingToFlush() {
    if (!_needsPull) onPhase(CloudSyncPhase.idle);
  }

  /// Chờ tới lượt rồi chạy [body]. Trả false khi lỗi hoặc phiên đã đổi.
  Future<bool> run(
    Future<CloudSyncPhase> Function(CloudSyncAttempt attempt) body, {
    bool isPull = false,
  }) async {
    final session = _session;
    while (_turn != null) {
      await _turn!.future;
      if (session != _session) return false;
    }
    final uid = account();
    if (uid == null) return false;
    final turn = _turn = Completer<void>();
    onPhase(CloudSyncPhase.syncing);

    final attempt = CloudSyncAttempt._(this, session);
    var result = CloudSyncPhase.error;
    Object? failure;
    try {
      if (!await SyncAccountGuard.instance.allows(uid)) {
        throw const CloudOtherAccount();
      }
      if (!await hasCloudNetwork()) throw const CloudOffline();
      attempt.ensureCurrent();
      result = await body(attempt);
      attempt.ensureCurrent();
    } catch (error) {
      failure = error;
      result = error is CloudOtherAccount
          ? CloudSyncPhase.otherAccount
          : CloudSyncPhase.error;
    }

    if (session != _session) {
      turn.complete();
      return false;
    }
    if (isPull) _needsPull = failure != null;
    _lastError = failure;
    if (failure != null) debugPrint('⚠️ $name: $failure');
    final flushAgain = _flushQueued && failure == null;
    _flushQueued = false;
    _turn = null;
    onPhase(result);
    turn.complete();
    if (flushAgain) onQueuedFlush();
    return failure == null;
  }
}

/// Một lượt đang chạy của [CloudSyncQueue].
class CloudSyncAttempt {
  CloudSyncAttempt._(this._queue, this._session);

  final CloudSyncQueue _queue;
  final int _session;

  bool get _isCurrent => _session == _queue._session;

  /// Dừng lượt này nếu người dùng đã đăng xuất hoặc đổi tài khoản.
  void ensureCurrent() {
    if (!_isCurrent) throw const _SessionEnded();
  }

  /// Chờ [request] có hạn; bỏ kết quả nếu phiên đã đổi.
  Future<T> wait<T>(
    Future<T> request, {
    Duration limit = kCloudRequestTimeout,
  }) async {
    final value = await request.timeout(limit);
    ensureCurrent();
    return value;
  }

  /// Lệnh ghi quá hạn ở lượt trước còn nằm trong SDK thì chờ nó trước đã. Gọi
  /// TRƯỚC khi đọc hàng đợi để không gửi lại thứ vừa được xác nhận.
  Future<void> settlePrevious() async {
    final previous = _queue._unacknowledged;
    if (previous == null) return;
    try {
      await previous.timeout(kCloudRequestTimeout);
    } on TimeoutException {
      rethrow;
    } catch (_) {
      // SDK đã bỏ lệnh đó (vd. bị từ chối): lượt này gửi lại bản mới nhất.
    }
    ensureCurrent();
  }

  /// Gửi một lệnh ghi của SDK. [onAcknowledged] chỉ chạy khi server xác nhận —
  /// kể cả xác nhận về muộn sau hạn chờ — và khi phiên chưa đổi.
  Future<void> commit(
    Future<void> Function() send, {
    int size = 1,
    FutureOr<void> Function()? onAcknowledged,
  }) async {
    final write = send().then<void>((_) async {
      if (_isCurrent) await onAcknowledged?.call();
    });
    _queue._unacknowledged = write;
    void release() {
      if (identical(_queue._unacknowledged, write)) {
        _queue._unacknowledged = null;
      }
    }

    unawaited(write.then<void>(
      (_) => release(),
      onError: (Object _) => release(),
    ));
    await wait(
      write,
      limit: kCloudRequestTimeout + Duration(seconds: size ~/ 5),
    );
  }
}
