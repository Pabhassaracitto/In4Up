// packages/in4up_ai/lib/src/provider/ai_provider_fallback.dart
//
// PSRC-254 — fallback có giới hạn giữa các provider theo thứ tự ưu tiên.
//
// Mục tiêu: provider đầu lỗi ⇒ thử provider kế trong cùng MỘT lượt chat,
// nhưng KHÔNG thử lại vô hạn (mỗi provider bị "lạnh" một nhịp) và KHÔNG
// sinh thêm câu trả lời trùng: nếu provider đã trả về một phần token thì
// lượt đó coi như CÓ KẾT CỤC, facade không gọi provider khác nữa.
//
// AI-BYOK-001 (2026-12-07) — thêm trạng thái HẾT HẠN QUOTA (HTTP 429):
// lỗi 429 không phải "lỗi tạm thời 1 phút" mà là "hết hạn mức" ⇒ giữ
// provider này ra khỏi vòng quay LÂU HƠN (mặc định 5 phút, có thể dài hơn
// nếu server báo `Retry-After`), và KHÔNG được xoá khi engine được dựng
// lại (trước đây `_ensureRemoteEngine` clear cooldown mỗi lần tạo engine ⇒
// provider hết quota lại được thử ngay ⇒ user "bị giới hạn chat quá nhanh").

/// Thời gian tạm loại provider vừa lỗi (ms). Tránh vòng lặp thử lại liên tục
/// khi server chết, nhưng vẫn cho user thử lại sau một phút mà không cần đổi
/// cấu hình.
const int kAiProviderCooldownMs = 60 * 1000;

/// Thời gian tạm loại provider HẾT HẠN QUOTA (HTTP 429) — mặc định 5 phút.
const int kAiProviderQuotaCooldownMs = 5 * 60 * 1000;

/// Trần tối đa cho cooldown quota (ms) — `Retry-After` quá lớn không được
/// "đóng băng" provider vô hạn (30 phút).
const int kAiProviderQuotaCooldownCapMs = 30 * 60 * 1000;

/// Số provider TỐI ĐA được thử trong một lượt chat (kể cả provider đầu).
const int kAiProviderMaxAttemptsPerRequest = 3;

class AiProviderFallbackTracker {
  final Map<String, int> _failedAt = {};
  final Map<String, int> _quotaUntil = {};
  final int maxAttempts;
  final int cooldownMs;
  final int quotaCooldownMs;

  AiProviderFallbackTracker({
    this.maxAttempts = kAiProviderMaxAttemptsPerRequest,
    this.cooldownMs = kAiProviderCooldownMs,
    this.quotaCooldownMs = kAiProviderQuotaCooldownMs,
  });

  /// Các id đang bị làm lạnh tại thời điểm [nowMs].
  Set<String> coolingIds({required int nowMs}) => {
        for (final entry in _failedAt.entries)
          if (nowMs - entry.value < cooldownMs) entry.key,
        for (final entry in _quotaUntil.entries)
          if (nowMs < entry.value) entry.key,
      };

  bool isCooling(String id, {required int nowMs}) {
    final at = _failedAt[id];
    if (at != null && nowMs - at < cooldownMs) return true;
    return isQuotaExceeded(id, nowMs: nowMs);
  }

  /// Provider này đã HẾT HẠN QUOTA (429) chưa hết hạn chưa.
  bool isQuotaExceeded(String id, {required int nowMs}) {
    final until = _quotaUntil[id];
    return until != null && nowMs < until;
  }

  /// Còn bao lâu thì provider hết "lạnh" (ms). Null ⇒ không lạnh.
  ///
  /// Với provider hết quota ⇒ trả về thời gian còn lại của quota (dài hơn
  /// cooldown lỗi thường) để UI báo "còn N phút".
  int? remainingCooldownMs(String id, {required int nowMs}) {
    final until = _quotaUntil[id];
    if (until != null && nowMs < until) return until - nowMs;
    final at = _failedAt[id];
    if (at != null && nowMs - at < cooldownMs) {
      return cooldownMs - (nowMs - at);
    }
    return null;
  }

  /// Đánh dấu provider vừa lỗi TRƯỚC khi sinh được token nào.
  void markFailed(String id, {required int nowMs}) {
    _failedAt[id] = nowMs;
  }

  /// Đánh dấu provider HẾT HẠN QUOTA (HTTP 429).
  ///
  /// [retryAfterMs] = giá trị header `Retry-After` (ms) nếu server có; bị
  /// chặn trên [kAiProviderQuotaCooldownCapMs] và tối thiểu bằng
  /// [quotaCooldownMs] — 429 nhẹ (quota theo phút) cũng không nên chỉ lạnh
  /// 1 phút rồi lại đâm 429.
  void markQuotaExceeded(
    String id, {
    required int nowMs,
    int? retryAfterMs,
  }) {
    var cooldown = quotaCooldownMs;
    if (retryAfterMs != null && retryAfterMs > cooldown) {
      cooldown = retryAfterMs;
    }
    if (cooldown > kAiProviderQuotaCooldownCapMs) {
      cooldown = kAiProviderQuotaCooldownCapMs;
    }
    _quotaUntil[id] = nowMs + cooldown;
  }

  /// Xóa lạnh khi user thử lại thủ công hoặc cấu hình provider thay đổi.
  void clear(String id) {
    _failedAt.remove(id);
    _quotaUntil.remove(id);
  }

  /// Xoá cooldown LỖI THƯỜNG nhưng GIỮ trạng thái hết hạn quota.
  ///
  /// Dùng khi engine được dựng lại (user đổi cấu hình): lỗi mạng/5xx thì
  /// thử lại được ngay, nhưng provider đã hết quota thì vẫn phải nghỉ —
  /// nếu không, mỗi lần đổi model là lại đâm 429 và user lại "bị giới hạn
  /// chat quá nhanh".
  void clearTransient(String id) {
    _failedAt.remove(id);
  }

  void clearAll() {
    _failedAt.clear();
    _quotaUntil.clear();
  }

  /// Dùng cho test: số lượt thử còn lại tối đa.
  int get attemptsPerRequest => maxAttempts;
}
