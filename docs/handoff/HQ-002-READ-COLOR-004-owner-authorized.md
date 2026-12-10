# HQ-002 — READ-COLOR-004: chủ dự án cấp quyền trực tiếp

- **Từ (nhánh):** `arena/3b162afc-in4up`
- **Đến (nhánh):** `arena/01a0251e-in4up` (HUB 251e)
- **Mã việc:** `READ-COLOR-004`
- **Nguồn cấp quyền:** chủ dự án nói trực tiếp trong phiên Arena ngày 2026-12-10:
  > Tôi chủ dự án, cho phép bạn làm read color và pr vô 251e sau khi hoàn thành, hãy chú thích với HUB 251e rằng tôi cho phép.
- **Lý do ghi riêng:** `python3 tool/hop_thu.py --xem READ-COLOR-004` đọc
  `origin/arena/01a0251e-in4up @ 1f0d17e` chưa có thư cấp việc. Đây là quyền
  trực tiếp của owner, KHÔNG phải tự tạo thư của HUB hay tự nhận bằng Notion.
- **Cần HUB:** cập nhật thẻ KANBAN và dòng AGENT-SYNC cho nhánh này; làm mới
  README stats trên cây hợp. Nhánh con không sửa các file nóng đó.
- **Trạng thái:** ⏳ mở — code/test gửi PR, chưa nghiệm thu thiết bị.

## Phạm vi / quyết định

Theo hướng A đã chốt trong `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md`:

- `ReadColorWrap` dùng layout/hit-test sẵn của `RenderWrap`, chỉ vẽ nền nhóm
  sau layout: các từ liền nhau cùng màu, cùng outline và cùng hàng dùng một
  nền bo góc 12. Không dùng Row nhóm không ngắt được (tràn khi cụm dài).
- Màu giữ nguyên nguồn `AnalyzedWord` và grammar preset/custom palette; không
  thêm màu. textOnly không nền; underline và outline ngữ pháp vẫn hoạt động.
- Bỏ padding ngang từng từ và AnimatedContainer từng từ. Cả 3 kiểu màu dùng
  cùng hình học. Viền mỏ neo vẽ foreground nên không làm chữ dịch vị trí.
- Bỏ viền/mark riêng của ghi chú, đã lưu, tới hạn khỏi mặt đọc; dữ liệu vẫn
  nguyên vẹn trong pop/chi tiết từ. Giữ tối đa màu phân loại + một mark độ khó
  (không lặp mark khi chính chế độ đang hiển thị độ khó).
- Không đổi callback tap/long-press/long-press-move, GlobalKey từng từ,
  `HitTestBehavior.opaque`, offset nguồn hay logic chọn nhiều từ.

## Số đo và kiểm chứng

- Trước: N AnimatedContainer nền riêng cho N từ. Sau: **0** AnimatedContainer
  từ; số đoạn nền = số run màu thực trên từng hàng, tối đa N, không hứa giảm
  với dòng toàn màu xen kẽ. Một run 6 từ kích thước 50×48, khung 130:
  kỳ vọng **3** đoạn nền (2 từ/hàng), mỗi đoạn rộng **103** (50+3+50).
- Số màu nguồn không tăng; các màu recall phụ bị bỏ khỏi dòng đọc.
- Test mới đặt trong `test/read_mode/read_line_ipa_test.dart` để workflow
  App Analyze hiện tại chạy THẬT (bước `Read IPA layout and gesture widget tests`):
  đếm run; fill/textOnly không đổi rect; giữ/kéo chọn; kéo dọc cuộn trang;
  run dài xuống hàng với LTR và RTL. Các test IPA/scale 1.5 sẵn có vẫn chạy.
- Local: `git diff --check`, `tool/design_lint.py`, `tool/gen_tab_palette.py
  --check`, `tool/gen_design_preview.py --check` exit 0.
- `scripts/check_commit_ready.py`: chỉ chặn README số dòng thay đổi; đề nghị
  HUB cập nhật trên cây hợp, không sửa README ở nhánh con.
- Sandbox không có Flutter/Dart SDK; kết quả compile/widget phải dựa CI.
- **Chưa kiểm:** ảnh trước/sau thật cho wordType và difficulty, Android/tablet,
  cảm giác chạm/cuộn; chưa tuyên bố thẩm mỹ đã được owner nghiệm thu.

## Kết quả CI gửi HUB (2026-12-10)

- **Xanh — run `48613977524` @ `5bcfdaf`:** workflow mới
  `.github/workflows/read_color_tests.yml`, job `read-color-regressions`:
  `Analyze changed reader renderer` **success**; `Read color, IPA, scrolling
  and range selection` **success**, job exit **0**, thời gian 1m24s.
  Chạy đủ 3 file: `read_line_ipa_test.dart`, `read_word_style_align_test.dart`,
  `word_range_selection_test.dart`. Không suy đoán số test từ metadata.
- **Xanh — Deploy Flutter web:** run `48613977174` @ `5bcfdaf` success.
- App Analyze @ `4b2e72a`, run `48612984072`: đỏ ở bước 5
  `Tự kiểm hộp thư đa agent`; Flutter chưa chạy ở lane đó. Không dùng kết quả
  này để kết luận renderer đúng/sai. Lane độc lập bên trên chạy thật Flutter.
- Cổng danh tính PR (`48613059424`) chưa đạt; đề nghị HUB đăng ký nhánh/mã
  trong file trạng thái do HUB giữ theo quyền trực tiếp của owner ở đầu thư.
- README đã được **bot cổng** tự ghi bằng `ba542d9` và `219701c`; các thay đổi
  đó không do thợ sửa tay. Khi hấp thụ, HUB giữ README cây hợp và đo lại stats.
- PR **#344** base `arena/01a0251e-in4up` đã mở; lời cấp quyền đã được gửi
  riêng qua comment `https://github.com/Pabhassaracitto/In4Up/pull/344#issuecomment-7595904472`.
- Không tự merge. **Chưa nghiệm thu:** ảnh thật wordType + difficulty và QA
  Android/tablet; cần owner/HUB xác nhận trước khi đánh dấu hoàn thành toàn bộ.
