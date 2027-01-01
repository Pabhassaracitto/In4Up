// SYNC-OFFLINE-AUDIT-001 / issue #391 — đổi tài khoản khi còn dữ liệu chờ.
//
// A đăng xuất, B đăng nhập trên cùng máy: không gì của A được lên cloud của B,
// không gì của B được trộn vào dữ liệu của A, và phần A đang chờ còn nguyên để
// đẩy đúng chỗ khi A quay lại. Chạy đường production; chỉ tầng platform là giả.

// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/learn_by_heart/controllers/learn_by_heart_provider.dart';
import 'package:in4up/features/learn_by_heart/models/learn_by_heart_item.dart';
import 'package:in4up/features/learn_by_heart/services/learn_by_heart_storage.dart';
import 'package:in4up/features/learn_by_heart/services/learn_by_heart_sync_service.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/services/ai_settings_cloud_sync.dart';
import 'package:in4up/services/sync_account_guard.dart';
import 'package:in4up/services/vocab_sync_service.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_cloud.dart';

const _a = 'user-a';
const _b = 'user-b';
const _boxes = [
  'vocabulary_v2',
  'vocabulary_meta',
  'concept_nodes_v1',
  'vocabulary_output_v1',
  'vocabulary_form_link_ops_v1',
  'vocab_topic_ops_v1', // VOCAB-TOPIC-MANAGE-001: journal xoá/gộp chủ đề
  'vocab_sync_pending',
];

WordEntry _word(String id, {String meaning = 'nghĩa', DateTime? updatedAt}) =>
    WordEntry(
      id: id,
      word: 'word-$id',
      meaning: meaning,
      phonetic: 'x', // có sẵn thì addWord không đi tra phiên âm
      createdAt: DateTime.utc(2026, 1, 1),
      lastReviewed: DateTime.utc(2026, 1, 1),
      updatedAt: updatedAt ?? DateTime.utc(2026, 1, 1),
    );

