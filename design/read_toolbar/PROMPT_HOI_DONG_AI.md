# Prompt tham khảo hội đồng AI — Thiết kế lại thanh chức năng tab Đọc

> Copy toàn bộ phần dưới dấu phân cách và dán vào mỗi AI bạn muốn hỏi.
> Prompt tự chứa: người đọc không cần truy cập mã nguồn.

---

## VAI TRÒ

Bạn là chuyên gia thiết kế sản phẩm di động cấp cao, quen Apple HIG và Material 3,
từng giải bài toán "quá nhiều chức năng trên một màn hình đọc". Tôi cần phản biện
thẳng thắn, không cần khen.

## BỐI CẢNH SẢN PHẨM

**In4Up** — ứng dụng học ngôn ngữ (Flutter, Android + iOS), giao diện tối.
Người dùng chính: người Việt học tiếng Anh, cộng 8 locale khác
(`en, hi, zh, zh_TW, si, my, th, ja`).

**Tab Đọc** là màn hình đọc văn bản nhập vào (PDF/OCR/dán). Khi đọc, người dùng có
thể: tô màu từ theo từ loại hoặc độ khó, chạm từng từ để tra nghĩa/lưu từ, nghe
máy đọc, tách dòng, đánh giá độ khó của từ.

Màn hình này **vừa để đọc vừa để thao tác** — mâu thuẫn trung tâm: chữ cần không
gian yên tĩnh, còn chức năng thì nhiều.

## HIỆN TRẠNG — ĐÃ ĐO, KHÔNG PHẢI PHỎNG ĐOÁN

### Thanh trên cùng: 12 nút, một hàng ngang, trọng số bằng nhau

Theo đúng thứ tự trong mã nguồn:

| # | Nhãn | Loại | Hành vi |
|---|---|---|---|
| 1 | Từ vựng | mở màn hình | Thống kê + đánh giá độ khó hàng loạt |
| 2 | *(nhãn đổi theo chế độ)* | xoay vòng | Chế độ tô màu: **Không màu → Loại từ → CEFR → Độ khó** (4 giá trị) |
| 3 | Thông tin màu | bật/tắt | Hiện chú giải màu |
| 4 | Box từng từ | bật/tắt | Bọc mỗi từ trong ô chạm được |
| 5 | Màu IPA | bật/tắt | *Chỉ hiện khi IPA đang bật* |
| 6 | Đồng bộ tự động | bật/tắt | Tự cuộn theo dòng đang đọc |
| 7 | Hướng dẫn đọc theo dòng | mở sheet | Trợ giúp |
| 8 | Tách dòng tự động | mở sheet | Xử lý văn bản |
| 9 | Bố cục đọc | mở sheet | Tuỳ chọn hiển thị |
| 10 | Tạo bản đọc | mở màn hình | *Chỉ hiện khi đã có dòng* — xuất file nghe |
| 11 | Cài đặt | mở sheet | Cỡ chữ, giãn dòng, dịch, **chế độ màu**, **IPA**, giọng đọc |
| 12 | Chế độ Focus | bật/tắt | Ẩn bớt giao diện |

Khi bề rộng < 620 px (hoặc màn thấp) thanh **bỏ hết chữ, chỉ còn 12 icon**.

### Ba vấn đề đo được

**1. Trộn bốn loại câu hỏi khác nhau vào một hàng.**
Năm nút (2, 3, 4, 5, 9) trả lời cùng một câu hỏi — *"chữ trông thế nào?"* — nhưng
bị xen giữa bởi «Đồng bộ tự động» (hành vi cuộn) và «Hướng dẫn» (trợ giúp).
Nhóm còn lại: xử lý văn bản (8, 10), từ vựng (1), hệ thống (6, 11, 12).

**2. Trạng thái chỉ báo bằng màu icon.**
Ở chế độ chỉ-icon, muốn biết "đang tô màu theo gì" phải đoán qua màu/hình icon.
Nút #2 là nút xoay vòng 4 trạng thái mà không hiện danh sách — người dùng phải bấm
nhiều lần để dò.

**3. Cùng một chức năng nằm ở 2–3 nơi.**

| Chức năng | Nơi 1 | Nơi 2 | Nơi 3 |
|---|---|---|---|
| Chế độ màu | nút #2 thanh trên | sheet Cài đặt → «Màu & phiên âm» | — |
| Phiên âm / IPA | nút #5 | sheet Cài đặt | dock đáy |
| Đồng bộ tự động | nút #6 | sheet của dock đáy | — |
| Tạo bản đọc | nút #10 | sheet của dock đáy | — |
| Tách dòng tự động | nút #8 | dock đáy | — |

