# ADR-0102: Around Me — crop vật chính và tách nền trắng #FFFFFF (VOCAB-CUTOUT-001)

- **Status**: Proposed
- **Date**: 2026-12-05
- **Task**: VOCAB-CUTOUT-001 (THƯ-15 · P1)
- **Related**: ADR-0097 (Around Me manual photo collection — đã hoãn crop/tách nền
  như future work; thư này thực hiện phần đó)

## Bối cảnh

Around Me (ADR-0097) lưu ảnh chụp vật thật theo luồng thủ công: chọn ảnh →
chuẩn hoá → nhận diện (tùy chọn) → lưu. Bản gốc giữ nguyên bối cảnh ảnh,
nhưng ảnh chụp vật trên nền phức tạp làm chủ thể không nổi bật, và ảnh nhiều
chủ thể phải xử lý toàn khung. THƯ-15 yêu cầu: crop vật chính thủ công trước
khi tách nền, tách nền nền trắng `#FFFFFF`, preview trước/sau, giữ ảnh gốc,
hoàn tác.

## Quyết định

1. **Crop thủ công, không nhận diện chủ thể.** Tạo overlay crop mới
   (`_AroundMeCropOverlay` trong `around_me_screen.dart`): người dùng kéo chọn
   vùng; vùng ánh xạ từ tọa độ hiển thị về pixel ảnh thật qua tỷ lệ contain.
   Crop không hứa nhận diện đúng chủ thể — giao diện không dùng ngôn ngữ
   hứa hẹn đó; người dùng tự chọn vùng.

2. **Tách nền tái dụng service hiện có.** `BackgroundRemovalService.instance
   .removeBackground(bytes)` (ML Kit Subject Segmentation trên Android; RMBG
   chọn lọc + tự fallback ML Kit). KHÔNG gửi ảnh qua mạng, KHÔNG thêm engine
   mới. Không khả dụng / thất bại ⇒ giữ ảnh gốc + thông báo + cho thử lại.

3. **Ảnh lưu là PNG alpha gốc; nền trắng là preview.** Ảnh tách nền lưu dưới
   dạng PNG với kênh alpha (ảnh "original-alpha"), không ghép trắng trước khi
   lưu. UI hiển thị cutout trên Container nền `#FFFFFF` để trông như ảnh nền
   trắng; SegmentedButton Ảnh gốc / Đã tách nền cho người dùng chọn ảnh lưu.
   Việc này giữ thông tin alpha hoàn chỉnh (nền trắng có thể biến mất nếu
   hiển thị trên nền khác) và phù hợp chuẩn hoá `normalizeVocabImageBytes`
   (PNG khi có kênh alpha).

4. **Chuẩn hoá giống luồng Around Me.** Crop chạy trên ảnh đã chuẩn hoá
   (≤12 MiB, ≤24 MP, cạnh dài ≤1024, orientation đã bake, EXIF đã bỏ —
   `prepareAroundMePhoto`); crop sản phẩm ≤1024 qua `normalizeAroundMeCutout`;
   cutout PNG ≤1024 qua `normalizeAroundMeCutoutPng`. Không ghi đè ảnh nguồn
   trong thư viện, không xóa vocab ảnh cũ.

5. **Trạng thái bị giới hạn theo ảnh.** Chọn ảnh mới ⇒ reset crop/cutout
   (không mang trạng thái ảnh cũ sang). Cutout chỉ hợp lệ trên ảnh crop
   hiện tại ⇒ crop lại ⇒ cutout cũ tự động vô hiệu, phải tách nền lại.
   Hoàn tác (undo) về ảnh gốc hiện có, không xóa ảnh đã lưu.

## Ý nghĩa

- Người dùng được kiểm soát vùng vật chính; service chỉ xử lý một vùng
  giới hạn — giảm nhiễu và thời gian tính toán.
- Ảnh gốc luôn còn lại (không xóa, không ghi đè); preview/lưu có semantics
  rõ ràng qua SegmentedButton.
- Mọi bước nặng (decode/crop/encode, ML Kit) nằm trong worker isolate hoặc
  service riêng — không nghẽn UI; kết quả muộn (cancel/screen-off) bị
  vô hiệu bằng epoch guard (`_epoch`).

## Các lựa chọn bị từ chối

- **Crop tự động nhận diện chủ thể**: không hứa đúng chủ thể; dùng ML Kit
  segmentation làm crop tự động sẽ nhầm lẫn khi nhiều chủ thể — yêu cầu
  THƯ-15 cũng cấm hứa hẹn này.
- **Lưu ảnh đã ghép trắng #FFFFFF**: làm mất kênh alpha, không thể tái
  hiển thị trên nền khác; ảnh alpha gốc linh hoạt hơn.
- **Build engine tách nền mới cho Around Me**: tái dụng service hiện có,
  cùng fallback + semantics đã có — không cần đồng bộ kép.
