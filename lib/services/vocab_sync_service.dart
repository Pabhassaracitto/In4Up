// Offline-first sync: Hive → Firestore
//
// Luồng:
//   1. Hive ghi TRƯỚC (instant)
//   2. markDirty(wordId) → pending queue
//   3. Khi có mạng → flushPending() lên Firestore
//   4. Khi mở app → pullFromFirestore() (chỉ pull những gì mới hơn)
//   Mỗi lượt đẩy/kéo đi qua [CloudSyncQueue]: có hạn chờ, chạy lần lượt, mất
//   mạng thì báo lỗi và giữ nguyên hàng đợi để thử lại.
//
// Firestore schema:
//   users/{uid}/vocabulary/{wordId}   ← WordEntry JSON
//   users/{uid}/vocab_meta/checkpoint ← { lastSyncedAt: Timestamp }

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../features/backup/services/local_backup_write_gate.dart';
import 'cloud_sync_queue.dart';
import 'firebase_rest_auth.dart';
import 'firestore_rest_client.dart';

enum SyncStatus { idle, syncing, success, error, otherAccount }

class VocabSyncService {
  static final VocabSyncService _instance = VocabSyncService._();
  factory VocabSyncService() => _instance;
  VocabSyncService._();

  FirebaseFirestore? _db;
  FirebaseFirestore get db {
    _db ??= _tryGetFirestore();
    return _db!;
  }

  bool? _pluginDbOk;

  /// True khi plugin cloud_firestore khả dụng (Android/iOS/macOS/Windows/Web).
  bool get hasDb => _pluginDbOk ??= _tryHasDb();