### Còn một bố cục thứ hai song song

Ứng dụng cho người dùng **chọn vị trí công cụ**: `trên cùng` hoặc `dock đáy`
(hai lựa chọn loại trừ nhau, đổi trong Cài đặt). Dock đáy là một tệp 1.348 dòng
với bộ nút riêng, chồng lấn như bảng trên.

→ Mọi phương án thiết kế **phải trả lời: giữ cả hai bố cục, hay bỏ một?**

### Quy mô mã nguồn liên quan

| Tệp | Dòng |
|---|---|
| Thanh trên cùng | 523 |
| Dock đáy | 1.348 |
| Sheet Cài đặt | 2.501 |
| Tổng vùng ảnh hưởng | ~4.900 |

## RÀNG BUỘC CỨNG — CI CHẶN, KHÔNG THƯƠNG LƯỢNG

1. **Cỡ chữ ≥ 11sp** ở mọi nơi. Không có ngoại lệ "chữ nhỏ cho đẹp".
2. **Vùng chạm ≥ 40×40**, ưu tiên **44×44** (Apple HIG). Icon 24–28px phải nằm
   trong khung ≥ 44×44.
3. **Không được chỉ dùng màu để báo trạng thái** — phải có nhãn hoặc hình khác nhau.
4. **Đa ngôn ngữ 8 locale:** `en, hi, zh, zh_TW, si, my, th, ja` (không có ngôn
   ngữ châu Âu nào ngoài tiếng Anh). Mọi chuỗi mới phải khai đủ 8 thứ tiếng.
   Độ dài nhãn chênh nhau lớn: tiếng Hindi, Sinhala, Miến Điện thường dài hơn
   tiếng Việt đáng kể; tiếng Trung/Nhật ngắn hơn nhưng chữ cao hơn; Thái và Miến
   có dấu phụ chồng tầng cần thêm chiều cao dòng. Thiết kế dựa vào "nhãn ngắn vừa
   khít một hàng" sẽ vỡ ở ít nhất 3 trong 8 locale.
5. **Sheet đáy phải chừa Home Indicator** (`SafeArea`).
6. **Luật UX đã ghi trong tài liệu nội bộ của chính dự án:**
   > "Tối đa 1 CTA chính nổi bật trên mỗi vùng nhìn. Nút phụ gom vào Bottom Sheet
   > có drag-handle hoặc menu ••• — **không bày 6–9 chip/nút trên một hàng**."

   **Thanh hiện tại có 12 nút — đang vi phạm luật của chính nó.**

## BA HƯỚNG TÔI ĐÃ PHÁC — HÃY PHẢN BIỆN

### Hướng A — "Ba tầng"

```
┌──────────────────────────────────────────┐
│ Đang tô màu theo LOẠI TỪ        [đổi ▾]  │  ← tầng 1: trạng thái bằng CHỮ
├──────────────────────────────────────────┤
│ [Loại từ] [Chú giải] [Box từ] [IPA] [Bố cục] │  ← tầng 2: 5 chip CÙNG nhóm
├──────────────────────────────────────────┤
│ Tám nút còn lại ▾                        │  ← tầng 3: ngăn kéo có TÊN
└──────────────────────────────────────────┘
```

- Tầng 1 nói trạng thái bằng câu tiếng Việt, không bắt đoán màu.
- Tầng 2 chỉ chứa 5 nút trả lời cùng câu hỏi "chữ trông thế nào".
- Tầng 3 là ngăn kéo, nhưng nhãn **nói rõ bên trong có gì** thay vì «•••».
- Ưu: thay đổi hành vi ít nhất, mọi nút vẫn ở chỗ cũ về mặt logic.
- Nhược: chiếm 3 dòng chiều cao — tốn không gian đọc nhất.

### Hướng B — "Một nút + ngăn kéo"

```
   (mặt đọc hoàn toàn sạch, không thanh nào)

                                    ╭────╮
                                    │ Aa │  ← nút nổi góc phải dưới
                                    ╰────╯
```
Chạm **Aa** → sheet chia hai nhóm rõ: **HIỂN THỊ** / **CÔNG CỤ**.

- Ưu: mặt đọc sạch nhất, đúng tinh thần "đọc là chính".
- Nhược: mọi thứ ẩn sau một nút không nói mình chứa gì. Rủi ro người dùng không
  bao giờ tìm thấy. Thêm 1 chạm cho mọi thao tác.

### Hướng C — "Thích ứng theo việc đang làm"

```
Khi đang đọc:      [ Loại từ ] [ Aa ] [ Từ vựng ]
Khi chạm 1 từ:  ✕  [ Nghĩa ] [ Lưu ] [ Độ khó ] [ Đọc lên ]
```

