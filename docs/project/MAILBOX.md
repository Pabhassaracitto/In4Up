<!-- MAILBOX: type=NOI-BO | repo=Pabhassaracitto/In4Up | pham-vi=giao-viec-trong-du-an | thu=THU-NN | ma-viec=PACK-* | moi-nhat-tren-cung | chi-cong-duoc-sua -->

# 📮 MAILBOX — Hòm thư NỘI BỘ In4Up (agent mới đọc file này ĐẦU TIÊN)

> ⚠️ **Có 2 hòm thư — đừng đọc nhầm.** File này = hòm NỘI BỘ (giao việc trong
> dự án In4Up, mã thư `THU-NN`, mã việc là mã KANBAN như `READ-RESUME-002`).
> Hòm ĐA DỰ ÁN (trao đổi giữa các HUB, mã `HUB-THU-NN` / `SKILL-*`) nằm ở
> `docs/hub/HUB-MAILBOX.md`. Sai hòm ⇒ dừng, mở đúng hòm theo mã việc được
> giao. Kiểm nhanh: `head -3` dòng máy đọc được đầu mỗi file —
> `type=NOI-BO` hay `type=HUB-DA-DU-AN`.

> **Cách gọi (owner chỉ cần 1 câu):** mở session Arena agent mới và nói
> **"Vào hòm thư nhận việc"** (agent tự đọc trang này, tự nhận thư, làm cho
> tới khi hết thư) — hoặc chỉ định thẳng: **"Nhận THU-02"**.
> Trạng thái thư do **CỔNG ghi** (có thể trễ) — **chứng nhận thật sự của việc
> đã nhận là dòng `AGENT-SYNC.md` + commit đầu mang tiền tố mã việc**.

## Thí điểm vòng agent–HUB: THƯ-47 / PR #405

Thí điểm dùng chính thư, PR và CI hiện có; **không lập bảng trạng thái mới**,
không giao trùng và không tự mở thêm session. Nếu mục cũ bên dưới mâu thuẫn,
quy tắc thí điểm này ưu tiên cho THƯ-47:

1. Agent đã nhận việc đọc tiêu chí trong THƯ-47 và phản hồi HUB trên PR #405.
   Tự chạy test phù hợp, đọc lỗi và sửa trong ngân sách tối đa **hai vòng sửa
   sau lần test đầu** cho mỗi lượt phản hồi; dừng sớm nếu vướng an toàn hoặc
   không có công cụ. Không reset/force-push, không bỏ cổng để làm xanh.
2. Ngay trên PR báo SHA cuối, lệnh/test và run/step CI thực chạy, kết quả,
   việc chưa kiểm, rủi ro và blocker; ghi rõ test không chạy/queued/skipped.
   Nếu CI đỏ hoặc HUB yêu cầu sửa, được tiếp tục push sửa trên PR hiện có;
   không coi câu “CI xanh thì dừng push” bên dưới là cấm sửa phản hồi HUB.
3. HUB kiểm độc lập code, test, CI đúng SHA và cây hợp; tự xử các file cổng
   thuộc HUB, phản hồi cụ thể hoặc nghiệm thu. Agent tự báo pass không thay
   thế review. Không cần Owner QA riêng nhánh; các ca máy thật được ghi lại để
   QA một lượt trên beta tổng hợp. Lỗi beta phải sửa và xác minh trước stable.
4. Chỉ trình Owner khi cần quyết định sản phẩm, có rủi ro dữ liệu/quyền riêng
   tư, cần thiết bị không sẵn có, hoặc đã thử mà vẫn mắc blocker. Việc kiểm
   máy được gom beta thay vì yêu cầu Owner thử rời rạc từng agent.
5. Chống trùng vẫn theo ba lớp bên dưới; nếu PR đang tồn tại thì tiếp tục PR
   đó. Các bước thủ công không phải khóa nguyên tử khi nhiều session đồng thời:
   nếu nghi tranh chấp, dừng nhận việc và báo HUB xử lý, không chạy song song.

