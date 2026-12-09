# Hướng dẫn owner — Firestore Security Rules cho 4 vùng (2026-12-09)

> **Đối tượng:** owner, tài khoản `be.you8778@gmail.com`.
> **Firebase project:** `vipsound-df903`.
> **Vì sao có file này:** 4 vùng dữ liệu (Web channel · Kho API dùng chung ·
> Thư viện chung · Thư viện văn bản cá nhân) đều đọc/ghi Firestore, nhưng
> **repo chưa có file rules nào** (`firestore.rules` không tồn tại). Hiện rules
> chỉ sống trong Firebase Console — nghĩa là chúng **không được version hoá và
> có thể đã lệch** với code đang chạy.
>
> **Cảnh báo quan trọng nhất:** nếu project đang để `allow read, write: if true`
> (chế độ test) thì **4 block dưới đây vẫn không bảo vệ được gì**. Phải kiểm
> điểm này trước — Bước 1.

---

## Đường dẫn điền rules (link để mở)

| Việc | Link |
|---|---|
| **Firestore Rules** (rules ở đây) | <https://console.firebase.google.com/project/vipsound-df903/firestore/rules> |
| Rules Playground (mô phỏng trước khi publish) | cùng trang trên → tab **Rules Playground** |
| Firestore Data (tạo doc admin, xem collection) | <https://console.firebase.google.com/project/vipsound-df903/firestore/data> |
| Authentication → Users (lấy UID của bạn) | <https://console.firebase.google.com/project/vipsound-df903/authentication/users> |
| Tổng quan project | <https://console.firebase.google.com/project/vipsound-df903/overview> |

**UID của owner (đã có sẵn trong repo):** `xCOoQZ6KX0OscU4X6EqWteHq8rZ2`
(có trong `docs/great_library_owner_setup_guide.md`). Nếu nghi ngờ UID đổi thì
lấy lại ở trang Authentication → Users.

---

## Bước 0 — Đọc hiểu 4 vùng dữ liệu thật trong code

| Vùng | Đường dẫn Firestore | Ai ghi | Ai đọc | Neo trong code |
|---|---|---|---|---|
| **Thư viện văn bản** (cá nhân) | `users/{uid}/text_library/{docId}` | chủ tài khoản | chủ tài khoản | `lib/services/text_library_service.dart:1–12` |
| **Web channel** — từ vựng web | `users/{uid}/web_core_vocab/{docId}` | chủ tài khoản | chủ tài khoản | `lib/features/web_core/web_cloud_service.dart:82–101` |
| **API dùng chung** (admin) | `config/ai_shared_pool/current` ⚠️ xem dưới | **chỉ admin** | mọi user đã đăng nhập | `lib/services/ai_shared_key_pool.dart:212` |
| **Thư viện chung** (great library) | `gl_packs`, `gl_pack_versions`, `gl_contributions`, `gl_config/admins` | admin (`gl_config` sửa tay) | tùy collection | `docs/great_library_firestore_schema.md` |

### ⚠️ Một điểm code có thể đang sai — cần bạn quyết

`lib/services/ai_shared_key_pool.dart:212` khai:

```dart
static const String docPath = 'config/ai_shared_pool/current';
```

Đường dẫn **ba đoạn** với Firestore SDK nghĩa là
`collection config` → `document ai_shared_pool` → **`collection current`** — tức
nó trỏ tới **một collection tên `current`**, không phải một document. Trong khi
ADR-0034 (`docs/adr/0034-…:100`) và `docs/project/AI_BYOK_QUOTA_PLAN.md:178`
đều ghi là **collection `config/ai_shared_pool`, document `current`**.

⇒ **Hai bên đang nói khác nhau về cùng một chỗ.** Trước khi dán rules, xác nhận
trên Console (Bước 1) doc `current` **nằm ở đâu**:

- Nếu thấy `config` → `ai_shared_pool` → **`current`** *nằm cuối như một document*: code sai, cần sửa thành
  `'config/ai_shared_pool'` + `.doc('current')`.
- Nếu thấy `config` → `ai_shared_pool` → `current` → *các document con khác*: rules khai theo dạng **3 tầng** (đã ghi chú trong khối dưới).

Đừng tự sửa cả hai bên cùng lúc rồi mất dấu — ghi lại kết quả bạn thấy.

---

## Bước 1 — Kiểm điểm chế độ test (2 phút, LÀM TRƯỚC)

Mở <https://console.firebase.google.com/project/vipsound-df903/firestore/rules>:

- Nếu thấy dòng `allow read, write: if true;` **ở cấp cao nhất** (hoặc
  `if request.time < timestamp.date(...)` sắp hết hạn) ⇒ project **đang mở toàn
  bộ**. Mọi rules chi tiết dán bên dưới sẽ **không có tác dụng** vì rule đầu
  tiên khớp là rule được dùng.
- Ghi lại nội dung rules **hiện tại** (copy ra file nháp) trước khi sửa. Rules
  không có undo.

---

## Bước 2 — Khối rules cần dán

Nguyên tắc: **dán BÊN TRONG** khối `match /databases/{database}/documents { … }`,
tức là **trước hai dấu `}` cuối cùng**. Dán ra ngoài sẽ báo `unexpected 'match'`.
Giữ nguyên mọi `match` hiện có của app.

```
    // ══════════════════════════════════════════════════════════════
    // I4U — 4 vùng dữ liệu (dán trong match /databases/.../documents)
    // Chủ sở hữu admin: be.you8778@gmail.com · uid xCOoQZ6KX0OscU4X6EqWteHq8rZ2
    // ══════════════════════════════════════════════════════════════

    // ── Hàm dùng chung ───────────────────────────────────────────
    function i4uAdminEmail() {
      return request.auth != null
        && request.auth.token.email == 'be.you8778@gmail.com'
        && request.auth.token.email_verified == true;
    }

    // Admin theo UID khai trong doc — dùng cho Thư viện chung (GLIB-003)
    function glIsAdmin() {
      return request.auth != null
        && exists(/databases/$(database)/documents/gl_config/admins)
        && request.auth.uid in get(/databases/$(database)/documents/gl_config/admins).data.uids;
    }

    // ── 1+2. Dữ liệu CÁ NHÂN: users/{uid}/… ──────────────────────
    // Gồm text_library (thư viện văn bản), web_core_vocab (web channel),
    // learn_by_heart + vocab_meta, vocabulary (bản sao từ vựng).
    // Chặn tuyệt đối: người khác đọc/ghi dữ liệu của user này.
    match /users/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
      // Admin KHÔNG được đọc ké dữ liệu cá nhân — cố ý không có nhánh admin.
    }

    // ── 3. KHO API DÙNG CHUNG (admin phát hành, mọi user đọc) ────
    // Doc chỉ chứa MÔ TẢ (relayBaseUrl, chatModel, expiresAtMs…),
    // KHÔNG BAO GIỜ chứa apiKey — key thật nằm ở Secret Manager của relay.
    // Đường dẫn: xem cảnh báo ở Bước 0 trước khi chọn 3a hay 3b.
    //
    // 3a — nếu Console cho thấy collection config/ai_shared_pool, doc current:
    match /config/ai_shared_pool {
      allow read:  if request.auth != null;
      allow write: if i4uAdminEmail();
    }
    // 3b — nếu Console cho thấy current là COLLECTION (đúng như code hiện tại):
    // match /config/ai_shared_pool/current/{docId} {
    //   allow read:  if request.auth != null;
    //   allow write: if i4uAdminEmail();
    // }
    // ⚠️ Chỉ bật MỘT trong 3a / 3b. Bật cả hai không sai nhưng dễ mở nhầm.

    // ── 4. THƯ VIỆN CHUNG (GLIB-003) ─────────────────────────────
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

    // Cổng admin — CHỈ sửa tay trong Console, app không bao giờ ghi được.
    // (Bạn phải tạo doc này trước, nếu không glIsAdmin() luôn false.)
    match /gl_config/{docId} {
      allow read: if request.auth != null;
      allow write: if false;
    }
```

**Vì sao `match /users/{uid}/{document=**}` bao trùm được cả 4 collection con:**
`text_library`, `web_core_vocab`, `learn_by_heart`, `vocab_meta`,
`vocabulary` đều nằm dưới `users/{uid}/`, nên một rule đúng cho gốc là đủ. Nếu
sau này có collection con cần công khai (ví dụ chia sẻ pack), thêm `match` riêng
**sau** rule gốc — rule cụ thể hơn sẽ thắng.

---

## Bước 3 — Tạo doc cổng admin `gl_config/admins` (bắt buộc, 2 phút)

Nếu thiếu bước này, `glIsAdmin()` **luôn false** ⇒ không duyệt được pack, không
ghi được `gl_packs`.

