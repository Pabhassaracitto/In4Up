# Design 2 — P0: Sara có căn cứ · Ôn ngay · Đích của tôi

> Owner chốt 2026-12-04: SARA-GUARD-001 + TPI-LEARN-003 + PATH-001-lite.
> Phạm vi: nhánh arena/c8456b70-in4up. Không lộ trình pháp năm bậc,
> không retrieval toàn kho, không scheduler/schema kiến thức mới.

## 0. TL;DR

- Sara P0 dùng **quote-first offline**: nguồn cấu trúc do reader cấp, nguyên văn,
  nhãn phạm vi và câu hỏi phản tỉnh cố định. Không giao model tự viết diễn giải
  giáo lý rồi dùng citation hợp lệ để hợp thức hóa. Thiếu nguồn → cùng tra.
- Reader → Ôn đoạn này ngay → ActiveRecallScreen → back về reader. Tái dùng
  LearnByHeartProvider/FSRS; không tự chấm, không tạo scheduler.
- Home: lựa chọn đích nhẹ, bỏ qua/đổi được, lưu local; một bước tiếp theo.

## A. Chẩn đoán / bằng chứng

- reader_screen._learnWholeSegment đã gọi TipitakaLearnByHeartService.savePassage,
  nhưng chỉ hiện snackbar. Service mặc định ưu tiên Pāli/VI, ID không phân biệt kho.
- LearnByHeartItem có sourceAnchor/contextSnapshot; ActiveRecallScreen có cloze,
  voice, FSRS. Không tạo mô hình bài tập thứ hai.
- MascotController dùng AiServiceFacade; history streaming dùng chung. Chặn sau
  khi stream xong là quá muộn: không được để nội dung chưa kiểm lên màn hình.
- Home có sẵn callbacks điều hướng 7 mode và ContinueLearningCard.

## B. Hợp đồng

### SARA-GUARD-001

1. Lượt «Cùng tra đoạn này» nhận anchor + snapshot từ DB, không nhận citation
   do model/user tự khai. Nguồn chỉ dùng trong lượt này, không kéo sang lượt sau.
2. Kết quả: nguyên văn đoạn đã chọn + nhãn trích nguồn (không là đáp án giáo lý)
   + một câu hỏi gợi mở. Source link mở được từ card Sara.
3. Không có nguồn: thông báo chưa đủ căn cứ; không gọi LLM cho lượt pháp được nhận diện.
4. Không parse/trình diễn action protocol trong văn bản nguồn. Quote không được
   đưa vào command router; không tự TTS/chiếm audio.
5. FAQ và lệnh app giữ nguyên. Nhận diện câu hỏi pháp tự do là best-effort đa ngữ,
   KHÔNG tuyên bố đây là semantic firewall toàn ngôn ngữ. Lối reader cấu trúc là
   boundary được bảo đảm; mở rộng paraphrase/retrieval cần ADR/review mới.

### TPI-LEARN-003

- Ôn toàn đoạn đúng ngôn ngữ hiển thị (Pāli khi chế độ Pāli; ngôn ngữ chính khi
  đọc bản dịch), lưu anchor/snapshot rồi push ActiveRecallScreen.
- Nội dung/locale không có → dùng fallback có thật, không tạo bài rỗng.
- Dedupe theo kho (loại size/mtime của fingerprint, giữ đường dẫn/hash import) + đoạn + ngôn ngữ; giữ lịch sử/FSRS. Bài legacy chỉ được nhận
  lại khi cùng kho và cùng phía/ngôn ngữ học; không thay đổi nội dung bài đã ôn.
- Nút nguồn ngay trong recall; back trả về route reader hiện hành.

### PATH-001-lite

- Ba đích: đọc hiểu / nghe theo / ghi nhớ. Chọn hoặc bỏ qua; đổi được sau này.
- Local prefs với mã ổn định, invalid/cũ an toàn. Không popup tự động.
- Một CTA điều hướng có thật; tái dùng số từ đến hạn từ VocabularyProvider, không
  phần trăm hiểu pháp/tu tập. Không điểm tổng hợp streak/due/coverage.

## C. File / tái dùng

- mascot_dharma_guard.dart + MascotController + mascot_chat_sheet: quote-first,
  structured source receipt riêng (như FAQ), dùng lại controller/voice wiring;
  không tạo engine hay chat history cạnh tranh.
- tipitaka_learn_by_heart_service.dart + reader_screen.dart + active_recall_screen.dart.
- home learning_goal model/store + LearningGoalCard, dùng callbacks Home hiện có.
- priority UI overrides: VI/EN/HI/ZH/ZH_TW/SI; English fallback locale khác.

## D. Pha thực hiện

F0 plan/ADR → F1 guard/source card → F2 ôn ngay + identity/language →
F3 đích local → F4 tests/i18n/design/analyze → F5 thiết bị (owner).

## E. Test / nghiệm thu

- Guard: thiếu nguồn, nguồn trống, quote khớp snapshot, trích nguồn không phải lệnh,
  không giữ nguồn qua lượt/phiên; câu hỏi pháp VI/EN và locale ưu tiên.
