# THƯ-42 · So sánh backend hiển thị `.docx` trước khi chọn phương án

**Trạng thái (02/01/2027, theo chỉ đạo HUB):** *tạm dừng quyết định nhập bộ đọc DOCX riêng*.
Bộ đọc bố cục bằng Flutter (PoC hướng (D)) **giữ nguyên mã + test** nhưng **TẮT mặc định**
(`--dart-define=DOCX_LAYOUT_POC=true` mới bật), dùng làm phương án dự phòng và để **so sánh**.
Phần **xuất `.docx` nội dung học** giữ nguyên (nghiệp vụ riêng của In4Up, không phụ thuộc cờ).
Chỉ chọn backend sau khi **đo trên cùng bộ tài liệu mẫu**.

> Chưa có số của "Artefact": repo **chưa có** gói/plugin nào tên này trong `pubspec.yaml`
> và báo cáo khảo sát §3 cũng chưa khảo sát nó. Cần HUB cho biết **tên gói + phiên bản + cách
> cài (dependency / app ngoài / SDK)** trước khi đo cột đó. Không điền số ước lượng vào cột chưa đo.

## 1. Trước → sau (đối chiếu bắt buộc khi hạ mặc định)

| Hạng mục | Trước THƯ-42 (base `f6b588f7`) | `d50936df` (bản trước commit này) | **Sau commit này** |
|---|---|---|---|
| Mở `.docx` ở tab Đọc | rơi nhánh **văn bản** (`docx` nằm trong danh sách đuôi văn bản) | mở **màn đọc bố cục** + nạp chữ vào `TextProvider` | cờ **TẮT** (mặc định) ⇒ **như trước THƯ-42**: nạp văn bản, không có trình đọc thứ hai. Cờ **BẬT** ⇒ như `d50936df` |
| Màn đọc "gần nguyên bản" | không có | mặc định mở khi nhập `.docx` | chỉ mở khi cờ bật; mã + test **giữ nguyên** |
| Tra từ / đọc to / chọn câu | chạy trên chữ `TextSourceLoader` | chạy trên cùng chữ đó (`plainText` dựng từ XML đã đọc) | **không đổi** (đường văn bản nguyên vẹn) |
| Xuất `.docx` nội dung học | không có | có, qua cổng ADR-0029 | **giữ nguyên**, không phụ thuộc cờ |
| Dữ liệu vào sổ "gần đây" | tệp văn bản | tệp `.docx` (bản sao app) | **không đổi** khi cờ tắt |
| Ghi đĩa / quyền | — | chỉ ghi bản sao app (`persistImportedFile`) | không đổi |
| Phụ thuộc mới | — | +0 (`archive` đã có) | +0 |
| Dung lượng APK | — | mã PoC nằm trong APK | **vẫn nằm** (≈79 KB nguồn; APK delta **chưa đo**) |
| Cờ build | — | không có | `DOCX_LAYOUT_POC` (dart-define, mặc định `false`), đọc **một chỗ**: `DocxLayoutSettings` |

Điểm quyết định duy nhất: `DocxOpenSeam.shouldOpenLayoutReader()` (hàm thuần, có test khoá
cả hai trạng thái cờ). Không có `if` rải rác trong UI.

## 2. Ma trận 7 tiêu chí HUB yêu cầu (cùng bộ mẫu)

