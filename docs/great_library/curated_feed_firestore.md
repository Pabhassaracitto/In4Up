# Đề xuất từ quản trị — Firestore schema & Security Rules (CURATED-001)

> ADR-0082 · Ngày 2026-12-04. Repo **không** giữ file `firestore.rules` (rules
> quản trong Firebase Console — xem `docs/great_library/great_library_firestore_schema.md`).
> **Owner dán block dưới đây vào Console một lần.** Không dán thì:
> - người dùng không tải được đề xuất (đọc bị từ chối ⇒ app giữ trạng thái trống, không lỗi);
> - admin bấm "Đăng" sẽ báo *"Tài khoản này chưa có quyền quản trị…"*.

## 1. Collection `i4u_curated/{id}`

Một doc = một mục đề xuất. Id do app sinh: `<kind>-<millis>` (vd. `yt_channel-1733312345678`).

| Field | Kiểu | Ghi chú |
|---|---|---|
| `kind` | string | `web_collection` · `yt_channel` · `yt_playlist` |
| `status` | string | luôn `published` (admin xoá = xoá hẳn doc) — **query công khai lọc field này** |
| `title` | string | bắt buộc |
| `description` | string | có thể rỗng |
| `emoji` | string | chỉ thư mục web |
| `links` | array\<map\> | chỉ thư mục web: `{title, url, note?}` — ít nhất 1 link `http(s)` |
| `ytId` | string | kênh `UC…` (24 ký tự) / playlist `PL…` |
| `ytHandle` | string | `@handle` của kênh (hiển thị) |
| `createdAt`, `updatedAt` | timestamp | |
| `updatedBy` | string | uid admin ghi lần cuối |

Admin = uid trong `gl_config/admins.uids` — **dùng chung** với Thư Viện Chung
(owner chọn 2026-12-04). Thêm/bớt admin = sửa mảng đó trong Console.

## 2. Rules — dán bổ sung vào Firestore Rules

Đặt **bên trong** `match /databases/{database}/documents { … }`, cạnh block
`gl_*`. Hàm `glIsAdmin()` đã có từ block Thư Viện Chung; nếu chưa dán block đó,
copy cả hàm từ `docs/great_library/great_library_firestore_schema.md` §2.

```
    // ===== Đề xuất từ quản trị (CURATED-001, ADR-0082) =====
    match /i4u_curated/{itemId} {
      // Ai cũng đọc được mục đã công khai (kể cả chưa đăng nhập).
      allow read: if resource.data.status == 'published' || glIsAdmin();

      // Chỉ admin tạo/sửa, và dữ liệu phải đúng hình dạng tối thiểu.
      allow create, update: if glIsAdmin()
        && request.resource.data.status == 'published'
        && request.resource.data.kind in ['web_collection', 'yt_channel', 'yt_playlist']
        && request.resource.data.title is string
        && request.resource.data.title.size() > 0
        && request.resource.data.title.size() <= 200;

      allow delete: if glIsAdmin();
    }
```

## 3. Kiểm tra sau khi dán (~2 phút)

1. Mở app bằng tài khoản admin → Tab Web (hoặc YouTube → Kênh của tôi) →
   biểu tượng 📣 / ⚙ "Cài đặt đề xuất" → **Quản lý đề xuất (quản trị)** → thêm
   một thư mục web → Đăng.
2. Mở app trên máy khác (hoặc tài khoản thường) → Tab Web: mục hiện ở
   "Đề xuất từ quản trị" với nhãn **Mới** (tự cập nhật tối đa 2 giờ một lần;
   bấm "Cập nhật ngay" trong cài đặt đề xuất để thấy liền).
3. Tài khoản thường KHÔNG ghi được (AT3):

```bash
curl -s -o /dev/null -w '%{http_code}' -X PATCH \
  "https://firestore.googleapis.com/v1/projects/vipsound-df903/databases/(default)/documents/i4u_curated/hack" \
  -H 'Content-Type: application/json' \
  -d '{"fields":{"status":{"stringValue":"published"},"kind":{"stringValue":"yt_channel"},"title":{"stringValue":"x"}}}'
# Kỳ vọng: 401/403
```

## 4. Hành vi ở máy người dùng (tóm tắt)

- Tự cập nhật khi mở Tab Web / bảng Kênh của tôi, tối đa mỗi 2 giờ; offline ⇒ dùng bản đã lưu.
- **Ẩn** từng mục (khôi phục trong "Cài đặt đề xuất"); **tắt hẳn** ⇒ không tải, không hiện.
- Admin xoá ⇒ mục biến mất ở lần cập nhật kế tiếp; bản người dùng đã
  "Lưu vào nhóm của tôi" / "Theo dõi" là bản sao riêng, không bị xoá.
