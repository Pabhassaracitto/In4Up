# AI-BYOK-001 — Kế hoạch: người dùng KHÔNG bị giới hạn chat quá nhanh

> **Nguồn yêu cầu:** owner (2026-12-07) — *"lên kế hoạch để đảm bảo người dùng
> không bị giới hạn chat quá nhanh bằng những cách hướng dẫn tự tạo, lấy API,
> và khi cái này đạt giới hạn thì cho cái này vô"* + *"thiết lập admin cho
> tài khoản be.you8778@gmail.com để khi tôi dùng tài khoản này có thể vừa dùng
> API các nhân và có thể share cho toàn bộ tài khoản khác có nhận API đó"*.
>
> **Nhánh:** `arena/855f7c8e-in4up` · **Nền:** `arena/60e35d65-in4up` @ `49563d0`
> **ADR liên quan:** [`docs/adr/0034-byok-onboarding-quota-failover-va-kho-api-dung-chung.md`](../adr/0034-byok-onboarding-quota-failover-va-kho-api-dung-chung.md)

---

## 0. Tóm tắt một trang

| # | Lớp | Vấn đề | Cách sửa (đã làm trong PR này) |
|---|---|---|---|
| 1 | **Dẫn đường lấy key** | User không biết lấy key ở đâu → dán nhầm → chat chết | Khối *"Lấy API key miễn phí"* trong màn **Server & API**: 3 hãng dễ lấy nhất (Gemini / Groq / OpenRouter), mỗi hãng có nút **mở thẳng trang tạo key** + hướng dẫn **3 bước** + nút điền sẵn form (baseUrl + model mặc định) |
| 2 | **Chuẩn hoá & kiểm tra key** | Dán từ điện thoại dính dòng/khoảng trắng ⇒ 401 khó hiểu | `normalizeApiKey()` (bỏ khoảng trắng/dấu nháy/`Bearer`) + `classifyApiKey()` (cảnh báo dán nhầm URL / sai prefix, **không chặn**) |
| 3 | **Failover theo hạn mức** | 429 ⇒ provider bị thử lại liên tục ⇒ "bị giới hạn chat quá nhanh" | 429 ⇒ **quota cooldown 5 phút** (tôn trọng `Retry-After`, trần 30 phút); provider đang nghỉ bị **loại khỏi `resolveProvider`** ⇒ lượt chat kế **tự chuyển sang provider kế**; cooldown quota **không bị xoá** khi dựng lại engine |
| 4 | **Trạng thái minh bạch** | User không biết vì sao chat dừng | Thẻ provider hiện *"đang tạm nghỉ (429) — sẽ tự chuyển sang provider kế tiếp"* + báo cáo *"AI đang chạy"* chỉ đúng provider đang phục vụ |
| 5 | **Kho API dùng chung (admin)** | Owner muốn dùng key của mình **và** chia cho mọi tài khoản | Admin phát hành **mô tả** (relay + model + hạn dùng); mọi tài khoản "Dùng ngay" ⇒ provider `isShared` (**key riêng của user luôn ưu tiên trước**) |
| 6 | **Không phát tán key của admin** | Publish key thật lên Firestore = key công khai, ai cũng dùng hết hạn mức của owner | Mô hình **relay (proxy) của owner**: key thật nằm trong Secret Manager phía server; client chỉ gửi **ID token Firebase của chính mình**; relay xác thực + áp quota + ghi audit log |

> **Nguyên tắc bất di bất dịch (giữ nguyên từ ADR-0008):** app **không kèm
> key nào** trong repo. Key dùng chung do **owner tự phát hành** từ tài khoản
> admin của họ, không nằm trong mã nguồn, không nằm trong CI secret do agent
> quản lý, và **không nằm trong Firestore**.

---

## 1. Chẩn đoán: vì sao user "bị giới hạn chat quá nhanh"

Trạng thái **trước PR này** (đã đối chiếu trên code):

