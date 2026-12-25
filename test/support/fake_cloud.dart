// test/support/fake_cloud.dart
//
// SYNC-OFFLINE-AUDIT-001 — Firestore/Auth/Connectivity GIẢ để chạy đúng code
// đồng bộ production mà không chạm dịch vụ thật.
//
// Bản giả nằm ở tầng platform-interface (dưới API công khai của plugin), nên
// service/provider trong lib/ chạy nguyên vẹn. Hành vi bám SDK Firestore:
//   • GHI khi mất mạng: lệnh nằm trong hàng đợi của SDK, future KHÔNG xong
//     cho tới khi server xác nhận — có mạng lại SDK tự gửi, đúng thứ tự.
//   • ĐỌC mặc định (server + cache) khi mất mạng: trả bản lưu đệm.
//   • ĐỌC `Source.server` khi mất mạng: lỗi `unavailable`, hoặc im lặng nếu
//     sóng vẫn báo có mà gói tin không đi (Wi-Fi không Internet).

// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';

enum CloudLink {
  /// Server trả lời ngay.
  online,

  /// SDK biết là mất mạng.
  offline,

  /// Có sóng nhưng không có Internet: không lỗi, không trả lời.
  silent,

  /// Server từ chối (hết quyền / phiên hết hạn).
  denied,
}

class CloudView {
  const CloudView(this.docs, {required this.fromCache});
  final Map<String, Map<String, dynamic>> docs;
  final bool fromCache;
}

/// Kho "server" + "bản lưu đệm trên máy" + hàng đợi ghi của SDK.
class FakeCloud {
  final Map<String, Map<String, dynamic>> server = {};
  final Map<String, Map<String, dynamic>> cache = {};

  CloudLink link = CloudLink.online;

  /// Server xác nhận chậm bao lâu (chỉ khi [CloudLink.online]).
  Duration writeDelay = Duration.zero;

  /// Số lệnh ghi app đã giao cho SDK (mỗi batch/set/update/delete là một).
  int writes = 0;
  int reads = 0;

  /// Móc để ngắt mạng ĐÚNG lúc một lệnh sắp được gửi.
  void Function()? beforeWrite;
  void Function()? beforeRead;

  final List<void Function()> _held = [];
  int _tick = 0;

  int get heldRequests => _held.length;

  void reset() {
    server.clear();
    cache.clear();
    _held.clear();
    link = CloudLink.online;
    writeDelay = Duration.zero;
    writes = 0;
    reads = 0;
    beforeWrite = null;
    beforeRead = null;
  }

  /// Có mạng lại: SDK gửi nốt những gì đang giữ, đúng thứ tự.
  void restore() {
    link = CloudLink.online;
    final held = List<void Function()>.of(_held);
    _held.clear();
    for (final release in held) {
      release();
    }
  }

  /// Ghi thẳng lên server như thể một THIẾT BỊ KHÁC vừa đẩy.
  void putFromOtherDevice(String path, Map<String, dynamic> data) {
    server[path] = {...data, '_syncedAt': _serverTime()};
  }

  Iterable<String> pathsUnder(String prefix) =>
      server.keys.where((path) => path.startsWith(prefix));

  Timestamp _serverTime() => Timestamp.fromDate(
      DateTime.utc(2030).add(Duration(seconds: ++_tick)));

  Future<void> write(List<CloudWrite> batch) {
    beforeWrite?.call();
    writes++;
    final acknowledged = Completer<void>();
    void land() {
      for (final item in batch) {
        item.applyTo(server, _serverTime);
        item.applyTo(cache, _serverTime);
      }
      acknowledged.complete();
    }

    switch (link) {
      case CloudLink.online:
        if (writeDelay == Duration.zero) {
          scheduleMicrotask(land);
        } else {
          Timer(writeDelay, land);
        }
      case CloudLink.offline:
      case CloudLink.silent:
        _held.add(land);
      case CloudLink.denied:
        acknowledged.completeError(_error('permission-denied'));
    }
    return acknowledged.future;
  }

  /// [single] = đường dẫn doc khi đọc MỘT doc: cache không có thì SDK báo
  /// `unavailable` chứ không trả "không tồn tại".
  Future<CloudView> read(Source source, {String? single}) {
    beforeRead?.call();
    reads++;
    final answer = Completer<CloudView>();
    void fromServer() {
      cache
        ..clear()
        ..addAll(_copy(server));
      answer.complete(CloudView(_copy(server), fromCache: false));
    }

    void fromCache() {
      if (single != null && !cache.containsKey(single)) {
        answer.completeError(_error('unavailable'));
      } else {
        answer.complete(CloudView(_copy(cache), fromCache: true));
      }
    }

    if (source == Source.cache) {
      scheduleMicrotask(fromCache); // không đụng tới mạng
      return answer.future;
    }
    switch (link) {
      case CloudLink.online:
        scheduleMicrotask(fromServer);
      case CloudLink.offline:
        if (source == Source.server) {
          answer.completeError(_error('unavailable'));
        } else {
          scheduleMicrotask(fromCache);
        }
      case CloudLink.silent:
        if (source == Source.server) {
          _held.add(fromServer);
        } else {
          // SDK tự coi là offline sau 10 giây không có phản hồi.
          Timer(const Duration(seconds: 10), fromCache);
        }
      case CloudLink.denied:
        answer.completeError(_error('permission-denied'));
    }
    return answer.future;
  }