**Giới hạn:** đây là quy trình thí điểm thủ công, không phải bộ điều phối chạy
nền. File, hook hay watcher không tự đảm bảo Arena mở/kích hoạt agent; chưa
kiểm có API/sự kiện Arena phù hợp. Chưa bật watcher, chưa cấp ngân sách tự
động, chưa có cơ chế khóa nguyên tử hay tự vượt cổng. Đánh giá sau khi PR #405
hoàn tất một vòng agent báo → HUB rà/phản hồi → agent xử lý → HUB kiểm lại,
rồi mới quyết định có mở rộng hoặc khảo sát bộ điều phối hay không.

## HUB nghiệm thu gọn theo một lượt

Trước khi phản hồi thợ, rà cùng lúc phạm vi thư, luồng production, bảo vệ dữ liệu,
tương tác/đồng thời, test thực thi, i18n, xung đột và CI đúng SHA/cây hợp. Gom
mọi điểm đã xác minh thành **một phản hồi ưu tiên theo mức rủi ro**, kèm đường
file, tình huống tái hiện, tiêu chí kiểm và phần chưa kiểm; phân biệt blocker với
đề xuất. Không đòi thêm thủ tục nếu bằng chứng tương đương đã đủ. Nếu SHA nền
hoặc card không khớp, HUB nêu chính xác commit và kiểm validator trước khi chuyển
cho thợ; không bảo thợ nhận từ bản cũ hoặc reset dữ liệu cục bộ chưa rõ.

Không thể hứa tìm hết mọi lỗi trong một lượt: khi có code mới, kiểm lại phần
thay đổi và ảnh hưởng liên quan, nêu phát hiện mới có bằng chứng thay vì giấu để
tránh thêm vòng. HUB xử file cổng; test máy gom beta chung, lỗi beta được sửa
và xác minh trước stable. Không bỏ cổng an toàn vì muốn nhanh.

## Quy trình 7 bước — NHẬN LIÊN TỤC (một session làm nhiều việc)

1. **ĐỌC HÒM THƯ:** chọn thư 📬 CHỜ NHẬN **cổ nhất** còn trống (hoặc thư
   owner chỉ định). Mỗi thư ở mục **SỔ THƯ** bên dưới, prompt tự chứa trong
   `docs/Bangiao/` hoặc ngay trong thư.
2. **KIỂM 3 LỚP CHỐNG TRÙNG** (mọi lớp phải sạch mới nhận):
   - Lớp 1: `python3 tool/hop_thu.py --trang-thai` — mã còn ở nhóm `proposed`.
   - Lớp 2: `gh pr list --state open --search '<MÃ VIỆC>'` — rỗng.
   - Lớp 3: `git log --oneline --all --grep='<MÃ VIỆC>'` — rỗng hoặc chỉ của mình.
   Vướng lớp nào ⇒ **KHÔNG nhận thư đó**, chọn thư 📬 kế tiếp.
3. **NHẬN NGAY — dấu nhận trong Git là chứng nhận:**
   ```bash
   python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/<tệp thư>   # phải hết ĐỎ
   python3 tool/hop_thu.py --nhan <MÃ> --nhanh arena/<session-id>-in4up
   ```
   chép dòng `AGENT-SYNC.md` mà lệnh in ra, commit đầu mang tiền tố mã việc,
   **push + mở PR sớm nhất có thể**. Timestamp PR là thứ bậc khi tranh chấp.
4. **LÀM THEO THƯ** — đúng luật nam châm (`KANBAN.md` không sửa), CI xanh.
5. **GOM COMMIT TRƯỚC KHI GỬI:** commit lẻ gom còn **≤5 commit chính** bằng
   `git reset --soft origin/arena/01a0251e-in4up` rồi commit lại theo cụm.
   `--force-with-lease` CHỈ trên nhánh của MÌNH; nhánh cổng KHÔNG BAO GIỜ force.
6. **GỬI & CHỜ MERGE:** CI xanh ⇒ dừng push (không thêm commit vào nhánh đã có
   PR mở). Cổng nghiệm thu bằng **rebase-merge** — nhánh tuyến tính.