| Mắt xích | Thực tế trong code | Hậu quả với user |
|---|---|---|
| Chỉ 1 provider dùng chung | `builtin_ai_providers.dart` seed **OpenRouter** (`openrouter/free`) | Tất cả user dồn vào **một** hạn mức free ⇒ nghẽn nhanh |
| 429 bị xem như lỗi tạm 1 phút | `AiProviderFallbackTracker.markFailed` — cooldown **60 s** cho mọi lỗi | Hết hạn quota 5–15 phút ⇒ app vẫn thử lại ⇒ đâm 429 liên tục |
| Cooldown bị xoá khi dựng lại engine | `_ensureRemoteEngine()` gọi `_providerFallback.clear(provider.id)` | Mỗi lần đổi model/mở lại app là provider hết quota lại "sống" ⇒ vòng lặp 429 |
| Chỉ chat có fallback | Fallback tracker nằm trong `AiServiceFacade` | Dịch/TTS/STT vẫn gọi thẳng provider đang hết quota |
| Không có đường dẫn lấy key | Màn Server & API chỉ có dropdown preset + ô trống | User phải tự mò web, dán key sai ⇒ lỗi mơ hồ lúc chat |
| Key lưu thô | `_apiKey.text` lưu nguyên (có khoảng trắng/xuống dòng) | 401 "key không hợp lệ" dù user đã dán đúng |
| Không có "kho dùng chung" | Không tồn tại | Owner không có cách cho user khác dùng API của mình |

**Kết luận:** vấn đề không nằm ở "app gọi API quá nhiều" mà nằm ở **3 tầng
thiếu**: thiếu *đường vào* (lấy key), thiếu *lớp dự phòng* (khi hết hạn),
thiếu *lớp chia sẻ* (API của admin cho user khác). PR này vá cả 3.

---

## 2. Kiến trúc mục tiêu (3 lớp, không phá offline-first)

```
┌──────────────────────────────────────────────────────────────────────┐
│ LỚP 1 — DẪN ĐƯỜNG (onboarding)          màn "Server & API"          │
│   • 3 preset lấy key nhanh + nút mở trang tạo key + hướng dẫn 3 bước│
│   • chuẩn hoá key + cảnh báo sai định dạng + nút "Kiểm tra kết nối"  │
│   • preset model mặc định (user không cần biết tên model)           │
└───────────────┬──────────────────────────────────────────────────────┘
                │ cấu hình provider (nhiều provider, kéo-thả thứ tự)
┌───────────────▼──────────────────────────────────────────────────────┐
│ LỚP 2 — FAILOVER THEO HẠN MỨN          AiProviderStore.fallback     │
│   • 429 ⇒ quota cooldown 5' (Retry-After, trần 30')                  │
│   • provider đang nghỉ bị loại khỏi resolveProvider ⇒ tự chuyển      │
│   • tracker dùng CHUNG cho chat/dịch/TTS/STT + báo cáo              │
│   • key RIÊNG của user ưu tiên; provider dùng chung là dự phòng cuối │
└───────────────┬──────────────────────────────────────────────────────┘
                │ (admin phát hành MÔ TẢ — không có key)
┌───────────────▼──────────────────────────────────────────────────────┐
│ LỚP 3 — KHO API DÙNG CHUNG              AiSharedKeyPool              │
│   admin (be.you8778@gmail.com): publish mô tả / revoke              │
│   mọi tài khoản: đọc → "Dùng ngay" → provider isShared              │
│   ┌───────────────────────────────────────────────────────────────┐  │
│   │ RELAY (proxy) của owner — key thật nằm ở Secret Manager       │  │
│   │ client gửi ID token Firebase CỦA CHÍNH MÌNH ⇒ không lộ key     │  │
│   │ relay: xác thực + consent + quota theo user + audit log       │  │
│   └───────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────┘
```

**Bất biến giữ nguyên:** `offlineOnly` ⇒ **không** có request API nào đi ra;
chưa cấu hình gì ⇒ app hành xử y hệt trước khi có tầng API; key **không**
ghi log; key cloud **không** đi qua http công cộng (guard `isCleartextAllowed`);
provider dùng chung **không** có key trong cấu hình ⇒ không lọt vào cloud sync.

---

## 3. Checklist màn BYOK ("Server & API") — hạng mục cần hoàn thiện