  bool _tryHasDb() {
    try {
      _db ??= FirebaseFirestore.instance;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Linux: plugin cloud_firestore không tồn tại → đồng bộ qua Firestore REST
  /// (token lấy từ FirebaseRestAuth — cùng uid với Android/Windows).
  bool get _useRestSync => !hasDb;

  FirestoreRestClient get _rest => FirestoreRestClient();

  FirebaseFirestore? _tryGetFirestore() {
    try {
      return FirebaseFirestore.instance;
    } catch (e) {
      debugPrint('⚠️ VocabSyncService: FirebaseFirestore not available (Linux offline): $e');
      return null;
    }
  }

  static const _pendingBoxName = 'vocab_sync_pending';
  static const _vocabBoxName = 'vocabulary_v2';
  static const _deletedPrefix = '__del__';

  Timer? _debounceTimer;
  StreamSubscription? _connectivitySub;
  String? _currentUid;

  /// Id bị sửa SAU khi đã đóng gói vào lệnh ghi đang bay: server xác nhận lệnh
  /// đó thì vẫn phải giữ id trong hàng đợi để đẩy bản mới.
  final Set<String> _editedSincePacked = {};

  late final CloudSyncQueue _cloud = CloudSyncQueue(
    name: 'VocabSync',
    account: () => _currentUid,
    onPhase: _onPhase,
    onQueuedFlush: () => unawaited(flushPending()),
    onAccountMerged: () => unawaited(_mergeAccount()),
  );

  /// Chưa kéo được (mạng hỏng, hoặc dữ liệu trên máy thuộc tài khoản khác) thì
  /// chưa được đẩy.
  bool get needsPull => _cloud.needsPull;

  final ValueNotifier<SyncStatus> status = ValueNotifier(SyncStatus.idle);
  final ValueNotifier<DateTime?> lastSyncedAt = ValueNotifier(null);

  /// Tăng khi một lượt đẩy phải kéo trước và đã đổi dữ liệu trên máy → provider
  /// nạp lại danh sách.
  final ValueNotifier<int> localRevision = ValueNotifier(0);

  void _onPhase(CloudSyncPhase phase) {
    status.value = SyncStatus.values.byName(phase.name);
    if (phase != CloudSyncPhase.success) return;
    Future.delayed(const Duration(seconds: 3), () {
      if (status.value == SyncStatus.success) status.value = SyncStatus.idle;
    });
  }

  /// Bắt đầu phiên cho [uid] và kéo dữ liệu mới về. Trả về số từ đã cập nhật
  /// trên máy; mạng lỗi thì [status] là `error`, hàng đợi còn nguyên.
  Future<int> initialize(String uid) async {
    dispose();
    _currentUid = uid;
    lastSyncedAt.value = null;
    if (!hasDb) {
      if (FirebaseRestAuth().currentUser != null) {
        debugPrint('🔁 VocabSyncService.initialize: REST mode (Linux) uid=$uid');
      } else {
        debugPrint(
            '⚠️ VocabSyncService.initialize: no Firestore & no REST auth, skip sync');
        return 0;
      }
    }
    final session = _cloud.session;
    if (!Hive.isBoxOpen(_pendingBoxName)) {
      await Hive.openBox<String>(_pendingBoxName);
      if (session != _cloud.session) return 0;
    }
    unawaited(_loadCachedCheckpoint());
    // Lượt kéo phải giữ chỗ TRƯỚC khi nghe mạng: có nền báo trạng thái ngay lúc
    // đăng ký, và lượt đẩy đó không được chạy trước khi kéo xong.
    final pulled = pullFromFirestore();
    _listenConnectivity();
    return pulled;
  }

  void _listenConnectivity() {
    try {
      _connectivitySub =
          Connectivity().onConnectivityChanged.listen((results) {
        if (hasAnyNetwork(results)) unawaited(flushPending());
      });
    } catch (e) {
      // Desktop (Linux) có thể không có connectivity plugin → bỏ qua listener,
      // flushPending vẫn chạy qua debounce + các điểm gọi trực tiếp.
      debugPrint('⚠️ VocabSync: connectivity listener không khả dụng: $e');
    }
  }

  /// Mốc đồng bộ gần nhất còn trong bản lưu đệm — chỉ để hiện cho người dùng
  /// khi chưa có mạng; không chạm tới server.
  Future<void> _loadCachedCheckpoint() async {
    if (!hasDb) return;
    final session = _cloud.session;
    try {
      final doc = await db
          .collection('users')
          .doc(_currentUid)
          .collection('vocab_meta')
          .doc('checkpoint')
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

  /// Kết thúc phiên (đăng xuất). Hàng đợi trên máy được giữ lại.
  void dispose() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
    _debounceTimer?.cancel();
    _currentUid = null;
    _editedSincePacked.clear();
    _cloud.restart();
  }

  void markDirty(String wordId) {
    if (!Hive.isBoxOpen(_pendingBoxName)) return;
    Hive.box<String>(_pendingBoxName).put(wordId, wordId);
    _editedSincePacked.add(wordId);

    // Debounce: Đợi 5 giây sau lần thay đổi cuối cùng mới flush
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 5), () {
      flushPending();
    });
  }

  void markDeleted(String wordId) => markDirty('$_deletedPrefix$wordId');

  Future<void> flushPending() async {
    if (_currentUid == null || !Hive.isBoxOpen(_pendingBoxName)) return;
    if (_cloud.isBusy) {
      _cloud.queueFlush();
      return;
    }
    // Kéo trước, kể cả khi hàng đợi rỗng: có mạng lại mà lần kéo trước hỏng thì
    // từ ở máy khác vẫn chưa về.
    if (_cloud.needsPull) {
      if (await pullFromFirestore() > 0) localRevision.value++;
      if (_cloud.needsPull) return;
    }
    if (Hive.box<String>(_pendingBoxName).isEmpty) {
      _cloud.nothingToFlush();
      return;
    }
    await _cloud.run(_useRestSync ? _flushRest : _flushPlugin);
  }

  List<String> _pendingIds() =>
      [for (final key in Hive.box<String>(_pendingBoxName).keys) '$key'];

  Future<void> _dequeue(Iterable<String> acknowledged) async {
    if (!Hive.isBoxOpen(_pendingBoxName)) return;
    await Hive.box<String>(_pendingBoxName).deleteAll(
      acknowledged.where((id) => !_editedSincePacked.contains(id)).toList(),
    );
  }

  Future<CloudSyncPhase> _flushPlugin(CloudSyncAttempt attempt) async {
    final user = db.collection('users').doc(_currentUid);
    final col = user.collection('vocabulary');
    await attempt.settlePrevious();

    final vocabBox = Hive.box<String>(_vocabBoxName);
    final ids = _pendingIds();
    for (int i = 0; i < ids.length; i += 400) {
      final chunk = ids.skip(i).take(400).toList();
      _editedSincePacked.removeAll(chunk);
      final batch = db.batch();
      for (final id in chunk) {
        if (id.startsWith(_deletedPrefix)) {
          batch.delete(col.doc(id.substring(_deletedPrefix.length)));
          continue;
        }
        final json = vocabBox.get(id);
        if (json == null) continue; // không còn trên máy → chỉ gỡ khỏi hàng đợi
        try {
          final map = jsonDecode(json) as Map<String, dynamic>;
          map['_syncedAt'] = FieldValue.serverTimestamp();
          batch.set(col.doc(id), map);
        } catch (_) {}
      }
      await attempt.commit(
        batch.commit,
        size: chunk.length,
        onAcknowledged: () => _dequeue(chunk),
      );
    }

    await attempt.commit(() => user
        .collection('vocab_meta')
        .doc('checkpoint')
        .set({'lastSyncedAt': FieldValue.serverTimestamp()}));

    lastSyncedAt.value = DateTime.now();
    debugPrint('✅ VocabSync: flushed ${ids.length} items');
    return CloudSyncPhase.success;
  }

  // ═══════════════════════════════════════════════════════════
  // Shared & REST (Linux) helpers
  // ═══════════════════════════════════════════════════════════

  /// Áp dụng 1 doc kéo về: quy tắc "updatedAt mới hơn thắng".
  /// Trả về true nếu local được cập nhật từ remote.
  Future<bool> _applyPulledDoc(
    String docId,
    Map<String, dynamic> remoteData,
    Box<String> vocabBox,
  ) async {
    remoteData.remove('_syncedAt');

    // Đã xoá trên máy lúc mất mạng, lệnh xoá còn chờ đẩy: đừng dựng từ này dậy.
    if (Hive.box<String>(_pendingBoxName)
        .containsKey('$_deletedPrefix$docId')) {
      return false;
    }

    final localJson = vocabBox.get(docId);
    if (localJson != null) {
      try {
        final local = jsonDecode(localJson) as Map<String, dynamic>;
        final localUpdateStr = local['updatedAt'] ?? local['lastReviewed'];
        final remoteUpdateStr =
            remoteData['updatedAt'] ?? remoteData['lastReviewed'];

        final localTs = DateTime.tryParse(localUpdateStr ?? '');
        final remoteTs = DateTime.tryParse(remoteUpdateStr ?? '');

        // QUY TẮC: Bản ghi nào có updatedAt mới hơn sẽ thắng
        if (localTs != null && remoteTs != null && localTs.isAfter(remoteTs)) {
          // Local mới hơn -> Đánh dấu để đẩy lên Cloud thay vì tải về
          markDirty(docId);
          return false;
        }
      } catch (_) {}
    }

    await LocalBackupWriteGate.instance.put(
        vocabBox, docId, jsonEncode(_jsonSafe(remoteData)));
    return true;
  }

  /// Chuyển giá trị không jsonEncode được (Timestamp/DateTime) thành ISO
  /// string — phòng khi remote có field timestamp ngoài _syncedAt.
  dynamic _jsonSafe(dynamic v) {
    if (v is DateTime) return v.toIso8601String();
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is Map) {
      return {
        for (final e in v.entries) e.key.toString(): _jsonSafe(e.value),
      };
    }
    if (v is Iterable) return [for (final e in v) _jsonSafe(e)];
    return v;
  }

