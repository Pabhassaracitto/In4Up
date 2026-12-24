// SYNC-OFFLINE-AUDIT-001 — Thuộc Lòng: SharedPreferences ↔ Firestore khi
// mất/tắt mạng. Đường production: LearnByHeartProvider →
// LearnByHeartSyncService → plugin; chỉ tầng platform là giả.

// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/learn_by_heart/controllers/learn_by_heart_provider.dart';
import 'package:in4up/features/learn_by_heart/models/learn_by_heart_item.dart';
import 'package:in4up/features/learn_by_heart/services/learn_by_heart_storage.dart';
import 'package:in4up/features/learn_by_heart/services/learn_by_heart_sync_service.dart';
import 'package:in4up/services/sync_account_guard.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_cloud.dart';

const _uid = 'user-a';

String _path(String id, {String uid = _uid}) => 'users/$uid/learn_by_heart/$id';

LearnByHeartItem _item(String id, {String title = 'Bài'}) => LearnByHeartItem(
      id: id,
      title: title,
      paliText: 'pali $id',
      vietnameseText: 'vi $id',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

Map<String, dynamic> _remote(String id) => {
      ..._item(id).toJson(),
      'updatedAt': DateTime.utc(2026, 1, 1).toIso8601String(),
      'deleted': false,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebase firebase;
  late FakeCloud cloud;
  final storage = LearnByHeartStorage.instance;

  setUpAll(() async {
    firebase = await FakeFirebase.install();
    cloud = firebase.cloud;
  });

  void offlineCase(
    String name,
    void Function(FakeAsync async, LearnByHeartProvider provider) body,
  ) {
    test(name, () {
      fakeAsync((async) {
        firebase.reset();
        // Tài khoản đã đồng bộ từ trước ⇒ không rơi vào nhánh "lần đầu, cloud
        // trống thì đẩy hết".
        cloud.putFromOtherDevice(
            'users/$_uid/lhb_meta/checkpoint', <String, dynamic>{});
        cloud.server['users/$_uid/lhb_meta/checkpoint']!['lastSyncedAt'] =
            cloud.server['users/$_uid/lhb_meta/checkpoint']!['_syncedAt'];
        SharedPreferences.setMockInitialValues({});
        storage.debugResetPrefsCache();
        unawaited(storage.saveItems([_item('a'), _item('b')]));
        async.flushMicrotasks();
        final provider = LearnByHeartProvider();
        unawaited(provider.loadData());
        async.flushMicrotasks();
        try {
          body(async, provider);
        } finally {
          provider.disableSync();
          cloud.restore();
          async.elapse(const Duration(minutes: 5));
        }
      });
    });
  }

  Set<String> queue(FakeAsync async) {
    Set<String>? ids;
    unawaited(storage.loadPendingIds().then((value) => ids = value));
    async.flushMicrotasks();
    return ids!;
  }

  void signIn(FakeAsync async, LearnByHeartProvider provider) {
    unawaited(provider.enableSync(_uid));
    async.elapse(const Duration(seconds: 10));
    expect(provider.isSyncEnabled, isTrue);
    expect(queue(async), isEmpty);
  }

  void toggle(FakeAsync async, LearnByHeartProvider provider, String id) {
    unawaited(provider.toggleFavorite(id));
    async.flushMicrotasks();
  }

  bool cloudFavorite(String id) =>
      cloud.server[_path(id)]!['isFavorite'] as bool;

  offlineCase('mất mạng từ trước: dừng ngay, báo lỗi, giữ hàng đợi',
      (async, provider) {
    signIn(async, provider);
    firebase.connectivity.change(const [ConnectivityResult.none]);
    cloud.link = CloudLink.offline;
    toggle(async, provider, 'a');
    final sent = cloud.writes;

    var finished = false;
    unawaited(provider.syncNow().then((_) => finished = true));
    async.elapse(const Duration(seconds: 6));

    expect(finished, isTrue);
    expect(provider.syncStatus, LhbSyncStatus.error);
    expect(queue(async), {'a'});
    expect(cloud.writes, sent);
    expect(provider.allItems.map((item) => item.id), ['a', 'b']);
  });

  offlineCase('mất mạng đúng lúc đẩy: dừng, báo lỗi; có mạng lại thì tự xong',
      (async, provider) {
    signIn(async, provider);
    toggle(async, provider, 'a');
    cloud.beforeWrite = () => cloud.link = CloudLink.silent;

    var finished = false;
    unawaited(provider.syncNow().then((_) => finished = true));
    async.elapse(const Duration(minutes: 3));
    expect(finished, isTrue, reason: 'syncNow phải kết thúc hữu hạn');
    expect(provider.syncStatus, LhbSyncStatus.error);
    expect(queue(async), {'a'});

    // Sửa thêm lúc đang mất mạng, rồi mạng trở lại: cả hai bài phải lên.
    toggle(async, provider, 'b');
    cloud.beforeWrite = null;
    cloud.restore();
    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    async.elapse(const Duration(seconds: 2));

    expect(queue(async), isEmpty);
    expect(cloudFavorite('a'), isTrue);
    expect(cloudFavorite('b'), isTrue);
    expect(cloud.pathsUnder('users/$_uid/learn_by_heart/'), hasLength(2));
    expect(provider.syncStatus, isNot(LhbSyncStatus.error));
    expect(provider.syncStatus, isNot(LhbSyncStatus.syncing));
  });

  offlineCase('mạng chết cả khi thử lại: không xếp thêm bản sao lệnh ghi',
      (async, provider) {
    signIn(async, provider);
    toggle(async, provider, 'a');
    cloud.beforeWrite = () => cloud.link = CloudLink.silent;
    unawaited(provider.syncNow());
    async.elapse(const Duration(minutes: 3));
    final afterFirst = cloud.writes;
    for (var i = 0; i < 3; i++) {
      unawaited(provider.pushAllToCloud());
      async.elapse(const Duration(minutes: 3));
      expect(provider.syncStatus, LhbSyncStatus.error);
    }
    expect(cloud.writes, afterFirst);
    expect(queue(async), {'a', 'b'});
  });

  offlineCase('sửa tiếp trong lúc đang đẩy: thay đổi mới không bị rớt',
      (async, provider) {
    signIn(async, provider);
    toggle(async, provider, 'a'); // → true
    cloud.writeDelay = const Duration(seconds: 8);
    unawaited(provider.syncNow());
    async.elapse(const Duration(seconds: 1));
    toggle(async, provider, 'a'); // → false khi bản true còn đang bay
    async.elapse(const Duration(minutes: 2));

    expect(queue(async), isEmpty);
    expect(cloudFavorite('a'), isFalse);
  });

  offlineCase('cache của SDK không được tính là đã đồng bộ', (async, provider) {
    signIn(async, provider);
    cloud.link = CloudLink.offline;
    unawaited(provider.syncNow());
    async.elapse(const Duration(minutes: 1));
    expect(provider.syncStatus, LhbSyncStatus.error);
    expect(provider.allItems, hasLength(2));

    cloud.restore();
    cloud.putFromOtherDevice(_path('c'), _remote('c'));
    unawaited(provider.syncNow(forceAll: true));
    async.elapse(const Duration(seconds: 2));
    expect(provider.allItems.map((item) => item.id), containsAll(['a', 'b', 'c']));
    expect(provider.syncStatus, isNot(LhbSyncStatus.error));
  });

  offlineCase('đăng xuất giữa lượt đang treo: phiên mới không bị kẹt hay lẫn',
      (async, provider) {
    signIn(async, provider);
    cloud.putFromOtherDevice(_path('only-a'), _remote('only-a'));
    cloud.link = CloudLink.silent;
    unawaited(provider.syncNow(forceAll: true));
    async.elapse(const Duration(seconds: 1));

    provider.disableSync();
    expect(provider.syncStatus, LhbSyncStatus.idle);

    cloud.link = CloudLink.online;
    cloud.putFromOtherDevice(_path('only-b', uid: 'user-b'), _remote('only-b'));
    // B đã nhận dữ liệu trên máy; chưa nhận thì sync_account_switch_test phủ.
    unawaited(SyncAccountGuard.instance.moveDataTo('user-b'));
    unawaited(provider.enableSync('user-b'));
    async.elapse(const Duration(seconds: 5));
    cloud.restore();
    async.elapse(const Duration(minutes: 3));

    final ids = provider.allItems.map((item) => item.id);
    expect(ids, contains('only-b'));
    expect(ids, isNot(contains('only-a')));
    expect(provider.syncStatus, isNot(LhbSyncStatus.syncing));
    expect(provider.syncStatus, isNot(LhbSyncStatus.error));
  });
}
