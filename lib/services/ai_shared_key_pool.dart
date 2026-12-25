// lib/services/ai_shared_key_pool.dart
//
// AI-BYOK-001 — "KHO API DÙNG CHUNG" cho tài khoản admin.
//
// Yêu cầu owner (2026-12-07):
//   *"thiết lập admin cho tài khoản be.you8778@gmail.com để khi tôi dùng
//   tài khoản này có thể vừa dùng API các nhân và có thể share cho toàn bộ
//   tài khoản khác có nhận API đó"*
//
// ⚠️ BẢO MẬT — vì sao KHÔNG publish key thật lên Firestore
//
//   Bản đầu của tính năng này publish luôn `apiKey` của admin xuống Firestore
//   để "mọi tài khoản dùng được". Đó là **key công khai**: bất kỳ tài khoản
//   nào đọc được doc Firestore đều lấy được key ⇒ ai cũng dùng hết hạn mức
//   của owner, và key bị lộ khi log/crash/backup. Nó cũng vi phạm luật của
//   ADR-0008 ("app không kèm key").
//
//   ⇒ Bản này dùng mô hình **RELAY (proxy) của owner**:
//
//        owner ──► RELAY (Cloud Function) ──► provider (Gemini/Groq/…)
//                   • key thật nằm trong Secret Manager (KHÔNG rời server)
//                   • xác thực ID token Firebase của từng user
//                   • áp quota + consent + audit log
//                   │
//        client ──► relay, `Authorization: Bearer <ID token Firebase của tôi>`
//
//   ⇒ Client KHÔNG BAO GIỜ nhận key của admin; doc Firestore chỉ chứa
//     **mô tả** (relay URL + model + hạn dùng), không có credential nào.
//
//   Toàn bộ key của admin nằm trong Secret Manager phía server — cần deploy
//   relay trước khi tính năng này dùng được (xem
//   `docs/adr/0034-byok-onboarding-quota-failover-va-kho-api-dung-chung.md`
//   §"Relay mẫu" cho code Cloud Function tham chiếu).
//
// Rules Firestore (owner tự dán trong Firebase Console):
//        match /config/ai_shared_pool/{docId} {
//          allow read:  if request.auth != null;
//          allow write: if request.auth != null
//                       && request.auth.token.email == 'be.you8778@gmail.com';
//        }
//   (client cũng tự kiểm tra email admin trước khi ghi, nhưng quyền thật
//    nằm ở rules — không giao cho client quyết định.)
//
// Không đụng engine nào; chỉ đọc/ghi 1 document Firestore + 1 provider trong
// `AiProviderStore` (cờ `isShared` ⇒ routing ưu tiên key riêng của user).

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:in4up_ai/in4up_ai.dart';

import 'auth_service.dart';
import 'cloud_sync_queue.dart';
import 'firestore_rest_client.dart';

/// Email admin mặc định (ghi đè bằng `--dart-define=AI_ADMIN_EMAILS=`).
const List<String> kBuiltinAiAdminEmails = <String>[
  'be.you8778@gmail.com',
];

const String _kAdminEmailsEnv =
    String.fromEnvironment('AI_ADMIN_EMAILS', defaultValue: '');

/// Địa chỉ relay mặc định của owner (ghi đè bằng
/// `--dart-define=AI_SHARED_RELAY_URL=`). Rỗng ⇒ admin phải nhập tay.
const String _kRelayUrlEnv =
    String.fromEnvironment('AI_SHARED_RELAY_URL', defaultValue: '');

/// Danh sách email được quyền quản lý kho API dùng chung.
List<String> get aiAdminEmails {
  final raw = _kAdminEmailsEnv.trim();
  if (raw.isEmpty) return kBuiltinAiAdminEmails;
  final parsed = raw
      .split(',')
      .map((e) => e.trim().toLowerCase())
      .where((e) => e.isNotEmpty)
      .toList();
  return parsed.isEmpty ? kBuiltinAiAdminEmails : parsed;
}

/// Email này có quyền admin không (không phân biệt hoa/thường).
bool isAiAdminEmail(String? email) {
  if (email == null) return false;
  final e = email.trim().toLowerCase();
  if (e.isEmpty) return false;
  return aiAdminEmails.contains(e);
}

/// Địa chỉ relay gợi ý cho admin (có thể để trống).
String get defaultAiSharedRelayUrl => _kRelayUrlEnv.trim();

/// Id provider cục bộ cho provider dùng chung (ổn định để không nhân bản).
const String kAiSharedProviderId = 'shared-pool';

