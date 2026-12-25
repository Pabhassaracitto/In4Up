// lib/features/learn_by_heart/services/learn_by_heart_sync_service.dart
//
// LHB-006 — Đồng bộ lưu trữ Thuộc Lòng đa thiết bị (offline-first).
//
// Cùng kiến trúc với `VocabSyncService` (WordList) nhưng cho dữ liệu LHB:
//   1. SharedPreferences ghi TRƯỚC (instant) + `markDirty(id)` → hàng đợi pending
//   2. Có mạng → `flushPending()` đẩy doc lên Firestore (debounce 5s)
//   3. Mở app / bật sync → `pullFromFirestore()` kéo doc mới hơn checkpoint
//      rồi HÒA GIẢI qua [LearnByHeartMerge] (LWW + bia mộ)
//   Mỗi lượt đẩy/kéo đi qua [CloudSyncQueue]: có hạn chờ, chạy lần lượt, mất
//   mạng thì báo lỗi và giữ nguyên hàng đợi để thử lại.
//
// Schema Firestore (không tạo collection mới ngoài nhánh `users/{uid}`):
//   users/{uid}/learn_by_heart/{itemId}  = item JSON + updatedAt + deleted
//   users/{uid}/lhb_meta/checkpoint      = { lastSyncedAt }
//   users/{uid}/lhb_meta/stats           = { streak, lastActiveDate, updatedAt }
//
// Linux (không có plugin cloud_firestore) → đi qua Firestore REST đúng như
// ADR-0005 (AuthService/FirebaseRestAuth dùng chung uid với Android/Windows).

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../../services/cloud_sync_queue.dart';
import '../../../services/firebase_rest_auth.dart';
import '../../../services/firestore_rest_client.dart';
import '../models/learn_by_heart_item.dart';
import '../models/learn_by_heart_stats.dart';
import 'learn_by_heart_merge.dart';
import 'learn_by_heart_storage.dart';

enum LhbSyncStatus { idle, syncing, success, error, otherAccount }

/// Những gì một lượt kéo đọc được từ cloud, chưa hòa giải.
typedef _CloudChanges = ({
  DateTime? lastSync,
  List<FirestoreRestDoc> docs,
  Map<String, dynamic>? stats,
});

class LearnByHeartSyncService {
  static final LearnByHeartSyncService instance = LearnByHeartSyncService._();
  LearnByHeartSyncService._();

  static const String _collection = 'learn_by_heart';
  static const String _metaCollection = 'lhb_meta';
  static const String _checkpointDoc = 'checkpoint';
  static const String _statsDoc = 'stats';
  static const String _fieldSyncedAt = '_syncedAt';

  static const Duration _debounceDelay = Duration(seconds: 5);

  /// Giới hạn ghi của Firestore: 500 writes/commit → chừa biên an toàn.
  static const int _pluginBatchSize = 400;
  static const int _restBatchSize = 200; // mỗi doc = 2 writes (update + transform)

  final LearnByHeartStorage _storage = LearnByHeartStorage.instance;

  FirebaseFirestore? _db;
  bool? _pluginOk;

  /// Trạng thái cho UI badge.
  final ValueNotifier<LhbSyncStatus> status = ValueNotifier(LhbSyncStatus.idle);

  /// Lần đồng bộ thành công gần nhất.
  final ValueNotifier<DateTime?> lastSyncedAt = ValueNotifier(null);

  /// Tăng mỗi khi PULL làm thay đổi dữ liệu cục bộ → provider nạp lại UI.
  final ValueNotifier<int> localRevision = ValueNotifier(0);

  String? _uid;
  bool _statsDirty = false;

  /// Bài bị sửa/xoá SAU khi đã đóng gói vào lệnh ghi đang bay: server xác nhận
  /// lệnh đó thì vẫn phải giữ id trong hàng đợi để đẩy bản mới.
  final Set<String> _editedSincePacked = {};

  late final CloudSyncQueue _cloud = CloudSyncQueue(
    name: 'LHB sync',
    account: () => _uid,
    onPhase: _onPhase,
    onQueuedFlush: () => unawaited(flushPending()),
    onAccountMerged: () => unawaited(_mergeAccount()),
  );

  /// Chưa kéo được (mạng hỏng, hoặc dữ liệu trên máy thuộc tài khoản khác) thì
  /// chưa được đẩy.
  bool get needsPull => _cloud.needsPull;