  // ─── REST (Linux): flush pending queue lên Firestore ───────
  Future<CloudSyncPhase> _flushRest(CloudSyncAttempt attempt) async {
    final user = 'users/$_currentUid';
    final vocabBox = Hive.box<String>(_vocabBoxName);
    final ids = _pendingIds();

    // Mỗi doc cần ≤ 2 writes (update + serverTime transform) → chunk 200
    // để luôn nằm dưới limit 500 writes/commit của Firestore.
    const chunkSize = 200;
    for (int i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.skip(i).take(chunkSize).toList();
      _editedSincePacked.removeAll(chunk);
      final writes = <Map<String, dynamic>>[];
      for (final id in chunk) {
        if (id.startsWith(_deletedPrefix)) {
          writes.add(_rest.deleteWrite(
              '$user/vocabulary/${id.substring(_deletedPrefix.length)}'));
          continue;
        }
        final json = vocabBox.get(id);
        if (json == null) continue;
        try {
          final map = jsonDecode(json) as Map<String, dynamic>;
          final path = '$user/vocabulary/$id';
          writes.add(_rest.updateWrite(path, map));
          writes.add(_rest.serverTimeWrite(path, '_syncedAt'));
        } catch (_) {}
      }
      if (writes.isNotEmpty) {
        await attempt.wait(_rest.commitWrites(writes),
            limit: kCloudCollectionTimeout);
      }
      await _dequeue(chunk);
    }

    // Checkpoint (giống plugin: FieldValue.serverTimestamp())
    final cpPath = '$user/vocab_meta/checkpoint';
    await attempt.wait(
      _rest.commitWrites([
        _rest.updateWrite(cpPath, const <String, dynamic>{}),
        _rest.serverTimeWrite(cpPath, 'lastSyncedAt'),
      ]),
      limit: kCloudCollectionTimeout,
    );

    lastSyncedAt.value = DateTime.now();
    debugPrint('✅ VocabSync (REST): flushed ${ids.length} items');
    return CloudSyncPhase.success;
  }

