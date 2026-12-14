# TTS-001-CLONE-ARTIFACT — rà soát #369 và kế hoạch nghe

Trạng thái: **CHƯA nghiệm thu code, CHƯA nghiệm thu âm thanh**. Không gán số THƯ. PR #369; việc phát nối chunk riêng: #373.

## Cây được rà và bằng chứng

- Đầu PR khi rà: `4c8302e221c4dfc0a9d291f24f2bc776a217c338`, sau `7d808245f637ac07e9c71c6af5083e4b34a8080f` chỉ đổi README. GitHub báo `CONFLICTING`, base `832ed5b1fcc26de85d1ce355439b5cb8773cae9a`, chưa có merge commit. Không được suy diễn kết quả cây hợp từ CI của nhánh.
- Run push [49350817965](https://github.com/Pabhassaracitto/In4Up/actions/runs/49350817965), SHA `7d80824`: App Analyze + Locale success. API job `151871288642` cho biết bước TTS engine tests success và workflow có liệt kê hai file test cache; VieNeu native engine contract cũng success. API redirect tải log chi tiết bị chặn trong sandbox, nên chưa đối chiếu được từng test có thực sự chạy qua log. Run VieNeu engine build trên cùng SHA báo success. Đây không phải kiểm chứng SHA `4c8302e` hay cây hợp.
- Sandbox không có Flutter/Dart hoặc thiết bị Android; không chạy được test cache/DSP/F0/native tại đây. Không thay bằng mô phỏng Python hay source-scan. Cần chạy lại và lưu log từng test + build trên SHA cuối và cây hợp sau khi xử lý conflict, kể cả `test/tts/vieneu_state_contract_test.dart` (gọi DSP/F0) và hai file cache production.

## Ma trận rà soát (chưa coi là nghiệm thu)

| Tiêu chí | Bằng chứng / khoảng trống |
|---|---|
| Tạo đơn và lô | Cả `_cloneVoice` và vòng lô gọi `bumpVoiceGeneration` sau clone. Chưa có test hành vi production điều khiển hai đường UI/clone thật để chứng minh từng thành công vô hiệu hoá và không đụng giọng khác. |
| Giọng khác / online | Test cache có giọng khác và online, nhưng chưa chứng minh cả hai đường clone production. `get` so generation theo voiceId chứ không theo engine; cần kiểm online có cùng ID hoặc xung đột danh tính. |
| 0→1 | Có test `debugLocalChunkAudio` trong `tts_cache_race_production_test.dart`. Cần log pass trên SHA cuối/cây hợp. |
| Đọc nguội đồng thời bump / reload | Có test điều phối hook qua cache và `_localChunkAudio`, nhưng chưa chứng minh trên cây hợp. `voiceGeneration` dùng chung khoá với bump và tránh đọc file đang ghi bằng temp/rename. |
| Hai giọng bump | Có test 24 giọng × 3 vòng và đọc lại. Là test cache, không phải test luồng clone lô. |
| Hai caller khác generation | Có test qua `_localChunkAudio`; cần log pass. |
| Audio cũ về muộn | Test không-ghi-đè hiện gọi `cache.put` trực tiếp ở bước quan trọng; cần test production điều phối lượt tổng hợp cũ thực sự hoàn tất sau audio mới. |
| Phụ chú thiếu/hỏng | Có test cache khi generation > 0; generation 0 cố ý bỏ qua kiểm phụ chú. Cần kiểm write failure, crash giữa hai rename và startup. |
| Lỗi đọc/ghi generation | Khi đọc lỗi, `voiceGeneration` vẫn trả 0 cho lần gọi đó: có thể dùng nhầm cache cũ; không lưu 0 vào RAM chưa đủ fail-closed. Bump bắt lỗi ghi và vẫn trả số mới, clone tiếp tục thành công: sau restart có thể quay về generation cũ. Chưa có test tiêm lỗi ghi qua production. |
| Audio/phụ chú | `put` rename audio trước khi ghi/rename JSON; catch lỗi JSON không xoá phụ chú cũ. Audio mới và phụ chú cũ có thể ghép sai, đặc biệt nếu phụ chú cũ khớp generation. Hai rename riêng không phải giao dịch nguyên tử khi crash. Cần test tiêm lỗi + restart, đảm bảo không bao giờ trả cặp không nhất quán và không xoá nhầm dữ liệu. |

Ngoài ra `_writeStaleDraft` ghi và quét đồng bộ trên isolate gọi; có thể ảnh hưởng phản hồi UI với file lớn. Cần đo chứ không khẳng định hiệu năng.

## DSP/F0 và chi phí UI

`analyzeVieneuSampleFile` gọi đồng bộ `computeVieneuSpeakerProfile` sau khi đọc file; `_refreshTempSpeakerReport` gọi tuần tự từ UI. Phân tích F0 dùng 16 kHz để giảm chi phí so với 48 kHz. Chưa có số đo Dart trên máy thật, và tương đương tuyệt đối giữa hai tần số trên mọi mẫu không được chứng minh. Đo thời gian và frame jank trên máy Android thấp/trung/cao, mẫu ngắn/dài, 1 và nhiều file, ghi model, build, số lần, median/p95, khung hình >16,7 ms và giới hạn được owner chấp nhận. Nếu UI khựng, chuyển phân tích ra isolate và đo lại. Không dùng benchmark mô phỏng làm kết quả thiết bị.

## Chunk: tách riêng khỏi chất lượng mẫu

`_playFile` dùng `AudioPlayer.setFilePath` và `play` theo từng tệp. Không có bằng chứng phát gapless; khoảng hở có thể vẫn xảy ra trong beta, độc lập chất lượng mẫu và chưa chứng minh là nguyên nhân duy nhất của triệu chứng. #373 theo dõi điều tra/đo/sửa và test nối chunk.

## Kịch bản nghe A/B trên thiết bị (chưa thực hiện)

1. Ghi model máy, Android, app SHA/build, model VieNeu, tai nghe/loa, môi trường, tốc độ, nguồn mic, mức ồn, thời gian và người nghe; giữ cùng thiết lập cho A/B. Có sự đồng ý sử dụng mẫu; không tải mẫu cá nhân vào issue/log.
2. Hai nguồn: (a) người dùng tự thu bằng mic, (b) mẫu có sẵn được phép sử dụng/import. Với mỗi nguồn kiểm quyền mic từ chối/cho phép, thu, nghe preview, import WAV, tạo giọng và phát; tạo lại **cùng ID** sau khi đổi mẫu và xác nhận giọng mới, giữ giọng khác và giọng online.
3. Mỗi nguồn/mỗi bản A/B đọc các câu cố định: ngắn «Xin chào.»; dài ít nhất ba chunk; phụ âm đầu/cuối «Trăng sáng, gió thoảng qua ngõ.»; nối đoạn «Một hai ba. Bốn năm sáu. Bảy tám chín.» Chọn thêm câu thực tế có biên chunk đúng vị trí phụ âm. Ghi văn bản và ranh giới chunk.
4. So sánh bản nền và bản sửa trong điều kiện giống nhau, cả cache lạnh và ấm, tốc độ mặc định và tốc độ thay đổi; ghi số lần, thứ tự A/B đảo hoặc làm mù nếu khả thi. Đánh giá riêng click/cắt phụ âm trong mẫu, chất giọng, khoảng hở tại biên, lặp/mất từ và độ trễ. Không nhầm khoảng nghỉ dấu câu với lỗi phát.
5. Kiểm tạm dừng/tiếp tục, dừng, đổi giọng, đọc dài, mất quyền mic và file import lỗi; không xoá mẫu hay giọng người dùng. Lưu kết quả pass/fail, đoạn thời gian lỗi và bản ghi âm đầu ra nếu được phép. Không ghi pass trước khi có dữ liệu máy thật.

## Cổng hoàn tất

Chỉ đề nghị nghiệm thu code sau khi đóng các lỗi trên, test tái lập/production pass kèm log cache + DSP/F0 + native Android trên SHA cuối **và** cây hợp, không phá giọng khác/online. Chất lượng âm thanh chỉ nghiệm thu sau nghe A/B trên thiết bị và owner xác nhận tiêu chí. Không tự nhập PR.