  static Map<String, Map<String, dynamic>> _copy(
          Map<String, Map<String, dynamic>> source) =>
      {
        for (final entry in source.entries)
          entry.key: Map<String, dynamic>.of(entry.value),
      };

  static FirebaseException _error(String code) =>
      FirebaseException(plugin: 'cloud_firestore', code: code);
}

enum CloudWriteKind { set, merge, update, delete }

class CloudWrite {
  CloudWrite(this.kind, this.path, [this.data = const {}]);

  final CloudWriteKind kind;
  final String path;
  final Map<String, dynamic> data;

  void applyTo(
    Map<String, Map<String, dynamic>> docs,
    Timestamp Function() serverTime,
  ) {
    if (kind == CloudWriteKind.delete) {
      docs.remove(path);
      return;
    }
    final resolved = {
      for (final entry in data.entries)
        // App chỉ dùng FieldValue.serverTimestamp().
        entry.key: entry.value is FieldValuePlatform ? serverTime() : entry.value,
    };
    docs[path] = kind == CloudWriteKind.set
        ? resolved
        : {...?docs[path], ...resolved};
  }
}

class FakeFirestorePlatform extends FirebaseFirestorePlatform {
  FakeFirestorePlatform(this.cloud);

  final FakeCloud cloud;
  int _autoId = 0;

  String nextId() => 'auto-${++_autoId}';

  @override
  FirebaseFirestorePlatform delegateFor(
          {required FirebaseApp app, required String databaseId}) =>
      this;

  @override
  CollectionReferencePlatform collection(String collectionPath) =>
      _FakeCollection(this, collectionPath);

  @override
  DocumentReferencePlatform doc(String documentPath) =>
      _FakeDocument(this, documentPath);

  @override
  WriteBatchPlatform batch() => _FakeBatch(this);
}

class _FakeCollection extends CollectionReferencePlatform {
  _FakeCollection(this._fake, String path) : super(_fake, path) {
    parameters.addAll({
      'where': <List<dynamic>>[],
      'orderBy': <List<dynamic>>[],
    });
  }

  final FakeFirestorePlatform _fake;

  @override
  DocumentReferencePlatform doc([String? path]) =>
      _FakeDocument(_fake, '${this.path}/${path ?? _fake.nextId()}');

  @override
  Future<QuerySnapshotPlatform> get(
          [GetOptions options = const GetOptions()]) =>
      _FakeQuery(_fake, path, parameters).get(options);

  @override
  QueryPlatform where(List<List<dynamic>> conditions) =>
      _FakeQuery(_fake, path, {...parameters, 'where': conditions});

  @override
  QueryPlatform orderBy(Iterable<List<dynamic>> orders) =>
      _FakeQuery(_fake, path, {...parameters, 'orderBy': orders.toList()});
}

class _FakeQuery extends QueryPlatform {
  _FakeQuery(this._fake, this._path, Map<String, dynamic> parameters)
      : super(_fake, parameters);

  final FakeFirestorePlatform _fake;
  final String _path;

  @override
  QueryPlatform where(List<List<dynamic>> conditions) =>
      _FakeQuery(_fake, _path, {...parameters, 'where': conditions});

  @override
  QueryPlatform orderBy(Iterable<List<dynamic>> orders) =>
      _FakeQuery(_fake, _path, {...parameters, 'orderBy': orders.toList()});

  @override
  Future<QuerySnapshotPlatform> get(
      [GetOptions options = const GetOptions()]) async {
    final view = await _fake.cloud.read(options.source);
    final depth = _path.split('/').length + 1;
    final matches = [
      for (final entry in view.docs.entries)
        if (entry.key.startsWith('$_path/') &&
            entry.key.split('/').length == depth &&
            _passes(entry.value))
          DocumentSnapshotPlatform(
            _fake,
            entry.key,
            Map<String?, Object?>.of(entry.value),
            PigeonSnapshotMetadata(
                hasPendingWrites: false, isFromCache: view.fromCache),
          ),
    ];
    return QuerySnapshotPlatform(matches, const [],
        SnapshotMetadataPlatform(false, view.fromCache));
  }

