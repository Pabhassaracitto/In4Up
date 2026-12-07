# ADR-0034 — BYOK: dẫn đường lấy key + failover theo hạn mức + kho API dùng chung (admin)

- **Ngày:** 2026-12-07
- **Trạng thái:** triển khai trên `arena/855f7c8e-in4up`; **chờ nghiệm thu máy**
  (owner), không tự phát hành.
- **Nguồn:** owner (2026-12-07) — *"lên kế hoạch để đảm bảo người dùng không bị
  giới hạn chat quá nhanh bằng những cách hướng dẫn tự tạo, lấy API, và khi cái
  này đạt giới hạn thì cho cái này vô"* + *"thiết lập admin cho tài khoản
  be.you8778@gmail.com để khi tôi dùng tài khoản này có thể vừa dùng API các
  nhân và có thể share cho toàn bộ tài khoản khác có nhận API đó"*.
- **Kế hoạch chi tiết:** [`docs/project/AI_BYOK_QUOTA_PLAN.md`](../project/AI_BYOK_QUOTA_PLAN.md)
- **Bổ sung cho:** [ADR-0008](0008-server-api-layer.md) (tầng Server API — BYOK,
  offline-first, OpenAI-compatible).

## Bối cảnh

ADR-0008 chốt: **BYOK**, app không kèm key, offline-first, 1 client
OpenAI-compatible. Nhưng khi user cài app và bật "ưu tiên online" (provider có
sẵn OpenRouter, model `openrouter/free`), **mọi user dồn vào một hạn mức free**
và gặp 429 rất nhanh. Ba tầng còn thiếu:

1. **Đường vào** — không có chỗ dẫn user tới trang lấy key; dán sai ⇒ lỗi mơ hồ.
2. **Lớp dự phòng** — 429 bị xử lý như lỗi tạm 1 phút, và cooldown bị xoá mỗi
   lần dựng lại engine ⇒ provider hết quota vẫn bị thử lại liên tục.
3. **Lớp chia sẻ** — chưa có cách nào để owner dùng key của mình *và* cho tài
   khoản khác dùng key đó.

## Quyết định

### D1 — Dẫn đường lấy key nằm TRONG app, chỉ 3 hãng

- Khối *"Lấy API key miễn phí"* ở màn **Server & API**: **3 hãng** (Google AI
  Studio/Gemini, Groq, OpenRouter) — dễ lấy, free, **không cần thẻ tín dụng**.
  Liệt kê nhiều hơn ⇒ người dùng rối (quyết định của owner trong tư vấn).
- Mỗi hãng: nút **mở thẳng trang tạo key** + hướng dẫn **3 bước** ngắn +
  nút điền sẵn form (baseUrl + model mặc định).
- Model mặc định chỉ là **gợi ý điền nhanh**; danh sách model vẫn lấy từ
  `/v1/models` (giữ nguyên luật "không hard-code tên model" của ADR-0008).

### D2 — Key luôn được chuẩn hoá + kiểm tra nhẹ, KHÔNG chặn

- `normalizeApiKey()`: bỏ khoảng trắng đầu/cuối, bỏ dấu nháy kép bọc ngoài,
  bỏ tiền tố `Bearer `, gộp khoảng trắng/xuống dòng còn lại. Lưu **key đã
  chuẩn hoá** (dán từ điện thoại không còn gây 401 khó hiểu).
- `classifyApiKey()`: phân loại `empty | ok | looksLikeUrl | wrongPrefix` theo
  mẫu định dạng từng hãng. `wrongPrefix`/`looksLikeUrl` chỉ **cảnh báo** —
  proxy/gateway có thể dùng key khác format, không được chặn người dùng.

### D3 — 429 là "hết hạn quota", không phải "lỗi tạm 1 phút"

- Tách hai loại cooldown trong `AiProviderFallbackTracker`:
  * lỗi thường (mạng/5xx) → **60 s** (giữ nguyên PSRC-254);
  * **hết hạn quota (429)** → **5 phút** mặc định, tôn trọng `Retry-After`,
    **trần 30 phút** để không "đóng băng" provider vô hạn.
- `clearTransient()` (xoá cooldown lỗi, **giữ** cooldown quota) thay cho
  `clear()` ở nơi dựng lại engine — trước đây mỗi lần dựng lại engine là
  provider hết quota lại được thử ngay.
- **Tracker nằm ở `AiProviderStore.fallback`** (một nguồn sự thật) thay vì
  nằm trong facade ⇒ chat / dịch / TTS / STT **và** báo cáo "AI đang chạy" đều
  thấy cùng một trạng thái nghỉ.

### D4 — Provider đang nghỉ bị loại khỏi đường đi (tự chuyển)

- `AiProviderStore.resolveProvider()` bỏ các provider đang nghỉ (nếu còn
  provider ấm thì chọn provider ấm). Nếu **tất cả** đều nghỉ ⇒ vẫn trả 1
  provider (lớp trên quyết định có thử hay không) — không "chết im lặng".
- Lặp chat của facade vẫn loại provider nghỉ ⇒ lượt chat rơi về provider kế
  trong **cùng một lượt**; nếu không còn provider ⇒ fallback engine cục bộ
  (offline-first giữ nguyên).

### D5 — Provider dùng chung là lớp DỰ PHÒNG CUỐI, không phải lựa chọn đầu