/// Mô tả 1 provider dùng chung — KHÔNG chứa key, chỉ chứa nơi gọi và model.
///
/// [relayBaseUrl] là endpoint relay của owner (Cloud Function). Client gọi
/// thẳng endpoint này với ID token của chính mình; relay thêm key thật.
@immutable
class AiSharedProvider {
  /// Tên hiển thị cho user ("API dùng chung của In4Up"…).
  final String label;

  /// Endpoint relay của owner (KHÔNG phải endpoint của provider).
  final String relayBaseUrl;

  final String? chatModel;
  final String? translationModel;
  final String? sttModel;
  final String? ttsModel;

  /// Lúc phát hành (ms).
  final int publishedAtMs;

  /// Hạn sử dụng (ms) — null ⇒ không hạn.
  final int? expiresAtMs;

  const AiSharedProvider({
    required this.label,
    required this.relayBaseUrl,
    this.chatModel,
    this.translationModel,
    this.sttModel,
    this.ttsModel,
    this.publishedAtMs = 0,
    this.expiresAtMs,
  });

  /// Đã hết hạn chưa (dùng để tự ẩn khỏi UI).
  bool get isExpired {
    final exp = expiresAtMs;
    if (exp == null) return false;
    return DateTime.now().millisecondsSinceEpoch > exp;
  }

  /// Có model chat để dùng không (không có ⇒ provider vô dụng).
  bool get hasUsableModel {
    final model = chatModel;
    return model != null && model.trim().isNotEmpty;
  }

  /// Relay URL hợp lệ không (https bắt buộc — không gửi token qua http).
  bool get hasValidRelay {
    final url = relayBaseUrl.trim();
    if (url.isEmpty) return false;
    return url.startsWith('https://');
  }

  /// Chuyển thành provider cục bộ.
  ///
  /// `apiKey` = **null** (không có key trên máy!) và
  /// `authMode` = `firebaseIdToken` ⇒ client gửi ID token của chính mình,
  /// relay tự thêm key thật. Cờ `isShared` ⇒ routing ưu tiên key RIÊNG của
  /// user, provider dùng chung làm lớp dự phòng cuối.
  AiProviderConfig toProviderConfig() => AiProviderConfig(
        id: kAiSharedProviderId,
        label: label,
        baseUrl: relayBaseUrl,
        apiKey: null,
        chatModel: chatModel,
        translationModel: translationModel,
        sttModel: sttModel,
        ttsModel: ttsModel,
        enabled: true,
        isShared: true,
        authMode: AiProviderAuthMode.firebaseIdToken,
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'relayBaseUrl': relayBaseUrl,
        if (chatModel != null) 'chatModel': chatModel,
        if (translationModel != null) 'translationModel': translationModel,
        if (sttModel != null) 'sttModel': sttModel,
        if (ttsModel != null) 'ttsModel': ttsModel,
        'publishedAtMs': publishedAtMs,
        if (expiresAtMs != null) 'expiresAtMs': expiresAtMs,
      };

  static AiSharedProvider? fromJson(Map<String, dynamic> json) {
    final label = json['label'] as String?;
    final relay = json['relayBaseUrl'] as String?;
    if (label == null || label.isEmpty || relay == null || relay.isEmpty) {
      return null;
    }
    final published = json['publishedAtMs'];
    final expires = json['expiresAtMs'];
    return AiSharedProvider(
      label: label,
      relayBaseUrl: relay,
      chatModel: json['chatModel'] as String?,
      translationModel: json['translationModel'] as String?,
      sttModel: json['sttModel'] as String?,
      ttsModel: json['ttsModel'] as String?,
      publishedAtMs: published is int ? published : 0,
      expiresAtMs: expires is int ? expires : null,
    );
  }
}

/// Quản lý kho API dùng chung (publish mô tả / fetch / revoke / áp dụng).
class AiSharedKeyPool extends ChangeNotifier {
  AiSharedKeyPool._() {
    // App cắm nguồn lấy ID token (plugin firebase hoặc REST fallback) — tầng
    // `in4up_ai` không phụ thuộc firebase nên phải tiêm vào.
    AiIdentityTokenStore.instance.tokenProvider = _fetchIdentityToken;
  }

  static final AiSharedKeyPool instance = AiSharedKeyPool._();