- Thanh đổi nội dung theo ngữ cảnh: đang đọc thì ít nút; chạm vào một từ thì hiện
  đúng 4 việc làm được với từ đó.
- Ưu: luôn đúng việc, ít nút nhất tại mỗi thời điểm.
- Nhược: thay đổi hành vi nhiều nhất; thanh "nhảy" có thể gây mất phương hướng;
  khó đoán trước nút sẽ ở đâu.

## LỖI TÔI TỰ BẮT ĐƯỢC TRONG BẢN PHÁC (đã sửa, nêu để bạn biết tôi đã kiểm gì)

1. **Nhãn nói dối trạng thái** — chip ghi «Loại từ» nhưng bấm vào lại chuyển sang
   tô theo *độ khó*. Nhãn sai còn tệ hơn không nhãn.
2. **Chữ nhấn trên nền nhấn** — chữ xanh ngọc trên nền xanh ngọc, tương phản 1.27×
   (ngưỡng tối thiểu 4.5×).
3. **Bản phác của tôi chỉ có 3 chế độ màu, trong khi thật ra có 4** (thiếu CEFR) —
   nghĩa là nút xoay vòng còn nặng hơn tôi tưởng.
4. **Bản phác chưa đụng gì tới bố cục dock đáy** — mới giải một nửa bài toán.

## NHỮNG GÌ TÔI KHÔNG BIẾT (đừng giả định giúp tôi)

- **Không có số liệu sử dụng.** Dự án chưa gắn log sự kiện cho bất kỳ nút nào
  trong 12 nút trên. Mọi phát biểu kiểu "nút X dùng nhiều hơn nút Y" đều là
  phỏng đoán, kể cả của tôi.
- **Chưa phỏng vấn người dùng** về thanh này.
- **Chưa đo** người dùng mất bao lâu để tìm một chức năng trong bố cục hiện tại.

Nếu khuyến nghị của bạn phụ thuộc vào một trong ba thứ trên, xin nói rõ: *"cần đo
X trước khi quyết"* thay vì đoán hộ.

## CÂU HỎI CẦN BẠN TRẢ LỜI

1. **Chọn hướng nào, vì sao?** Hoặc đề xuất hướng D nếu cả ba đều sai hướng.
2. **Nút xoay vòng 4 trạng thái (chế độ màu) nên xử lý thế nào?** Xoay vòng, menu
   thả xuống, hay segmented control? *(Lưu ý: tôi KHÔNG có số liệu sử dụng thật —
   dự án chưa gắn log sự kiện cho các nút này. Đừng giả định tần suất; nếu câu trả
   lời của bạn phụ thuộc vào tần suất, hãy nói rõ cần đo gì trước.)*
3. **Giải quyết trùng lặp 2–3 nơi ra sao?** Nguyên tắc nào quyết định một chức
   năng thuộc về thanh hay thuộc về sheet Cài đặt?
4. **Giữ cả hai bố cục (trên cùng / dock đáy) hay bỏ một?** Nếu giữ, làm sao để
   không phải thiết kế và bảo trì hai lần?
5. **Với màn hẹp (< 360 dp) và 8 ngôn ngữ nhãn dài ngắn khác nhau**, phương án bạn
   chọn có vỡ không? Vỡ ở đâu?
6. **Rủi ro lớn nhất của phương án bạn chọn là gì**, và dấu hiệu sớm nào cho biết
   nó đang thất bại sau khi phát hành?

## ĐỊNH DẠNG TRẢ LỜI MONG MUỐN

- Kết luận trước, lý do sau.
- Nếu bác bỏ một hướng, nói rõ **bác vì lý do gì** chứ không chỉ "không thích".
- Nêu ít nhất một điều bạn **không chắc** và cần đo bằng người dùng thật.
- Không cần vẽ ASCII đẹp; mô tả bằng lời là đủ.

---

## Ghi chú cho riêng tôi (không gửi cho hội đồng)

- Bản mô phỏng bấm được: `design/read_toolbar/prototype/index.html`
- Bản vẽ nhập Figma: `design/read_toolbar/read_toolbar_options.svg`
- Phân tích đầy đủ: `design/read_toolbar/README.md`
- Nguồn dữ kiện: `read_top_bar.dart` (523 dòng), `read_bottom_dock.dart` (1.348),
  `read_settings_sheet.dart` (2.501), `color_mode.dart`, `read_chrome_layout.dart`,
  `AGENTS.md` mục "Calm Bento & Progressive Disclosure".
- Chưa đụng một dòng mã ứng dụng nào — vẫn đang ở giai đoạn "chỉ thử".