1. Mở <https://console.firebase.google.com/project/vipsound-df903/firestore/data>
2. **+ Start collection** → Collection ID: `gl_config`
3. Document ID: `admins`
4. Field `uids`, kiểu **array**, thêm 1 phần tử string:
   `xCOoQZ6KX0OscU4X6EqWteHq8rZ2` (UID của bạn)
5. **Save** (doc này chỉ sửa tay — rules ở trên đã khoá ghi từ app)

---

## Bước 4 — Thử trước khi publish (Rules Playground)

Ở tab **Rules Playground** của trang Rules, mô phỏng 4 ca. Tất cả phải cho kết
quả đúng **trước khi** bấm Publish:

| Ca | Đường dẫn | Auth | Kỳ vọng |
|---|---|---|---|
| Người lạ đọc dữ liệu cá nhân | `users/ABC/text_library/x` | unauthenticated | **Deny** |
| User A đọc dữ liệu user B | `users/B/text_library/x` | uid = A | **Deny** |
| User thường đọc kho API dùng chung | `config/ai_shared_pool` | uid bất kỳ, đã đăng nhập | **Allow** |
| User thường ghi kho API dùng chung | `config/ai_shared_pool` | email ≠ owner | **Deny** |

Nếu ca 3 báo `null` / lỗi đường dẫn ⇒ bạn đang dùng nhầm 3a/3b — quay lại Bước 0.

---

## Bước 5 — Publish và kiểm bằng app thật

1. Bấm **Publish** ở trang Rules.
2. Mở app → đăng nhập bằng `be.you8778@gmail.com`:
   - **Kho API dùng chung**: phải phát hành được mô tả (nút admin hiện).
   - **Thư viện chung**: phải thấy biểu tượng **khiên admin** trên AppBar.
   - **Thư viện văn bản**: tạo 1 văn bản → tắt app → mở lại → vẫn còn.
   - **Web channel**: lưu 1 từ → mở lại → vẫn còn.
3. Đăng nhập tài khoản **thường** (khác owner): vào Kho API dùng chung phải
   **đọc được** mô tả nhưng **không** thấy nút phát hành/thu hồi.

---

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân | Cách xử lý |
|---|---|---|
| `Missing or insufficient permissions` khi lưu văn bản | `request.auth == null` (chưa đăng nhập) hoặc rules chưa publish | Đăng nhập lại; kiểm `request.auth` trong Playground |
| Rules báo `unexpected 'match'` khi Publish | Dán **ngoài** khối `match /databases/…/documents` | Dán trước **hai dấu `}` cuối** |
| Không thấy khiên admin Thư viện chung | `gl_config/admins` chưa có, hoặc UID sai | Bước 3, kiểm lại UID ở Authentication → Users |
| Admin vẫn không ghi được `gl_packs` | `email_verified == false` trên token | Firebase Auth → Users → xác minh email, hoặc đăng nhập lại |
| Mọi thứ vẫn "cho phép" dù rules đã siết | Còn `allow read, write: if true` ở trên | Xoá dòng đó, publish lại |
| Web channel lưu được nhưng máy khác không thấy | Ghi vào `users/{uid}/web_core_vocab`, khoá theo uid — **đúng thiết kế** | Đây không phải lỗi: dữ liệu theo tài khoản |
| Kho API dùng chung không đọc được ở desktop Linux | Linux không có plugin Firestore ⇒ đi đường REST | Bình thường; kiểm bằng Android/web |

---

## Ghi chú kỹ thuật cho agent (owner có thể bỏ qua)

- **Repo chưa có `firestore.rules` / `firebase.json` deploy rules.** Nên đề nghị
  thêm `firestore.rules` + `firebase.json` vào repo và deploy bằng
  `firebase deploy --only firestore:rules` — hiện rules chỉ sống trên Console ⇒
  không review được trong PR, không rollback được.
- **`docPath` 3 tầng** (`ai_shared_key_pool.dart:212`) nghi vấn sai như Bước 0.
  Test `test/ai_shared_key_pool_test.dart` **không** chạm `docPath` và **không**
  gọi Firestore ⇒ lỗi này sẽ không bị CI bắt. Cần owner xác nhận trên Console
  rồi mới sửa.
- **Rules chưa kiểm `request.resource.size`** cho `text_library.content` (văn
  bản dài). Nếu cần chặn payload lớn, thêm
  `&& request.resource.data.content.size() < 200000`.
- Không có Storage rules ở đây: pack seed phát hành qua **GitHub Releases**
  (miễn phí), Storage cần gói Blaze — xem
  `docs/great_library_owner_setup_guide.md` Bước 3.