- Recall: kho trùng ID khác nhau; cùng bài không nhân đôi/reset FSRS; chọn EN khi
  có VI/Pāli; translation-only; source link; chống nhấn lặp khi đang lưu.
- Goal: chọn/đổi/bỏ qua/reload/giá trị prefs lạ; 3 đích đúng callback.
- I18n: locale ưu tiên đủ dịch, locale lạ fallback EN; chrome không dịch nguồn.
- Chạy các script guard local; Flutter SDK không có trong sandbox → dùng CI hiện có
  nếu có thể, ghi đúng kết quả, không tuyên bố thiết bị đã nghiệm thu.

## F. Không làm

Không năm bậc tu tập, không mục tiêu giác ngộ bằng điểm số, không modal nhắc hằng
ngày, không mode thứ tám, không sửa audio FFI, không đổi schema SRS hay gộp kỹ năng.

## G. Bàn giao triển khai — 2026-12-04

| Thẻ | Kết quả code | Còn nghiệm thu |
|---|---|---|
| SARA-GUARD-001 | Reader cấp evidence cấu trúc; thẻ có nguyên văn + tên/đoạn nguồn + reopen; thiếu nguồn trả thông báo an toàn. Voice chỉ đọc thông báo cố định theo locale sau yêu cầu voice, không tự đọc nguồn. | QA thiết bị; review nội dung/UX. Bộ nhận diện câu hỏi tự do không phải semantic firewall. |
| TPI-LEARN-003 | Ôn **toàn đoạn**, chọn ngôn ngữ thật có sẵn, vào Active Recall; giữ FSRS và source link. Dedupe không bị size/mtime khi DB lưu ghi chú. Dừng audio recall trước khi reopen. | QA reader → recall → back, DB thay thế, đa cửa sổ; chọn câu con là phần mở rộng chưa làm. |
| PATH-001-lite | Home chọn/đổi/bỏ qua đích, local persistence, 3 callback mode hiện có; số từ đến hạn lấy thật từ VocabularyProvider, không điểm hiểu pháp. | QA EN + locale ưu tiên, màn nhỏ, reload/offline. |

### Bằng chứng kiểm tra

- Commit `ec69a6a`: [CI 47429467195](https://github.com/Pabhassaracitto/In4Up/actions/runs/47429467195)
  đã qua Analyze full app, web-build-validation, Linux Home/navigation và bước
  MASCOT (bao gồm `test/mascot/design2_p0_test.dart`). Các lane review/audio,
  vocabulary, knowledge, ML Kit cũng đã xanh khi ghi nhận; wide oracle vẫn chạy.
- Local: `check_commit_ready.py`, `design_lint.py` (ratchet), palette/preview
  checks, `git diff --check`, syntax scan Dart đều qua.
- Legacy generator `generate_legacy_ui_fallbacks.py` vẫn bị baseline chặn bởi
  **1064 stale overrides**. Đã đối chiếu bản base `81404e8` trong thư mục tạm:
  cùng 1064 lỗi; không nới guard hay xóa hàng loạt catalog. Các literal P0 mới
  có catalog riêng và English overrides; hai nhãn reader cũ không còn dùng đã
  được bỏ khỏi override đầu vào. Chưa tái sinh toàn bộ catalog legacy.
- Bản polish citation/audio/locale sau `ec69a6a` cần CI trên SHA mới; không gán
  kết quả SHA cũ cho SHA mới. Chưa nghiệm thu thiết bị, chưa merge/release.

Tài liệu này giữ checklist bàn giao cục bộ; không sửa bảng KANBAN/PLAN mà hub
đang giữ độc quyền trên các nhánh con theo AGENTS.md.


### Tích hợp tuyến tính vào 251e (owner yêu cầu)

- Bản trước rebase `85da154`: wide oracle **47431184869**, Design guard
  **47431184929**, Docs stats **47431184981**, web build **47431184921** đều success.
- Rebase lên `aada281` của `arena/01a0251e-in4up`; giữ nguyên Sara source-study,
  curated feed, web auth handoff, Tipiṭaka F8 và VieNeu của nhánh đích.
- ADR Design 2 đổi **0081 → 0084** vì 251e đã sở hữu ADR-0081 Sara source-study.
- Hợp nhất catalog dịch hai phía, đo lại README, xóa duplicate reset do auto-merge;
  khi guard từ chối lượt pháp, bỏ pending citation của lượt đó, không gắn vào
  lượt chat kế tiếp. Gom ba commit triển khai và điều chỉnh tích hợp thành một.
- Cần CI trên commit tích hợp mới trước khi dùng `gh pr merge --rebase`; không
  dùng merge commit hay force-push vào 251e. QA thiết bị vẫn là cổng riêng.


### Refresh ngay trước landing

Trong lúc chờ CI, 251e tiến lên `04c95a9` (Listen/Understand/Home UX). Rebase
lại một commit lên nền này; giữ toàn bộ bản sửa upstream và đo lại README.
CI integrated head `67d13cb` trước refresh đã xanh wide oracle 47437034162
**6/6**, Design/Docs/Read; native VieNeu riêng chạy lại do Gradle network baseline.
Không gán kết quả head trước cho head mới; PR #297 theo dõi kiểm tra cuối.
