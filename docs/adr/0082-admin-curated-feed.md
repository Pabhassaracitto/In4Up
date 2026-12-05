# ADR-0082 — Đề xuất từ quản trị (thư mục web, kênh & playlist YouTube)

- Trạng thái: Accepted — 2026-12-04
- Card: CURATED-001 · Liên quan: ADR-0036 (Thư Viện Chung), WEB-AUTH-HANDOFF-001

## Bối cảnh

Owner muốn Gmail quản trị viên **đăng thêm thư mục web và kênh/playlist
YouTube** hữu ích cho số đông; app người dùng có mạng tự nhận về, không muốn thì
xoá/ẩn được. Trước đây bộ sưu tập web là preset cứng trong code
(`WebReaderController._buildPresetCollections`) ⇒ mỗi lần thêm phải sửa code,
build, phát hành.

## Quyết định (owner chốt 2026-12-04)

1. **Admin = `gl_config/admins.uids`** — một danh sách cho cả app, dùng chung với
   Thư Viện Chung. Không tạo cơ chế quyền thứ hai.
2. **Admin đăng ngay trong app** (màn `CuratedAdminScreen`) — không qua Console,
   không qua code/agent.
3. Mục mới **tự hiện** (nhãn "Mới" đến khi người dùng mở).
4. Admin xoá ⇒ mất ở mọi máy, **trừ** bản người dùng đã tự lưu ("Lưu vào nhóm
   của tôi" / "Theo dõi" kênh) — đó là bản sao cục bộ.
5. YouTube: **kênh + playlist** (không video lẻ).
6. Người dùng **ẩn** từng mục (khôi phục được) và có quyền **tắt hẳn** việc nhận
   đề xuất — khi tắt, app không gọi mạng cho tính năng này.

## Thiết kế

- Firestore `i4u_curated/{id}`, đọc công khai khi `status == 'published'`, ghi
  chỉ `glIsAdmin()`. Rules + checklist: `docs/curated_feed_firestore.md`.
- Truy cập qua **Firestore REST** (giống `gl_catalog_transport_firestore`) ⇒ chạy
  cả Linux, không thêm plugin. Token lấy từ `AuthService().getIdToken()` (đường
  thống nhất plugin/REST — `FirebaseRestAuth` một mình không có phiên trên
  Android khi người dùng đăng nhập bằng plugin).
- `CuratedFeed` (singleton, `ChangeNotifier`): snapshot + tuỳ chọn ở
  SharedPreferences; TTL 2 giờ; lỗi mạng giữ bản cũ; dọn id ẩn/đã xem của mục đã
  bị xoá.
- Tab Web: mục "Đề xuất từ quản trị" (trước preset), thư mục hiển thị như
  `WebCollection` chỉ-đọc id `curated-<docId>` ⇒ ghim được như preset.
- YouTube: phần đầu bảng "Kênh của tôi"; playlist tải keyless qua
  `YtSearchService.fetchPlaylistVideosResult` (explode → parse `ytInitialData`).

## Hệ quả

- Owner phải dán rules một lần; chưa dán thì tính năng im lặng (không lỗi).
- `WebReaderController.allCollections` gồm cả mục đề xuất (để ghim hoạt động).
- Preset cứng vẫn giữ — không xoá dữ liệu cũ của người dùng.
- Không đẩy thông báo (push) — cập nhật kéo khi mở màn; đủ cho tần suất admin
  đăng thấp và không cần FCM.
