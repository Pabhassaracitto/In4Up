// lib/features/curated/services/curated_feed.dart
//
// CURATED-001 — trạng thái "Đề xuất từ quản trị" ở MÁY NGƯỜI DÙNG (ADR-0082).
//
// Quyết định của owner (2026-12-04):
//   • Admin = danh sách `gl_config/admins` của Thư Viện Chung.
//   • Admin đăng ngay trong app; mục mới TỰ HIỆN (huy hiệu "Mới").
//   • Admin xoá ⇒ mất ở mọi máy, TRỪ bản người dùng đã tự lưu vào nhóm riêng /
//     "Kênh của tôi" (đó là bản sao cục bộ, feed không đụng tới).
//   • Người dùng ẨN từng mục (khôi phục được) hoặc TẮT HẲN việc nhận đề xuất.
//     Tắt ⇒ không gọi mạng, không hiện gì; bật lại ⇒ cập nhật ngay.
//
// Offline-first: snapshot cuối cùng lưu SharedPreferences; lỗi mạng giữ bản cũ.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../services/auth_service.dart';
import '../../great_library/services/admin_gate.dart';
import '../models/curated_item.dart';
import 'curated_transport.dart';

class CuratedFeed extends ChangeNotifier {
  CuratedFeed({
    CuratedTransport? transport,
    Future<bool> Function()? adminCheck,
    DateTime Function()? now,
    this.ttl = const Duration(hours: 2),
  })  : _transport = transport,
        _adminCheck = adminCheck,
        _now = now ?? DateTime.now;

  /// Instance dùng chung của app (Tab Web + YouTube cùng một nguồn).
  static final CuratedFeed instance = CuratedFeed();

  static const String _cacheKey = 'curated_feed_cache_v1';
  static const String _enabledKey = 'curated_feed_enabled_v1';
  static const String _hiddenKey = 'curated_feed_hidden_v1';
  static const String _seenKey = 'curated_feed_seen_v1';

  CuratedTransport? _transport;
  CuratedTransport get transport => _transport ??= FirestoreCuratedTransport();

  final Future<bool> Function()? _adminCheck;
  final DateTime Function() _now;

  /// Khoảng tối thiểu giữa hai lần tự cập nhật (mở Tab Web / YouTube).
  final Duration ttl;

  bool _loaded = false;
  Future<void>? _loading;
  bool _enabled = true;
  List<CuratedItem> _items = const <CuratedItem>[];
  final Set<String> _hidden = <String>{};
  final Set<String> _seen = <String>{};
  DateTime? _fetchedAt;
  bool _refreshing = false;
  Object? _lastError;
  Future<void>? _inFlight;

  // ─── Trạng thái công khai ───────────────────────────────────────

  bool get isLoaded => _loaded;
  bool get enabled => _enabled;
  bool get isRefreshing => _refreshing;
  DateTime? get fetchedAt => _fetchedAt;
  Object? get lastError => _lastError;

  /// Mọi mục đang công khai (kể cả đã ẩn) — cho màn khôi phục.
  List<CuratedItem> get allItems => List.unmodifiable(_items);

  /// Mục hiển thị: đã bật nhận + chưa ẩn.
  List<CuratedItem> get visibleItems => _enabled
      ? List.unmodifiable(_items.where((i) => !_hidden.contains(i.id)))
      : const <CuratedItem>[];

  List<CuratedItem> get hiddenItems =>
      List.unmodifiable(_items.where((i) => _hidden.contains(i.id)));

  List<CuratedItem> get webCollections => _ofKind(CuratedKind.webCollection);
  List<CuratedItem> get ytChannels => _ofKind(CuratedKind.ytChannel);
  List<CuratedItem> get ytPlaylists => _ofKind(CuratedKind.ytPlaylist);

  List<CuratedItem> _ofKind(CuratedKind kind) =>
      List.unmodifiable(visibleItems.where((i) => i.kind == kind));

  bool isHidden(String id) => _hidden.contains(id);

  /// "Mới" = chưa từng mở/đánh dấu đã xem trên máy này.
  bool isNew(String id) => !_seen.contains(id);

  /// Số mục mới đang hiển thị của một loại (để vẽ huy hiệu).
  int newCount(Iterable<CuratedKind> kinds) {
    final set = kinds.toSet();
    return visibleItems
        .where((i) => set.contains(i.kind) && isNew(i.id))
        .length;
  }

  // ─── Nạp / cập nhật ─────────────────────────────────────────────

  /// Đọc cache + tuỳ chọn ở máy (một lần), rồi cập nhật nếu đã quá [ttl].
  /// Gọi thoải mái mỗi lần mở Tab Web / sheet YouTube.
  Future<void> ensureFresh() async {
    await _ensureLoaded();
    final last = _fetchedAt;
    if (!_enabled) return;
    if (last == null || _now().difference(last) >= ttl) {
      await refresh();
    }
  }

