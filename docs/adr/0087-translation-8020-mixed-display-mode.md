# ADR-0087 — Trộn 80/20: chế độ hiển thị xen từ khóa ngôn ngữ mới vào nền quen

- Trạng thái: Accepted — 2026-12-05
- Card: I4U-20-80-001 · Liên quan: ADR-0031 (đổi vai), ADR-0028 (giữ nguồn)

## Bối cảnh

Owner đề xuất (I4U - 20/80): app đã có sẵn **bản gốc** và **bản dịch** cho
mỗi dòng. Từ đó có thể dựng dòng "trộn" theo phương pháp 80/20
(Contextual Code-Switching / Macaronic Blending): 80% là ngôn ngữ quen
(nền), 20% là từ khóa của ngôn ngữ mới được chèn vào đúng ngữ cảnh. Ý nghĩa,
âm thanh và chữ viết của từ mới xuất hiện **cùng nhau nhiều lần**, cái quen
thuộc "lây" cho cái xa lạ (giống người thân dẫn bạn lạ tới chơi, lâu ngày
thành quen). Đưa từ mới đi một mình (danh sách từ vựng trơ trọi) sẽ không
để lại ấn tượng.

Hai kiểu nền:
1. **nền 80 Việt, chính 20 Anh** — nền là văn bản gốc, chèn từ bản dịch;
2. **nền 80 Anh, chính 20 Việt** — nền là bản dịch, chèn từ văn bản gốc.

## Quyết định

1. **Đặt chế độ ở Tab Đọc (reader), KHÔNG ở tab phụ Viết.** Chế độ hoạt
   động trên cặp gốc ⇄ dịch của vùng đọc — nơi đã có toolbar dịch, IPA,
   tô màu, TTS. Tab Viết (Write Studio) là nơi **sản xuất** (dictation/cloze/
   paraphrase), không có ngữ cảnh đọc cặp ngôn ngữ, không phù hợp.
2. **Thêm giá trị `mixed8020` vào `TranslationDisplayMode`** — cùng một
   cơ chế hiển thị với hidden/stackedBelow/sideBySide, được chọn từ chip
   «Trộn» trong `_LayoutSelector` (toolbar dịch) và ChoiceChip «Trộn» trong
   bảng Hiển thị (ReadTopBar). Chiều nền là trạng thái riêng
   (`mixed8020Inverse`), persist qua SharedPreferences
   (`read_mixed_8020_inverse`), có nút đảo chiều riêng (chỉ hiện khi đang ở
   chế độ Trộn).
3. **Logic dựng dòng trộn là file thuần Dart**
   (`lib/features/translation/mixed_language_8020.dart`), không phụ thuộc
   Flutter ⇒ unit-test nhanh và dùng lại được ở các panel khác.
4. **Tỷ lệ chèn**: số từ chèn = nền × ratio/(1−ratio), ratio mặc định 0.2
   ⇒ 20% tổng số từ là từ mới. Lọc trợ từ (EN+VI), bỏ từ đã có trong nền;
   các từ chèn đều nhau trên nền, chèn sau dấu câu, không đè lên nhau.
   Không chèn bậy khi nền/ngôn ngữ mới rỗng hay không còn từ khóa đáng chèn
   (trả nguyên nền).
5. **Giao diện**: dòng trộn là nội dung chính, từ khóa tô màu nổi bật;
   **chạm dòng** để hiện nguyên bản + bản dịch bên dưới (kiểu bật/tắt như
   làm mờ), cho phép lặp lại exposure «ý nghĩa + âm thanh + chữ viết cùng
   ngữ cảnh nhiều lần». Làm mờ bản dịch ⇒ từ chèn cũng mờ theo (chế độ
   ôn: chỉ nền, chạm hiện lại).
6. **i18n**: chuỗi mới qua ARB (`translationMixed`, `translationMixedTooltip`,
   `mixed8020*`) đủ `en` fallback + `hi/zh/zh_TW/si` cùng PR (rule vàng #5),
   không hard-code chrome tiếng Việt.

## Thiết kế

- `TranslationDisplayMode.mixed8020` + `TranslationMixin.mixed8020Inverse`
  (getter/setter/restore, persist như `read_blur_translations`).
- `buildMixed8020(background, insert, {ratio, maxKeywords})` ⇒
  `MixedLanguage8020Result(text, keywords: List<MixedKeywordSpan>)`.
- `TranslationLineDisplay` nhận branch `mixed8020` →
  `_MixedTranslationText` (StatefulWidget: tap reveal).
- Toolbar: chip «Trộn» + `Mixed8020DirectionButton`; ReadTopBar: ChoiceChip
  «Trộn» + SwitchListTile «Nền là bản dịch» (chỉ hiện khi đang Trộn).

## Không làm (giai đoạn này)

- Tự động sinh/gợi ý từ khóa bằng AI (chỉ dùng từ có sẵn trong bản dịch).
- Lưu dạng trộn vào dữ liệu học tập (Memory Garden/SRS) — đây là chế độ
  hiển thị đọc, không phải bài học mới.
- Thực hành nói/viết — dùng làm bước "mồi" nhận diện/đoán nghĩa, sau đó
  chuyển sang đọc/nghe câu gốc và ôn giãn cách (theo gợi ý phương pháp).

## Lịch sử

- 2026-12-05 | proposed→accepted | agent `arena/b6e60f65-in4up` | owner đề
  xuất I4U - 20/80, thống nhất đặt ở Tab Đọc; implement + ADR + Kanban.