  /// Đường dẫn DOCUMENT Firestore của kho dùng chung.
  ///
  /// PHẢI là **số đoạn CHẴN** (collection/document xen kẽ). Bản cũ khai
  /// `'config/ai_shared_pool/current'` — **3 đoạn** ⇒ SDK hiểu là
  /// `collection config` → `document ai_shared_pool` → **`collection current`**,
  /// tức `FirebaseFirestore.instance.doc(...)` nhận một *collection reference*
  /// và `.get()/.set()/.delete()` **ném lỗi ngay**, không cần biết rules viết gì.
  /// Lỗi này không lộ ra ở test vì test chỉ kiểm phần parse dữ liệu.
  ///
  /// Ba nguồn thiết kế đều khai **2 đoạn**: ADR-0034 §kho API dùng chung,
  /// `docs/project/AI_BYOK_QUOTA_PLAN.md`, `docs/Bangiao/DIEN-RULE-O-DAU-2026-12-10.md`
  /// (khối `match /config/ai_shared_pool/{docId}`) — và chính comment ở đầu tệp
  /// này. Vậy sửa CODE cho khớp thiết kế, KHÔNG sửa rules.
  ///
  /// Đường dẫn đúng là **collection `config`, document `ai_shared_pool`** — 2 đoạn,
  /// khớp khối rules `match /config/ai_shared_pool` (khối "3a" trong
  /// `docs/FIRESTORE_RULES_OWNER_GUIDE.md`).
  ///
  /// Vì sao KHÔNG phải `config/ai_shared_pool/current`: đó là **3 đoạn** ⇒ đoạn
  /// cuối là *collection* ⇒ `doc()` trả về collection reference ⇒ luôn ném lỗi.
  /// Vì sao cũng KHÔNG phải `config/ai_shared_pool/current/current` (4 đoạn, cũng
  /// chẵn): 4 đoạn là *document nằm trong subcollection* ⇒ cần khối rules
  /// `match /config/ai_shared_pool/{docId}` — mà mẫu đó có **3 đoạn (lẻ)** nên
  /// bản thân nó không thể publish được. Hai bên phải cùng 2 đoạn.
  static const String collectionPath = 'config';
  static const String docId = 'ai_shared_pool';

  /// Đường dẫn document đầy đủ (2 đoạn — luôn chẵn).
  static const String docPath = '$collectionPath/$docId';

  AiSharedProvider? _current;
  bool _loading = false;
  bool _writing = false;
  String? _errorMessage;
  DateTime? _lastSyncedAt;

  /// Provider đang được chia sẻ (null ⇒ chưa có gì trong kho).
  AiSharedProvider? get current => _current;

  bool get isLoading => _loading;
  bool get isWriting => _writing;

  /// Lỗi gần nhất (mã kỹ thuật — UI tự dịch/ghép câu).
  String? get errorMessage => _errorMessage;

  DateTime? get lastSyncedAt => _lastSyncedAt;

  /// Tài khoản đang đăng nhập có quyền admin không.
  bool get isAdmin => isAiAdminEmail(AuthService().email);

  /// Đã đăng nhập chưa — doc Firestore của kho dùng chung yêu cầu đăng nhập.
  bool get isSignedIn => AuthService().isSignedIn;

  Future<String?> _fetchIdentityToken() async {
    try {
      return await AuthService().getIdToken();
    } catch (_) {
      return null;
    }
  }

  /// Chốt bất biến "đường dẫn document phải CHẴN đoạn" ngay tại biên dịch-gần
  /// nhất có thể: sai số đoạn là lỗi chỉ nổ ở máy thật (không test nào bắt),
  /// nên chặn bằng assert để lần sửa sau không tái phạm.
  static void _chotDuongDanHopLe() {
    assert(
      docPath.split('/').where((s) => s.isNotEmpty).length.isEven,
      'docPath phải có SỐ ĐOẠN CHẴN (collection/document): "$docPath"',
    );
  }

  bool _hasPlugin() {
    _chotDuongDanHopLe();
    try {
      FirebaseFirestore.instance;
      return true;
    } catch (_) {
      // Linux: không có plugin ⇒ dùng REST.
      return false;
    }
  }