LearnByHeartItem _item(String id) => LearnByHeartItem(
      id: id,
      title: 'Bài $id',
      paliText: 'pali $id',
      vietnameseText: 'vi $id',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebase firebase;
  late FakeCloud cloud;
  final storage = LearnByHeartStorage.instance;
  final guard = SyncAccountGuard.instance;

  setUpAll(() async {
    firebase = await FakeFirebase.install();
    cloud = firebase.cloud;
  });

  Iterable<String> cloudOf(String uid) => cloud.pathsUnder('users/$uid/');
  Set<String> wordsOf(String uid) => {
        for (final path in cloud.pathsUnder('users/$uid/vocabulary/'))
          path.split('/').last,
      };

  // ───────────────────────────── Từ vựng ─────────────────────────────

  Box<String> words() => Hive.box<String>('vocabulary_v2');
  Box<String> queue() => Hive.box<String>('vocab_sync_pending');

  /// Mở app: provider mới đọc lại dữ liệu đang có trên máy.
  VocabularyProvider openApp(FakeAsync async) {
    final provider = VocabularyProvider();
    unawaited(provider.loadData());
    async.flushMicrotasks();
    return provider;
  }

  void signIn(FakeAsync async, VocabularyProvider provider, String uid) {
    unawaited(provider.enableSync(uid));
    async.elapse(const Duration(seconds: 10));
  }

  /// Máy của A: 'sua' và 'xoa' đã có trên cloud, A đang đăng nhập.
  void vocabCase(
    String name,
    void Function(FakeAsync async, VocabularyProvider provider) body,
  ) {
    test('Từ vựng: $name', () {
      fakeAsync((async) {
        firebase.reset();
        SharedPreferences.setMockInitialValues({});
        for (final box in _boxes) {
          unawaited(Hive.openBox<String>(box, bytes: Uint8List(0)));
        }
        unawaited(Hive.openBox<dynamic>('settings', bytes: Uint8List(0)));
        async.flushMicrotasks();
        for (final id in ['sua', 'xoa']) {
          unawaited(words().put(id, jsonEncode(_word(id).toJson())));
          cloud.putFromOtherDevice(
              'users/$_a/vocabulary/$id', _word(id).toJson());
        }
        final provider = openApp(async);
        signIn(async, provider, _a);
        expect(queue().isEmpty, isTrue);
        try {
          body(async, provider);
        } finally {
          provider.disableSync();
          firebase.connectivity.reset();
          cloud.restore();
          async.elapse(const Duration(minutes: 5));
          unawaited(Hive.close());
          async.flushMicrotasks();
        }
      });
    });
  }

  const pendingOfA = {'them', 'sua', '__del__xoa'};

  /// A thêm, sửa, xoá khi mất mạng ⇒ cả ba nằm chờ.
  void editOffline(FakeAsync async, VocabularyProvider provider) {
    firebase.connectivity.change(const [ConnectivityResult.none]);
    provider.addWord(_word('them'));
    provider.updateWordScore('sua', Skill.read, 0.5);
    provider.removeWord('xoa');
    async.elapse(const Duration(seconds: 10));
    expect(queue().keys.toSet(), pendingOfA);
  }

  void expectReachedA() {
    expect(wordsOf(_a), {'them', 'sua'});
    final sua = Map<String, dynamic>.of(
        cloud.server['users/$_a/vocabulary/sua']!)
      ..remove('_syncedAt');
    expect(WordEntry.fromJson(sua).readData.score, 0.5);
    expect(queue().isEmpty, isTrue);
  }

  vocabCase('thêm, sửa, xoá đang chờ của A không sang B; A quay lại thì đẩy đúng chỗ',
      (async, provider) {
    editOffline(async, provider);
    provider.disableSync();
    firebase.connectivity.change(const [ConnectivityResult.wifi]);

    signIn(async, provider, _b);
    unawaited(provider.syncNow());
    async.elapse(const Duration(minutes: 1));
    expect(cloudOf(_b), isEmpty);
    expect(provider.syncStatus, SyncStatus.otherAccount);
    expect(queue().keys.toSet(), pendingOfA);
    expect(words().keys.toSet(), {'them', 'sua'});

    // Nút "đẩy tất cả" cũng không được mở đường vòng.
    unawaited(provider.forcePushAll());
    async.elapse(const Duration(minutes: 1));
    expect(cloudOf(_b), isEmpty);

    provider.disableSync();
    signIn(async, provider, _a);
    async.elapse(const Duration(seconds: 10));
    expectReachedA();
    expect(cloudOf(_b), isEmpty);
  });

  vocabCase('dữ liệu của B không trộn vào dữ liệu của A', (async, provider) {
    cloud.putFromOtherDevice(
        'users/$_b/vocabulary/chi-b', _word('chi-b').toJson());
    cloud.putFromOtherDevice(
        'users/$_b/vocabulary/sua',
        _word('sua', meaning: 'của B', updatedAt: DateTime.utc(2099)).toJson());
    editOffline(async, provider);
    provider.disableSync();
    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    signIn(async, provider, _b);
    unawaited(provider.syncNow(forceAll: true));
    async.elapse(const Duration(minutes: 1));
    expect(words().containsKey('chi-b'), isFalse);
    expect(words().get('sua'), isNot(contains('của B')));

    provider.disableSync();
    signIn(async, provider, _a);
    async.elapse(const Duration(seconds: 10));
    expectReachedA();
    expect(wordsOf(_b), {'chi-b', 'sua'});
    expect(cloud.server['users/$_b/vocabulary/sua']!['meaning'], 'của B');
  });

  vocabCase('người dùng đồng ý gộp: lên B đủ cả, cloud của A đứng yên',
      (async, provider) {
    cloud.putFromOtherDevice(
        'users/$_b/vocabulary/chi-b', _word('chi-b').toJson());
    editOffline(async, provider);
    provider.disableSync();
    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    signIn(async, provider, _b);

    unawaited(guard.moveDataTo(_b));
    async.elapse(const Duration(seconds: 10));
    expect(wordsOf(_b), {'them', 'sua', 'chi-b'});
    expect(words().keys.toSet(), {'them', 'sua', 'chi-b'});
    expect(provider.allWords.map((w) => w.id), contains('chi-b'));
    expect(queue().isEmpty, isTrue);
    expect(wordsOf(_a), {'sua', 'xoa'});

    // Giờ dữ liệu là của B: đến lượt A bị chặn.
    provider.disableSync();
    signIn(async, provider, _a);
    expect(provider.syncStatus, SyncStatus.otherAccount);
    expect(wordsOf(_a), {'sua', 'xoa'});
  });

  vocabCase('lệnh ghi của A về muộn khi B đã đăng nhập', (async, provider) {
    cloud.beforeWrite = () => cloud.link = CloudLink.silent;
    provider.updateWordScore('sua', Skill.read, 0.5);
    unawaited(provider.syncNow());
    async.elapse(const Duration(seconds: 2)); // đã gửi, chưa được xác nhận
    provider.disableSync();
    cloud.beforeWrite = null;
    cloud.link = CloudLink.online;

    signIn(async, provider, _b);
    cloud.restore(); // server xác nhận lệnh cũ
    async.elapse(const Duration(minutes: 1));
    expect(cloudOf(_b), isEmpty);
    expect(queue().keys, ['sua'],
        reason: 'xác nhận về muộn không được đụng hàng đợi của phiên khác');

    provider.disableSync();
    signIn(async, provider, _a);
    async.elapse(const Duration(seconds: 10));
    expect(wordsOf(_a), {'sua', 'xoa'});
    expect(queue().isEmpty, isTrue);
  });

  vocabCase('B đăng nhập lúc mất mạng, mở lại app rồi mới có mạng',
      (async, provider) {
    editOffline(async, provider);
    provider.disableSync();
    signIn(async, provider, _b);
    provider.disableSync();

    var reopened = openApp(async); // khởi động lại, B vẫn đăng nhập
    signIn(async, reopened, _b);
    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    async.elapse(const Duration(minutes: 1));
    expect(cloudOf(_b), isEmpty);
    expect(queue().keys.toSet(), pendingOfA);
    reopened.disableSync();

    reopened = openApp(async); // khởi động lại, A đăng nhập
    signIn(async, reopened, _a);
    async.elapse(const Duration(seconds: 10));
    expectReachedA();
    reopened.disableSync();
  });

  // ──────────────────────────── Thuộc Lòng ────────────────────────────

  test('Thuộc Lòng: cloud của B trống cũng không nhận bài và chuỗi ngày của A',
      () {
    fakeAsync((async) {
      firebase.reset();
      SharedPreferences.setMockInitialValues({});
      storage.debugResetPrefsCache();
      unawaited(storage.saveItems([_item('a'), _item('b')]));
      async.flushMicrotasks();
      final provider = LearnByHeartProvider();
      unawaited(provider.loadData());
      async.flushMicrotasks();
      unawaited(provider.enableSync(_a));
      async.elapse(const Duration(seconds: 10));
      expect(cloud.pathsUnder('users/$_a/learn_by_heart/'), hasLength(2));

      firebase.connectivity.change(const [ConnectivityResult.none]);
      unawaited(provider.toggleFavorite('a'));
      unawaited(provider.deleteItem('b'));
      async.elapse(const Duration(seconds: 10));
      provider.disableSync();
      firebase.connectivity.change(const [ConnectivityResult.wifi]);

      unawaited(provider.enableSync(_b));
      async.elapse(const Duration(seconds: 10));
      unawaited(provider.syncNow(forceAll: true));
      async.elapse(const Duration(minutes: 1));
      unawaited(provider.pushAllToCloud());
      async.elapse(const Duration(minutes: 1));
      expect(cloudOf(_b), isEmpty);
      expect(provider.syncStatus, LhbSyncStatus.otherAccount);
      Set<String>? waiting;
      unawaited(storage.loadPendingIds().then((ids) => waiting = ids));
      async.flushMicrotasks();
      expect(waiting, containsAll(['a', 'b']));

      provider.disableSync();
      unawaited(provider.enableSync(_a));
      async.elapse(const Duration(seconds: 20));
      expect(cloud.server['users/$_a/learn_by_heart/a']!['isFavorite'], isTrue);
      expect(cloud.server['users/$_a/learn_by_heart/b']!['deleted'], isTrue);
      expect(cloudOf(_b), isEmpty);
      provider.disableSync();
      async.elapse(const Duration(minutes: 1));
    });
  });

  // ─────────────────────────── Cài đặt AI ────────────────────────────

  test('Cài đặt AI: khoá API của A không lên tài khoản B', () {
    fakeAsync((async) {
      firebase.reset();
      SharedPreferences.setMockInitialValues({});
      final store = AiProviderStore.instance;
      final sync = AiSettingsCloudSync.instance;
      unawaited(store.ensureLoaded());
      async.flushMicrotasks();
      sync.attach(store: store);

      firebase.auth.signIn(_a);
      async.elapse(const Duration(seconds: 5));
      unawaited(store.upsert(const AiProviderConfig(
        id: 'a-provider',
        label: 'A',
        baseUrl: 'https://a.example/v1',
        apiKey: 'khoa-thu-cua-A',
      )));
      async.elapse(const Duration(seconds: 10));
      const docOfA = 'users/$_a/ai_settings/current';
      expect(cloud.server[docOfA]!['payload'], contains('khoa-thu-cua-A'));

      unawaited(firebase.auth.signOut());
      async.elapse(const Duration(seconds: 1));
      firebase.auth.signIn(_b);
      async.elapse(const Duration(minutes: 1));
      unawaited(sync.syncNow());
      async.elapse(const Duration(minutes: 1));
      expect(cloudOf(_b), isEmpty);
      expect(sync.status.state, AiSettingsSyncState.otherAccount);
      expect(store.byId('a-provider'), isNotNull);

      unawaited(firebase.auth.signOut());
      async.elapse(const Duration(seconds: 1));
      firebase.auth.signIn(_a);
      async.elapse(const Duration(seconds: 10));
      expect(sync.status.state, AiSettingsSyncState.ok);
      expect(cloud.server[docOfA]!['payload'], contains('khoa-thu-cua-A'));

      // Chỉ khi người dùng đồng ý gộp thì khoá mới lên tài khoản B.
      unawaited(firebase.auth.signOut());
      async.elapse(const Duration(seconds: 1));
      firebase.auth.signIn(_b);
      async.elapse(const Duration(seconds: 10));
      expect(cloudOf(_b), isEmpty);
      unawaited(guard.moveDataTo(_b));
      async.elapse(const Duration(seconds: 10));
      expect(sync.status.state, AiSettingsSyncState.ok);
      expect(cloud.server['users/$_b/ai_settings/current']!['payload'],
          contains('khoa-thu-cua-A'));
      unawaited(firebase.auth.signOut());
      async.elapse(const Duration(minutes: 1));
    });
  });

  // ─────────────────────── Cập nhật từ bản cũ ────────────────────────

  vocabCase('bản cũ đã đổi A sang B khi còn hàng đợi của A, rồi mới nâng cấp',
      (async, provider) {
    editOffline(async, provider);
    provider.disableSync();
    firebase.connectivity.change(const [ConnectivityResult.wifi]);
    SharedPreferences.setMockInitialValues({}); // bản cũ không ghi chủ

    // Mở bản mới: phiên khôi phục là B, nhưng không gì chứng minh dữ liệu của B.
    unawaited(guard.noteRestoredSession(_b));
    async.flushMicrotasks();
    var reopened = openApp(async);
    signIn(async, reopened, _b);
    unawaited(reopened.syncNow(forceAll: true));
    async.elapse(const Duration(minutes: 1));
    expect(cloudOf(_b), isEmpty);
    expect(reopened.syncStatus, SyncStatus.otherAccount);
    expect(queue().keys.toSet(), pendingOfA);
    reopened.disableSync();

    // A quay lại cũng phải xác nhận, rồi mới đẩy tiếp.
    reopened = openApp(async);
    signIn(async, reopened, _a);
    expect(queue().keys.toSet(), pendingOfA);
    unawaited(guard.moveDataTo(_a));
    async.elapse(const Duration(seconds: 10));
    expectReachedA();
    expect(cloudOf(_b), isEmpty);
    reopened.disableSync();
  });

  group('chưa biết dữ liệu trên máy của ai', () {
    test('máy chưa từng đăng nhập: tài khoản đầu tiên nhận dữ liệu', () async {
      SharedPreferences.setMockInitialValues({});
      await guard.noteRestoredSession(null);
      expect(await guard.allows(_a), isTrue);
      expect(await guard.allows(_b), isFalse);
      await guard.noteRestoredSession(_b);
      expect(await guard.allows(_b), isFalse);
      expect(await guard.allows(_a), isTrue);
    });

    test('hai tài khoản cùng hỏi một lúc: chỉ một được nhận', () async {
      for (final pair in [
        [_a, _b],
        [_b, _a],
      ]) {
        SharedPreferences.setMockInitialValues({});
        // Ai được nhận không quan trọng (chưa ai đồng bộ gì); quan trọng là
        // đúng một, và hỏi lại vẫn ra câu trả lời đó.
        final answers = await Future.wait(pair.map(guard.allows));
        expect(answers.where((allowed) => allowed), hasLength(1));
        expect(await Future.wait(pair.map(guard.allows)), answers);
        expect(await Future.wait(pair.reversed.map(guard.allows)),
            answers.reversed);
      }
    });

    test('phiên còn lại từ bản cũ không phải bằng chứng: phải hỏi', () async {
      SharedPreferences.setMockInitialValues({});
      await guard.noteRestoredSession(_b);
      expect(await guard.allows(_b), isFalse);
      expect(await guard.allows(_a), isFalse);
      await guard.moveDataTo(_b);
      expect(await guard.allows(_b), isTrue);
      expect(await guard.allows(_a), isFalse);
    });

    test('đã đăng xuất nhưng máy từng đồng bộ: phải hỏi', () async {
      SharedPreferences.setMockInitialValues(
          {'ai_settings_last_synced_ms_v1': 1});
      expect(await Future.wait([_a, _b].map(guard.allows)), [false, false]);
      await guard.moveDataTo(_a);
      expect(await guard.allows(_a), isTrue);
    });
  });
}
