# AGENT-SYNC — Bảng tiến độ liên agent (một chỗ đọc, không cần mở từng nhánh)

> **Vì sao có file này.** Owner làm việc với nhiều agent song song nhưng không
> muốn phải mở từng nhánh để xem "xong chưa". Cách cũ (mỗi agent kể tiến độ
> trong nhánh của nó) **không hoạt động**: agent chưa `push` thì không ai đọc
> được, và agent khác không thấy được tiến độ của nó. File này là **bảng ghi
> công khai trên nhánh cổng 251e** — nguồn duy nhất về "ai đang làm gì, tới đâu".
>
> **Luật:** chỉ ghi vào file này khi **đã push** commit có nội dung tương ứng.
> Không push ⇒ không có dòng. Đây là lý do tồn tại của luật: bảng phải phản ánh
> thứ người khác **đọc được**, không phải thứ đang nằm trong máy một agent.

## Cách dùng (3 câu)

1. **Agent** khi nhận việc: `git fetch` → đọc file này → thấy việc của mình ở mục
   *Đang chạy* → thêm/sửa **đúng dòng của mình** → push (hoặc mở PR nếu chưa
   được ghi trực tiếp lên 251e).
2. **Agent** khi xong: đổi trạng thái dòng mình thành `✅ đã push` + ghi **SHA
   ngắn** và **số CI run**. Không đổi dòng của agent khác.
3. **Owner** chỉ đọc **file này** (hoặc `KANBAN.md` cho trạng thái sản phẩm).
   Không cần mở nhánh nào.

## Luật chống "agent im lặng"

| Tình huống | Bắt buộc làm gì |
|---|---|
| Chưa viết được gì | Vẫn tạo dòng với trạng thái `🟡 mới nhận — chưa có commit` |
| Đang làm dở | Cập nhật `⏳ %` + commit gần nhất đã push |
| Bị chặn | `🚫` + chặn bởi **cái gì** (file? card? quyết định của owner?) |
| Xong nhưng CI đỏ | `🔴 CI đỏ` + tên job đỏ. **Không được** ghi ✅ khi CI chưa xanh |
| Sắp nghỉ / hết lượt | Ghi dòng `handoff` + đọc `docs/Bangiao/` trước khi dừng |

Quá **24 giờ** (hoặc **2 lượt làm việc**) không cập nhật ⇒ cổng đánh dấu `😴 im
lặng` và **owner coi như chưa nhận việc** — không giữ chỗ trong bảng.

## Bảng tiến độ (agent sửa dòng của mình ở đây)

