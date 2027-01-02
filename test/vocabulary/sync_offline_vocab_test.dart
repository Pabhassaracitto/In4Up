// SYNC-OFFLINE-AUDIT-001 — WordList: Hive ↔ Firestore khi mất/tắt mạng.
//
// Chạy đúng đường production (VocabularyProvider → VocabSyncService → plugin
// cloud_firestore); chỉ tầng platform là giả. Thời gian do FakeAsync điều
// khiển nên "chờ 3 phút" không tốn giây nào.

// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/services/sync_account_guard.dart';
import 'package:in4up/services/vocab_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_cloud.dart';

const _uid = 'user-a';
const _boxes = [
  'vocabulary_v2',
  'vocabulary_meta',
  'concept_nodes_v1',
  'vocabulary_output_v1',
  'vocabulary_form_link_ops_v1',
  'vocab_topic_ops_v1', // VOCAB-TOPIC-MANAGE-001: journal xoá/gộp chủ đề
  'vocab_sync_pending',
];

String _path(String id, {String uid = _uid}) => 'users/$uid/vocabulary/$id';

Map<String, dynamic> _word(String id, {String meaning = 'nghĩa'}) => WordEntry(
      id: id,
      word: 'word-$id',
      meaning: meaning,
      createdAt: DateTime.utc(2026, 1, 1),
      lastReviewed: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ).toJson();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebase firebase;
  late FakeCloud cloud;

  setUpAll(() async {
    firebase = await FakeFirebase.install();
    cloud = firebase.cloud;
  });

  Box<String> words() => Hive.box<String>('vocabulary_v2');
  Box<String> queue() => Hive.box<String>('vocab_sync_pending');

  /// Mỗi ca có box trong bộ nhớ + provider mới, tất cả trong cùng FakeAsync.
  void offlineCase(
    String name,
    void Function(FakeAsync async, VocabularyProvider provider) body, {
    int localWords = 1,
  }) {
    test(name, () {
      fakeAsync((async) {
        firebase.reset();
        SharedPreferences.setMockInitialValues({});
        for (final box in _boxes) {
          unawaited(Hive.openBox<String>(box, bytes: Uint8List(0)));
        }
        unawaited(Hive.openBox<dynamic>('settings', bytes: Uint8List(0)));
        async.flushMicrotasks();
        for (var i = 0; i < localWords; i++) {
          unawaited(words().put('w$i', jsonEncode(_word('w$i'))));
        }
        final provider = VocabularyProvider();
        unawaited(provider.loadData());
        async.flushMicrotasks();
        try {
          body(async, provider);
        } finally {
          provider.disableSync();
          cloud.restore();
          async.elapse(const Duration(minutes: 5));
          unawaited(Hive.close());
          async.flushMicrotasks();
        }
      });
    });
  }

  /// Bật đồng bộ khi mạng còn tốt.
  void signIn(FakeAsync async, VocabularyProvider provider) {
    unawaited(provider.enableSync(_uid));
    async.elapse(const Duration(seconds: 10));
    expect(provider.isSyncEnabled, isTrue);
  }

  /// Sửa một từ qua API production (ghi Hive + xếp hàng đợi).
  void edit(VocabularyProvider provider, String id, double score) =>
      provider.updateWordScore(id, Skill.read, score);

  double cloudScore(String id) {
    final data = Map<String, dynamic>.of(cloud.server[_path(id)]!)
      ..remove('_syncedAt');
    return WordEntry.fromJson(data).readData.score;
  }

  Iterable<String> cloudWords() => cloud.pathsUnder('users/$_uid/vocabulary/');

  offlineCase('mất mạng từ trước: dừng ngay, báo lỗi, giữ hàng đợi',
      (async, provider) {
    signIn(async, provider);
    firebase.connectivity.change(const [ConnectivityResult.none]);
    cloud.link = CloudLink.offline;
    edit(provider, 'w0', 0.5);
    final sent = cloud.writes;

    var finished = false;
    unawaited(provider.syncNow().then((_) => finished = true));
    async.elapse(const Duration(seconds: 6));

    expect(finished, isTrue);
    expect(provider.syncStatus, SyncStatus.error);
    expect(queue().keys, ['w0']);
    expect(words().containsKey('w0'), isTrue);
    expect(cloud.writes, sent, reason: 'không có mạng thì không gửi lệnh ghi');
  });

  offlineCase('có sóng nhưng không có Internet: hết hạn chờ rồi báo lỗi',
      (async, provider) {
    signIn(async, provider);
    cloud.link = CloudLink.silent;
    edit(provider, 'w0', 0.5);

    var finished = false;
    unawaited(provider.syncNow().then((_) => finished = true));
    async.elapse(const Duration(minutes: 3));

    expect(finished, isTrue, reason: 'syncNow phải kết thúc hữu hạn');
    expect(provider.syncStatus, SyncStatus.error);
    expect(queue().keys, ['w0']);
    expect(cloudWords(), isEmpty);
  });

  offlineCase('mất mạng đúng lúc đẩy: spinner dừng, có mạng lại thì đẩy nốt',
      (async, provider) {
    signIn(async, provider);
    edit(provider, 'w0', 0.5);
    cloud.beforeWrite = () => cloud.link = CloudLink.silent;

    unawaited(provider.syncNow());
    async.elapse(const Duration(minutes: 3));
    expect(provider.syncStatus, SyncStatus.error);
    expect(queue().keys, ['w0'], reason: 'chưa ack thì chưa được xoá');

    cloud.beforeWrite = null;
    cloud.restore();
    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    async.elapse(const Duration(seconds: 2));
    unawaited(provider.syncNow());
    async.elapse(const Duration(seconds: 2));

    expect(queue().isEmpty, isTrue);
    expect(provider.syncStatus, isNot(SyncStatus.error));
    expect(provider.syncStatus, isNot(SyncStatus.syncing));
    expect(cloudScore('w0'), 0.5);
    expect(cloudWords(), hasLength(1));
  });

  offlineCase('đứt giữa hai lô: lô đã xác nhận không gửi lại, lô sau còn nguyên',
      localWords: 401, (async, provider) {
    signIn(async, provider);
    for (var i = 0; i < 401; i++) {
      edit(provider, 'w$i', 0.5);
    }
    var batches = 0;
    cloud.beforeWrite = () {
      if (++batches == 2) cloud.link = CloudLink.silent;
    };

    unawaited(provider.syncNow());
    async.elapse(const Duration(minutes: 3));
    expect(provider.syncStatus, SyncStatus.error);
    expect(queue().length, 1);
    expect(cloudWords(), hasLength(400));

    cloud.beforeWrite = null;
    cloud.restore();
    unawaited(provider.syncNow());
    async.elapse(const Duration(seconds: 5));
    expect(queue().isEmpty, isTrue);
    expect(cloudWords(), hasLength(401));
    expect(words().length, 401);
  });

  offlineCase('bấm thử lại nhiều lần khi mạng vẫn chết: không chồng lệnh ghi',
      (async, provider) {
    signIn(async, provider);
    edit(provider, 'w0', 0.5);
    cloud.beforeWrite = () => cloud.link = CloudLink.silent;
    unawaited(provider.syncNow());
    async.elapse(const Duration(minutes: 3));
    final afterFirst = cloud.writes;

    for (var i = 0; i < 3; i++) {
      unawaited(VocabSyncService().flushPending());
      async.elapse(const Duration(minutes: 3));
      expect(provider.syncStatus, SyncStatus.error);
    }
    expect(cloud.writes, afterFirst,
        reason: 'lệnh cũ còn nằm trong SDK thì không xếp thêm bản sao');

    // Người dùng sửa tiếp trong lúc mất mạng: bản mới nhất phải lên.
    edit(provider, 'w0', 0.9);
    cloud.beforeWrite = null;
    cloud.restore();
    async.elapse(const Duration(seconds: 10));
    expect(queue().isEmpty, isTrue);
    expect(cloudScore('w0'), 0.9);
  });

  offlineCase('sửa tiếp trong lúc đang đẩy: thay đổi mới không bị rớt',
      (async, provider) {
    signIn(async, provider);
    edit(provider, 'w0', 0.3);
    cloud.writeDelay = const Duration(seconds: 8);
    unawaited(VocabSyncService().flushPending());
    async.elapse(const Duration(seconds: 1));

    edit(provider, 'w0', 0.8);
    async.elapse(const Duration(minutes: 2));

    expect(queue().isEmpty, isTrue);
    expect(cloudScore('w0'), 0.8);
  });

  offlineCase('cache của SDK không được tính là đã đồng bộ', (async, provider) {
    signIn(async, provider);
    cloud.putFromOtherDevice(_path('remote'), _word('remote'));
    cloud.link = CloudLink.offline; // máy vẫn báo có Wi-Fi

    unawaited(provider.syncNow());
    async.elapse(const Duration(minutes: 1));
    expect(provider.syncStatus, SyncStatus.error);

    cloud.restore();
    unawaited(provider.syncNow(forceAll: true));
    async.elapse(const Duration(seconds: 2));
    expect(words().containsKey('remote'), isTrue);
    expect(words().containsKey('w0'), isTrue);
    expect(provider.syncStatus, isNot(SyncStatus.error));
  });

  offlineCase('server từ chối: báo lỗi, giữ nguyên hàng đợi và dữ liệu',
      (async, provider) {
    signIn(async, provider);
    edit(provider, 'w0', 0.5);
    cloud.link = CloudLink.denied;
    unawaited(provider.syncNow());
    async.elapse(const Duration(seconds: 6));
    expect(provider.syncStatus, SyncStatus.error);
    expect(queue().keys, ['w0']);
    expect(words().containsKey('w0'), isTrue);
  });

  offlineCase('mở app khi mạng chết: vẫn bật đồng bộ, không rớt từ vừa sửa',
      (async, provider) {
    cloud.link = CloudLink.silent;
    unawaited(provider.enableSync(_uid));
    async.elapse(const Duration(seconds: 1));
    edit(provider, 'w0', 0.7); // đang chờ mạng, chưa bật xong
    async.elapse(const Duration(minutes: 5));

    expect(provider.isSyncEnabled, isTrue, reason: 'để còn nút thử lại');
    expect(provider.syncStatus, SyncStatus.error);
    expect(queue().keys, ['w0']);

    cloud.restore();
    unawaited(provider.syncNow());
    async.elapse(const Duration(seconds: 5));
    expect(queue().isEmpty, isTrue);
    expect(cloudScore('w0'), 0.7);
  });

  offlineCase('có mạng lại: kéo trước rồi mới đẩy, không đè bản mới hơn',
      (async, provider) {
    cloud.link = CloudLink.silent;
    unawaited(provider.enableSync(_uid));
    async.elapse(const Duration(seconds: 1));
    edit(provider, 'w0', 0.7);
    async.elapse(const Duration(minutes: 5));

    // Trong lúc máy này mất mạng, máy khác lưu một bản MỚI HƠN của cùng từ.
    cloud.putFromOtherDevice(_path('w0'), {
      ..._word('w0', meaning: 'bản mới từ máy khác'),
      'updatedAt': DateTime.utc(2099).toIso8601String(),
    });
    cloud.restore();
    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    async.elapse(const Duration(seconds: 10));

    expect(cloud.server[_path('w0')]!['meaning'], 'bản mới từ máy khác');
    expect(provider.allWords.single.meaning, 'bản mới từ máy khác');
    expect(queue().isEmpty, isTrue);
  });

  offlineCase('mở app khi mất mạng, không có gì chờ đẩy: có mạng lại thì kéo về',
      (async, provider) {
    cloud.putFromOtherDevice(_path('remote'), _word('remote'));
    firebase.connectivity.change(const [ConnectivityResult.none]);
    unawaited(provider.enableSync(_uid));
    async.elapse(const Duration(seconds: 5));
    expect(provider.syncStatus, SyncStatus.error);
    expect(queue().isEmpty, isTrue);

    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    async.elapse(const Duration(seconds: 5));
    expect(provider.syncStatus, isNot(SyncStatus.error));
    expect(words().containsKey('remote'), isTrue);
    expect(words().containsKey('w0'), isTrue);
  });

  offlineCase('xoá từ lúc mất mạng: thử lại không làm từ sống lại',
      (async, provider) {
    cloud.putFromOtherDevice(_path('w0'), _word('w0'));
    signIn(async, provider);
    firebase.connectivity.change(const [ConnectivityResult.none]);
    provider.removeWord('w0');
    async.elapse(const Duration(minutes: 1));
    expect(queue().keys, ['__del__w0']);

    firebase.connectivity.reset();
    unawaited(provider.syncNow(forceAll: true));
    async.elapse(const Duration(seconds: 5));
    expect(words().isEmpty, isTrue);
    expect(cloudWords(), isEmpty);
    expect(queue().isEmpty, isTrue);
  });

  offlineCase('đăng xuất giữa lượt đang treo: phiên mới không bị kẹt hay lẫn',
      (async, provider) {
    signIn(async, provider);
    cloud.putFromOtherDevice(_path('only-a'), _word('only-a'));
    cloud.link = CloudLink.silent;
    unawaited(provider.syncNow(forceAll: true));
    async.elapse(const Duration(seconds: 1));

    provider.disableSync();
    expect(provider.isSyncEnabled, isFalse);
    expect(provider.syncStatus, isNot(SyncStatus.syncing));

    // Đăng nhập tài khoản khác khi mạng đã tốt; trả lời của phiên cũ về muộn.
    cloud.link = CloudLink.online;
    cloud.putFromOtherDevice(_path('only-b', uid: 'user-b'), _word('only-b'));
    // B đã nhận dữ liệu trên máy; chưa nhận thì sync_account_switch_test phủ.
    unawaited(SyncAccountGuard.instance.moveDataTo('user-b'));
    unawaited(provider.enableSync('user-b'));
    async.elapse(const Duration(seconds: 5));
    cloud.restore();
    async.elapse(const Duration(minutes: 3));

    expect(provider.isSyncEnabled, isTrue);
    expect(words().containsKey('only-b'), isTrue);
    expect(words().containsKey('only-a'), isFalse,
        reason: 'kết quả đọc của phiên đã đăng xuất phải bị bỏ');
    expect(provider.syncStatus, isNot(SyncStatus.syncing));
    expect(provider.syncStatus, isNot(SyncStatus.error));
  });

  offlineCase('không đọc được cloud thì chẩn đoán báo null, không báo 0',
      (async, provider) {
    signIn(async, provider);
    cloud.link = CloudLink.silent;
    VocabSyncDiagnostic? result;
    unawaited(provider.inspectSyncCounts().then((value) => result = value));
    async.elapse(const Duration(minutes: 3));
    expect(result, isNotNull);
    expect(result!.cloudCount, isNull);
    expect(result!.localCount, 1);
  });
}