> Chú thích: ✅ = đã làm trong PR này · 🟡 = mở đường sẵn, cần UI polish ·
> ⬜ = chưa làm (xem §7 lộ trình).

### 3.1 Dẫn đường lấy key (giảm "khớp" cho người dùng)

| # | Hạng mục | Trạng thái | Ghi chú |
|---|---|---|---|
| 1 | Chỉ liệt kê **2–3 nhà cung cấp miễn phí dễ lấy nhất** | ✅ | Gemini (Google AI Studio), Groq, OpenRouter — đều không cần thẻ tín dụng |
| 2 | Nút **mở thẳng trang tạo key** theo từng hãng | ✅ | `openAiSignupPage()` → `launchUrl(..., externalApplication)` |
| 3 | Hướng dẫn **3 bước** ngay trên màn | ✅ | Bước 1 đăng nhập → Bước 2 bấm *Create API Key* → Bước 3 dán + Kiểm tra kết nối |
| 4 | Tự dọn khoảng trắng / dấu nháy khi lưu key | ✅ | `normalizeApiKey()` — dán từ điện thoại không còn 401 |
| 5 | Nhận diện định dạng key, cảnh báo nhẹ | ✅ | `classifyApiKey()` — dán nhầm URL / sai prefix ⇒ cảnh báo, **không chặn** |
| 6 | Nút **Kiểm tra kết nối** cạnh ô nhập | ✅ (có sẵn từ WP0) | `healthCheck()` → `GET /v1/models`, báo xanh/đỏ + latency + số model |
| 7 | **Preset model mặc định** theo từng hãng | ✅ | `gemini-2.5-flash` / `llama-3.3-70b-versatile` / `openrouter/free` (vẫn load `/v1/models` để không ghim tên model) |
| 8 | Danh sách chọn model **nâng cao** (mở khi cần) | ✅ (có sẵn từ MODEL-PICKER-001) | Ô tìm kiếm + gõ tay |
| 9 | Chế độ **dự phòng khi chưa có key** | 🟡 | App vẫn chạy offline đầy đủ; cần thêm một dòng "chat AI cần 1 key miễn phí cá nhân" ở màn chat (xem §7 WP-4) |
| 10 | Nhắc "lưu trữ an toàn + minh bạch quyền riêng tư" | ✅ | `aiProvidersPrivacy` (ARB) + dòng trong khối dẫn đường |

### 3.2 Chống giới hạn (failover)

| # | Hạng mục | Trạng thái | Ghi chú |
|---|---|---|---|
| 11 | Nhiều provider + **kéo-thả thứ tự ưu tiên** | ✅ (có sẵn từ PSRC-254) | Thứ tự này chính là thứ tự dự phòng |
| 12 | **429 ⇒ nghỉ lâu hơn** lỗi tạm | ✅ | quota 5' vs lỗi 1' |
| 13 | Tôn trọng `Retry-After` | ✅ | có trần 30' để không "đóng băng" provider |
| 14 | **Tự chuyển provider kế** khi hết hạn | ✅ | `resolveProvider` loại provider đang nghỉ |
| 15 | Áp dụng cho **mọi năng lực**, không chỉ chat | ✅ | Tracker chuyển vào `AiProviderStore.fallback` |
| 16 | **Không xoá cooldown quota** khi dựng lại engine | ✅ | `clearTransient()` thay cho `clear()` |
| 17 | Hiện trạng thái "đang nghỉ" cho user | ✅ | Chip/text trên thẻ provider |
| 18 | Báo cáo "AI đang chạy" chỉ provider **đang phục vụ** | ✅ | Báo cáo dùng chung `resolveProvider` |
| 19 | **Nhớ trạng thái hết quota qua các lần mở app** | ⬜ | Hiện chỉ trong RAM (xem §7 WP-1) |
| 20 | **Bộ key dự phòng** cho cùng một hãng (2 key Gemini, luân phiên) | ⬜ | Cần mô hình "nhiều key / một hãng" (xem §7 WP-2) |

### 3.3 Kho API dùng chung (admin) — qua relay

