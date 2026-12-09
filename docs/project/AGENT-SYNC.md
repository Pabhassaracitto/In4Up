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
| `TTS-001-VOICE-FOLDER` | *(chưa cấp)* | **VieNeu**: mẫu thu âm đọc sai + thư mục nhiều mẫu chỉ hiện 1 dòng + tối ưu UI đặt tên/tạo giọng/thêm mẫu | 🟠 **ĐÃ CÓ QUYẾT ĐỊNH — đọc mục "OWNER ĐÃ QUYẾT" trong prompt rồi làm, KHÔNG hỏi lại** — prompt: `docs/Bangiao/PROMPT-4-VIEC-2026-12-09.md` | — | — | mục Lỗi 2 cần owner quyết: 1 thư mục = 1 giọng hay nhiều giọng |
| `AI-001-CHAT-DEPTH` | *(chưa cấp)* | **Chat AI**: 3 chế độ trả lời (ngắn/cân bằng/chuyên sâu) + chuyển MODEL trong cùng API trước khi chuyển API | 🟡 **chờ nhận** — prompt cùng file | — | — | cần owner chọn mặc định chế độ + có cần "Hỏi tôi" khi chuyển |
| `WEB-001-RECENT-SITES` | *(chưa cấp)* | **Web**: lịch sử web gần đây + chọn web đang mở để thêm vào thư mục có sẵn hoặc tạo thư mục mới | 🟡 **chờ nhận** — prompt cùng file | — | — | — |
| `DICT-002-EUDIC-PARITY` | *(chưa cấp)* | **Từ điển**: đối chiếu màu + bố cục với bản gốc trong Eudic (2 ảnh owner gửi) | 🟡 **chờ nhận** — prompt cùng file | — | — | nền đen của Eudic là theme hệ thống, KHÔNG phải yêu cầu |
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
| — | `arena/ec1978f1-in4up` | **MASCOT-LIPSYNC-001** — sửa toàn diện khớp miệng 6 diện mạo (gồm Mitta áo trắng) theo 2 review Gemini: ADR-0100, brand `In4Up` (không `IN4UV`), EN/VI từng từ + prosody/stress, rig theo IPA, neo từ & index sau co-articulation, clock sub-frame + `0.65×`, spline khóe môi/mày/chớp mắt/settle, mặt cắt X-Ray giải phẫu | ⏳ 15% — đã chốt ADR-0100 + khảo sát truy vết từng mốc giây; đang code domain/timing/render + regression test | `e4e3732` (chỉ docs) | chờ run CI trên nhánh | sandbox không có Flutter/Dart SDK (dùng CI oracle); `README*`, `KANBAN` sẽ gửi cổng 251e qua handoff + PR |
| — | `arena/ec1978f1-in4up` | **MASCOT-LIPSYNC-001** — sửa toàn diện khớp miệng 6 diện mạo (gồm Mitta áo trắng) theo 2 review Gemini: ADR-0100, brand `In4Up` (không `IN4UV`), EN/VI từng từ + prosody/stress, rig theo IPA, neo từ & index sau co-articulation, clock sub-frame + `0.65×`, spline khóe môi/mày/chớp mắt/settle, mặt cắt X-Ray giải phẫu | ⏳ 40% — đã push D1–D5 (brand `In4Up`, router EN/VI từng từ, core lexicon + diphthong/glide, rig theo IPA, C¹ coarticulation 7 kênh, pause/stress, clock sub-frame + `0.65×`, index/neo từ sau coarticulation) + 2 file regression test; `c5a50f0` vá 3 lỗi analyze của `1d72428`; đang làm TTS/ASR hook + UI + mesh/painter/X-Ray D6–D7 | `c5a50f0` | `c5a50f0` đang chạy; `1d72428` đỏ analyze do 3 lỗi type/const-set/identifier (đã vá); Design guard chỉ đỏ `README stats --check` (thuộc cổng 251e) | sandbox không có Flutter/Dart SDK (dùng CI oracle); `README*`, `KANBAN` sẽ gửi cổng 251e qua handoff + PR |
| `arena/ec1978f1-in4up` | **MASCOT-LIPSYNC-001** — sửa toàn diện khớp miệng 6 diện mạo (gồm Mitta áo trắng) theo 2 review Gemini: ADR-0100, brand `In4Up` (không `IN4UV`), EN/VI từng từ + prosody/stress, rig theo IPA, neo từ & index sau co-articulation, clock sub-frame + `0.65×`, spline khóe môi/mày/chớp mắt/settle, mặt cắt X-Ray giải phẫu | ⏳ 90% — đã cài đủ D1–D8 theo ADR-0100: brand `In4Up` một nguồn cho TTS/lip-sync/ASR (`IN4UV` không đánh vần), router EN/VI từng từ + core lexicon + VI Bắc (`uyê`, `ie/ye/uo` không dấu, `th[tʰ]`≠`θ`), rig theo IPA + C¹ coarticulation 7 kênh, prosody/neo từ sau coarticulation, clock sub-frame + `0.65×` + trả tốc độ/unduck sau `awaitLineFinished()`, mesh đối xứng 6 skin `0.18/0.72` + mày/tilt/scale + settle ≤220/200 ms + one-shot blink 3.6–6.0 s (`size≥76`), `SagittalOralGeometry` X-Ray hướng phải + manner interior, live/chat/scrubber + 3 file test (`sagittal_mesh_d6_d7_test` mới) + card_update/Bangiao + `HQ-001` gửi cổng 251e | `b49e83a` (+ bản vá case `kk · 3/3` & D8 docs) | `b49e83a` (run 48326864077): `Analyze full app` XANH; `MASCOT-001/002` còn fail (đã tự rà & đảo về đúng wire case `kk · 3/3`, chờ annotations cuối job để vá nốt nếu còn ca khác); `e0279db` (run 48323465982): `review-audio-regressions`, `build`, `web-build`, `Test hoà sắc`, `knowledge-`, `mlkit-language-`, `around-me-native`, `vocabulary-tools` xanh; `IMPORT-MODELS-001` đỏ nền sẵn trên cổng `3a310070`; `vocabulary-form-regressions` đỏ 2 ca `vocab_quick_save_forms_test` (xanh trên cổng, nhánh không chạm vocab/sheet/l10n); Design guard đỏ `README stats --check` thuộc cổng 251e | Sandbox không có Flutter/Dart SDK (CI là oracle; local delims/import/const/nullable guard + `design_lint`, `dart_glass_lint`, `gen_tab_palette --check`, `gen_design_preview --check` đều pass); số đo README tại nhánh: lib `1121` file / `472,909` dòng, test `570`, ADR `125`, `665 files` — đã gửi cổng 251e qua `docs/handoff/HQ-001-refresh-readme-stats-sau-merge-mascot-lipsync.md`; chưa đóng thẻ cho tới khi QA thiết bị thật 6 skin & `0.65×/1.25×`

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