  /// Kéo những từ mới hơn checkpoint về Hive (hoặc tất cả khi [forceAll]).
  /// Trả về số từ đã ghi xuống máy; lỗi mạng thì [status] là `error`.
  Future<int> pullFromFirestore({bool forceAll = false}) async {
    if (_currentUid == null || !Hive.isBoxOpen(_vocabBoxName)) return 0;
    var updated = 0;
    await _cloud.run(isPull: true, (attempt) async {
      final vocabBox = Hive.box<String>(_vocabBoxName);
      final all = forceAll || vocabBox.isEmpty;
      final docs = _useRestSync
          ? await _fetchRest(attempt, all)
          : await _fetchPlugin(attempt, all);
      for (final doc in docs) {
        if (await _applyPulledDoc(doc.id, doc.data, vocabBox)) updated++;
        attempt.ensureCurrent();
      }
      debugPrint('✅ VocabSync: pulled ${docs.length} docs, $updated applied');
      if (updated > 0) lastSyncedAt.value = DateTime.now();
      return docs.isEmpty ? CloudSyncPhase.idle : CloudSyncPhase.success;
    });
    return updated;
  }

  Future<List<FirestoreRestDoc>> _fetchPlugin(
      CloudSyncAttempt attempt, bool all) async {
    final user = db.collection('users').doc(_currentUid);
    final meta = await attempt.wait(
        user.collection('vocab_meta').doc('checkpoint').get(kFromServer));
    final lastSync = meta.data()?['lastSyncedAt'] as Timestamp?;
    _adoptCheckpoint(lastSync?.toDate());

    Query<Map<String, dynamic>> query = user.collection('vocabulary');
    if (lastSync != null && !all) {
      // Chỉ lấy những bản ghi có _syncedAt mới hơn checkpoint
      query = query.where('_syncedAt', isGreaterThan: lastSync);
    }
    final snapshot = await attempt.wait(query.get(kFromServer),
        limit: kCloudCollectionTimeout);
    return [
      for (final doc in snapshot.docs)
        FirestoreRestDoc(doc.id, Map<String, dynamic>.of(doc.data())),
    ];
  }