| # | Hạng mục | Trạng thái | Ghi chú |
|---|---|---|---|
| 21 | Tài khoản admin `be.you8778@gmail.com` | ✅ | `kBuiltinAiAdminEmails` (ghi đè bằng `--dart-define=AI_ADMIN_EMAILS=`) |
| 22 | Admin **phát hành mô tả** (relay + model + hạn dùng) | ✅ | `AiSharedKeyPool.publish()` → `config/ai_shared_pool/current` |
| 23 | Admin **thu hồi** bản chia sẻ | ✅ | `revoke()` (xoá doc) |
| 24 | Mọi tài khoản **nhận** + **bật** provider dùng chung | ✅ | Nút "Dùng ngay" → `applyToDevice()` |
| 25 | **Key riêng của user luôn ưu tiên trước** key chung | ✅ | `isShared` ⇒ dự phòng cuối |
| 26 | **KHÔNG phát tán key của admin** | ✅ | Doc Firestore không có field key; provider dùng chung `apiKey = null`, `authMode = firebaseIdToken` |
| 27 | **Hạn dùng** cho bản chia sẻ (TTL) | ✅ | `expiresAtMs` + UI chọn 1/7/30 ngày hoặc không hạn |
| 28 | **Relay của owner** (Secret Manager + quota + audit) | ⬜ | Owner tự deploy (mã tham chiếu ở §6) — repo app không có backend |
| 29 | **Rules Firestore** chặn user thường ghi đè | ⬜ | Owner tự dán trong Firebase Console (snippet ở §5.3) |

---

## 4. Nội dung hướng dẫn 3 bước (đã gắn thẳng vào UI)

**Chung cho mọi hãng** (giữ ngắn — người dùng không đọc dài):

1. **Đăng nhập vào trang của nhà cung cấp.**
2. **Bấm Create API Key (miễn phí).**
3. **Dán key vào ô bên dưới rồi bấm Kiểm tra kết nối.**

**Riêng theo hãng** (link + gợi ý model):

| Hãng | Trang lấy key | Model mặc định | Ghi chú cho user |
|---|---|---|---|
| Google AI Studio (Gemini) | `https://aistudio.google.com/app/apikey` | `gemini-2.5-flash` | Cần tài khoản Google; gói free rộng |
| Groq | `https://console.groq.com/keys` | `llama-3.3-70b-versatile` | Nhanh nhất cho hội thoại ngắn; free tier theo phút |
| OpenRouter | `https://openrouter.ai/keys` | `openrouter/free` | Một key mở nhiều model; free tier **hạn chế** ⇒ dùng làm dự phòng |

> **Vì sao chỉ 3 hãng:** liệt kê nhiều ⇒ người dùng rối. Ba hãng trên là ba
> đường lấy key nhanh nhất, không cần thẻ tín dụng, và phủ đủ ba nhu cầu:
> đa mô hình (OpenRouter) · tốc độ (Groq) · hạn mức rộng (Gemini).

---

## 5. Thiết lập admin cho `be.you8778@gmail.com` (vài bước)

### 5.1 Trong app (đã có)

1. Đăng nhập bằng **be.you8778@gmail.com**.
2. Vào **Cài đặt → Server & API**.
3. Ở khối **"Kho API dùng chung"** sẽ hiện phần **admin**:
   * nhập **địa chỉ relay (proxy)** của bạn,
   * nhập **model dùng chung** (vd `openrouter/free`),
   * chọn **thời hạn chia sẻ** (1 / 7 / 30 ngày hoặc không hạn),
   * bấm **Chia sẻ** ⇒ phát hành mô tả lên Firestore,
   * bấm **Thu hồi bản chia sẻ** khi muốn dừng.
4. Tài khoản khác mở màn này ⇒ thấy provider dùng chung ⇒ bấm **Dùng ngay**.

### 5.2 Firestore (owner tự tạo 1 lần)

* Collection: `config/ai_shared_pool`, document: `current`
  (app tự tạo khi admin publish — nhưng rules phải có trước, xem 5.3).
* Nội dung doc **không có key**, chỉ có:
  ```json
  {
    "label": "API dùng chung",
    "relayBaseUrl": "https://<region>-<project>.cloudfunctions.net/aiSharedRelay",
    "chatModel": "openrouter/free",
    "publishedAtMs": 1767225600000,
    "expiresAtMs": 1767830400000
  }
  ```

