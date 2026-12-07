# Thanh chức năng tab Đọc — 3 phương án thiết kế

**Đây là bản vẽ, KHÔNG phải code đã sửa.** Chưa có dòng nào trong `lib/` bị đổi.
Mục đích: chọn hướng trước khi động vào Flutter.

## Tệp

| Tệp | Dùng để |
|---|---|
| `read_toolbar_options.svg` | Kéo thả vào Figma → mỗi hộp/chữ thành layer sửa được |
| `preview.webp` | Xem nhanh cả 3 phương án cạnh nhau |
| `panel_A.webp` `panel_B.webp` `panel_C.webp` | Xem từng phương án phóng to |
| `make_svg.py` · `render_preview.py` | Sinh lại bản vẽ (cùng bố cục, hai định dạng) |
| **`prototype/index.html`** | **Bản mô phỏng BẤM ĐƯỢC — mở cái này để thử** |

## Vấn đề đo được từ code hiện tại

`lib/screens/read_mode/widgets/read_top_bar.dart` dựng **12 nút ngang hàng** trong
một hàng, cùng kích thước, cùng kiểu. Đọc kỹ thì 12 nút đó KHÔNG cùng loại:

| Nhóm | Số nút | Gồm |
|---|---|---|
| Cách chữ hiện ra | **5** | chế độ tô màu · thông tin màu · box từng từ · màu IPA · bố cục đọc |
| Việc với văn bản | 2 | tách dòng tự động · tạo bản đọc |
| Từ vựng | 1 | từ vựng (thống kê + đánh giá hàng loạt) |
| Hệ thống / trợ giúp | 3 | đồng bộ tự động · hướng dẫn đọc · cài đặt |
| Tư thế đọc | 1 | chế độ Focus |

**5/12 nút cùng trả lời MỘT câu hỏi** ("chữ trông thế nào") nhưng bị xen với
"Đồng bộ" và "Hướng dẫn". Đó là lý do hàng nút khó đọc: không phải vì quá dài,
mà vì **trộn ba câu hỏi khác nhau vào một hàng**.

Một điểm nữa: muốn biết đang đọc ở chế độ tô màu nào, người dùng phải **suy từ
màu icon**. Trạng thái không được nói thành chữ.

## Ba phương án

### A — Ba tầng (khuyến nghị)

```
┌──────────────────────────────────────────────┐
│ ● Tô màu theo từ loại                    ›   │  tầng 1: TRẠNG THÁI (chữ)
│   12 từ đã đánh giá · 3 đang học             │
│                                              │
│ CÁCH CHỮ HIỆN RA                             │  tầng 2: 5 nút cùng nhóm
│ ┌──────────────────────────────────────────┐ │
│ │ ✿ Từ loại   T Nhãn   ⠿ Box   ✿ IPA  ▢ Bố cục│
│ └──────────────────────────────────────────┘ │
│                                              │
│ ┌──────────────────────────────────────────┐ │  tầng 3: cửa tự giải thích
│ │ ⋯  Tám nút còn lại                    ›  │ │
│ │    Từ vựng · Tách dòng · Đọc lên · …     │ │
│ └──────────────────────────────────────────┘ │
└──────────────────────────────────────────────┘
```

- Tầng 1 trả lời "tôi đang đọc thế nào" **bằng chữ**, và trả lời luôn câu
  "đã đánh giá bao nhiêu từ" (nối với tính năng thống kê vừa làm).
- Tầng 2 gom đúng 5 nút cùng câu hỏi, đặt cạnh nhau.
- Tầng 3 **không** giấu sau icon "⋯" trống nghĩa — ngay trên mặt nút liệt kê
  nội dung bên trong.

**Đánh đổi:** thêm 1 lần bấm cho 8 nút ít dùng. Hàng nút gọn một nửa.

### B — Một nút + ngăn kéo

Chữ là nhân vật chính; mọi thứ sau một nút "Aa" ở góc phải dưới.
**Đánh đổi:** người mới không biết app có gì nếu không mở ra.

### C — Thích ứng theo việc