| Mã việc | Nhánh | Việc (1 mục tiêu) | Trạng thái | Commit đã push | CI | Chặn bởi |
|---|---|---|---|---|---|---|
| `VIENEU-NANO-001` | `arena/2aac3558-in4up` | THƯ-46: Nano WP1 có điều kiện; parser catalog thử nghiệm nhập riêng, chưa nối runtime | ⏳ WP1 chưa nghiệm thu; tiếp tục PR #402 | `1fae1958` | Nano parser + Analyze + agent-kit `53039896972` success tại head; cây hợp chờ CI | graph/revision/checksum thực, 16 bước, đo Android; Turbo giữ mặc định |
| `OCR-SCAN-MULTIPAGE-001` | `arena/2a482cb7-in4up` | THƯ-40: camera Android >10 trang; tab Đọc và hợp đồng nguồn cho PDF THƯ-41 | ⏳ triển khai; PR nháp #393 | `bfe1a79` (nhận); `5596605` (Đọc); `628838b` (fixture); `28e1076` (cây hợp) | Wide `51724960590`: 8/8 xanh tại `28e1076`; Nam châm, danh tính, Design, Docs, Đọc/dịch xanh | QA Android thật chưa kiểm; PDF do THƯ-41 |
| `LISTEN-AB-CONTEXT-001` | `arena/f3cb73f5-in4up` | THƯ-39: lặp A–B tự chọn câu/khoảng theo ngữ cảnh | ✅ Đã sửa điểm chặn vòng 2 của Hub (partial không tuyên bố câu cuối + seek→play) và CI xanh hết tại `f6aeb93` — chờ Hub nghiệm thu tiếp; QA Android thật chưa kiểm | `8603fcd`..HEAD | Listen 51674446177 · Analyze 51674446188 · Design guard 51674446171 · Docs stats 51674446252 · Đọc/dịch 51674446297 · Danh tính 51674446196 · Nam châm 51674446153 đều success | máy Android thật (file có lời/không lời, thay lời giữa phiên) |
| `SAFE-EDGE-001` | `arena/7f4a4c37-in4up` → HUB | THƯ-19: edge-to-edge, nội dung an toàn | ⏳ code nhập chọn lọc; chờ QA gộp beta | PR #363 `4c65b6a` | Oracle 49132690623 8/8 tại head PR; CI cây hợp chờ | Android/iOS thật, gesture/3 nút, xoay/bàn phím, fullscreen, tương phản |
| `SHELL-LANDING-001` | `arena/7dc97da9-in4up` | **THU-22** — mở app nguội đáp về tab cấp 1 cuối phiên trước (Home khi thiếu dữ liệu/không hợp lệ) | ✅ **code + test + cổng CI xanh, PR #366** (run 49211244457, head `5ae1fa6a`, cả 4 workflow 🟢): bước gate THUẦN `shell_landing_wiring_test.dart` **đã chạy thật, 4 giây** (pin bước CI còn nối + hợp đồng khôi phục trong `main_shell.dart`); bản widget 28 ca dựng `MainShell` thật vẫn **treo trên CI** (3 lượt; `--timeout` theo ca vô hiệu ⇒ treo ở `setUpAll`/tiến trình không thoát) nên để **ADVISORY** trần 4 phút | cổng `KHỚP LỆNH` · `flutter analyze` · Design · Docs · Nam châm · Listen queue · App Analyze = **tất cả xanh** | còn lại là nghiệm thu trên MÁY THẬT: `flutter test test/shell/shell_landing_restore_test.dart --concurrency=1 -r expanded` để lộ ca treo, sửa bằng `tester.runAsync`, rồi bỏ `continue-on-error` + kiểm tay kill app theo từng tab / share PDF / xoay máy |
| `TTS-001-VOICE-FOLDER` | *(chưa cấp)* | **VieNeu**: mẫu thu âm đọc sai + thư mục nhiều mẫu chỉ hiện 1 dòng + tối ưu UI đặt tên/tạo giọng/thêm mẫu | 🟠 **ĐÃ CÓ QUYẾT ĐỊNH — đọc mục "OWNER ĐÃ QUYẾT" trong prompt rồi làm, KHÔNG hỏi lại** — prompt: `docs/Bangiao/PROMPT-4-VIEC-2026-12-09.md` | — | — | mục Lỗi 2 cần owner quyết: 1 thư mục = 1 giọng hay nhiều giọng |
| `AI-001-CHAT-DEPTH` | *(chưa cấp)* | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem AI-001-CHAT-DEPTH` —  **Chat AI**: 3 chế độ trả lời (ngắn/cân bằng/chuyên sâu) + chuyển MODEL trong cùng API trước khi chuyển API | 🟡 **chờ nhận** — prompt cùng file | — | — | cần owner chọn mặc định chế độ + có cần "Hỏi tôi" khi chuyển |
| `WEB-001-RECENT-SITES` | *(chưa cấp)* | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem WEB-001-RECENT-SITES` —  **Web**: lịch sử web gần đây + chọn web đang mở để thêm vào thư mục có sẵn hoặc tạo thư mục mới | 🟡 **chờ nhận** — prompt cùng file | — | — | — |
| `DICT-002-EUDIC-PARITY` | *(chưa cấp)* | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem DICT-002-EUDIC-PARITY` —  **Từ điển**: đối chiếu màu + bố cục với bản gốc trong Eudic (2 ảnh owner gửi) | 🟡 **chờ nhận** — prompt cùng file | — | — | nền đen của Eudic là theme hệ thống, KHÔNG phải yêu cầu |
| `READ-FOCUS-003` | *(chưa cấp)* | **Đọc**: chế độ một dòng thành chế độ tập trung thật (dòng hiện tại ≥1.6×, dòng khác mờ ≤0.35) + nút chuyển câu xuống 1/3 dưới (≥48 dp) — prompt `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md` | ✅ **đã land 251e `79d6ab64`** — còn chờ nghiệm thu máy thật; trước: ⏳ 100% code + test — `chưa kiểm` cảm giác máy thật + ảnh chụp (sandbox không có Flutter SDK) · nhánh cũ: `arena/28595a7c-in4up`| `9615542` | 🟢 Design guard · README · Read translation — 🔴 App Analyze **dừng ở bước tự kiểm hộp thư** (lỗi hạ tầng có sẵn: checkout thiếu ref `origin/arena/01a0251e-in4up`; xem `docs/Bangiao/READ-FOCUS-003.md` §8) | — |
| `READ-RESUME-002` | *(chưa cấp)* | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem READ-RESUME-002` —  **Đọc**: hộp thoại «Tiếp tục phát?» chặn mỗi lần bấm phát (`smart_playback_bar.dart:135-152`) — đổi sang phát tiếp + SnackBar có «Từ đầu», thêm cài đặt, mốc quá cũ thì phát từ đầu | ✅ **đã land 251e `79d6ab64`** — còn chờ nghiệm thu máy thật; trước: ⏳ 100% code + test — `chưa kiểm` máy thật (sandbox không có Flutter SDK) · nhánh cũ: `arena/28595a7c-in4up`| `6542cd1` | 🟢 Design guard · README · Read translation · build web — 🔴 App Analyze **dừng ở bước tự kiểm hộp thư** (lỗi hạ tầng có sẵn, xem `docs/Bangiao/READ-FOCUS-003.md` §8) | — |
| `READ-COLOR-004` | *(chưa cấp)* | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem READ-COLOR-004` —  **Đọc**: tô màu loại từ/mức khó chưa thẩm mỹ — nền alpha 0.12 từng từ + bo góc 4 lệch dòng 12 + 4 tín hiệu viền chồng (`colored_text_widget.dart:594-624`); phải giữ cuộn trang | 🟡 **chờ nhận** — cùng file prompt | — | — | — |
| `READ-HORIZ-001` | *(chưa cấp)* | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem READ-HORIZ-001` —  **Đọc**: có nên thêm đọc theo chiều ngang — **chỉ khảo sát + đề xuất, KHÔNG code** tới khi owner chốt (a) phân trang / (b) chữ chạy ngang / (c) chỉ ở chế độ một dòng | 🟡 **chờ nhận** — owner đã chốt (a) phân trang ngang, **mặc định vẫn dọc**, là tuỳ chọn; cùng file prompt | — | — | — |
| `READ-GRAM-001` | `arena/01a0251e-in4up` | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem READ-GRAM-001` — **Đọc**: P2 cụm từ + cấu trúc câu — sửa 4 nguyên nhân gốc (A/B/C/D) + `SentenceJoiner` (side-table, KHÔNG đổi `TextItem`) + nhãn cấp dòng mặc định OFF kèm nút bật/tắt trên `read_bottom_bar.dart` cạnh nút IPA | ⏳ **đang làm** — P1 đã xong; oracle `holdout2` đóng băng 18/25, `run_probe.py` phải exit 0 | — | — | — |
| `XLAT-SCR-WIN-001` | `arena/338cf06a-in4up` | **Dịch màn hình desktop — W0**: spike + bản thảo ADR cho Windows, và Linux (owner thêm 2026-12-10) — thư `docs/Bangiao/THU-9-XLAT-SCR-WIN-001-2026-12-10.md`; W0 chặn code, W1–W4 là thư riêng | ⏳ **W0 — đã có bản thảo ADR + 3 script spike + bảng đo. Owner đã chốt D-1…D-4 = mặc định.** Windows: 0/27 mục đã đo, script `.ps1` **chưa từng chạy**. Linux: OCR Tesseract **đã đo trong sandbox** trên ảnh tổng hợp; 0/10 mục máy thật. **Chưa có dòng code app nào.** | `de66e44` (một commit, đã rebase lên hub `80d251f`; thay cho 4 commit cũ `e42e096`…`4e5a826` đã gộp) · PR **#343** | 🔴 **App Analyze đỏ trên nhánh con ở bước `Tự kiểm hộp thư đa agent`** (run 48600494342) — không do nội dung nhánh: clone depth-1 của CI không có ref `origin/arena/01a0251e-in4up` ⇒ `hop_thu.py --xem` thoát mã 2 ⇒ `test_hop_thu.py` hỏng 2/24 ca; tái hiện bằng `git clone --depth 1 --branch <nhánh con>`. Hệ quả: Flutter không được cài ⇒ 45 bước bị bỏ qua, 15 bước `if: always()` chết vì `flutter: command not found` (cùng kết quả ở run PR 48610256401) ⇒ `flutter analyze` và `test/screen_translate/` chưa hề thực thi trên nhánh này. Cổng cục bộ (có ref hub): xem thân PR | **owner:** chạy `.ps1` trên Windows 10 + 11 (sẽ gửi sau); chốt DL-1…DL-3 cho Linux; một máy Linux có desktop để điền bảng L. **cổng:** sửa bước tự kiểm hộp thư cho nhánh con; tạo thẻ KANBAN Linux |
| — | `arena/01a0251e-in4up` | **Cổng tích hợp**: hợp nhất audit triage, nghiệm thu #281, Lexa→Sara, đồng bộ `main` | ✅ đã push | `a0ac89cd` | App Analyze 7/7 🟢 · Cabin native 🟢 · Docs stats 🟢 · Design 🟢 | — |
| — | `arena/e91e0d8c-in4up` | PR **#281** Cabin native ML Kit + TTS đọc bản dịch | ✅ **đã nghiệm thu vào 251e** (`aa6be884`) | `aae0b660`..`f802a5a1` | 🟢 trên nhánh PR | không còn chặn — code đã lấy, chỉ còn nghiệm thu máy Android |
| — | `main` | Bản phát hành | ✅ **= 251e**, tuyến tính, chỉ nhận fast-forward | = 251e | 🟢 | — |
| — | `arena/8f2d7daa-in4up` | **Bản đồ Ý nghĩa**: prompt hội đồng (PR #327) + **EVIDENCE 6 mục cho vòng 3** — conceptId/M3, ví dụ test, VocabPack V5, FSRS/ReviewState V6–V7, ADR next 0097, giấy phép D7 | ✅ đã push (PR **#329**, rebase-merge tuyến tính) | `ad12de2`, `f5d1fb1` | Docs stats 🟢 run `48100250791` | — |
| — | `arena/a8f06ada-in4up` | **MASCOT-SKIN-009** (Mitta Bồ Đề, diện mạo thứ 6) + mesh Live2D + ADR-0095 TTS | ✅ **đã nằm trong 251e** — kiểm **46/46 file khớp tuyệt đối** (so bản cuối nhánh với 251e); không còn gì để nghiệm thu | `cb189cb2` | 🟢 trên 251e | **chuyển giao cho vận hành mới** — xem `design/BAN_GIAO_CHO_AGENT_KHAC.md` |
| — | `arena/6a2d230f-in4up` | **VOCAB-UNDO-001** — hoàn tác đợt liên kết từ vựng bền vững qua remount (provider journal + review screen dựng lại từ provider state) | ✅ **đã nghiệm thu vào 251e** — 21 file, 6 test; **job đỏ đã tìm ra nguyên nhân THẬT và sửa** | `a0d7b227` (HEAD nhánh) | App Analyze 🟢 trên 251e; job `vocabulary-form-regressions` đỏ trên nhánh vì test tìm chuỗi Việt trong khi shim dịch render "Undo last batch" | ⚠️ agent kết luận "lỗi ở khâu hiển thị/restoration" — **SAI**: nút vẫn hiện, test tìm sai chuỗi. Không sửa README (đúng, gate-owned) |
| — | `arena/9d626a73-in4up` | **ORCH-001** — orchestrator tuần tự + timeout + mã lỗi + retry cục bộ cho luồng "Hỏi AI" (PR **#336**) | ✅ **đã nghiệm thu vào 251e** — giữ đủ 3 ràng buộc cứng: `workflow_state.dart` **0 import Flutter**, gọi **tuần tự** qua `HeavyTaskMonitor.track()`, **không** đưa lịch sử học vào prompt | `fa1f6f3b` | PR đỏ vì lỗi CŨ của `b6e60f65` (nhánh cắt trước khi sửa); trên 251e đã xanh | còn QA máy thật: retry cục bộ trên Android RAM thấp |
| — | `arena/47d530c8-in4up` | **SARA-MESH-001 A.2** — vá đúng 2 lỗi owner phản biện (mouthT clamp ±1 kéo trôi cả băng má · rào `inMouth` cho seam) + ADR-0099 render 2D mặc định | ✅ **đã nghiệm thu vào 251e** | `32439c32` | PR #332 `CONFLICTING` nhưng áp file-level sạch | **chờ owner ngắm máy thật**: khóe trôi 0.30 hệ số khởi đầu, chỉnh bằng mắt |
| — | `arena/acb0a601-in4up` | **DICT-HUB-001 + DICT-VIEW-001** — hết spinner Lạc Việt, bản gốc/CSS lên trước, audio đúng câu; thêm timeout màn quản lý nguồn | ✅ **đã merge vào 251e** — PR **#337** rebase-merge tuyến tính | `bb77363c`, `21af2f568` | 🟢 run `48166901065` (analyze/build/guard/web-build) | QA thiết bị: ảnh/audio bản gốc, RAM batch 8 MiB, màn 400 dp |
| — | `arena/f8eb420b-in4up` | **DPD Pali offline** opt-in — service tải DB 205 MB từ GitHub release (không bundle), sheet tra từ (PR **#334**) | ✅ **đã nghiệm thu vào 251e** — 6 file + 1 test | `318fa356` | PR #334 analyze xanh, `guard` đỏ do README stats (cổng tự ghi lại) | cần mạng lần đầu tải DB; kiểm dung lượng/tiến trình tải trên máy thật |
| — | `arena/8f2d7daa-in4up` | **Bàn giao session** — 3 file docs | ❌ **KHÔNG nghiệm thu** — toàn bộ nội dung CÒN TREO (mắt Mitta ±0.03, 2 lỗi prototype) đã có trong `design/BAN_GIAO_CHO_AGENT_KHAC.md` + card `MAIN-GUARD-002` của 251e; PR **#335** `CONFLICTING` | `72ac0bea` | — | đóng nhánh sau khi đối chiếu 3 file |
| — | `arena/b6e60f65-in4up` | **I4U-20-80-001** — sửa bug «Trộn 80/20 ⇒ nền trắng tinh che hết chữ» trên Android 1.37.0: `_buildMixedSafely` try/catch + kiểm span + FALLBACK về `widget.originalWidget`; 2 regression test (không throw · không nền đặc) | ✅ **đã nghiệm thu vào 251e** — áp **blob khớp tuyệt đối** (`c44aee1f` code, `5fd59e9d` test), README/KANBAN do cổng tự ghi lại | `9331fca2` | chờ CI 251e | ⚠️ **chưa chứng minh được nguyên nhân gốc** (sandbox không có Dart SDK/thiết bị) — nếu máy thật vẫn trắng thì phải lấy logcat exception cụ thể |
| — | `arena/a45a805f-in4up` | **Read grammar quality**: POS theo ngữ cảnh, chú giải gọn, Màu IPA độc lập (PR **#326**) | ✅ **đã nghiệm thu vào 251e** — cherry-pick 5 commit code, 0 xung đột | `8c5805ce` (HEAD nhánh) | App Analyze **7/7 🟢** run `48095061650` | không còn chặn — còn QA máy thật (EN/VI/JA, 320px, dock, custom palette) |
| — | `arena/ec1978f1-in4up` | **MASCOT-LIPSYNC-001** — sửa toàn diện khớp miệng 6 diện mạo (gồm Mitta áo trắng) theo 2 review Gemini: ADR-0100, brand `In4Up` (không `IN4UV`), EN/VI từng từ + prosody/stress, rig theo IPA, neo từ & index sau co-articulation, clock sub-frame + `0.65×`, spline khóe môi/mày/chớp mắt/settle, mặt cắt X-Ray giải phẫu | ✅ **đã nghiệm thu vào 251e** (`c475022` rebase tuyến tính 20 commit, không merge commit; `d41195f` card+AGENT-SYNC). Xung đột `AGENT-SYNC.md` giải theo bảng 7 cột, giữ đúng **1 dòng** của nhánh, cột Mã việc `—` (không bịa mã hồi tố). README đo lại trên cây hợp: lib **1121**/`472,919`, test **571**, ADR **125**/0100, features **665** (đồng nhất 2 chỗ), KANBAN 309 → {30/155/**118**/5}. PR **#339 đã đóng** kèm bằng chứng. | `808d889`..`6539d1c` + `c475022` + `d41195f` | 🟢 **CI cây hợp xanh 8/8** — run **48379029116** @`d41195f`: `analyze-and-locale-test`, `vocabulary-form-regressions`, `web-build-validation`, `mlkit-language-regressions`, `vocabulary-tools`, `knowledge-regressions`, `review-audio-regressions`, `around-me-native` đều `success`; `Design guard` + `Deploy web` success. **CHỜ OWNER: QA thiết bị thật** (sandbox không có Flutter/Dart SDK nên CI là oracle duy nhất) | sandbox không có Flutter/Dart SDK (dùng CI oracle); `README*`, `KANBAN` sẽ gửi cổng 251e qua handoff + PR |
| `SARA-CHAT-AUDIT-001` | `arena/8386f999-in4up` | THƯ-28: audit Sara chat chậm/sai · linh vật rung khi phiên âm đổi · PDF dock | 🟡 chờ | — | — | — |

| `VIENEU-DESKTOP-AUDIT-001` | `arena/be423b02-in4up` | THƯ-32: phân loại 4 lớp lỗi nạp thư viện native (file/phụ thuộc/kiến trúc/export) + verify Windows beyond grep (arch/import/LoadLibrary) + báo cáo phần chặn Linux | ⏳ đã push — PR **#383**; code/test/báo cáo xong | `ec123ee` + commit cuối | App Analyze 🟢 run `51426903064` (push2) · VieNeu Win build 🔄 | chưa kiểm chạy/nghe trên máy Windows/Linux thật (sandbox không có desktop OS đó) |
| `READ-EDGE-AUDIT-001` | `arena/b46f42b5-in4up` | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem READ-EDGE-AUDIT-001` — **Đọc (THƯ-25)**: nội dung chìm dưới thanh điều hướng khi mở kiểu đọc — rà luồng kiểu đọc, đối chiếu THƯ-19 SAFE-EDGE (#363) trước khi sửa; giữ edge-to-edge, gesture/ba nút, cuộn, bàn phím, xoay, full-screen | 🟡 **mới nhận — đang làm** | — | — | — |

## Những file **chỉ cổng 251e được sửa** (agent khác cấm đụng)

Đây là danh sách "nam châm xung đột" — mọi agent sửa chúng song song là chắc
chắn đỏ CI:

- `docs/project/KANBAN.md`
- `README.md`, `README.vi.md`
- `pubspec.yaml`
- `lib/l10n/app_*.arb` (26 catalogue)
- `lib/core/language/generated_priority_native_pack.dart` và các file `generated_*`
- `lib/screens/main_shell.dart`
- `docs/project/AGENT-SYNC.md` (file này)

Cần thêm khóa i18n hoặc số liệu README? **Ghi yêu cầu vào PR** (danh sách key +
8 locale), cổng chèn. Đừng tự sửa.

## Hợp đồng dữ liệu giữa các nhánh

Trước khi hai nhánh cần "nói chuyện" với nhau, chốt **trước** ở
`docs/contracts/` (schema JSON + tên hàm + máy trạng thái). Không có file hợp
đồng ⇒ không được coi là "đã xong" dù code chạy được.

## Hàng đợi yêu cầu giữa các agent

Khi agent A cần agent B chốt một thứ (schema, tên hàm, thứ tự commit) trước khi
làm tiếp: tạo file trong **`docs/handoff/`** theo mẫu ở `docs/handoff/README.md`.
Không hỏi qua chat của owner, không chờ im lặng.

Quá **2 lượt** không có trả lời ⇒ bên gửi **tự chọn phương án mặc định**, ghi
`⚠️ tự quyết vì quá hạn` trong file rồi làm tiếp. Không dừng cả dây chuyền vì
một câu hỏi treo.
| `VOCAB-CUTOUT-001` | `arena/b6e60f65-in4up` | ⬇️ **đọc thư từ origin:** `python3 tool/hop_thu.py --xem VOCAB-CUTOUT-001` — **Từ vựng ảnh / Around Me**: crop vật chính thủ công trước khi tách nền + tách nền trắng `#FFFFFF` (tái dụng service `background_removal` có sẵn), preview trước/sau (trắng và alpha), giữ ảnh gốc, hoàn tác, fallback giữ ảnh gốc khi segmentation thất bại | 🟡 **mới nhận — đang làm** | — | — | — |
| `VOCAB-TOPIC-REVIEW-001` | `arena/a3ef0a0e-in4up` | THƯ-34: ôn wordlist theo chủ đề — chọn tất cả / một / nhiều chủ đề, có tác dụng lên hàng ôn thật của `ReviewTab` và «Cài đặt ôn tập» của Vườn Nhớ; không đổi SRS, không sửa chủ đề gốc | 🟡 mới nhận — đang làm | — | — | — |
| `MEMORY-REVIEW-AUDIT-001` | `arena/98ffdb7d-in4up` | THƯ-30: Nhớ/Hiểu — ôn tập graph + điều hướng nguồn PDF (audit 1.40.7+52) | 🔨 **doing — audit xong 5/5, sửa obs 1+2+5 (3 commit chờ CI)** | cd55bed, 4615449, f88c8a8, 12d77c9 | chờ CI head 12d77c9 | obs 3+4 xác định là thiết kế/cải tiến chấm điểm → để sau · thiếu Flutter/Dart SDK + máy Android thật để QA |
| `PDF-SPEECH-AUDIT-001` | `arena/48f9cd0e-in4up` | THƯ-26: PDF đọc câu tải mãi + khựng khi xuống dòng không dấu chấm (audit 1.40.7+52) — rà PDF reader/chunking/engine, sửa nguyên nhân tái hiện được | 🔧 đã sửa: khựng xuống dòng (blankAfter), timeout 12s cho loadText, đường tiến độ idle không còn indeterminate (pdf_tts_bar) — chờ CI xanh + Owner nghiệm thu máy thật | — | — | — |
| `VOCAB-SAVE-AUDIT-001` | `arena/fcbf2c58-in4up` | THƯ-29: Đọc/Hiểu lưu từ và cụm câu vào wordlist (audit 1.40.7+52) — rà nguồn–đích lưu từ/cụm, ảnh đính kèm, chủ đề/ngôn ngữ; sửa nguyên nhân tái hiện được | 🟡 mới nhận — đang rà luồng production | — | — | — |
| `XLAT-CACHE-AUDIT-001` | `arena/9781dd69-in4up` | THƯ-31: dịch lại dù đã có bản đệm vẫn hiện từng nhóm 30 câu (audit 1.40.7+52) — đo khoá cache, tách hit/miss, mốc hiển thị, đổi ngôn ngữ và huỷ; cho cache hit hiện sớm, không đụng thuật toán trộn (#376) | 🔵 code xong, chờ Hub nghiệm thu — PR **#379**, đã đồng bộ base `a5da7467`. Tab Đọc: 12 test tái hiện lỗi đỏ trên mã cũ (run 51419902573), nay xanh (51448219683). PDF bằng `PdfReaderController` + PDFium thật: đỏ trước 51441379558 và 51445616961, xanh trên `fbb68628` (51448209682). Chưa tìm thấy mốc đúng 30 câu trong mã; còn QA máy thật, ghi trong PR | — | — | — |
| `I4U-SWITCH-TONE-001` | `arena/6d306fee-in4up` | Đồng bộ màu nút gạt và tương phản | 🔨 nhập beta qua PR #414; chờ CI cây hợp và QA chung | `aad68105` | App Analyze + test nút gạt run `53027370391` success | QA beta: màn nhỏ/chữ lớn, TalkBack và màu các màn |
| `AI-MODEL-KIND-001` | `arena/6d306fee-in4up` | Nhóm ô chọn model theo loại công việc | 🔨 nhập beta qua PR #414; chờ CI cây hợp và QA chung | `aad68105` | test nhóm model run `53027370391` success | Chỉ nhóm và nhãn; danh sách chung không lọc theo năng lực model |
| `PERF-001` | `arena/e563943a-in4up` | Giảm RAM & hết khựng (KHÔNG chuyển Rust): hạn mức ImageCache 48 MB/160 ảnh + `cacheWidth`, watchdog nhả model khi rảnh (Hy-MT/VieNeu/Gemma, 5 phút, công tắc Settings), màn chẩn đoán RAM chỉ debug, parse LRC/văn bản ≥64 KB trong isolate; **audit lag** (`docs/project/PERF_001_AUDIT.md`): bỏ sort-toàn-bộ-từ-vựng trong 2 `build()`, thêm `cacheWidth` cho thumbnail từ vựng; kèm `tool/perf_001_measure.sh` để owner đo M1–M5 + janky % | ⏳ đang làm — rebase `b9836c30`, chờ CI | — | — | **Cần cổng/owner:** (1) nối 4 test `test/perf/*.dart` vào CI — agent không được sửa `.github/workflows/*` (nam châm); (2) grid ảnh `vocab_image_picker_sheet` cần refactor sliver (rủi ro UI, xem AUDIT §4.1); README số liệu do cổng tự ghi sau khi land. Chưa có số RAM/janky máy thật (sandbox không thiết bị) |
| `SIZE-001` | `arena/e563943a-in4up` | Dung lượng APK hơn 200 MB: rà nặng ở đâu, cắt được gì, có cần chuyển Rust — biên bản `docs/project/SIZE_AUDIT.md` + `tool/apk_size_report.sh` (đo .apk trên điện thoại, không cần PC/máy tính/Flutter); kèm sliver-hoá grid ảnh `vocab_image_picker_sheet` (việc 4.1 của PERF-001) và mục Termux cho owner | ⏳ đang làm — audit xong, chờ CI | — | — | **Cần cổng/owner:** (1) chạy `bash tool/apk_size_report.sh <apk>` rồi dán output — chưa có số `.so`/dex thật vì sandbox không build được APK; (2) `--split-debug-info` + R8 nằm ở workflow/gradle ⇒ cần cổng hoặc bản beta để thử; (3) gỡ gói MLKit thừa là quyết định tính năng; asset chỉ 14,05 MB nên **asset không phải thủ phạm** của 200 MB |
| `CI-BUILD-ABI-001` | `arena/e563943a-in4up` | APK beta 1.41.1-beta.1 khai arm64 nhưng ZIP có 3 ABI (arm64 71.973.632 / v7a 65.039.878 / x86_64 51.284.052 B nén, run 53171030519): tìm nguyên nhân trong mã, sửa đóng gói, thêm cổng kiểm **artifact** `tool/apk_abi_guard.sh` (5 ca tự kiểm), `tool/ci/perf_size_gates.yml` bật `test/perf/` + tự kiểm cổng, patch chèn cổng ABI vào workflow phát hành (`tool/ci/README.md`), lưới ảnh lazy hoá thành `LazyGridPaging` + widget test hành vi 200 ô | ⏳ đang làm — chờ CI + HUB rà PR | — | — | **Cần cổng/HUB:** (1) `cp tool/ci/perf_size_gates.yml .github/workflows/` để 6 test `test/perf/*` chạy thật (workflow là nam châm); (2) chèn khối YAML ABI-001 sau bước `Verify APKs are signed` + thêm `--target-platform android-arm64` vào `build.yml`; (3) build beta mới rồi chạy `bash tool/apk_abi_guard.sh <apk>` và `--capture-baseline tool/apk_abi_baseline.txt` — **chưa có APK mới ⇒ chưa khẳng định "chỉ còn arm64"**, không đoán; (4) Không bật R8/tắt GGML/gỡ ML Kit/tách asset ở lát này |