### 5.3 Rules Firestore (đề xuất — owner dán trong Firebase Console)

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /config/ai_shared_pool/{docId} {
      allow read:  if request.auth != null;                       // mọi tài khoản đã đăng nhập đều nhận được
      allow write: if request.auth != null
                   && request.auth.token.email == 'be.you8778@gmail.com';
    }
    // … các rule hiện có cho users/{uid}/… giữ nguyên
  }
}
```

> Client cũng tự kiểm tra email admin trước khi ghi (chặn nhầm), nhưng **quyền
> thật nằm ở rules** — không giao cho client quyết định.

### 5.4 Vận hành an toàn (khuyến nghị cho owner)

| Việc | Vì sao |
|---|---|
| Dùng **key riêng** cho relay, **không** dùng key chính | Key chia sẻ là key công khai — mọi user đều dùng qua relay của bạn |
| Đặt **hạn mức tiền** (ví dụ 5 USD/tháng) trên provider | Chặn việc bị lạm dụng làm cháy quota |
| **Luân phiên key** trong Secret Manager khi thấy lạm dụng | Không cần build lại app |
| **Thu hồi** trước khi rời máy / chia sẻ máy | Nút Thu hồi xoá doc ⇒ mọi máy mất provider dùng chung ở lần tải kế |
| **Đặt hạn** cho bản chia sẻ | Bản chia sẻ tự biến mất, không phải lo key "mồ côi" |

---

## 6. Relay (proxy) của owner — mã tham chiếu

> Repo này là **app Flutter** (không có backend) ⇒ relay do owner tự deploy
> trong Firebase Functions của project. Dưới đây là **mã tham chiếu** đủ
> để owner dựng nhanh; các yêu cầu bảo mật bắt buộc đã đánh dấu.

**Node.js (Firebase Functions v2, region cố định):**

```js
const { onRequest } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp();

// Key thật của admin — nằm trong Secret Manager, KHÔNG trong code.
const UPSTREAM_KEY = defineSecret('SHARED_UPSTREAM_API_KEY');
const UPSTREAM_BASE = 'https://openrouter.ai/api/v1';

// Quota theo user (số request / ngày) — chỉnh theo owner.
const DAILY_QUOTA = 200;