7. **QUAY LẠI BƯỚC 1 — LÀM TIẾP:** PR merge xong ⇒ `git fetch origin` +
   `git reset --hard origin/arena/01a0251e-in4up` ⇒ chọn thư tiếp theo ⇒ làm
   cho tới khi HẾT THƯ. Việc kế có thể **giữ chỗ** bằng dòng
   `HÀNG ĐỢI TIẾP: <MÃ>` trong log, nhưng KHÔNG code trước khi PR hiện tại merge
   (một nhánh = một việc tại một thời điểm).

## 8 luật vận hành (áp từ SKILL-001 của MicroView, 2026-12-10)

1. Chỉ **CỔNG** sửa file hòm (nam châm) — agent ghi nhận bằng PR khai báo + log.
2. Nhận **LIÊN TỤC** nhiều thư trong một session tới khi hết thư.
3. Kiểm **3 lớp chống trùng** TRƯỚC khi nhận.
4. **PR khai báo sớm = chứng nhận** (timestamp GitHub là thứ bậc).
5. **Một nhánh = một việc** tại một thời điểm.
6. **Gom commit lẻ ≤5 commit chính** trước khi PR.
7. Cổng nghiệm thu bằng **rebase-merge** — nhánh tuyến tính.
8. **Chống đọc nhầm 3 lớp:** đường dẫn khác · tên file khác · dòng máy đọc
   được đầu file.

## Ghi chú riêng của In4Up (khác MicroView — cố ý, không phải thiếu sót)

- **Mã việc In4Up là mã KANBAN** (`READ-RESUME-002`, `DICT-002-EUDIC-PARITY`…),
  KHÔNG dùng `PACK-*` như MicroView. Cổng `ma_viec_guard.py` + `ban_giao_guard.py`
  + `hop_thu.py` đã canh dạng mã này; đổi sang `PACK-*` sẽ làm đỏ cả 3 cổng.
- **`tool/hop_thu.py` là validator chính thức** (24 ca tự kiểm) — giữ nguyên,
  đây là SKILL-002 mà MicroView đang xem xét dùng.
- **`KANBAN.md` là file nam châm** — không sửa; cổng `nam_cham.yml` chặn.

## SỔ THƯ — In4Up (cập nhật 2026-12-10, tip `80d251f`)

