# DICT-002-EUDIC-PARITY — đối chiếu màu và thứ tự khối

Trạng thái: **draft, chưa nghiệm thu**. Không có payload hai ảnh trong workspace; cột Eudic dùng mô tả của owner, không phải lấy mẫu pixel. Không suy ra phải làm nền đen. Không thay model, schema, dữ liệu hay parser từ điển.

## Bảng đối chiếu baseline (trước thay đổi)

Các mã I4U lấy từ code baseline. Mô tả Eudic không đủ để xác định hex.

| Eudic (ảnh) | I4U hiện tại | Chênh lệch |
|---|---|---|
| Headword hổ phách | Sheet kết quả/chi tiết `#FFFFFF`, 30sp | Trắng thay vì hổ phách |
| IPA trong hộp xám/nâu | `grey[400]` = `#BDBDBD`, không hộp | Chưa tách khối |
| Số nghĩa cam | accent `#64B5F6` alpha 0.9 | Lam thay vì cam |
| Chữ nghĩa trắng | `#FFFFFF` tối; black87 trên sáng | Cần token theo bề mặt |
| Ví dụ xám nghiêng | `#BDBDBD`, nghiêng | Có nghiêng; chưa dùng token |
| Loa xanh lá trước ví dụ | Không có | Thiếu affordance nghe câu |
| Blockquote viền trái lam | `#64B5F6` alpha 0.35, 2px | Viền mờ theo accent |
| Nhãn loại từ nền nâu chữ trắng | Chip chữ `#CE93D8`, nền grammar alpha 0.16 | Tím, khác mô tả nâu |
| Breadcrumb bộ → H → happy, dải đỏ | Không có breadcrumb; AppBar `#101820` | Thiếu đường dẫn |
| Nền theo theme | HTML tối `#10151C`, chữ `#E8EEF5`; sáng `#FFFFFF/#111111` | Tối có màu ngoài hệ tầng app |
| Link | HTML `#90CAF9` | Chưa đo trên trắng |
| Chấm mức độ; S1/W1 viền xám | Không có khối tương ứng trong cleaned view | Chưa triển khai; không suy diễn dữ liệu |
| WORD ORIGIN / EXAMPLES / THESAURUS / COLLOCATIONS / PHRASES / WORD FAMILY | Không có hàng nút tương ứng | Chưa triển khai; không dựng nút giả |
| OPP sad: nhãn cam | Không có vai render riêng | Chưa xử lý |
| Bản dịch trắng thụt lề, marker ▸ cam | Cleaned view không phân vai bản dịch; original giữ markup/CSS nguồn | Chưa xác minh với bộ LACVIET thực |

## Sau thay đổi

- Hai sheet dùng `DictHeadword`: `gold #F4C95D`; IPA `textSecondary #CBD5E1` trên hộp `glassOceanMid #163148`.
- Cleaned view: số nghĩa `warning #E0843E`; nghĩa `textPrimary #F8F4EA`; ví dụ nghiêng `textMuted #94A3B8`; viền trái 2px `TabPalette.read #419DE2`.
- Có callback nghe câu: loa `accentRemember #4BA964`, vùng chạm cả câu cao tối thiểu 44. Không có callback thì không vẽ loa giả. Hai sheet nối callback đến TTS có sẵn; không thay engine.
- POS dùng `categoryVideo #CD8D6D`, nền alpha 0.16, viền alpha 0.45: **không phải** nền nâu đặc/chữ trắng của mô tả Eudic.
- Breadcrumb dùng biểu tượng sách → tên bộ → chữ cái đầu → từ, trên nền `#163148`, **không phải dải đỏ**. Chưa biết dải đỏ Eudic mang ý nghĩa gì.
- HTML base tối dùng `surfaceModal #12283C / textPrimary #F8F4EA`, link tab Đọc; nền sáng giữ trắng. CSS/markup nguồn vẫn qua sanitizer hiện có; không tuyên bố mọi khối original đã mang màu cleaned view.
- Các caller còn truyền accent cũ và header `DictSourceEntries #90CAF9` chưa được đồng bộ trong patch này. Các mục chưa xử lý ở bảng trên là phần việc còn lại.

## Bằng chứng số: WCAG sRGB

Đo độc lập từ RGB bằng công thức WCAG `(Lmax + .05)/(Lmin + .05)`. Không phải ảnh chụp runtime.

| Vai tối | Màu | Modal #12283C | Modal nhẹ #1E354A |
|---|---|---:|---:|
| Headword | #F4C95D | 9.58 | 8.03 |
| Số nghĩa | #E0843E | 5.41 | 4.53 |
| Nghĩa | #F8F4EA | 13.71 | 11.49 |
| Ví dụ/meta | #94A3B8 | 5.87 | 4.92 |
| POS | #CD8D6D | 5.47 | 4.59 |
| Viền/link | #419DE2 | 5.12 | 4.30 |
| Loa | #4BA964 | 5.13 | 4.30 |

Link original nằm trên modal chuẩn (5.12). Trên modal nhẹ, viền/loa chỉ dùng làm đồ họa (ngưỡng 3:1), không dùng làm chữ. IPA trên hộp #163148 đạt 9.03:1 (tính từ RGB; cần test SDK đối chiếu).

Nền trắng không thể dùng nguyên token tối: gold 1.57; warning 2.79; read 2.94; remember 2.93. `readableOnLightSurface` hạ HSL L từng bước .06, giữ hue/saturation đến ≥4.5. Đây là **màu dẫn xuất mới**, không thêm token/hex nhấn cố định. Kết quả tính độc lập: gold → #906A0A (4.94), warning → #A7581B (5.18), POS → #A65D39 (4.95), read → #1A6EAD (5.42), remember → #387F4B (4.88). Flutter test phải xác nhận rounding thực tế. Chữ black54 được alpha-composite trên trắng (~#757575, 4.6:1), không đo RGB đen trần. Meta sáng đổi black45 → black54 để tránh dưới AA.

## Kiểm chứng

- `python3 tool/dart_glass_lint.py`: 0 lỗi.
- `python3 tool/design_lint.py`: không tái phát, dọn 138/766 so baseline; không có nghĩa toàn repo không còn cảnh báo.
- `git diff --check`: đạt tại lúc soạn.
- Thêm `test/dictionary/dict_eudic_parity_test.dart`: widget tests màu số nghĩa, chữ nghĩa, ví dụ, viền 2px, loa/callback, hộp IPA, breadcrumb; kiểm tra palette cả sáng/tối và CSS token.
- Test chỉ mount widget trình bày, không DB/WebView/TTS plugin. Workflow có step riêng, timeout 3 phút, không nối vào nhóm dictionary-plugin cũ.
- **Chưa chạy Flutter analyze/test local** vì không có Flutter/Dart SDK. Chưa có ảnh runtime trước/sau, chưa nghiệm thu thiết bị. Code trước/sau và phép đo không thay thế các bước đó.
- Generator legacy fallback đang có lỗi sàn reviewed-overrides (1072 > 1068); không nâng sàn để che lỗi.

Không tuyên bố “khớp Eudic”. Cần CI xanh và ảnh chạy cùng entry LACVIET trên hai nền trước khi chuyển khỏi draft.