| Tiêu chí | (A) Backend ngoài "Artefact" | (D) PoC Flutter (hiện có) | Văn bản thuần (đường cũ) |
|---|---|---|---|
| Độ giống Word | **chờ đo** | Trung bình–tốt trong phạm vi kiểm: đoạn/run (đậm, nghiêng, gạch, màu, cỡ), tiêu đề, list, bảng, ảnh, header/footer phần đầu; **không** trang cố định, **không** cột, không font nhúng | Không bố cục (chỉ chữ + xuống dòng) |
| Tra từ / TTS | **chờ đo** (nếu là app ngoài ⇒ mất tra từ trong app: phải quay lại In4Up) | Có — `plainText` cùng pipeline `TextSourceLoader` | Có (bản gốc) |
| Dung lượng | **chờ đo** (gói/plugin) | +0 dependency; mã PoC ≈79 KB nguồn; APK delta **chưa đo** | +0 |
| RAM | **chờ đo** | Trần cấu trúc: tệp ≤ 80 MiB · 1 phần ≤ 64 MiB · tổng ≤ 128 MiB · ảnh ≤ 32 MiB & ≤ 16 MP/ảnh, ≤ 64 MP/tài liệu; **RSS máy thật chưa đo** | Thấp nhất (chỉ chữ) |
| Tốc độ | **chờ đo** | Có ngân sách trong CI: mỗi mẫu parse **< 5 s**; số thật in ra dòng `DOCX_METRIC …` ở log job `analyze-and-locale-test` | Nhanh nhất |
| Lỗi / fail-closed | **chờ đo** | Từ chối tệp hỏng/mật khẩu/`.doc` cũ/quá trần/khai man kích thước; cảnh báo phần bị bỏ | Báo "không đọc được" |
| Không có mạng | **chờ đo** (phải chứng minh offline) | 100% offline, không có mã mạng trong đường đọc | 100% offline |

## 3. Bộ mẫu chung (không đổi giữa các backend)

Sinh bằng code, không commit nhị phân — `test/docx_reader/docx_fixture.dart`:

1. `vietnameseRichDocx()` — tiếng Việt, nhiều định dạng inline, tiêu đề, list, căn, entity.
2. `tableImageHeaderDocx()` — bảng 2×2 + ảnh nhúng + header/footer.
3. `complexDocx(paragraphs: 400)` — tài liệu lớn để đo tốc độ/RAM.

Lệnh đo phía PoC (chạy thật trong CI):

```bash
flutter test test/docx_reader/docx_zip_safety_test.dart -r expanded | grep DOCX_METRIC
```

Dòng in ra: `sample, file_bytes, parse_ms, blocks, chars, images, image_bytes, warnings` —
đủ để điền cột (D) mà không phải đoán.

Đo trên máy thật (khi có gói Artefact): dùng **đúng 3 mẫu trên**, đo
`adb shell dumpsys meminfo <pid>` trước/sau khi mở, thời gian tới màn hình đầu (log `Stopwatch`
trong đường mở), chế độ máy bay bật, và ghi lỗi/logcat. Cùng một tệp, cùng một thiết bị.

## 4. Cách chọn (gác cứng trước, so sánh sau)

**Gác cứng (một tiêu chí trượt là loại, không cần so điểm):**
1. Chạy **offline hoàn toàn** trên Android.
2. **Không mất nội dung**: mở được mà không đổi/ghi tệp nguồn.
3. **Tra từ/đọc to vẫn dùng được** — hoặc trực tiếp, hoặc In4Up vẫn nạp được chữ từ chính tệp đó.
4. Không thêm phụ thuộc thương mại/dịch vụ khi chưa được duyệt (luật của thư 42).

**So sánh sau gác cứng:** độ giống Word (điểm mù/mất định dạng) → tốc độ/RAM trên thiết bị yếu →
dung lượng APK → công sức duy trì. Chỉ chọn backend ngoài khi nó **thắng ở độ giống Word** và
không vi phạm gác cứng; nếu không, giữ PoC (bật cờ) hoặc chỉ dùng văn bản thuần.

## 5. Cần HUB / Owner quyết

1. **"Artefact" là gì**: tên gói pub, plugin native, hay app ngoài? Phiên bản, license, cách cài
   (`pubspec.yaml` là file nam châm — thêm dependency phải do cổng/owner).
2. Có cho phép **thêm dependency** (hoặc gọi app ngoài bằng intent) hay không.
3. Nếu là app ngoài: chấp nhận việc **rời In4Up** để xem bố cục (mất tra từ trong lúc xem) hay không.
4. Ai chạy **QA máy thật** cho phép đo (sandbox không có thiết bị): HUB gom vào **một beta tổng hợp**
   như bình luận beta.
