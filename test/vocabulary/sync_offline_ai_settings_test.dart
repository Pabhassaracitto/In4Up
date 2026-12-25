// SYNC-OFFLINE-AUDIT-001 — "Server & API": đồng bộ cấu hình AI khi mất mạng.
//
// AiSettingsCloudSync là singleton chỉ gắn được một lần (`attach`), nên các
// bước nối tiếp nhau trong một ca, đúng như một phiên dùng thật.

// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/services/ai_settings_cloud_sync.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_cloud.dart';

const _doc = 'users/user-a/ai_settings/current';

AiProviderConfig _provider(String id) =>
    AiProviderConfig(id: id, label: id, baseUrl: 'https://$id.example/v1');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebase firebase;
  late FakeCloud cloud;

  setUpAll(() async {
    firebase = await FakeFirebase.install();
    cloud = firebase.cloud;
  });

  test('mất mạng thì dừng và báo lỗi; thử lại không mất cấu hình bên nào', () {
    fakeAsync((async) {
      firebase.reset();
      SharedPreferences.setMockInitialValues({});
      final store = AiProviderStore.instance;
      final sync = AiSettingsCloudSync.instance;
      unawaited(store.ensureLoaded());
      async.flushMicrotasks();
      sync.attach(store: store);

      Set<String> cloudProviders() {
        final payload = jsonDecode(cloud.server[_doc]!['payload'] as String);
        return {
          for (final provider in (payload as Map)['providers'] as List)
            (provider as Map)['id'] as String,
        };
      }

      bool isDirty() {
        bool? dirty;
        SharedPreferences.getInstance()
            .then((prefs) => dirty = prefs.getBool('ai_settings_dirty_v1'));
        async.flushMicrotasks();
        return dirty ?? false;
      }

      // Máy khác đã lưu cấu hình; máy này đăng nhập đúng lúc mạng chết.
      cloud.putFromOtherDevice(_doc, {
        'payload': jsonEncode(AiSettingsSnapshot(
          providers: [_provider('other-device')],
          updatedAtMs: 1000,
        ).toJson()),
      });
      cloud.link = CloudLink.silent;
      firebase.auth.signIn('user-a');
      async.elapse(const Duration(minutes: 1));
      expect(sync.status.state, AiSettingsSyncState.error);

      // Vẫn mất mạng, người dùng thêm một provider.
      unawaited(store.upsert(_provider('this-device')));
      async.elapse(const Duration(minutes: 1));
      expect(sync.status.state, AiSettingsSyncState.error,
          reason: 'không được kẹt ở "đang đồng bộ"');
      expect(isDirty(), isTrue);
      expect(cloudProviders(), {'other-device'});

      // Có mạng lại, bấm "Đẩy lên Firebase".
      cloud.restore();
      unawaited(sync.syncNow(store: store));
      async.elapse(const Duration(seconds: 2));
      expect(sync.status.state, AiSettingsSyncState.ok);
      expect(cloudProviders(), containsAll(['other-device', 'this-device']));
      expect(store.byId('other-device'), isNotNull);
      expect(isDirty(), isFalse);

      // Mất mạng đúng lúc ghi; bấm lại nhiều lần không xếp thêm bản sao.
      cloud.beforeWrite = () => cloud.link = CloudLink.silent;
      unawaited(store.upsert(_provider('late')));
      async.elapse(const Duration(minutes: 1));
      expect(sync.status.state, AiSettingsSyncState.error);
      expect(isDirty(), isTrue);
      final afterFirst = cloud.writes;
      for (var i = 0; i < 3; i++) {
        unawaited(sync.syncNow(store: store));
        async.elapse(const Duration(minutes: 1));
        expect(sync.status.state, AiSettingsSyncState.error);
      }
      expect(cloud.writes, afterFirst);

      // Sửa tiếp khi lệnh cũ còn treo rồi có mạng lại: bản mới nhất phải lên.
      unawaited(store.upsert(_provider('latest')));
      async.flushMicrotasks();
      cloud.beforeWrite = null;
      cloud.restore();
      async.elapse(const Duration(seconds: 10));
      expect(sync.status.state, AiSettingsSyncState.ok);
      expect(cloudProviders(), containsAll(['late', 'latest']));
      expect(isDirty(), isFalse);

      // Đăng xuất khi một lượt đang treo: kết quả về muộn không báo thành công.
      cloud.link = CloudLink.silent;
      unawaited(sync.syncNow(store: store));
      async.elapse(const Duration(seconds: 1));
      unawaited(firebase.auth.signOut());
      async.flushMicrotasks();
      cloud.restore();
      async.elapse(const Duration(minutes: 3));
      expect(sync.status.state, AiSettingsSyncState.signedOut);
    });
  });
}