  Timer? _debounce;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  bool get isEnabled => _uid != null;
  String? get uid => _uid;

  /// True khi plugin cloud_firestore khả dụng (Android/iOS/macOS/Windows/Web).
  bool get hasDb {
    _pluginOk ??= _tryPlugin();
    return _pluginOk!;
  }

  bool _tryPlugin() {
    try {
      _db ??= FirebaseFirestore.instance;
      return true;
    } catch (e) {
      debugPrint('⚠️ LHB sync: cloud_firestore không khả dụng (Linux?): $e');
      return false;
    }
  }

  /// Linux: không plugin → Firestore REST (cần phiên FirebaseRestAuth).
  bool get _useRestSync => !hasDb;

  bool get _restReady => FirebaseRestAuth().currentUser != null;

  FirestoreRestClient get _rest => FirestoreRestClient();

  // ══════════════════════════════════════════════════════════════
  // VÒNG ĐỜI
  // ══════════════════════════════════════════════════════════════

  /// Bắt đầu phiên cho [uid]: kéo cloud về trước, rồi đẩy hàng đợi. Mạng lỗi
  /// thì [status] là `error`, dữ liệu và hàng đợi trên máy còn nguyên.
  Future<void> initialize(String uid) async {
    dispose();
    _uid = uid;
    lastSyncedAt.value = null;
    if (!hasDb && !_restReady) {
      debugPrint(
          '⚠️ LHB sync: không có Firestore plugin & không có phiên REST → chỉ xếp hàng cục bộ');
    }

    unawaited(_loadCachedCheckpoint());
    // Lượt kéo phải giữ chỗ TRƯỚC khi nghe mạng: có nền báo trạng thái ngay lúc
    // đăng ký, và lượt đẩy đó không được chạy trước khi kéo xong.
    final synced = _pullThenFlush();
    _listenConnectivity();
    await synced;
  }