Thanh đổi theo ngữ cảnh: đang đọc → 3 nút; vừa chạm một từ → 4 nút việc-với-từ-đó.
**Đánh đổi:** mạnh nhất về ngữ cảnh nhưng **thay đổi hành vi nhiều nhất** —
người quen vị trí cũ sẽ mất chỗ dựa.

## Bản mô phỏng bấm được (`prototype/index.html`)

Không cần build, không cần Flutter. Mở file là chạy. Ba khung điện thoại giả lập
với văn bản tiếng Anh thật, các nút đều bấm được:

- **A:** chạm thanh trạng thái để đổi chế độ tô màu · bật/tắt Nhãn, Box từ ·
  chạm «Tám nút còn lại» để mở ngăn kéo.
- **B:** chạm nút **Aa** để mở ngăn kéo · đổi chip bên trong.
- **C:** chạm từ **resilience** hoặc **valley** trong bài → thanh đổi thành 4
  việc-với-từ · bấm **Nghĩa** để xem thẻ nghĩa · ✕ để quay lại.

Bấm vào một khung để phóng to. Thanh trên cùng để so sánh cạnh nhau hoặc xem
từng phương án.

## Năm lỗi bắt được khi tự kiểm (3 ở bản vẽ, 2 ở prototype)

Bản vẽ và prototype đều được kiểm tự động (24 → 27 assertion), không chỉ nhìn.

### Ở prototype

5. **Nhãn chip nói dối về trạng thái.** Chip ghi «Từ loại» nhưng bấm vào lại
   chuyển sang tô màu *theo độ khó*. Người dùng đọc nhãn để biết hiện trạng —
   nhãn sai còn tệ hơn không có nhãn. Sửa: nhãn đổi theo chế độ
   («Từ loại» → «Độ khó» → «Không tô»). Đúng họ với lỗi công tắc YouTube.
6. **Selector quá rộng.** `document.querySelector('[data-b="mode"]')` khớp
   nút của phương án **A** chứ không phải B — bấm chip ở B thì A đổi màu.
   Chỉ lộ ra khi chạy nhiều phương án trên cùng một trang.

### Ở bản vẽ

Ghi lại vì chúng đáng chú ý hơn bản thân ba phương án:

1. **Icon jade trên nền pill jade** → icon biến mất. Đây đúng là lỗi người dùng
   vừa phàn nàn ở công tắc YouTube (track 32% jade vs nền xám = 1,27×). Tôi lặp
   lại chính lỗi mình vừa sửa, ở một màn khác, trong cùng một ngày.
2. **Alpha hex 8 ký tự không hoạt động** — `#53D6BD2E` (jade 18%) bị đọc thành
   jade **đặc**. Lỗi "âm thầm": giá trị trông đúng, kết quả sai, không báo gì.
   Cùng họ với lỗi #1: **một giá trị alpha bị bỏ qua**.
3. Nhãn nhóm đè lên hộp bên dưới (toạ độ y sai).
4. Bản đồ nút ban đầu của tôi **sai**: tôi coi "Cài đặt" là nơi chứa các toggle
   hiển thị. Đọc `read_settings_sheet.dart` thì nó là font/TTS/ngôn ngữ. Phải
   đọc code mới biết, không suy được từ tên nút.

Bài học giống hệt việc YouTube: **sửa xong phải NHÌN**, không chỉ kiểm tra hợp lệ.
SVG hợp lệ, XML hợp lệ, mà mắt người đọc thì gần như không thấy chữ.

Và lần này thêm một bài nữa: **phải BẤM**, không chỉ nhìn. Hai lỗi ở prototype
không thể thấy bằng mắt — chúng chỉ lộ khi có người thật sự bấm vào và đọc lại
nhãn.

## Nếu chọn A — điểm cần chốt trước khi code

1. Tầng 1 có cần **bấm được** (mở nhanh bảng chế độ tô màu) hay chỉ để đọc?
2. Tầng 3 mở bằng **bottom sheet** hay **trượt ngang** trên cùng hàng nút?
3. Ở màn hẹp (<360 dp), tầng 2 gộp còn icon hay vẫn giữ nhãn?
4. Có giữ tuỳ chọn "chrome trên cùng" cũ cho người đã quen không, hay thay hẳn?