  Future<void> _ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _loadLocal();
  }

  Future<void> _loadLocal() async {
    try {
      final sp = await SharedPreferences.getInstance();
      _enabled = sp.getBool(_enabledKey) ?? true;
      _hidden
        ..clear()
        ..addAll(sp.getStringList(_hiddenKey) ?? const <String>[]);
      _seen
        ..clear()
        ..addAll(sp.getStringList(_seenKey) ?? const <String>[]);
      final raw = sp.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _fetchedAt = DateTime.tryParse('${decoded['fetchedAt'] ?? ''}');
          final list = decoded['items'];
          if (list is List) {
            _items = _sorted(
              list.map(CuratedItem.fromJson).whereType<CuratedItem>(),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('CuratedFeed._loadLocal: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  /// Cập nhật từ máy chủ ngay (nút "Cập nhật ngay", sau khi admin sửa).
  /// Lỗi mạng ⇒ giữ snapshot cũ, ghi [lastError], KHÔNG ném.
  Future<void> refresh() async {
    await _ensureLoaded();
    if (!_enabled) return;
    return _inFlight ??= _doRefresh().whenComplete(() => _inFlight = null);
  }

  Future<void> _doRefresh() async {
    _refreshing = true;
    notifyListeners();
    try {
      final fresh = await transport.fetchPublished();
      _items = _sorted(fresh);
      _fetchedAt = _now();
      _lastError = null;
      // Dọn id ẩn/đã xem của mục admin đã xoá — không để rác tích luỹ.
      final ids = _items.map((i) => i.id).toSet();
      _hidden.removeWhere((id) => !ids.contains(id));
      _seen.removeWhere((id) => !ids.contains(id));
      await _persistAll();
    } catch (e) {
      _lastError = e;
      debugPrint('CuratedFeed.refresh: $e');
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  static List<CuratedItem> _sorted(Iterable<CuratedItem> items) {
    final list = items.where((i) => i.isValid).toList();
    // Mới đăng trước — đúng tinh thần "đề xuất mới".
    list.sort((a, b) {
      final ta = a.createdAt ?? a.updatedAt ?? DateTime(2000);
      final tb = b.createdAt ?? b.updatedAt ?? DateTime(2000);
      return tb.compareTo(ta);
    });
    return List.unmodifiable(list);
  }

  // ─── Hành động của người dùng ───────────────────────────────────

  Future<void> setEnabled(bool value) async {
    await _ensureLoaded();
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_enabledKey, value);
    } catch (e) {
      debugPrint('CuratedFeed.setEnabled: $e');
    }
    if (value) unawaited(refresh());
  }

  Future<void> hide(String id) async {
    await _ensureLoaded();
    if (!_hidden.add(id)) return;
    notifyListeners();
    await _persistList(_hiddenKey, _hidden);
  }

  Future<void> restore(String id) async {
    await _ensureLoaded();
    if (!_hidden.remove(id)) return;
    notifyListeners();
    await _persistList(_hiddenKey, _hidden);
  }

  Future<void> restoreAll() async {
    await _ensureLoaded();
    if (_hidden.isEmpty) return;
    _hidden.clear();
    notifyListeners();
    await _persistList(_hiddenKey, _hidden);
  }

  Future<void> markSeen(String id) async {
    await _ensureLoaded();
    if (!_seen.add(id)) return;
    notifyListeners();
    await _persistList(_seenKey, _seen);
  }

  // ─── Quản trị ───────────────────────────────────────────────────

  bool? _adminCached;
  String? _adminCachedUid;

  /// Tài khoản hiện tại có thuộc `gl_config/admins` không. Lỗi ⇒ false (ẩn nút).
  /// Bảo mật thật ở Firestore rules — đây chỉ quyết định UI.
  Future<bool> isAdmin() async {
    final check = _adminCheck;
    if (check != null) return check();
    String uid;
    try {
      uid = AuthService().userId ?? '';
    } on Object {
      uid = '';
    }
    if (uid.isEmpty) return false;
    if (_adminCachedUid == uid && _adminCached != null) return _adminCached!;
    final result = await AdminGate(
      fetcher: FirestoreAdminGateFetcher(
        idTokenProvider: () => AuthService().getIdToken(),
      ),
      currentUid: uid,
    ).isAdmin();
    _adminCachedUid = uid;
    _adminCached = result;
    return result;
  }

  // ─── Lưu trữ ────────────────────────────────────────────────────

  Future<void> _persistAll() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        _cacheKey,
        jsonEncode(<String, dynamic>{
          'fetchedAt': _fetchedAt?.toIso8601String(),
          'items': _items.map((i) => i.toJson()).toList(),
        }),
      );
      await sp.setStringList(_hiddenKey, _hidden.toList()..sort());
      await sp.setStringList(_seenKey, _seen.toList()..sort());
    } catch (e) {
      debugPrint('CuratedFeed._persistAll: $e');
    }
  }

  Future<void> _persistList(String key, Set<String> values) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList(key, values.toList()..sort());
    } catch (e) {
      debugPrint('CuratedFeed._persistList($key): $e');
    }
  }
}