exports.aiSharedRelay = onRequest(
  { region: 'asia-southeast1', secrets: [UPSTREAM_KEY] },
  async (req, res) => {
    res.set('Access-Control-Allow-Origin', '*');
    res.set('Access-Control-Allow-Headers', 'Authorization,Content-Type');
    if (req.method === 'OPTIONS') return res.send(204);

    // 1) Xác thực ID token Firebase của client (bắt buộc).
    const auth = req.headers.authorization || '';
    if (!auth.startsWith('Bearer ')) return res.status(401).json({ error: 'missing token' });
    let uid;
    try {
      uid = (await getAuth().verifyIdToken(auth.slice(7))).uid;
    } catch (e) {
      return res.status(401).json({ error: 'invalid token' });
    }

    // 2) Đọc mô tả do admin phát hành (không có key trong doc).
    const snap = await getFirestore().doc('config/ai_shared_pool/current').get();
    if (!snap.exists) return res.status(404).json({ error: 'no shared api' });
    const cfg = snap.data();
    if (cfg.expiresAtMs && Date.now() > cfg.expiresAtMs) {
      return res.status(410).json({ error: 'expired' });
    }

    // 3) Consent: user phải bật "dùng API dùng chung" trong app (doc riêng).
    const consent = await getFirestore().doc(`users/${uid}/ai_consent/shared`).get();
    if (!consent.exists || consent.data().granted !== true) {
      return res.status(403).json({ error: 'consent required' });
    }

    // 4) Quota theo user theo ngày.
    const day = new Date().toISOString().slice(0, 10);
    const counter = getFirestore().doc(`ai_shared_quota/${uid}_${day}`);
    const used = await counter.get();
    if ((used.data()?.count || 0) >= DAILY_QUOTA) {
      return res.status(429).json({ error: 'quota exceeded' });
    }
    await counter.set({ count: FieldValue.increment(1), day });

    // 5) Audit log (KHÔNG ghi nội dung chat — chỉ metadata).
    await getFirestore().collection('ai_shared_audit').add({
      uid, at: FieldValue.serverTimestamp(), path: req.path, model: req.body?.model || null,
    });

    // 6) Chuyển tiếp tới provider, gắn key thật.
    const upstream = await fetch(`${UPSTREAM_BASE}${req.path}`, {
      method: req.method,
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${UPSTREAM_KEY.value()}`,
      },
      body: ['GET', 'HEAD'].includes(req.method) ? undefined : JSON.stringify(req.body || {}),
    });
    res.status(upstream.status);
    res.set('Content-Type', upstream.headers.get('content-type') || 'application/json');
    res.send(await upstream.text());
  },
);
```

**Checklist vận hành relay (owner):**

| # | Việc | Ghi chú |
|---|---|---|
| 1 | Deploy function vùng cố định + **allow unauthenticated** | Client tự gửi ID token trong header |
| 2 | Lưu key thật vào **Secret Manager** (`SHARED_UPSTREAM_API_KEY`) | Không để trong code hay .env trong repo |
| 3 | Tạo collection `ai_shared_quota` + `ai_shared_audit` | Audit chỉ ghi metadata, **không** ghi nội dung chat |
| 4 | Consent: client tạo `users/{uid}/ai_consent/shared` khi user bấm "Dùng ngay" | Relay chỉ cho qua khi `granted == true` |
| 5 | Đặt quota tiền ở provider + hạn mức/ngày ở relay | 2 lớp bảo vệ quota |
| 6 | Kiểm tra CORS nếu có bản web | `Access-Control-Allow-Origin` + `OPTIONS` |

---

## 7. Lộ trình tiếp theo (đề xuất cho PR sau)

| WP | Hạng mục | Nội dung | AT (nghiệm thu) |
|---|---|---|---|
| **WP-1** | Nhớ trạng thái hết quota qua app restart | Ghi `providerId → hết hạn` vào SharedPreferences (kèo giờ hệ thống) | Tắt app khi đang 429 → mở lại ⇒ provider vẫn nghỉ, không đâm lại |
| **WP-2** | Nhiều key cho một hãng (luân phiên) | Cho phép thêm nhiều provider cùng baseUrl; 429 provider A ⇒ thử provider B (cùng hãng, key khác) | 2 key Gemini ⇒ hết key 1 vẫn chat được bằng key 2 |
| **WP-3** | Bảng điều khiển hạn mức | Đếm số lần 429 theo provider/ngày, hiện trong màn | "Groq: 12 lần 429 hôm nay" |
| **WP-4** | Nhắc nhở khi chưa có key | Banner ở màn chat: *"chat AI cần 1 key miễn phí cá nhân"* + nút mở màn Server & API | Chưa có key ⇒ chat hiện hướng dẫn thay vì lỗi |
| **WP-5** | Consent + báo cáo dùng chung cho owner | Ghi `users/{uid}/ai_consent/shared`; relay trả số user đã nhận | Owner thấy "12 tài khoản đang dùng key chung" |
| **WP-6** | Bảo mật key: `flutter_secure_storage` | ADR-0008 nêu đã chờ duyệt; key hiện ở SharedPreferences | Chuyển sang Keystore/Keychain (cần owner duyệt dependency) |
| **WP-7** | Relay đọc `/v1/models` để relay tự chọn model | Khi owner đổi model ở provider ⇒ không phải sửa mô tả trong Firestore | Đổi model ở OpenRouter ⇒ app không cần publish lại |

---

## 8. Rủi ro & đối sách

| Rủi ro | Mức | Đối sách đã có / kế hoạch |
|---|---|---|
| Key của admin lộ ra máy user | **Cao** | Đã chặn: doc Firestore không có key; provider dùng chung `apiKey = null`; client dùng ID token của chính mình; key chỉ ở Secret Manager |
| Lạm dụng relay ⇒ cháy quota của owner | **Cao** | Relay áp quota theo user/ngày + rate limit + audit log; owner đặt hạn mức tiền ở provider; nút Thu hồi; TTL cho bản chia sẻ |
| Relay là điểm tắc trung (mọi user đi qua) | Trung bình | Owner tự chọn vùng/nhà cung cấp; audit log không ghi nội dung; có thể dựng relay riêng cho nhóm nhỏ |
| Nội dung chat đi qua relay của owner | Trung bình | Nói rõ trong UI (không có bảo mật nội dung ở relay ⇒ owner nên không log nội dung) |
| Key lộ trong log/crash report | Thấp | Không log key ở bất kỳ đâu trong PR này; `debugPrint` chỉ in id provider |
| Người dùng dán nhầm key của hãng khác | Thấp | `classifyApiKey()` cảnh báo trước khi lưu + nút "Kiểm tra kết nối" |
| Provider hết quota làm app "im" | Thấp | 429 ⇒ chuyển provider kế; nếu không còn provider ⇒ fallback offline (Gemma/mock) trung thực |
| Rules Firestore chưa cấu hình ⇒ tính năng lỗi | Thấp | Service bắt lỗi ⇒ hiện thông báo rõ; hướng dẫn rules ở §5.3 |

---

## 9. Bản đồ mã nguồn (để người sau đọc tiếp)

| File | Vai trò |
|---|---|
| `packages/in4up_ai/lib/src/provider/ai_provider_presets.dart` | Preset dẫn đường + `normalizeApiKey` + `classifyApiKey` (thuần) |
| `packages/in4up_ai/lib/src/provider/ai_provider_fallback.dart` | Quota cooldown (429), `clearTransient`, `remainingCooldownMs` |
| `packages/in4up_ai/lib/src/provider/ai_provider_store.dart` | `fallback` (tracker dùng chung) + `resolveProvider` bỏ qua provider nghỉ + ưu tiên key riêng |
| `packages/in4up_ai/lib/src/provider/ai_provider_config.dart` | Cờ `isShared` + `authMode` (BYOK vs ID token) |
| `packages/in4up_ai/lib/src/provider/ai_identity_token.dart` | Giữ ID token Firebase của user (làm mới trước hạn ~1h) |
| `packages/in4up_ai/lib/src/provider/openai_compat_client.dart` | Gắn header `Authorization` theo `useIdentityToken` (không log header) |
| `packages/in4up_ai/lib/src/engine/ai_engine_remote.dart` | Truyền `useIdentityToken` xuống client |
| `packages/in4up_ai/lib/src/facade/ai_service_facade.dart` | 429 ⇒ `markQuotaExceeded`; làm mới token; không xoá cooldown quota khi dựng lại engine |
| `lib/services/ai_shared_key_pool.dart` | Kho API dùng chung: publish MÔ TẢ / fetch / revoke / áp dụng + quyền admin |
| `lib/screens/settings/ai_providers_screen.dart` | UI: khối dẫn đường lấy key, trạng thái nghỉ, kho dùng chung (admin) |
| `lib/core/language/priority_ui_overrides.dart` | Chuỗi mới (en + hi/zh/zh_TW/si) theo rule vàng #5 |
| `test/ai_byok_presets_test.dart` | Test thuần cho preset + chuẩn hoá/kiểm tra key |
| `test/ai_provider_quota_failover_test.dart` | Test thuần cho quota cooldown + failover + ưu tiên key riêng |
| `test/ai_shared_key_pool_test.dart` | Test thuần cho quyền admin + (de)serialize + `isShared` + "không có key" |
| `test/ai_identity_token_test.dart` | Test thuần cho vòng đời ID token (đặt/hết hạn/làm mới) |

> **Lưu ý KANBAN:** PR này **không** sửa `docs/project/KANBAN.md` /
> `docs/project/PLAN.md` / `pubspec.yaml` version — theo luật nhánh con của hub
> `arena/60e35d65-in4up` (hub giữ độc quyền 3 file này để tránh xung đột 9
> phía). Card đề xuất: `AI-BYOK-001` (nhóm API, cùng họ `API-0xx`).
