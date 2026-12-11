# ĐIỀN RULE Ở ĐÂU — một trang duy nhất (2026-12-10)

> **Vì sao có tệp này:** owner hỏi *"xuất lại các điền rule trong Firestore, admin
> web, api, youtube… vì tin trôi xa quá"*. Đây là trang gom hết: **điền cái gì, ở
> đâu, dán khối nào, kiểm bằng gì**. Mọi đường dẫn dưới đây đã đối chiếu với repo.
>
> **Nếu tệp này lệch với repo thì repo đúng** — sửa lại tệp này, đừng sửa repo theo.

**Project Firebase:** `vipsound-df903` · **Tài khoản admin:**
`be.you8778@gmail.com` · **UID admin:** `xCOoQZ6KX0OscU4X6EqWteHq8rZ2`

---

## 0. Bảng tổng: 6 chỗ phải điền, theo thứ tự

| # | Điền gì | Ở đâu | Bắt buộc? | Không điền thì hỏng cái gì |
|---|---|---|---|---|
| 1 | Firestore Rules | [Console → Firestore → Rules](https://console.firebase.google.com/project/vipsound-df903/firestore/rules) | **BẮT BUỘC** | Nếu project còn `allow read, write: if true` thì **mọi dữ liệu mở cho cả thế giới** |
| 2 | Doc `gl_config/admins` | [Console → Firestore → Data](https://console.firebase.google.com/project/vipsound-df903/firestore/data) | **BẮT BUỘC** | `glIsAdmin()` luôn `false` ⇒ không duyệt pack, không đăng đề xuất, admin web vô dụng |
| 3 | Doc `config/ai_shared_pool` | cùng Console Data | tuỳ chọn | Không có ⇒ mục "API dùng chung" chỉ hiện hướng dẫn |
| 4 | Nhãn `nam-cham:owner-duyet` trên PR | GitHub → PR → Labels | khi cần | PR sửa README/workflow sẽ bị cổng `nam_cham.yml` chặn |
| 5 | Secret Manager (key thật) | **Không nằm trong repo** — relay do anh tự deploy | tuỳ chọn | Không có relay ⇒ không phát API cho user được |
| 6 | YouTube API key | **KHÔNG CẦN** — xem mục 6 | — | — |

---

## 1. Firestore Rules — dán cái này

**Đường dẫn mở:** <https://console.firebase.google.com/project/vipsound-df903/firestore/rules>

⚠️ **Làm Bước 0 trước**: nếu rules hiện tại có dòng `allow read, write: if true;`
ở cấp cao nhất thì project đang **mở toàn bộ** — dán rules chi tiết bên dưới cũng
không có tác dụng, vì rule khớp đầu tiên là rule được dùng. Copy rules hiện tại ra
một tệp nháp trước khi sửa: **rules không có undo**.

**Dán ở đâu:** BÊN TRONG khối `match /databases/{database}/documents { … }`, tức
**trước hai dấu `}` cuối cùng**. Dán ra ngoài sẽ báo `unexpected 'match'`.

Nguồn đầy đủ kèm giải thích: **`docs/great_library/FIRESTORE_RULES_OWNER_GUIDE.md`** (4 vùng dữ
liệu) + **`docs/great_library/curated_feed_firestore.md`** (đề xuất từ quản trị). Khối gộp:

```
    // ══ I4U — rules tổng hợp (dán trong match /databases/{database}/documents) ══
    function i4uAdminEmail() {
      return request.auth != null
        && request.auth.token.email == 'be.you8778@gmail.com'
        && request.auth.token.email_verified == true;
    }

    function glIsAdmin() {
      return request.auth != null
        && exists(/databases/$(database)/documents/gl_config/admins)
        && request.auth.uid in get(/databases/$(database)/documents/gl_config/admins).data.uids;
    }

    // 1. Dữ liệu CÁ NHÂN — text_library, web_core_vocab, learn_by_heart, vocab_meta, vocabulary
    //    Admin CỐ Ý không có nhánh đọc ké.
    match /users/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }

    // 2. KHO API DÙNG CHUNG — chỉ chứa MÔ TẢ (relayBaseUrl, chatModel, expiresAtMs…),
    //    KHÔNG BAO GIỜ chứa apiKey. Key thật ở Secret Manager của relay.
    match /config/ai_shared_pool/{docId} {
      allow read:  if request.auth != null;
      allow write: if i4uAdminEmail();
    }

    // 3. THƯ VIỆN CHUNG
    match /gl_packs/{packId} {
      allow read: if resource.data.status == 'published' || glIsAdmin();
      allow write: if glIsAdmin();
    }
    match /gl_pack_versions/{docId} {
      allow read: if true;
      allow write: if glIsAdmin();
    }
    match /gl_contributions/{contribId} {
      allow create: if request.auth != null
        && request.resource.data.authorUid == request.auth.uid
        && request.resource.data.status == 'pending';
      allow read: if glIsAdmin()
        || (request.auth != null && resource.data.authorUid == request.auth.uid);
      allow update, delete: if glIsAdmin();
    }
    // Cổng admin: CHỈ sửa tay trong Console, app không bao giờ ghi được.
    match /gl_config/{docId} {
      allow read: if request.auth != null;
      allow write: if false;
    }

    // 4. ĐỀ XUẤT TỪ QUẢN TRỊ (CURATED-001 · ADR-0082) — nguồn của tab Web + Kênh YouTube
    match /i4u_curated/{itemId} {
      allow read: if resource.data.status == 'published' || glIsAdmin();
      allow create, update: if glIsAdmin()
        && request.resource.data.status == 'published'
        && request.resource.data.kind in ['web_collection', 'yt_channel', 'yt_playlist']
        && request.resource.data.title is string
        && request.resource.data.title.size() > 0
        && request.resource.data.title.size() <= 200;
      allow delete: if glIsAdmin();
    }
```

**Một điểm CHƯA CHỐT, phải kiểm bằng mắt trước khi dán:** code khai
`'config/ai_shared_pool/current'` (`lib/services/ai_shared_key_pool.dart:212`).
Với Firestore SDK, chuỗi **ba đoạn** nghĩa là `collection config` → `document
ai_shared_pool` → **`collection current`** — tức trỏ tới một *collection*, không
phải *document*. Trong khi ADR-0034 và `AI_BYOK_QUOTA_PLAN.md` ghi là
*collection `config/ai_shared_pool`, document `current`*.

⇒ Mở Console, xem `current` nằm ở đâu:
- `current` là **document** ⇒ code sai, sửa thành `.doc('current')` — và dùng đúng
  khối `match /config/ai_shared_pool/{docId}` ở trên.
- `current` là **collection** ⇒ rules phải là
  `match /config/ai_shared_pool/current/{docId} { … }` (đổi tên khối).

Đừng sửa cả hai bên cùng lúc rồi mất dấu — ghi lại điều anh thấy.

---

## 2. `gl_config/admins` — tạo bằng tay, 2 phút

Thiếu doc này thì **`glIsAdmin()` luôn `false`** ⇒ không duyệt pack, không đăng đề
xuất, màn quản trị trong app báo *"Tài khoản này chưa có quyền quản trị…"*.

1. Mở <https://console.firebase.google.com/project/vipsound-df903/firestore/data>
2. **+ Start collection** → Collection ID: `gl_config`
3. Document ID: `admins`
4. Thêm field `uids` — kiểu **array** — một phần tử:
   `xCOoQZ6KX0OscU4X6EqWteHq8rZ2`
5. Save. Thêm/bớt admin về sau = sửa đúng mảng này (dùng chung cho Thư viện chung
   **và** đề xuất quản trị — owner đã chốt 2026-12-04).

---

## 3. API dùng chung — doc chỉ chứa MÔ TẢ

Đường dẫn (theo mục 1 ở trên — kiểm lại trước): collection `config`, document
`ai_shared_pool`, rồi `current`. Nội dung **chỉ** các field mô tả:

```json
{
  "relayBaseUrl": "https://<region>-<project>.cloudfunctions.net/aiRelay",
  "chatModel": "openrouter/free",
  "publishedAtMs": 1767225600000,
  "expiresAtMs": 1767830400000
}
```

### LUẬT BẤT BIẾN — key thật KHÔNG BAO GIỜ nằm ở đây

Bản đầu tiên của tính năng này đã publish thẳng `apiKey` của admin xuống Firestore
để "mọi tài khoản dùng được". Đó là **key công khai** — ai đọc được doc là dùng được
key. ADR-0034 đã đảo lại thành **mô hình relay**:

```
client ──► relay, Authorization: Bearer <ID token Firebase của CHÍNH user>
             relay xác thực → áp quota theo user → ghi audit log
             • key thật nằm trong Secret Manager — KHÔNG rời server
```

Checklist an toàn (từ `AI_BYOK_QUOTA_PLAN.md` §5.4):

| Việc | Vì sao |
|---|---|
| Key **riêng** cho relay, không dùng key chính | Key chia sẻ = key công khai |
| Đặt **hạn mức tiền** (vd 5 USD/tháng) ở provider | Chặn bị lạm dụng cháy quota |
| Luân phiên key trong Secret Manager khi thấy lạm dụng | Không cần build lại app |
| Nút **Thu hồi** = xoá doc | Mọi máy mất provider ở lần tải kế |
| Đặt **hạn** cho bản chia sẻ (`expiresAtMs`) | Bản chia sẻ tự biến mất, không có key "mồ côi" |

**Relay không nằm trong repo này** (repo là app Flutter). Mã tham chiếu Node.js
(Firebase Functions v2) ở `docs/project/AI_BYOK_QUOTA_PLAN.md` §6.

---

## 4. "Admin web" — thực tế là CÁI GÌ

Owner nhắc "admin web", trong repo **không có** web admin riêng. Việc quản trị nằm
ở **hai chỗ trong app** + Console:

| Việc quản trị | Làm ở đâu | Neo trong code |
|---|---|---|
| Đăng/sửa đề xuất (thư mục web, kênh YouTube, playlist) | **Trong app**, tài khoản admin: Tab Web (hoặc YouTube → Kênh của tôi) → 📣/⚙ *Cài đặt đề xuất* → **Quản lý đề xuất (quản trị)** | `lib/features/curated/ui/curated_admin_screen.dart` |
| Duyệt pack Thư viện chung | Console → `gl_packs` (`status` → `published`) | `docs/great_library/great_library_firestore_schema.md` |
| Thêm/bớt admin | Console → `gl_config/admins.uids` | mục 2 ở trên |
| Deploy web (GitHub Pages) | `.github/workflows/deploy-web.yml` — tự chạy, không điền tay | — |

Dữ liệu đề xuất đi vào collection **`i4u_curated`** — rules ở mục 1, khối 4.
Sau khi dán rules, kiểm: mở app bằng tài khoản admin → thêm một thư mục web → Đăng;
tài khoản thường phải **không** ghi được (kỳ vọng `401/403`, lệnh `curl` ở
`docs/great_library/curated_feed_firestore.md` §3).

---

## 5. API — 3 loại key, đừng lẫn

| Loại key | Nằm ở đâu | Ai dùng | Có trong repo? |
|---|---|---|---|
| Key provider AI **của owner** (cho relay) | Secret Manager của Firebase Functions | relay, không bao giờ xuống client | **Không** — đúng thiết kế |
| Key provider AI **của chính user** (BYOK) | máy user (store cục bộ) | user đó | Không |
| Đọc `config/ai_shared_pool` | Firestore | mọi user đã đăng nhập | Không có credential nào để lộ |

**Quota:** 429 = **"hết hạn quota"**, không phải "lỗi tạm 1 phút" ⇒ cooldown 5 phút,
tôn trọng `Retry-After` (ADR-0034 D3). Trạng thái hết quota hiện chỉ ở **RAM** —
mở lại app là mất, đây là ranh giới đã biết.

---

## 6. YouTube — KHÔNG cần API key

Đã kiểm trong code: `services/yt_channel_resolver.dart` đổi `@handle` / `/c/` /
`/user/` / `UC…` → `UC…` + tên kênh **mà không cần API key**. Phụ đề lấy qua 3 tầng
(`youtube_explode_dart`: explode → timedtext → HTML). Không có biến
`YOUTUBE_API_KEY` nào trong `lib/`.

⇒ **Không có gì phải điền cho YouTube.** Cái duy nhất cần là **đề xuất kênh/playlist
từ quản trị** (mục 4) — dữ liệu đó nằm trong `i4u_curated`, không gọi YouTube API.

Điều đã biết là **giịn**: tải YouTube là local-first vì máy chủ cloud bị YouTube
chặn IP; và `youtube_explode_dart` có thể gãy khi YouTube đổi client (ghi ở
`docs/project/PLAN.md` PLAN-020). Đây là rủi ro đã biết, không phải việc cần điền.

---

## 7. Điền NHÃN trên PR — việc anh phải làm khi cổng chặn

Cổng `nam_cham.yml` chặn agent sửa `README*`, `AGENTS.md`, `GOVERNANCE.md`,
`pubspec.yaml`, `.github/workflows/*`, `KANBAN.md`, và **chính các file trong `tool/`**.

Khi một PR **thật sự cần** sửa những file đó (ví dụ: đổi workflow, cập nhật số liệu
README sau khi land):

1. Mở PR trên GitHub → cột phải → **Labels** → chọn `nam-cham:owner-duyet`.
   Nhãn này **phải tạo trước một lần**: tab **Issues → Labels → New label**,
   tên đúng `nam-cham:owner-duyet`.
2. Cổng tự chạy lại (workflow bắt sự kiện `labeled`) và hạ **ĐỎ → VÀNG**.
3. Nhãn này = **anh duyệt tường minh**. Đừng gắn cho PR chưa xem.

Cách ưu tiên (không cần nhãn): **bảo agent bỏ phần sửa file nam châm ra khỏi PR**,
để cổng cập nhật README khi land.

---

## 8. Kiểm sau khi điền (5 phút, theo thứ tự)

1. Rules đã publish, **không còn** `allow read, write: if true` ở cấp cao nhất.
2. `gl_config/admins` tồn tại, `uids` chứa UID admin.
3. Mở app bằng tài khoản admin → Tab Web → *Quản lý đề xuất* → thêm 1 thư mục → Đăng **thành công**.
4. Mở app bằng tài khoản **thường** → bấm Đăng **thất bại** (kỳ vọng `401/403`).
5. Tab Web ở tài khoản thường → thấy mục vừa đăng (tự cập nhật tối đa 2 giờ; bấm
   *Cập nhật ngay* để thấy liền).

---

## Địa chỉ các tệp gốc (khi cần đọc sâu)

| Việc | Tệp |
|---|---|
| Rules 4 vùng dữ liệu | `docs/great_library/FIRESTORE_RULES_OWNER_GUIDE.md` |
| Rules + schema đề xuất quản trị | `docs/great_library/curated_feed_firestore.md` |
| Thư viện chung (schema, cổng admin) | `docs/great_library/great_library_firestore_schema.md` · `docs/great_library/great_library_owner_setup_guide.md` |
| API dùng chung, relay, quota, key | `docs/project/AI_BYOK_QUOTA_PLAN.md` · `docs/adr/0034-byok-onboarding-quota-failover-va-kho-api-dung-chung.md` |
| YouTube local-first | `docs/project/PLAN.md` — PLAN-020 |
| Cách giao việc cho agent | `docs/Bangiao/GIAO-VIEC-CHO-AGENT.md` |

*Ghi ngày 2026-12-10. Tệp này là bản gom để đọc trên điện thoại — sửa tệp gốc thì
sửa cả ở đây.*
