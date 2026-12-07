// packages/in4up_ai/lib/src/provider/ai_identity_token.dart
//
// AI-BYOK-001 (2026-12-07) — "Kho API dùng chung" KHÔNG phát tán key của
// admin cho mọi tài khoản.
//
// Vấn đề: yêu cầu owner là *"dùng API của tôi và share cho toàn bộ tài khoản
// khác"*, nhưng phát tán key dạng văn bản thuần (kể cả Firestore) là key
// công khai — ai đọc được là dùng hết hạn mức của owner.
//
// Cách giải quyết (giữ nguyên ý nghĩa "dùng/chia sẻ API"):
//
//   owner  ──►  RELAY / PROXY của owner (Cloud Function, Secret Manager)
//                 │  giữ key thật, KHÔNG bao giờ trả key cho client
//                 │  xác thực ID token của user, áp quota + audit
//                 ▼
//   client ──►  relay với `Authorization: Bearer <ID token Firebase của tôi>`
//
// ⇒ Client KHÔNG BAO GIỜ nhận key của admin. Client chỉ dùng ID token của
// CHÍNH MÌNH (đã có sẵn vì app đã đăng nhập) để chứng minh danh tính với
// relay.
//
// Tầng `in4up_ai` không phụ thuộc firebase ⇒ app cắm `tokenProvider` vào đây.
// Token được đọc ĐỒNG BỘ khi dựng header (request là async nên token được
// làm mới trước đó qua `ensureFresh()`).

/// Nơi giữ ID token Firebase hiện hành (dùng cho kho API dùng chung).
///
/// Vòng đời token: ID token Firebase sống ~1 giờ ⇒ giữ "hạn" nội bộ ngắn
/// hơn (mặc định 50 phút) và làm mới trước khi hết hạn 5 phút.
class AiIdentityTokenStore {
  AiIdentityTokenStore._();

  static final AiIdentityTokenStore instance = AiIdentityTokenStore._();

  /// Hạn dùng nội bộ của token đã lưu (ngắn hơn hạn thật của ID token).
  static const Duration defaultTtl = Duration(minutes: 50);

  /// Làm mới sớm trước khi hết hạn (tránh 401 giữa lúc chat).
  static const Duration refreshMargin = Duration(minutes: 5);

  String? _token;
  DateTime? _expiresAt;

  /// App cắm vào để lấy token mới (plugin firebase hoặc REST fallback).
  ///
  /// Để trống ⇒ không có token ⇒ request tới relay sẽ bị 401 (đúng như
  /// "chưa đăng nhập"), KHÔNG crash.
  Future<String?> Function()? tokenProvider;

  /// Token hiện hành (null ⇒ thiếu hoặc đã hết hạn nội bộ).
  String? get token {
    final value = _token;
    if (value == null || value.isEmpty) return null;
    final expiresAt = _expiresAt;
    if (expiresAt != null && DateTime.now().isAfter(expiresAt)) return null;
    return value;
  }

  /// Còn token dùng được không.
  bool get hasFreshToken => token != null;

  /// Lưu token mới (app gọi sau khi lấy được ID token).
  void set(String token, {Duration ttl = defaultTtl}) {
    if (token.isEmpty) {
      clear();
      return;
    }
    _token = token;
    _expiresAt = DateTime.now().add(ttl);
  }

  /// Xoá token (đăng xuất / đổi tài khoản).
  void clear() {
    _token = null;
    _expiresAt = null;
  }

  /// Lấy token mới từ [tokenProvider] (bỏ qua lỗi — caller tự xử lý 401).
  Future<void> refresh() async {
    final provider = tokenProvider;
    if (provider == null) return;
    try {
      final fresh = await provider();
      if (fresh != null && fresh.isNotEmpty) set(fresh);
    } catch (_) {
      // Im lặng: không có token ⇒ relay trả 401 ⇒ UI báo "cần đăng nhập".
    }
  }

  /// Đảm bảo có token còn hạn (làm mới nếu thiếu hoặc sắp hết hạn).
  Future<void> ensureFresh() async {
    final current = token;
    if (current != null) {
      final expiresAt = _expiresAt;
      if (expiresAt == null ||
          DateTime.now().isBefore(expiresAt.subtract(refreshMargin))) {
        return;
      }
    }
    await refresh();
  }
}
