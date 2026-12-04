# ADR-0047 — Shadowing: hai vỏ UI, một động cơ chẩn đoán phát âm dùng chung

**Bối cảnh.** Shadowing có hai bề mặt: tab Nói (`ShadowingWidget`, luyện theo
câu/bài, có lịch sử) và tab Hiểu (`PronunciationResultView`, luyện ngay trong
đoạn A-B đang nghe). Cả hai chung `ShadowingProvider` + `ShadowingTextScorer`
(mức từ) nhưng phần HIỂN THỊ kết quả mỗi nơi một kiểu; điểm âm vị cũ chỉ là bản
sao điểm từ nên không chỉ ra âm nào sai. Câu hỏi: gộp thành một màn hay giữ
riêng.

**Quyết định — chuyên biệt có kế thừa.** Không gộp màn: hai tab phục vụ hai
ngữ cảnh khác nhau (luyện chủ động vs. nhại lại ngay trong lúc nghe hiểu). Thay
vào đó tách một tầng dùng chung, thuần Dart, có test bảng ca:

- `PronunciationDiff` — Levenshtein có trọng số ở mức KÝ TỰ (mọi ngôn ngữ; khác
  dấu thanh = "gần đúng") và mức ÂM VỊ (tiếng Anh, CMU/G2P; nhóm cặp gần nhau
  /iː/–/ɪ/, /æ/–/ɛ/…).
- `PronunciationService.phonemeScoresFor` — điểm từng âm vị thật (khớp 1.0, gần
  0.6, thay 0.25, bỏ sót 0); từ STT nghe đúng ⇒ mọi âm vị đúng.
- `PronunciationTips` — mẹo khẩu hình theo âm vị lệch, nhắm lỗi điển hình của
  người Việt (th, phụ âm cuối, /r/, bật hơi p/t/k, nguyên âm dài/ngắn).
- `WordSpeakCheck` — chấm MỘT từ (pop tra từ, nút "luyện lại từ này").
- Widget dùng chung: `WordFeedbackView` (câu tô màu từng từ → chạm xem chi
  tiết → "Âm cần luyện" ≤ 3), `ShadowingPromptCard`, `WordSpeakCheckButton`.

Mỗi vỏ UI chỉ chọn cách bố trí; cùng một "ngôn ngữ màu": xanh đúng · vàng gần
đúng · đỏ sai · xám gạch bỏ sót.

**Giới hạn thành thật.** Chẩn đoán âm vị được SUY RA từ bản chép lời STT, không
đo âm học từng âm vị: nếu STT tự sửa về đúng từ thì không bắt được lỗi; điểm
"độ khớp sóng âm" chỉ là tham khảo. Không đổi mô hình nhận dạng (L9 "Không
làm"). Muốn chấm âm vị thật (GOP/forced alignment) cần ADR riêng.

**Hệ quả.** Thêm bề mặt mới (ví dụ flashcard nói) chỉ cần gọi động cơ chung.
Chuỗi chrome mới đi qua `tool/priority_native_pack.json` (8 locale). Ghi âm
một từ tạo `AudioRecorder` lười (khi bấm) để pop tra từ không phụ thuộc plugin
lúc dựng.