  /// Như SDK: lỗi được phát ra nhưng luồng KHÔNG tự đóng.
  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) {
    late final StreamController<QuerySnapshotPlatform> events;
    events = StreamController<QuerySnapshotPlatform>(
      onListen: () => get().then(events.add, onError: events.addError),
    );
    return events.stream;
  }

  /// App chỉ lọc `_syncedAt > mốc`.
  bool _passes(Map<String, dynamic> data) {
    for (final condition in parameters['where'] as List) {
      final field = (condition[0] as FieldPath).components.single;
      final value = data[field];
      if (condition[1] != '>' || value is! Timestamp) return false;
      if (value.compareTo(condition[2] as Timestamp) <= 0) return false;
    }
    return true;
  }
}

class _FakeDocument extends DocumentReferencePlatform {
  _FakeDocument(this._fake, String path) : super(_fake, path);

  final FakeFirestorePlatform _fake;

  @override
  Future<DocumentSnapshotPlatform> get(
      [GetOptions options = const GetOptions()]) async {
    final view = await _fake.cloud.read(options.source, single: path);
    final data = view.docs[path];
    return DocumentSnapshotPlatform(
      _fake,
      path,
      data == null ? null : Map<String?, Object?>.of(data),
      PigeonSnapshotMetadata(
          hasPendingWrites: false, isFromCache: view.fromCache),
    );
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) =>
      _fake.cloud.write([
        CloudWrite(
          (options?.merge ?? false) ? CloudWriteKind.merge : CloudWriteKind.set,
          path,
          data,
        ),
      ]);

  @override
  Future<void> update(Map<FieldPath, dynamic> data) => _fake.cloud.write([
        CloudWrite(CloudWriteKind.update, path, {
          for (final entry in data.entries)
            entry.key.components.join('.'): entry.value,
        }),
      ]);

  @override
  Future<void> delete() =>
      _fake.cloud.write([CloudWrite(CloudWriteKind.delete, path)]);
}

class _FakeBatch extends WriteBatchPlatform {
  _FakeBatch(this._fake);

  final FakeFirestorePlatform _fake;
  final List<CloudWrite> _items = [];

  @override
  void set(String documentPath, Map<String, dynamic> data,
      [SetOptions? options]) {
    _items.add(CloudWrite(
      (options?.merge ?? false) ? CloudWriteKind.merge : CloudWriteKind.set,
      documentPath,
      data,
    ));
  }

  @override
  void delete(String documentPath) =>
      _items.add(CloudWrite(CloudWriteKind.delete, documentPath));

  @override
  Future<void> commit() => _fake.cloud.write(List.of(_items));
}

/// Trạng thái "có sóng" của máy — khác với "có Internet" ([CloudLink]).
class FakeConnectivity extends ConnectivityPlatform {
  List<ConnectivityResult> current = const [ConnectivityResult.wifi];
  final StreamController<List<ConnectivityResult>> _changes =
      StreamController<List<ConnectivityResult>>.broadcast(sync: true);

  void reset() => current = const [ConnectivityResult.wifi];

  void change(List<ConnectivityResult> next) {
    current = next;
    _changes.add(next);
  }

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => current;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _changes.stream;
}

class FakeAuthPlatform extends FirebaseAuthPlatform {
  FakeAuthPlatform();

  UserPlatform? _user;
  final StreamController<UserPlatform?> _changes =
      StreamController<UserPlatform?>.broadcast(sync: true);

  void signIn(String uid) {
    _user = _FakeUser(
      this,
      PigeonUserDetails(
        userInfo: PigeonUserInfo(
          uid: uid,
          isAnonymous: false,
          isEmailVerified: true,
        ),
        providerData: const [],
      ),
    );
    _changes.add(_user);
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _changes.add(null);
  }

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) =>
      this;

  @override
  UserPlatform? get currentUser => _user;

  @override
  set currentUser(UserPlatform? user) => _user = user;

  @override
  Stream<UserPlatform?> authStateChanges() => _changes.stream;
}

class _FakeUser extends UserPlatform {
  _FakeUser(FirebaseAuthPlatform auth, PigeonUserDetails details)
      : super(auth, _FakeMultiFactor(auth), details);
}

class _FakeMultiFactor extends MultiFactorPlatform {
  _FakeMultiFactor(super.auth);
}

/// Bộ giả dùng chung; gọi một lần trong `setUpAll` của mỗi file test.
class FakeFirebase {
  FakeFirebase._(this.cloud, this.connectivity, this.auth);

  final FakeCloud cloud;
  final FakeConnectivity connectivity;
  final FakeAuthPlatform auth;

  static Future<FakeFirebase> install() async {
    setupFirebaseCoreMocks();
    final cloud = FakeCloud();
    final connectivity = FakeConnectivity();
    final auth = FakeAuthPlatform();
    FirebaseFirestorePlatform.instance = FakeFirestorePlatform(cloud);
    FirebaseAuthPlatform.instance = auth;
    ConnectivityPlatform.instance = connectivity;
    await Firebase.initializeApp();
    return FakeFirebase._(cloud, connectivity, auth);
  }

  void reset() {
    cloud.reset();
    connectivity.reset();
  }
}