  /// Đọc kho dùng chung (mọi tài khoản đã đăng nhập đều gọi được).
  Future<AiSharedProvider?> fetch() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      Map<String, dynamic>? raw;
      if (_hasPlugin()) {
        final snap = await FirebaseFirestore.instance
            .doc(docPath)
            .get()
            .timeout(kCloudRequestTimeout);
        raw = snap.exists ? snap.data() : null;
      } else {
        raw = await FirestoreRestClient().getDocument(docPath);
      }
      AiSharedProvider? parsed;
      if (raw != null) {
        // Doc có thể lưu payload JSON string (đồng bộ với `ai_settings`)
        // hoặc field phẳng — chấp nhận cả hai.
        final payload = raw['payload'];
        Map<String, dynamic>? data;
        if (payload is String && payload.isNotEmpty) {
          try {
            final decoded = jsonDecode(payload);
            if (decoded is Map) data = Map<String, dynamic>.from(decoded);
          } catch (_) {
            data = null;
          }
        } else {
          data = Map<String, dynamic>.from(raw);
        }
        if (data != null) parsed = AiSharedProvider.fromJson(data);
      }
      _current = (parsed != null && parsed.isExpired) ? null : parsed;
      _lastSyncedAt = DateTime.now();
      if (_current != null) {
        // Chuẩn bị ID token để gọi relay ngay (nếu có).
        await AiIdentityTokenStore.instance.ensureFresh();
      }
      return _current;
    } catch (e) {
      _errorMessage = '$e';
      return null;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Phát hành MÔ TẢ provider dùng chung lên kho (KHÔNG có key).
  ///
  /// [ttl] = thời hạn chia sẻ (null ⇒ không hạn). Trả false khi không phải
  /// admin hoặc ghi lỗi (xem [errorMessage]).
  Future<bool> publish(
    AiSharedProvider descriptor, {
    Duration? ttl,
  }) async {
    if (!isAdmin) {
      _errorMessage = 'not-admin';
      notifyListeners();
      return false;
    }
    if (!descriptor.hasValidRelay) {
      _errorMessage = 'invalid-relay';
      notifyListeners();
      return false;
    }
    if (!descriptor.hasUsableModel) {
      _errorMessage = 'missing-model';
      notifyListeners();
      return false;
    }
    _writing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      final shared = AiSharedProvider(
        label: descriptor.label,
        relayBaseUrl: descriptor.relayBaseUrl.trim(),
        chatModel: descriptor.chatModel,
        translationModel: descriptor.translationModel,
        sttModel: descriptor.sttModel,
        ttsModel: descriptor.ttsModel,
        publishedAtMs: now,
        expiresAtMs: ttl == null ? null : now + ttl.inMilliseconds,
      );
      final data = shared.toJson();
      if (_hasPlugin()) {
        await FirebaseFirestore.instance
            .doc(docPath)
            .set(data, SetOptions(merge: true))
            .timeout(kCloudRequestTimeout);
      } else {
        await FirestoreRestClient().commitWrites([
          FirestoreRestClient().updateWrite(docPath, data),
        ]);
      }
      _current = shared;
      _lastSyncedAt = DateTime.now();
      return true;
    } catch (e) {
      _errorMessage = '$e';
      return false;
    } finally {
      _writing = false;
      notifyListeners();
    }
  }

  /// Thu hồi bản chia sẻ (admin) — xoá doc ⇒ mọi máy mất provider dùng chung
  /// ở lần đồng bộ kế tiếp.
  Future<bool> revoke() async {
    if (!isAdmin) {
      _errorMessage = 'not-admin';
      notifyListeners();
      return false;
    }
    _writing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      if (_hasPlugin()) {
        await FirebaseFirestore.instance
            .doc(docPath)
            .delete()
            .timeout(kCloudRequestTimeout);
      } else {
        await FirestoreRestClient().commitWrites([
          FirestoreRestClient().deleteWrite(docPath),
        ]);
      }
      _current = null;
      _lastSyncedAt = DateTime.now();
      return true;
    } catch (e) {
      _errorMessage = '$e';
      return false;
    } finally {
      _writing = false;
      notifyListeners();
    }
  }

  /// Áp provider dùng chung vào máy này (mọi tài khoản).
  ///
  /// Provider được đánh dấu `isShared` ⇒ routing ưu tiên key RIÊNG của user,
  /// provider dùng chung làm lớp dự phòng.
  Future<bool> applyToDevice({bool enable = true}) async {
    final shared = _current;
    if (shared == null || shared.isExpired) return false;
    if (!shared.hasUsableModel) return false;
    final store = AiProviderStore.instance;
    await store.ensureLoaded();
    // Chuẩn bị ID token (relay cần để xác thực user).
    await AiIdentityTokenStore.instance.ensureFresh();
    final config = shared.toProviderConfig().copyWith(enabled: enable);
    await store.upsert(config);
    return true;
  }

  /// Gỡ provider dùng chung khỏi máy này (không đụng kho trên cloud).
  Future<void> removeFromDevice() async {
    final store = AiProviderStore.instance;
    await store.ensureLoaded();
    if (store.byId(kAiSharedProviderId) != null) {
      await store.remove(kAiSharedProviderId);
    }
  }
}