  void _listenConnectivity() {
    try {
      _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
        if (hasAnyNetwork(results)) unawaited(_pullThenFlush());
      });
    } catch (e) {
      // Desktop (Linux) có thể không có implementation connectivity → bỏ qua.
      debugPrint('⚠️ LHB sync: connectivity listener không khả dụng: $e');
    }
  }

  Future<void> _pullThenFlush() async {
    await pullFromFirestore();
    if (!needsPull) await flushPending();
  }

  Future<void> _mergeAccount() async {
    await pullFromFirestore(forceAll: true);
    if (!needsPull) await pushAll();
  }

  /// Kết thúc phiên (đăng xuất). Hàng đợi trên máy được giữ lại.
  void dispose() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
    _debounce?.cancel();
    _debounce = null;
    _uid = null;
    _editedSincePacked.clear();
    _cloud.restart();
  }

  // ══════════════════════════════════════════════════════════════
  // ĐÁNH DẤU THAY ĐỔI CỤC BỘ
  // ══════════════════════════════════════════════════════════════

  /// Bài vừa đổi ở máy → xếp hàng đẩy lên cloud (kể cả khi chưa đăng nhập:
  /// hàng đợi nằm lại SharedPreferences và được đẩy khi bật sync).
  void markDirty(String itemId) {
    if (itemId.trim().isEmpty) return;
    unawaited(_markPendingThenSchedule(itemId));
  }

  /// Bài vừa bị xoá ở máy → ghi bia mộ rồi xếp hàng đẩy.
  void markDeleted(String itemId) {
    if (itemId.trim().isEmpty) return;
    unawaited(_markDeletedAsync(itemId));
  }

  /// Nhịp học (streak/ngày hoạt động) vừa đổi → cần đẩy kèm.
  void markStatsDirty() {
    _statsDirty = true;
    _scheduleFlush();
  }

  Future<void> _markPendingThenSchedule(String id) async {
    await _storage.markPending(id);
    _editedSincePacked.add(id);
    _scheduleFlush();
  }

  Future<void> _markDeletedAsync(String id) async {
    await _storage.addTombstone(id);
    await _storage.markPending(id);
    _editedSincePacked.add(id);
    _scheduleFlush();
  }

  void _scheduleFlush() {
    if (!isEnabled) return;
    _debounce?.cancel();
    _debounce = Timer(_debounceDelay, () {
      unawaited(flushPending());
    });
  }

  // ══════════════════════════════════════════════════════════════
  // ĐẨY LÊN CLOUD
  // ══════════════════════════════════════════════════════════════

  Future<void> flushPending() async {
    if (!isEnabled) return;
    final session = _cloud.session;
    final pending = await _storage.loadPendingIds();
    if (session != _cloud.session) return;
    if (_cloud.isBusy) {
      _cloud.queueFlush();
      return;
    }
    if (pending.isEmpty && !_statsDirty) {
      _cloud.nothingToFlush();
      return;
    }
    if (_useRestSync && !_restReady) return;
    if (_cloud.needsPull) {
      await pullFromFirestore();
      if (_cloud.needsPull) return;
    }
    await _cloud.run(_useRestSync ? _flushRest : _flushPlugin);
  }

  Future<void> _dequeue(Iterable<String> acknowledged) => _storage.clearPending(
      acknowledged.where((id) => !_editedSincePacked.contains(id)).toList());

  /// Ghi nhịp học. Lỗi thì đánh dấu lại để lượt sau gửi tiếp.
  Future<void> _pushStats(
      Future<void> Function(LearnByHeartStats stats) send) async {
    if (!_statsDirty) return;
    _statsDirty = false;
    try {
      await send(await _storage.readStats());
    } catch (_) {
      _statsDirty = true;
      rethrow;
    }
  }

  /// Đẩy TOÀN BỘ bài cục bộ lên cloud (nút "Đẩy tất cả lên cloud").
  Future<void> pushAll() async {
    if (!isEnabled) return;
    final items = await _storage.readItems();
    await _queuePushAll(items);
    await flushPending();
  }

  Future<void> _queuePushAll(List<LearnByHeartItem> items) async {
    if (items.isEmpty) return;
    final pending = await _storage.loadPendingIds();
    for (final item in items) {
      pending.add(item.id);
    }
    await _storage.savePendingIds(pending);
  }

  /// Doc cần ghi cho [ids]; id không còn bài lẫn bia mộ thì bỏ qua.
  Future<Map<String, Map<String, dynamic>>> _pack(List<String> ids) async {
    _editedSincePacked.removeAll(ids);
    final byId = {for (final item in await _storage.readItems()) item.id: item};
    final tombstones = await _storage.loadTombstones();
    return {
      for (final id in ids)
        if (tombstones[id] case final at?)
          id: _tombstonePayload(id, at)
        else if (byId[id] case final item?)
          id: _itemPayload(item),
    };
  }

  Future<CloudSyncPhase> _flushPlugin(CloudSyncAttempt attempt) async {
    final firestore = FirebaseFirestore.instance;
    final user = firestore.collection('users').doc(_uid);
    final col = user.collection(_collection);
    final meta = user.collection(_metaCollection);
    await attempt.settlePrevious();

    final ids = (await _storage.loadPendingIds()).toList();
    for (int i = 0; i < ids.length; i += _pluginBatchSize) {
      final chunk = ids.skip(i).take(_pluginBatchSize).toList();
      final docs = await _pack(chunk);
      attempt.ensureCurrent();
      final batch = firestore.batch();
      docs.forEach((id, payload) {
        payload[_fieldSyncedAt] = FieldValue.serverTimestamp();
        batch.set(col.doc(id), payload);
      });
      if (docs.isEmpty) {
        await _dequeue(chunk);
        continue;
      }
      await attempt.commit(
        batch.commit,
        size: docs.length,
        onAcknowledged: () => _dequeue(chunk),
      );
    }

    await _pushStats((stats) => attempt.commit(() => meta.doc(_statsDoc).set({
          ..._statsPayload(stats),
          _fieldSyncedAt: FieldValue.serverTimestamp(),
        })));

    await attempt.commit(() => meta
        .doc(_checkpointDoc)
        .set({'lastSyncedAt': FieldValue.serverTimestamp()}));

    return _succeeded('✅ LHB sync: đẩy ${ids.length} thay đổi');
  }

  Future<CloudSyncPhase> _flushRest(CloudSyncAttempt attempt) async {
    final meta = 'users/$_uid/$_metaCollection';
    final collectionPath = 'users/$_uid/$_collection';
    Future<void> commit(List<Map<String, dynamic>> writes) => attempt
        .wait(_rest.commitWrites(writes), limit: kCloudCollectionTimeout);

    final ids = (await _storage.loadPendingIds()).toList();
    for (int i = 0; i < ids.length; i += _restBatchSize) {
      final chunk = ids.skip(i).take(_restBatchSize).toList();
      final docs = await _pack(chunk);
      attempt.ensureCurrent();
      if (docs.isNotEmpty) {
        await commit([
          for (final MapEntry(key: id, value: payload) in docs.entries) ...[
            _rest.updateWrite('$collectionPath/$id', payload),
            _rest.serverTimeWrite('$collectionPath/$id', _fieldSyncedAt),
          ],
        ]);
      }
      await _dequeue(chunk);
    }

    await _pushStats((stats) => commit([
          _rest.updateWrite('$meta/$_statsDoc', _statsPayload(stats)),
          _rest.serverTimeWrite('$meta/$_statsDoc', _fieldSyncedAt),
        ]));

    await commit([
      _rest.updateWrite('$meta/$_checkpointDoc', const <String, dynamic>{}),
      _rest.serverTimeWrite('$meta/$_checkpointDoc', 'lastSyncedAt'),
    ]);

    return _succeeded('✅ LHB sync (REST): đẩy ${ids.length} thay đổi');
  }

  // ══════════════════════════════════════════════════════════════
  // KÉO TỪ CLOUD (+ hòa giải)
  // ══════════════════════════════════════════════════════════════

  /// Kéo doc mới hơn checkpoint (hoặc tất cả khi [forceAll]) rồi hòa giải. Trả
  /// về số thay đổi đã áp dụng; lỗi mạng thì [status] là `error`.
  Future<int> pullFromFirestore({bool forceAll = false}) async {
    if (!isEnabled || (_useRestSync && !_restReady)) return 0;
    var applied = 0;
    await _cloud.run(isPull: true, (attempt) async {
      final hasLocal = (await _storage.readItems()).isNotEmpty;
      final all = forceAll || !hasLocal;
      final cloud = _useRestSync
          ? await _fetchRest(attempt, all)
          : await _fetchPlugin(attempt, all);

      final records = [
        for (final doc in cloud.docs)
          if (LearnByHeartRemoteRecord.fromFirestoreDoc(doc.id, doc.data)
              case final record?)
            record,
      ];
      applied = await _applyRecords(records);
      final stats = cloud.stats;
      if (stats != null) {
        await _applyRemoteStats(LearnByHeartStats.fromJson(stats));
      }

      // Lần đầu bật sync cho tài khoản này (chưa có checkpoint) mà cloud trống
      // trong khi máy đã có bài → đẩy toàn bộ lên để không mất dữ liệu.
      if (cloud.lastSync == null && records.isEmpty && hasLocal) {
        await _queuePushAll(await _storage.readItems());
      }
      return _succeeded(
          '✅ LHB sync: kéo ${records.length} doc, áp dụng $applied thay đổi');
    });
    return applied;
  }

  Future<_CloudChanges> _fetchPlugin(CloudSyncAttempt attempt, bool all) async {
    final user = FirebaseFirestore.instance.collection('users').doc(_uid);
    final meta = user.collection(_metaCollection);
    final checkpoint =
        await attempt.wait(meta.doc(_checkpointDoc).get(kFromServer));
    final lastSync = checkpoint.data()?['lastSyncedAt'] as Timestamp?;
    _adoptCheckpoint(lastSync?.toDate());

    Query<Map<String, dynamic>> query = user.collection(_collection);
    if (lastSync != null && !all) {
      query = query.where(_fieldSyncedAt, isGreaterThan: lastSync);
    }
    final snapshot = await attempt.wait(query.get(kFromServer),
        limit: kCloudCollectionTimeout);
    final stats = await attempt.wait(meta.doc(_statsDoc).get(kFromServer));
    return (
      lastSync: lastSync?.toDate(),
      docs: [
        for (final doc in snapshot.docs) FirestoreRestDoc(doc.id, doc.data()),
      ],
      stats: stats.data(),
    );
  }

  Future<_CloudChanges> _fetchRest(CloudSyncAttempt attempt, bool all) async {
    final user = 'users/$_uid';
    final checkpoint = await attempt
        .wait(_rest.getDocument('$user/$_metaCollection/$_checkpointDoc'));
    final lastSync = LearnByHeartItem.parseStamp(checkpoint?['lastSyncedAt']);
    _adoptCheckpoint(lastSync);

    final docs = await attempt.wait(
      lastSync != null && !all
          ? _rest.runQuery(
              parentPath: user,
              collectionId: _collection,
              filterField: _fieldSyncedAt,
              filterAfter: lastSync,
            )
          : _rest.listCollection('$user/$_collection'),
      limit: kCloudCollectionTimeout,
    );
    final stats = await attempt
        .wait(_rest.getDocument('$user/$_metaCollection/$_statsDoc'));
    return (lastSync: lastSync, docs: docs, stats: stats);
  }

  /// Áp các doc cloud lên kho cục bộ (hòa giải thuần ở [LearnByHeartMerge]).
  Future<int> _applyRecords(List<LearnByHeartRemoteRecord> records) async {
    if (records.isEmpty) return 0;

    final localItems = await _storage.readItems();
    final pending = await _storage.loadPendingIds();
    final tombstones = await _storage.loadTombstones();

    final result = LearnByHeartMerge.merge(
      localItems: localItems,
      remoteRecords: records,
      pendingIds: pending,
      tombstones: tombstones,
    );

    if (result.appliedCount > 0) {
      await _storage.saveItems(result.items);
    }
    if (!_sameTombstones(tombstones, result.tombstones)) {
      await _storage.saveTombstones(result.tombstones);
    }
    if (!_sameIds(pending, result.pendingIds)) {
      await _storage.savePendingIds(result.pendingIds);
    }
    if (result.appliedCount > 0) {
      localRevision.value = localRevision.value + 1;
    }
    return result.appliedCount;
  }

  Future<void> _applyRemoteStats(LearnByHeartStats remote) async {
    if (remote.isEmpty) return;
    final local = await _storage.readStats();
    final merged = LearnByHeartStats.reconcile(local, remote);
    if (merged.streak == local.streak &&
        merged.lastActiveDate == local.lastActiveDate) {
      return;
    }
    await _storage.writeStats(merged);
    localRevision.value = localRevision.value + 1;
  }

  // ══════════════════════════════════════════════════════════════
  // HELPER
  // ══════════════════════════════════════════════════════════════

  Map<String, dynamic> _itemPayload(LearnByHeartItem item) {
    final data = item.toJson();
    data['updatedAt'] = item.syncStamp.toUtc().toIso8601String();
    data['deleted'] = false;
    return data;
  }

  Map<String, dynamic> _statsPayload(LearnByHeartStats stats) => {
        'streak': stats.streak,
        'lastActiveDate': stats.lastActiveDate,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };

  Map<String, dynamic> _tombstonePayload(String id, DateTime at) {
    final iso = at.toUtc().toIso8601String();
    return <String, dynamic>{
      'id': id,
      'deleted': true,
      'deletedAt': iso,
      'updatedAt': iso,
    };
  }

  /// Mốc đồng bộ gần nhất còn trong bản lưu đệm — chỉ để hiện cho người dùng
  /// khi chưa có mạng; không chạm tới server.
  Future<void> _loadCachedCheckpoint() async {
    if (!hasDb) return;
    final session = _cloud.session;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection(_metaCollection)
          .doc(_checkpointDoc)
          .get(const GetOptions(source: Source.cache));
      final at = doc.data()?['lastSyncedAt'];
      if (session == _cloud.session && at is Timestamp) {
        _adoptCheckpoint(at.toDate());
      }
    } catch (_) {
      // Chưa từng lưu đệm: để trống.
    }
  }

  void _adoptCheckpoint(DateTime? at) {
    final known = lastSyncedAt.value;
    if (at != null && (known == null || at.isAfter(known))) {
      lastSyncedAt.value = at;
    }
  }

  void _onPhase(CloudSyncPhase phase) {
    status.value = LhbSyncStatus.values.byName(phase.name);
    if (phase != CloudSyncPhase.success) return;
    Future.delayed(const Duration(seconds: 3), () {
      if (status.value == LhbSyncStatus.success) {
        status.value = LhbSyncStatus.idle;
      }
    });
  }

  CloudSyncPhase _succeeded(String message) {
    lastSyncedAt.value = DateTime.now();
    debugPrint(message);
    return CloudSyncPhase.success;
  }

  bool _sameIds(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  bool _sameTombstones(Map<String, DateTime> a, Map<String, DateTime> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null || !other.isAtSameMomentAs(entry.value)) return false;
    }
    return true;
  }
}
