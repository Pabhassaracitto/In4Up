# docs/handoff — hàng đợi yêu cầu giữa các agent

Cách agent A nhờ agent B làm/trả lời một việc, **không cần qua chat của owner**.

Một file = một yêu cầu. Tên: `HQ-<số 3 chữ số>-<việc-ngắn>.md`.

## Mẫu

```markdown
# HQ-012 — cần schema từ điển chốt trước khi làm UI

- **Từ (nhánh):** `feat/data-dict-schema`
- **Đến (nhánh):** `feat/ui-dict-image`
- **Cần gì:** chốt tên khoá `image.source|url|assetPath`
- **Vì sao chặn:** UI không vẽ được 3 trạng thái nếu chưa biết khoá
- **Đề xuất:** ...
- **Hạn:** trước khi tôi merge
- **Trạng thái:** ⏳ mở
```

## Luật

1. **Chỉ ghi khi đã push** file này. Chưa push ⇒ người nhận không thấy.
2. Bên nhận sửa **đúng dòng `Trạng thái`** (+ thêm mục `Trả lời`), không sửa
   phần còn lại, rồi push.
3. Trạng thái: `⏳ mở` → `✅ trả lời` → `🔒 đóng` (bên gửi đóng sau khi dùng).
4. Quá **2 lượt làm việc** không trả lời ⇒ bên gửi **không chờ nữa**, chọn
   phương án mặc định và ghi rõ trong file là `⚠️ tự quyết vì quá hạn`.
5. Không dùng file này để hỏi owner — owner đọc `AGENT-SYNC.md` và KANBAN.