- Cờ `isShared` trên `AiProviderConfig` ⇒ `resolveProvider` ưu tiên provider
  **không** phải shared. Lý do: key chung bị mọi tài khoản dùng ⇒ hạn mức
  chung bị bào mòn nhanh; key riêng của user phải được bảo vệ trước.
- Lựa chọn rõ ràng của user (preferred provider) vẫn thắng ⇒ không giam user
  trong cấu hình mặc định.

### D6 — Kho API dùng chung qua RELAY của owner (KHÔNG phát tán key)

Yêu cầu owner: *"dùng API của tôi và share cho toàn bộ tài khoản khác"*.
Bản đầu tiên của tính năng này publish thẳng `apiKey` của admin xuống
Firestore để "mọi tài khoản dùng được". Đó là **key công khai** — ai đọc
được doc là lấy được key, dùng hết hạn mức của owner, và lộ key khi log/crash.
Nó cũng vi phạm luật ADR-0008 ("app không kèm key").

⇒ Quyết định: **mô hình relay (proxy) của owner**.

```
owner ──► RELAY (Cloud Function của owner) ──► provider (Gemini/Groq/…)
           • key thật nằm trong Secret Manager — KHÔNG rời server
           • xác thực ID token Firebase của từng user
           • áp consent + quota theo user + audit log
           │
client ──► relay, `Authorization: Bearer <ID token Firebase của chính tôi>`
```

- Tài khoản admin mặc định: **be.you8778@gmail.com**
  (`kBuiltinAiAdminEmails`, ghi đè bằng `--dart-define=AI_ADMIN_EMAILS=`).
- Firestore `config/ai_shared_pool/current` chỉ chứa **MÔ TẢ**: `relayBaseUrl`,
  model, `label`, `publishedAtMs`, `expiresAtMs`. **Không có field key nào.**
- Client dùng provider dùng chung với `authMode = firebaseIdToken` ⇒
  `Authorization` mang **ID token của chính user**, không mang key admin;
  `apiKey` của provider đó là `null` ⇒ không có credential nào để lộ.
- Vòng đời: admin **phát hành** (publish) / **thu hồi** (revoke); mọi tài khoản
  **nhận** và bấm "Dùng ngay" để có provider cục bộ (`isShared`).
- **KHÔNG** nhúng key nào vào repo/CI secret do agent quản lý (giữ luật
  ADR-0008: app không kèm key).
- Phần server (relay) **không nằm trong repo này** (repo là app Flutter);
  owner deploy Cloud Function riêng — mã tham chiếu ở
  `docs/project/AI_BYOK_QUOTA_PLAN.md` §6.

### D7 — Minh bạch trạng thái cho người dùng

- Thẻ provider hiện ngay "đang tạm nghỉ (429) — sẽ tự chuyển sang provider
  kế tiếp"; provider dùng chung có nhãn riêng.
- Chuỗi mới đi qua `context.uiText(...)` + catalog `priority_ui_overrides.dart`
  (bản `en` + hi/zh/zh_TW/si) — không để sót tiếng Việt ở locale ≠ vi
  (luật vàng #5).

## Hệ quả

- **Tích cực:** user có đường đi rõ ràng tới key hợp lệ; 429 không còn bị
  "đâm lại"; owner có thể chia API cho toàn bộ tài khoản mà **không** cần build
  lại app; key riêng của user được ưu tiên nên quota chung không ăn mất quota
  riêng.
- **Trung tính:** `AiProviderConfig` có thêm field `isShared` + `authMode`
  (JSON tương thích ngược: thiếu field ⇒ `false` / `apiKey`);
  `AiProviderFallbackTracker` có thêm `markQuotaExceeded` / `clearTransient`
  (API cũ giữ nguyên); `OpenAiCompatClient` có thêm cờ `useIdentityToken`.
- **Tiêu cực:** tính năng dùng chung **phụ thuộc relay** mà owner phải tự
  deploy (repo app không có backend) ⇒ khi chưa deploy, mục "Kho API dùng
  chung" chỉ hiện hướng dẫn, không có provider để dùng. Ngoài ra relay là
  **điểm tắc trung** (mọi user đi qua đó) ⇒ cần hạn mức theo user, rate
  limit, audit log và cảnh báo chi phí ở provider. Quyền ghi Firestore thật
  nằm ở rules (owner tự dán).
- **Ranh giới đã biết:** trạng thái hết quota mới chỉ ở **RAM** (mở lại app là
  quên) — đã ghi vào lộ trình PR sau (WP-1 trong
  `docs/project/AI_BYOK_QUOTA_PLAN.md`); tương tự, "nhiều key cho một hãng"
  (luân phiên key) chưa làm (WP-2).

## Đối chiếu ADR khác

- **ADR-0008** (tầng Server API): giữ nguyên BYOK, offline-first, OpenAI-compat,
  không hard-code key, không log key, cleartext chỉ LAN. ADR này **bổ sung** lớp
  dẫn đường + failover theo hạn mức + kho dùng chung, không nới lỏng bất kỳ
  luật bảo mật nào.
- **ADR-0021** (network policy / data leaves device): nội dung chat của user
  đi tới **relay của owner** rồi tới provider đã chọn — tức thêm một bước
  trung gian so với BYOK thuần; owner phải nói rõ với user và không ghi log
  nội dung. Key của admin **không** rời server nên không phát tán được.