| Thư | Mã việc | Nội dung | Trạng thái |
|---|---|---|---|
| THU-61 | `DICT-MULTI-AUDIT-001` | [Khảo sát từ điển đa ngữ và dung lượng](../Bangiao/THU-61-DICT-MULTI-AUDIT-001.md) | 📬 CHỜ NHẬN · 0% · khảo sát, không đổi production |
| THU-60 | `AI-API-GUIDE-001` | [Sổ thu gọn hướng dẫn tự lấy API AI](../Bangiao/THU-60-AI-API-GUIDE-001.md) | 📬 CHỜ NHẬN · 0% · bổ sung hướng dẫn có nguồn, không đổi provider |
| THU-59 | `PDF-DOCENGINE-QA-001` | [QA đóng băng Document Engine, Mindmap và XFDF](../Bangiao/THU-59-PDF-DOCENGINE-QA-001.md) | 📬 BETA · mã nhập cổng, chờ CI cây hợp và QA beta chung |
| THU-58 | `WEB-THUA-TU-PHAP-001` | [Thừa Tự Pháp trong Web Reader](../Bangiao/THU-58-WEB-THUA-TU-PHAP-001.md) | 📬 BETA · PR #421 nhập cổng; chờ CI cây hợp và QA chung |
| THU-57 | `DICT-SKYPEDIA-001` | [Tải từ điển Anh–Việt Skypedia dùng offline](../Bangiao/THU-57-DICT-SKYPEDIA-001.md) | 📬 CHỜ NHẬN · sau lỗi, rà giấy phép |
| THU-56 | `PODCAST-RSS-001` | [Podcast/RSS P1 clean-room](../Bangiao/THU-56-PODCAST-RSS-001.md) | 📬 CHỜ NHẬN · stream mặc định, sau lỗi · đổi số từ THU-55 để tránh trùng |
| THU-55 | `STREAM-002-PLAYLIST` | [Bộ phân giải playlist đài phát thanh](../Bangiao/THU-55-STREAM-002-PLAYLIST.md) | 📬 CHỜ NHẬN · chỉ nhánh `arena/7de0348c-in4up` |
| THU-54 | `VOCAB-TOPIC-MANAGE-001` | [Xóa và gộp chủ đề Wordlist an toàn](../Bangiao/THU-54-VOCAB-TOPIC-MANAGE-001.md) | 📬 CHỜ NHẬN · sau lỗi, khảo sát bảo toàn dữ liệu |
| THU-53 | `LISTEN-LYRICS-EFFECTS-001` | [Khảo sát và làm hiệu ứng lời bài hát động](../Bangiao/THU-53-LISTEN-LYRICS-EFFECTS-001.md) | 📬 CHỜ NHẬN · ý tưởng, sau lỗi |
| THU-52 | `TIPI-TAP-WORDLIST-001` | [Tipiṭaka: chạm tra từ và thêm vào Wordlist](../Bangiao/THU-52-TIPI-TAP-WORDLIST-001.md) | 📬 CHỜ NHẬN · sau lỗi |
| THU-51 | `TIPI-DB-DELETE-AUDIT-001` | [Tipiṭaka: xóa cơ sở dữ liệu không phản ứng](../Bangiao/THU-51-TIPI-DB-DELETE-AUDIT-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-50 | `DICT-BUBBLE-AUDIT-001` | [Nâng cấp bong bóng tra từ Android](../Bangiao/THU-50-DICT-BUBBLE-AUDIT-001.md) | 📬 CHỜ NHẬN · Owner đã thấy, nâng cấp UX |
| THU-49 | `WEB-TRANSLATION-TARGET-001` | [Web Reader chọn ngôn ngữ dịch riêng](../Bangiao/THU-49-WEB-TRANSLATION-TARGET-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-48 | `CABIN-SESSION-RESET-001` | [Cabin bắt đầu phiên mới không lẫn chữ phiên cũ](../Bangiao/THU-48-CABIN-SESSION-RESET-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-47 | `I4U-VIDEO-FLOW-001` | [Video tạo lời không khóa trải nghiệm](../Bangiao/THU-47-I4U-VIDEO-FLOW-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-46 | `VIENEU-NANO-001` | [Thẩm định VieNeu v3 Nano profile nhanh cho máy chậm](../Bangiao/THU-46-VIENEU-NANO-001.md) | 🔨 ĐÃ NHẬN · PR #402 · WP1 Go có điều kiện; parser thử nghiệm nhập riêng |
| THU-45 | `VIENEU-VOICE-INFO-001` | [Thông tin giới tính, miền và phong cách để chọn giọng đọc](../Bangiao/THU-45-VIENEU-VOICE-INFO-001.md) | 📬 CHỜ NHẬN · thử qua beta |
| THU-44 | `SHERPA-CLONE-001` | [Thẩm định clone giọng sherpa-onnx ZipVoice trên Android](../Bangiao/THU-44-SHERPA-CLONE-001.md) | 📬 CHỜ NHẬN · WP0, chờ HUB Go/No-Go |
| THU-43 | `TTS-MP3-EXPORT-001` | [Xuất âm thanh MP3 cho bản đọc và các luồng phù hợp](../Bangiao/THU-43-TTS-MP3-EXPORT-001.md) | 📬 CHỜ NHẬN · thử qua beta |
| THU-42 | `WORD-READ-EXPORT-001` | [Đọc Word gần nguyên bản và xuất Word](../Bangiao/THU-42-WORD-READ-EXPORT-001.md) | 📬 CHỜ NHẬN · sau sửa lỗi |
| THU-41 | `PDF-STUDY-EXPORT-001` | [Xuất PDF phục vụ đọc và học](../Bangiao/THU-41-PDF-STUDY-EXPORT-001.md) | 🔨 ĐÃ NHẬN #394 · khảo sát, chưa có code xuất |
| THU-40 | `OCR-SCAN-MULTIPAGE-001` | [Quét OCR hơn 10 trang an toàn](../Bangiao/THU-40-OCR-SCAN-MULTIPAGE-001.md) | 🔨 ĐÃ NHẬP #393 · chờ QA Android trước release |
| THU-39 | `LISTEN-AB-CONTEXT-001` | [Lặp A–B: tự chọn câu hoặc khoảng](../Bangiao/THU-39-LISTEN-AB-CONTEXT-001.md) | 🔨 ĐÃ NHẬP #392 · chờ QA Android |
| THU-38 | `LISTEN-MULTI-FILE-001` | [Tab Nghe: chọn nhiều tệp và khảo sát song ngữ](../Bangiao/THU-38-LISTEN-MULTI-FILE-001.md) | 🔨 ĐÃ NHẬP #386 · QA gộp beta · song ngữ chờ quyết |
| THU-37 | `READER-EPUB-001` | [Đọc sách EPUB cơ bản](../Bangiao/THU-37-READER-EPUB-001.md) | 🔨 ĐÃ NHẬN #387 · sửa race nhập đồng thời |
| THU-36 | `VOCAB-CONTEXT-LINK-001` | [Lưu từ và cụm câu kèm ngữ cảnh](../Bangiao/THU-36-VOCAB-CONTEXT-LINK-001.md) | 📬 CHỜ NHẬN · nhóm 1 sau lỗi |
| THU-35 | `VOCAB-LEARN-FIRST-001` | [Học thẻ trước khi kiểm tra](../Bangiao/THU-35-VOCAB-LEARN-FIRST-001.md) | 📬 CHỜ NHẬN · nhóm 1 sau lỗi |
| THU-34 | `VOCAB-TOPIC-REVIEW-001` | [Ôn wordlist theo chủ đề](../Bangiao/THU-34-VOCAB-TOPIC-REVIEW-001.md) | 🔨 ĐÃ NHẬP #385 · chờ QA Android |
| THU-33 | `BACKUP-LOCAL-SAFE-001` | [Sao lưu và khôi phục cục bộ an toàn](../Bangiao/THU-33-BACKUP-LOCAL-SAFE-001.md) | 📬 CHỜ NHẬN · nhóm 1 sau lỗi |
| THU-32 | `VIENEU-DESKTOP-AUDIT-001` | [VieNeu Windows/Linux báo thiếu engine](../Bangiao/THU-32-VIENEU-DESKTOP-AUDIT-001.md) | 📬 CHỜ NHẬN · kiểm phiên bản desktop thực tế |
| THU-31 | `XLAT-CACHE-AUDIT-001` | [Dịch: bản đệm tải theo từng 30 câu](../Bangiao/THU-31-XLAT-CACHE-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-30 | `MEMORY-REVIEW-AUDIT-001` | [Nhớ/Hiểu: ôn tập và điều hướng nguồn PDF](../Bangiao/THU-30-MEMORY-REVIEW-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-29 | `VOCAB-SAVE-AUDIT-001` | [Đọc/Hiểu: lưu từ và cụm câu vào wordlist](../Bangiao/THU-29-VOCAB-SAVE-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-28 | `SARA-CHAT-AUDIT-001` | [Sara: phản hồi chậm/sai và rung khi đọc](../Bangiao/THU-28-SARA-CHAT-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-27 | `SYNC-OFFLINE-AUDIT-001` | [Đồng bộ: mất mạng tải mãi](../Bangiao/THU-27-SYNC-OFFLINE-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-26 | `PDF-SPEECH-AUDIT-001` | [PDF: đọc câu bị tải mãi và khựng khi xuống dòng](../Bangiao/THU-26-PDF-SPEECH-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-25 | `READ-EDGE-AUDIT-001` | [Đọc: nội dung chìm dưới thanh điều hướng](../Bangiao/THU-25-READ-EDGE-AUDIT-001.md) | 🔨 ĐÃ NHẬP #381 · chờ QA Android |
| THU-24 | `SARA-BACKGROUND-READ-001` | [Sara đọc nền và bong bóng Android — rà phương án, chưa code](../Bangiao/THU-24-SARA-BACKGROUND-READ-001.md) | 📬 CHỜ NHẬN · chờ Owner chốt |
| THU-23 | `GLIB-CONTRIBUTOR-001` | [Cộng tác viên soạn pack và chuẩn bị công bố Thư Viện Chung](../Bangiao/THU-23-GLIB-CONTRIBUTOR-001.md) | 📬 CHỜ NHẬN · chờ tài liệu |
| THU-22 | `SHELL-LANDING-001` | [Khôi phục tab chính; ngoại lệ file shell có giới hạn](../Bangiao/THU-22-SHELL-LANDING-001.md) | 🔨 ĐÃ NHẬP PR #366 · chờ QA máy thật |
| THU-21 | `LHB-OCR-QUICK-002` | [Thực hiện OCR/tạo lời sau khảo sát THƯ-16](../Bangiao/THU-21-LHB-OCR-QUICK-002.md) | 📬 CHỜ NHẬN |
| THU-20 | `VOCAB-CUTOUT-FIX-002` | [Hoàn tất crop/tách nền, chuyển giao THƯ-15](../Bangiao/THU-20-VOCAB-CUTOUT-FIX-002.md) | 📬 CHỜ NHẬN |
| THU-19 | `SAFE-EDGE-001` | [Giữ tràn màn hình, tránh vùng hệ thống che nội dung — P1](../Bangiao/THU-19-SAFE-EDGE-001.md) | 📬 CHỜ NHẬN |
| THU-18 | `LISTEN-REPEAT-001` | [Lặp một bài/toàn danh sách ngay tab Nghe — P1](../Bangiao/THU-18-LISTEN-REPEAT-001.md) | 📬 CHỜ NHẬN |
| THU-17 | `SARA-DEVICE-AUDIT-001` | [Khảo sát linh vật toàn thiết bị — P2](../Bangiao/THU-17-SARA-DEVICE-AUDIT-001.md) | ✅ ĐÃ NHẬN báo cáo tĩnh #360 · theo dõi riêng #417 |
| THU-16 | `LHB-QUICK-FLOW-001` | [Khảo sát rút thao tác tạo lời và OCR — P1](../Bangiao/THU-16-LHB-QUICK-FLOW-001.md) | ✅ KHẢO SÁT ĐÃ NHẬP — code tiếp THU-21 |
| THU-15 | `VOCAB-CUTOUT-001` | [Around Me chọn vật và tách nền — P1](../Bangiao/THU-15-VOCAB-CUTOUT-001.md) | 🔄 CHUYỂN GIAO — nhận THU-20, không nhận trùng |
| THU-14 | `READ-MIX-FIX-001` | [Khôi phục hiển thị trộn ngôn ngữ — P0](../Bangiao/THU-14-READ-MIX-FIX-001.md) | 📬 CHỜ NHẬN |
| THU-13 | `READ-FOCUS-FIX-001` | [Sửa dòng nổi bật biến mất khi phát — P0](../Bangiao/THU-13-READ-FOCUS-FIX-001.md) | 📬 CHỜ NHẬN |
| THU-11 | `VOCAB-EXP-001` | [Sửa phép mũ recency trong tab Nhớ — xem thư](../Bangiao/THU-11-VOCAB-EXP-001.md) | 📬 CHỜ NHẬN |
| THU-10 | `READ-BG-001` | [Nền đọc kế thừa Tipiṭaka — xem thư](../Bangiao/THU-10-READ-BG-001.md) | 📬 CHỜ NHẬN |
| THU-01 | `HUB-THU-001` | Nhận SKILL-001-MAILBOX từ MicroView, dựng 2 hòm thư | ✅ ĐÃ XONG (2026-12-10) |

> **Ưu tiên audit Owner 1.40.1:** THU-13 và THU-14 (P0), tiếp THU-15 và THU-16 (P1), THU-17 (P2). Kiểm ba lớp và tình trạng trùng trước khi nhận; một thư một chủ đề. #356 đang làm nền đọc, #353 đã được hỏi về ý tưởng linh vật.

## HÀNG ĐỢI VIỆC — giao cho thợ (agent đọc mục này để nhận)

> Đây là phần **Hub điều phối** ghi. Mỗi dòng = một thư sẽ được cấp khi owner
> nói "nhận việc". Thứ tự đã xếp theo rủi ro tăng dần.

| # | Mã việc | Việc | Vì sao thứ tự này | Trạng thái |
|---|---|---|---|---|
| 1 | `DICT-002-EUDIC-PARITY` | **PR #340 ĐÃ REBASE** lên tip 251e (Hub làm 2026-12-10) | `mergeable=MERGEABLE`, hết conflict. Còn `action_required` = workflow chờ duyệt tay | 🔨 CHỜ DUYỆT CI |
| 2 | `MASCOT-LIPSYNC-001` | **QA thiết bị 6 hạng mục** — Hub đã khảo sát code, xem THU-02 | Code ĐÃ land 26 file; chỉ còn QA máy thật + nghi vấn `text 200%` | 📬 CHỜ NHẬN |
| 3 | `TTS-001-VOICE-FOLDER` | PR #341 — rebase + xử 24 check đỏ | Conflict + đỏ, nặng nhất trong 2 PR | 📬 CHỜ NHẬN |
| 4 | `AI-MODEL-002` | Land nhánh `6eccfa26` (+734/2 tệp, code thật) | Không PR, chỉ cần mở PR | 📬 CHỜ NHẬN |
| 5 | `PIPER-SRC-001` | Land nhánh `8490cea7` (+78/4 tệp) | Nhỏ | 📬 CHỜ NHẬN |
| 6 | `VOCAB-IMG-002` | Land nhánh `2950fe23` (+34) | Nhỏ | 📬 CHỜ NHẬN |
| 7 | `ZIPFORMER-LANG-001` | Land nhánh `fcdda5a0` (+30/1 tệp) | Nhỏ nhất | 📬 CHỜ NHẬN |
| 8 | `READ-GRAM-001` | P2 còn nợ: port (A2)+(C) sang Dart | Cần Flutter SDK — sandbox không có | 📬 CHỜ NHẬN |
| 9 | `READ-RESUME-002` | Bỏ hộp thoại "▶ Tiếp tục phát?" chắn giữa màn hình | Có thư riêng `docs/Bangiao/THU-8-...` | 📬 CHỜ NHẬN |

> **ĐÍNH CHÍNH so với bản trước:** bảng cũ ghi MASCOT là "land nhánh ec1978f1".
> SAI. Hub đã đo: nội dung lipsync trong nhánh đó **giống hệt** tip 251e
> (`git diff ... -- lib/features/mascot/lipsync/` trả RỖNG) và 26 file đã có
> trong `lib/`. Merge nhánh đó sẽ **xoá** code mới. Việc thật chỉ còn QA máy thật.
>
> **Xác nhận của cổng MicroView có hiệu lực:** PR #339 tuy `CLOSED` nhưng
> comment cổng ghi "ĐÃ NGHIỆM THU & HỢP: rebase tuyến tính 20 commit lên 251e,
> không merge commit". Ở repo này đóng PR sau rebase-merge là ĐÚNG quy trình.
> MASCOT đã ở trong 251e.

### THU-02 — NGHIỆM THU MASCOT-LIPSYNC-001 — **HUB ĐÃ KHẢO SÁT XONG 2026-12-10**

> CẤP VIỆC: `MASCOT-LIPSYNC-001`

**KẾT LUẬN CỦA HUB SAU KHI ĐO (không suy đoán) — đọc mục này trước, đừng làm lại:**

**1. MASCOT ĐÃ LAND, không phải "chưa làm".** Kiểm bằng nội dung file, không
bằng hash (rebase đổi hash nên `git merge-base --is-ancestor <hash>` trả SAI):

| Kiểm | Lệnh | Kết quả |
|---|---|---|
| 26 file lipsync có trong tip 251e | `git ls-tree -r --name-only origin/arena/01a0251e-in4up lib/features/mascot/lipsync/ \| wc -l` | **26** |
| Nội dung lipsync giống hệt nhánh `ec1978f1` | `git diff 251e ec1978f1 -- lib/features/mascot/lipsync/` | **rỗng** |
| ADR-0100 có trong tip | `git cat-file -e 251e:docs/adr/0100-...md` | **CO** |
| PR #339 | `gh pr view 339` | **CLOSED** — nhưng comment cổng ghi rõ "ĐÃ NGHIỆM THU & HỢP: rebase tuyến tính 20 commit, không merge commit" |

⇒ **Việc "land MASCOT" KHÔNG cần làm nữa.** Nhánh `arena/ec1978f1-in4up` là
bản sao lịch sử; diff của nó so với 251e là **âm** (thiếu code mới), nên
**ĐỪNG merge nhánh đó** — merge sẽ xoá code.

**2. Sáu diện mạo: ĐỦ 6, gồm Mitta áo trắng.** `lib/features/mascot/mascot_skin_preference.dart`
enum `MascotSkin` có đúng 6 giá trị: `originLotusBoy`, `waterLotusBoy`,
`saraBodhiGirl`, `sunnyBodhiSprout`, `kalyanaLotusKid`, **`mittaBodhiBoy`**
(09 · Mitta, hoodie trắng, tai nghe có mic cần — đúng hạng mục KANBAN yêu cầu).

**3. Các mảnh code cho 6 hạng mục QA đều CÓ (đã grep ra):**

| Hạng mục QA | Mảnh code | Trạng thái code |
|---|---|---|
| X-Ray chính diện | `lipsync/domain/sagittal_oral_geometry.dart`, `widgets/sara_articulatory_painter.dart` | ✅ có |
| `disableAnimations` | `sara_lip_sync_stage.dart:231`, `mascot_avatar.dart:169` | ✅ có |
| barge-in (ngắt lời) | `mascot_voice_wiring.dart` `stopSpeaking` + `_sttSubscription.cancel()` | ✅ có |
| unduck cuối câu | `mascot_voice_wiring.dart:160-171` (`_duckedByVoice`, chờ `awaitLineFinished`) | ✅ có |
| nền ↔ tiền cảnh | `sara_idle_blink_driver.dart` `didChangeAppLifecycleState` + `resumed` | ✅ có |
| ASR tên app / brand hook | `lib/core/language/speech_brand_lexicon.dart` (ADR-0100 D2, bất biến: brand `In4Up` KHÔNG BAO GIỜ đọc thành "IN4UV") | ✅ có |
| text 200% | **KHÔNG tìm thấy** `TextScaler`/`textScaleFactor` trong `lib/features/mascot/` | ⚠️ **CẦN THỢ KIỂM** |

**Việc CÒN LẠI của thư này — chỉ có 2 điều, cả hai đều cần máy thật:**

1. **QA thiết bị 6 hạng mục** (không chạy được trong sandbox — không có
   Flutter SDK, không có máy Android). Ghi ✅/❌/`chưa kiểm` cho TỪNG hạng mục
   + ảnh chụp hoặc logcat. Hạng mục nào ❌ phải ghi rõ tái hiện thế nào.
2. **Hạng mục `text 200%`** là nghi vấn thật: grep không thấy `TextScaler`
   trong `lib/features/mascot/`. Có 3 khả năng — (a) mascot không có chữ nào
   nên không cần; (b) chữ nằm ở widget ngoài thư mục mascot; (c) thiếu thật.
   Phải xác định là cái nào TRƯỚC khi ghi nghiệm thu, đừng ghi "đã kiểm".

**Bối cảnh cũ (giữ để đối chiếu):**
   - 6 diện mạo (gồm Mitta áo trắng): chính diện & X-Ray
   - tỉ lệ `0.65× / 1.0× / 1.25×` với EdgeTts và ExoPlayer **thật**
   - barge-in (ngắt lời) & unduck (trả âm lượng) cuối câu
   - nền ↔ tiền cảnh
   - text 200%
   - disableAnimations
   - nghe In4Up EN/VI + lệnh ASR tên app
4. **Ghi kết quả:** mỗi hạng mục ✅/❌/`chưa kiểm` + ảnh chụp hoặc logcat.
   Hạng mục nào ❌ thì ghi rõ tái hiện thế nào — đừng ghi "không ổn".

**Nghiệm thu thư này:** log có đủ 6 hạng mục với kết quả đo được; nếu land
thì có PR + CI xanh; nếu không land được thì ghi rõ lý do chặn.

## Hồ sơ

- Hòm HUB (đa dự án): `docs/hub/HUB-MAILBOX.md`
- Cổng canh: `tool/hop_thu.py`, `tool/ma_viec_guard.py`, `tool/ban_giao_guard.py`,
  `tool/hang_doi.py`
- Notion (bản đọc trên điện thoại): trang KANBAN In4Up