  Future<List<FirestoreRestDoc>> _fetchRest(
      CloudSyncAttempt attempt, bool all) async {
    final user = 'users/$_currentUid';
    final meta =
        await attempt.wait(_rest.getDocument('$user/vocab_meta/checkpoint'));
    final lastSync = meta?['lastSyncedAt'];
    _adoptCheckpoint(lastSync is DateTime ? lastSync : null);

    return attempt.wait(
      lastSync is DateTime && !all
          ? _rest.runQuery(
              parentPath: user,
              collectionId: 'vocabulary',
              filterField: '_syncedAt',
              filterAfter: lastSync,
            )
          : _rest.listCollection('$user/vocabulary'),
      limit: kCloudCollectionTimeout,
    );
  }

  Future<void> _mergeAccount() async {
    if (await pullFromFirestore(forceAll: true) > 0) localRevision.value++;
    if (!needsPull) await pushAll();
  }

  Future<void> pushAll() async {
    if (_currentUid == null) return;
    final vocabBox =
        Hive.isBoxOpen(_vocabBoxName) ? Hive.box<String>(_vocabBoxName) : null;
    if (vocabBox == null || vocabBox.isEmpty) return;
    final pendingBox = Hive.box<String>(_pendingBoxName);
    for (final key in vocabBox.keys) {
      pendingBox.put(key.toString(), key.toString());
    }
    await flushPending();
  }

  /// PSRC-262 — chẩn đoán đối chiếu SỐ LƯỢNG, best-effort (KHÔNG ghi gì).
  ///
  /// Trả về `(số từ trong Hive cục bộ, số document trên cloud, số đang chờ
  /// đẩy)`; `cloud` = null khi không đọc được (offline / lỗi) để UI phân
  /// biệt "không đọc được" với "cloud thật sự rỗng", thay vì đoán. Đây là
  /// bằng chứng "nguồn vs đã tải" mà người dùng cần khi thấy danh sách thiếu.
  Future<VocabSyncDiagnostic> inspectCounts() async {
    final localCount =
        Hive.isBoxOpen(_vocabBoxName) ? Hive.box<String>(_vocabBoxName).length : 0;
    final pendingCount = Hive.isBoxOpen(_pendingBoxName)
        ? Hive.box<String>(_pendingBoxName).length
        : 0;

    int? cloudCount;
    if (_currentUid != null) {
      try {
        if (await hasCloudNetwork()) {
          final docs = _useRestSync
              ? await _rest
                  .listCollection('users/$_currentUid/vocabulary')
                  .timeout(kCloudCollectionTimeout)
              : (await db
                      .collection('users')
                      .doc(_currentUid)
                      .collection('vocabulary')
                      .get(kFromServer)
                      .timeout(kCloudCollectionTimeout))
                  .docs;
          cloudCount = docs.length;
        }
      } catch (e) {
        debugPrint('⚠️ VocabSync.inspectCounts: $e');
        cloudCount = null;
      }
    }
    return VocabSyncDiagnostic(
      localCount: localCount,
      cloudCount: cloudCount,
      pendingCount: pendingCount,
    );
  }
}

/// PSRC-262 — kết quả đối chiếu số lượng (nguồn cloud vs đã lưu cục bộ vs
/// đang chờ đẩy). `cloudCount == null` nghĩa là KHÔNG đọc được cloud.
class VocabSyncDiagnostic {
  final int localCount;
  final int? cloudCount;
  final int pendingCount;
  const VocabSyncDiagnostic({
    required this.localCount,
    required this.cloudCount,
    required this.pendingCount,
  });

  /// Cloud đọc được VÀ chứa nhiều hơn local → dấu hiệu "thiếu từ đã lưu".
  bool get cloudHasMore => cloudCount != null && cloudCount! > localCount;

  @override
  String toString() =>
      'VocabSyncDiagnostic(local=$localCount, cloud=$cloudCount, pending=$pendingCount)';
}
