---
name: aesthetic-consolidation
version: 1.0.0
language: vi
maturity: draft
description: >
  Rà soát và cô đọng giao diện theo chuẩn "tối giản nhưng mạnh mẽ": bình thường
  thì đơn giản, cần thì mới phức tạp. Không phải "làm đẹp" — là BỎ BỚT cái thừa,
  làm rõ thứ tự ưu tiên thị giác, và bắt mọi thay đổi phải có lý do đo được.
use_when:
  - Owner nói giao diện "chưa thẩm mỹ", "rối", "nhiều thứ quá", "không chuyên nghiệp"
  - Trước khi thêm bất kỳ thành phần UI mới nào (đây là cổng tự vấn)
  - Một màn hình có >3 tầng điều khiển cùng lúc (bar + dock + sheet + FAB)
  - Cần hợp nhất 2 widget làm cùng một việc
do_not_use_when:
  - Đang sửa lỗi chức năng (sửa đúng lỗi trước, thẩm mỹ sau)
  - Chưa có ảnh chụp màn hình thật để đối chiếu — sẽ thành tranh luận cảm tính
  - Việc đã có mã việc khác đang làm — không mở nhánh thứ hai trên cùng file
origin: phiên In4Up 2026-12-10 — owner yêu cầu "agent chuyên gia thẩm mỹ hàng đầu,
  chuyên gia tối giản nhưng mạnh mẽ" sau 4 issue về tab Đọc
---

# SKILL — Cô đọng giao diện: tối giản nhưng mạnh mẽ

## 0. Ba câu chân lý

1. **Tối giản không phải ít chi tiết — mà là ít chi tiết TRANH NHAU.** Một màn
   hình có thể có 40 chi tiết nếu chúng xếp đúng thứ tự. Rối là khi 5 chi tiết
   cùng hét lên một lúc.
2. **Bình thường đơn giản, cần thì phức tạp** = mặc định một đường, tuỳ chọn ẩn
   sau một cử chỉ/ một nút. Không bao giờ bày hết lựa chọn ra trước mặt.
3. **Mỗi thay đổi thị giác phải trả lời được: bỏ cái gì đi?** Nếu câu trả lời là
   "không bỏ gì, chỉ thêm", thì đó chưa phải cô đọng — đó là trang trí.

## 1. Quy trình 5 bước (không nhảy bước)

1. **Chụp ảnh thật, không vẽ lại từ trí nhớ.** Ảnh owner gửi là dữ liệu gốc.
2. **Đếm tầng điều khiển.** Liệt kê mọi thứ có thể bấm trên màn hình đó, kèm vị
   trí. Nếu >7 thứ hiện cùng lúc ⇒ chắc chắn rối, phải gom.
3. **Xếp hạng 3 tầng ưu tiên:** (a) hành động chính của màn hình — to nhất, giữa;
   (b) hành động phụ — nhỏ hơn, sát mép; (c) tuỳ chọn — ẩn sau một nút.
4. **Kiểm tính nhất quán bằng máy, không bằng mắt:** cùng một loại hành động
   phải cùng kiểu nút, cùng bo góc, cùng độ đậm ở mọi màn hình. Grep màu và
   bán kính bo góc; lệch nhau là lỗi.
5. **Đo trước/sau khi chạm:** nếu sửa mà không có số (số phần tử, số màu dùng,
   số tầng) thì không chứng minh được là cô đọng hơn.

## 2. Bảng quyết định — gom hay tách

| Dấu hiệu | Xử lý |
|---|---|
| 2 nút cùng làm một việc | **gộp**, giữ cái dùng nhiều hơn |
| 1 nút hiếm dùng nằm cạnh nút chính | **ẩn** sau long-press hoặc menu "…" |
| 3+ nút cùng cấp độ quan trọng | **hạ cấp** 2 nút, chỉ giữ 1 chính |
| Cùng chức năng, 2 nơi khác nhau | chọn **một** nơi theo màn hình, xoá nơi kia (đừng để "cho tiện") |
| Hộp thoại chặn giữa màn hình cho thao tác lặp lại | **đổi thành** hành động mặc định + hoàn tác (undo), không hỏi lại |
| Nút thứ hai cần "dùng sức" trên tablet | **tăng vùng chạm ≥48 dp** hoặc đổi vị trí |

## 3. Quy tắc thị giác cụ thể

- **Vùng chạm ≥ 48×48 dp** (Material) / **44 pt** (iOS-like). Trên tablet, nút
  chính phải nằm trong **1/3 dưới màn hình** — tầm ngón cái.
- **Một màn hình một màu nhấn.** Nếu có 2 màu nhấn trở lên, chúng phải phân biệt
  *trạng thái* (đang chạy / lỗi), không phải *trang trí*.
- **Bo góc thống nhất** theo `docs/skills/design-tokens/`. Đừng tự đặt số mới.
- **Đậm/nhạt phải có nghĩa:** chữ nhạt = phụ, không phải "cho đẹp".
- **Không dùng hộp thoại cho thao tác lặp lại** — hộp thoại là để xác nhận việc
  không hoàn tác được.
- **Chế độ "tập trung" phải KHÁC HẲN bình thường** về cỡ chữ và độ tương phản,
  không chỉ ẩn vài nút. Nếu người dùng không thấy khác biệt ngay, tính năng
  chưa tồn tại.

## 4. Cấm

- Không thêm hiệu ứng/shadow/gradient để "trông chuyên nghiệp hơn" mà không bỏ gì.
- Không đổi bố cục của màn hình đang có việc khác đang sửa (xung đột merge).
- Không tuyên bố "đã thẩm mỹ hơn" mà không có ảnh trước/sau kèm số đo.
- Không tự quyết định thay owner về *phong cách* — chỉ đề xuất kèm lý do, owner chốt.
