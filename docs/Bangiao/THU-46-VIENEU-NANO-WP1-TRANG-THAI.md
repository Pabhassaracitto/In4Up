# THU-46 / VIENEU-NANO-001 — WP1 trạng thái

Cập nhật: 2026-12-26 (UTC). Nhánh: `arena/2aac3558-in4up`. Cơ sở WP0: `020e581`.

## 1. Quyết định của HUB (nguồn duy nhất)
Tất cả quyết định dưới đây nằm trong PR #402, không có nguồn nào khác:
- 06:19 UTC: HUB nêu chưa có quyết định Go/No-Go bằng văn bản cho WP1; yêu cầu sửa câu “HUB đã duyệt” không có nguồn; tạm dừng WP1 và không phân phối model khi license chưa xác minh.
- 07:06 UTC: HUB chưa cấp Go cho WP1; chưa cho tải trọng số từ nguồn chưa xác minh.
- 07:11 UTC: HUB đọc model card chính chủ (`pnnbao-ump/VieNeu-TTS-v3-Nano`) và báo có tuyên bố Apache-2.0 cho graph, config, constants và preset.
- 07:18 UTC: **GO CÓ ĐIỀU KIỆN cho spike WP1** (nghiên cứu/tích hợp thử, không phải nghiệm thu hay duyệt phát hành). Điều kiện: pin revision và chứng cứ license/NOTICE; không commit weights vào Git; không nhúng model trong APK; không tự tải khi mở app; Turbo vẫn mặc định.

Căn cứ: https://github.com/Pabhassaracitto/In4Up/pull/402#issuecomment-8087335952 (07:11) và comment 07:18 trên PR #402.

## 2. Kiểm chứng do agent thực hiện (2026-12-26)

| Mục | Kết quả | Mức xác minh |
|---|---|---|
| Model card HF chính chủ | Đọc được qua công cụ fetch: mục “Usage Rights & Licensing FAQ” và phần License ghi Apache-2.0 cho toàn bộ artifact, gồm graph, config, constants và preset. | ✅ Đã đọc trực tiếp nội dung trang. **Chưa đối chiếu revision/commit cụ thể.** |
| Mâu thuẫn trong model card | Phần giới thiệu ghi “6 built-in preset voices”, bảng ghi 11. Default ghi **Adam**, còn catalog `voices_v3_nano.json` của `pnnbao97/VieNeu-TTS@2e3532fd` ghi default **Minh Quân**. Card ghi `constants.npz`; release mirror có `constants.json` (đã chuyển đổi). | ✅ Đã thấy mâu thuẫn. Chưa xác định bản nào đúng. |
| Truy cập `huggingface.co` từ sandbox | Không kết nối được (exit 35). Không tải được graph từ HF. | ❌ Chưa xác minh được tệp thật. |
| Gói mirror `hieuka001/sachnoi-offline` tag `vieneu-nano-v1` | Repo license: **none** (GitHub không nhận diện license; mô tả release ghi Apache-2.0 nhưng đây là lời tự khai). Release có 7 tệp, digest SHA-256 theo API GitHub: `config.json` `3762f171…`, `constants.json` `6f4b9a49…`, `voices_v3_nano.json` `2ca4cbf4…`, các graph đều có digest. | ⚠️ Chỉ đọc được metadata API. Tải tệp bị chặn: redirect tới `objects.githubusercontent.com` không kết nối được. **Chưa tải, chưa kiểm digest thực tế.** |
| sea-g2p | Repo `pnnbao97/sea-g2p` license **Apache-2.0**; commit `dae5ca8` tồn tại (2026-09-23); PyPI `sea-g2p` 0.13.0 ghi Apache Software License. | ✅ Đã xác minh metadata. Chưa kiểm tương thích với Nano. |
| Parser catalog Nano (`packages/in4up_stt/lib/tts/vieneu_nano_catalog.dart`) | Đã viết và có test fixture tổng hợp (`test/tts/vieneu_nano_catalog_test.dart`). Không gọi từ app, không đưa vào assets. | ⚠️ **Chưa chạy test** (sandbox không có Flutter/Dart). Chờ CI đúng SHA. Chưa nghiệm thu. |

## 3. Chưa làm được / chưa đo
- **Spike ONNX 16 bước**: chưa chạy được vì không có graph (HF và objects.githubusercontent.com không truy cập được). Không khẳng định Nano 16 bước hoạt động.
- **Nano 8 bước + sway −1**: chưa kiểm. Chỉ đổi tham số trên cùng graph theo model card; chưa có bằng chứng từ chạy thật.
- **Kích thước**: model card ghi ~280 MB khi chạy; mirror metadata cộng ~282 MB cho 4 graph. Chưa xác minh bằng tệp thật.
- **ORT arm64 AAR, ABI, chi phí tích hợp**: chưa đo.
- **RTF, chất lượng, WAV 24 kHz, VieneuSpeedStats trên Android**: chưa đo (không có thiết bị và SDK). Số trong model card (RTF 0.22/0.11) là số của tác giả trên một CPU desktop, không phải số của dự án.
- **Đồng bộ**: lịch sử nhánh đã được fast-forward về `23bccce`; không force-push.

## 4. Việc tiếp theo
1. Sandbox không kết nối được HF hay objects.githubusercontent.com. Cần Owner/HUB cung cấp tệp hoặc mở đường mạng để agent tải và kiểm digest.
2. Khi có tệp: xác nhận revision, so sánh `constants.json` với `constants.npz`, và chạy spike Python `onnxruntime` trên Linux (PyPI có thể truy cập) để xác minh graph 16 bước trước khi làm Android.
3. Chờ CI đúng SHA cho parser; không gộp vào sản phẩm.
4. Giữ Turbo làm mặc định. Không đổi `kVieneuDefaultVoiceId`.

## 5. Cập nhật 2026-12-31 — phản hồi HUB 2026-12-30 (SHA `2459365`)

Nguồn: comment HUB 2026-12-30T20:08:43Z trên PR #402. HUB xác nhận fixture/parser tách namespace có giá trị; **chưa nghiệm thu WP1**, chưa nối runtime, Turbo vẫn mặc định.

**CI tại `2459365`** (workflow `App Analyze + Locale Test (wide oracle)`, run `52113935658`): thất bại.
- Nguyên nhân đã truy được: bước `Bản sao agent-kit khớp bản thật` đỏ vì `tool/test_ma_viec_guard.py` khác `tool/agent-kit/test_ma_viec_guard.py`.
- Lệch này **đã có sẵn ở commit nền `8c60917`**, không do nhánh này gây ra. Mọi nhánh dựa trên nền này sẽ đỏ ở bước đó. Đây là file thuộc cổng; agent không tự sửa. Cách sửa do HUB quyết định.
- Các bước test Nano chạy sau bước đỏ này, nên chưa có bằng chứng test Nano đã chạy hay đã qua.

**Test cần nối vào lane thực** (HUB xử cổng): `test/tts/vieneu_nano_catalog_test.dart`, phụ thuộc `packages/in4up_stt/lib/tts/vieneu_nano_catalog.dart`.

**Không chạy được trong sandbox:**
- Flutter/Dart SDK: không có trên PyPI, npm hay host được phép (đã kiểm 2026-12-31).
- Tải graph: `huggingface.co` và `objects.githubusercontent.com` không kết nối được (đã kiểm 2026-12-31). Không có spike ONNX 16/8 bước, revision/checksum thật, RTF hay Android.

**Kết luận:** WP1 chưa đủ điều kiện nghiệm thu trong đợt beta này nếu chỉ dựa vào nhánh này. Cần: (1) HUB xử lý lệch agent-kit trên nền để cổng không còn đỏ; (2) Owner cung cấp tệp graph Nano hoặc mở đường mạng tới HF/objects; (3) máy/CI có Flutter để chạy test parser và đo Android.

## 6. HUB cập nhật bằng chứng parser sau đồng bộ

Các ghi chú trước về test chưa chạy chỉ phản ánh thời điểm ghi. Head `1fae195862a789d24c699dc7421aaa4c67a64441`, run `53039896972`, job `164236529118`: bước bản sao agent-kit, `VIENEU-NANO-001 — parser catalog regression` và Analyze full app đều success. HUB nhập chọn lọc parser, test và báo cáo để dùng như **contract thử nghiệm độc lập**, không nối runtime. Test dùng fixture tổng hợp; chưa chứng minh tương thích catalog thật đã pin hay quy tắc id trên mọi hệ tệp. Default Adam theo yêu cầu owner phải được giữ khi tích hợp thật, không rút mặc định sản phẩm từ fixture Minh Quân.

Đây không phải nghiệm thu WP1/model, không chứng nhận graph 16/8 bước, license artifact thực, hiệu năng/chất lượng hoặc Android. Turbo vẫn mặc định, không tải/đóng gói weights. WP1 tiếp tục ở PR #402; chỉ hoàn tất khi đủ điều kiện THƯ-46, gồm đo `VieneuSpeedStats` trên thiết bị ≥3 mẫu/profile ≥1s và hồi quy Turbo/clone. Cổng phải chạy lại test trên cây hợp; kết quả trên head nhánh không tự chứng minh cây hợp.

## 7. Onas và spike Nano host — bước tiếp theo cho beta

HUB kiểm [Onas Audio](https://github.com/HoaPham98/Onas-Audio) `a0175b8908f3772159b4bf2495e57b2ddca72005`: README ghi VieNeu Turbo/audio.cpp; tìm `nano`, `vector_estimator` trong mã tracked không tìm thấy tích hợp Nano. GitHub không ghi license repo, không sao chép mã Onas. Điều này chỉ nói về revision đã kiểm, không khẳng định mọi nhánh/bản của Onas.

Đã bổ sung `tool/vieneu_nano/spike.py`, dùng API upstream [pnnbao97/VieNeu-TTS](https://github.com/pnnbao97/VieNeu-TTS) `63aead5deb7b21c1301c6e4dcd6be1edf19a1bbb`, nguồn model đã chuẩn bị cục bộ, 16 bước mặc định và Adam; ghi WAV + metadata/hash, không tự tải. Ba unit test host dùng mock, và có kiểm fail đúng khi thiếu graph: không chứng minh đã synth thật. Chưa có graph trong sandbox, chưa thử ONNX thật, không có Android runtime/đường chọn trong app. Tiếp tục WP1; chất lượng và tốc độ Android gom kiểm trong beta chung, không đòi QA riêng. Giữ Turbo mặc định, không đưa weight vào Git/APK.

## 8. Lõi Kotlin Nano — chuẩn bị Android

Đối chiếu [vinext-voice PR #2](https://github.com/BachDaThan/vinext-voice/pull/2), head `56f596a97958c1b05ca6f55a3862470a543de042`: repo MIT, job [nano-model 51369682718](https://github.com/BachDaThan/vinext-voice/actions/runs/51369682718/job/158712432321) xanh; có parity Kotlin/Python trên model thật trong CI upstream. Đó không chứng minh code In4Up đã chạy.

Nhập phần lõi Kotlin vào `tool/vieneu_nano/android_runtime`, giữ license/NOTICE, thay package và khởi tạo ORT CPU; có test đồ thị giả, workflow JVM độc lập. Model card chính chủ revision `58743fbdfbc6675cfdbe7b6f6d75489660cb16d9` có metadata LFS của bốn graph và constants ở `MODEL-REFERENCE.md`; chưa tải hay xác minh file thực tại sandbox. Chưa gắn lõi vào APK: cần tích hợp Android ORT/ABI, G2P, cấp model theo consent, catalog giọng và routing, test synth thật. Không coi là Nano đã chạy trong beta; Turbo giữ mặc định và QA Android sẽ gom đợt beta chung.

## 9. Kiểm tệp chính chủ trong CI

Nhận manifest năm file từ PR #402 commit `5134e511`: bốn graph và `constants.npz`, ghim URL revision và SHA-256 LFS chính chủ; HUB thêm `tools/verify_nano_manifest.py`, test và workflow `verify-nano.yml`. `config.json` kiểm riêng bằng Git blob ID `28775f73b90821ca586215eedc7c20be83d02ee3` và độ dài 2927 bytes; CI in SHA-256 đo được sau khi blob khớp, không nói nguồn đã công bố SHA-256 đó. Workflow tải vào thư mục tạm, không upload/commit model, chỉ cho phép đúng năm URL và digest đã ghim.

Test verifier cục bộ dùng fixture, không chứng minh download hay inference; chờ kết quả workflow trên đúng SHA cổng. Lõi Android vẫn chưa gắn vào app; test checksum không thay việc nối G2P/installer/routing và kiểm QA beta chung.

## 10. Cập nhật 2026-12-31 — đồng bộ base `28cbd50a` và trạng thái đường Android

**Đồng bộ**: nhánh đã merge base `arena/01a0251e-in4up` (`28cbd50a`) bằng merge commit, không rebase và không force-push (rebase nhánh đã đẩy lên sẽ buộc phải force-push). Xung đột duy nhất là tệp này; đã giữ bản của base (có mục HUB).

**Bằng chứng CI đã có, và giới hạn của nó**:
- Run `53052118092` (`VieNeu Nano Android core (JVM)`, head `28cbd50a`) thành công. Đây là test JVM của lõi Kotlin với **graph giả (mock)**. Không phải tổng hợp thật, không chứng minh model, APK hay Android.
- Parser/test catalog Nano đã có trên base, nội dung trùng với nhánh.

**Đường Android còn thiếu** (theo README của `tool/vieneu_nano/android_runtime`): nối G2P (sea-g2p), model installer có consent/dung lượng/checksum/tiến độ/hủy, chọn giọng trong namespace `nano/<id>`, định tuyến phát, đóng gói ORT theo ABI, lifecycle và cache. Hiện **không thể chọn Nano trong beta**.

**Hai quyết định chưa có đáp án từ owner/HUB**:
1. Giọng mặc định: HUB yêu cầu giữ **Adam** khi tích hợp thật; catalog upstream `voices_v3_nano.json` (`pnnbao97/VieNeu-TTS@2e3532fd`) ghi default **Minh Quân**. Cần chốt trước khi viết installer/voice picker.
2. Nguồn catalog giọng và graph để tải on-demand: graph chính chủ (revision `58743fbd…`, LFS SHA-256 trong `MODEL-REFERENCE.md`) chưa tải được từ sandbox; checksum đó chưa đối chiếu với tệp thật.

**Chưa làm trong lượt này**: không nối Flutter/routing (không có Flutter SDK để build), không tải graph (mạng chặn), không đo Android. Không đổi Turbo mặc định.

## 11. Quyết định owner — 2026-12-31

- **Giọng mặc định Nano: Adam** (owner chọn sau khi được hỏi lại; "Thiền Minh Đức" không có trong catalog Nano 11 giọng, gần nhất "Thiền Tâm Đức" chỉ có ở Turbo). Khi tích hợp thật, mặc định Nano phải là `nano/Adam`, **không** lấy `default_voice` của file upstream (Minh Quân). Parser hiện tại đọc `default_voice` từ file; cần ghi đè khi nối app.
- **Nguồn graph**: owner chọn mở mạng tới HF/objects. Kiểm lại 2026-12-31: **vẫn không kết nối được** (exit 35) từ sandbox. Chưa tải được graph, chưa đối chiếu checksum. Chờ owner mở đường mạng hoặc cung cấp tệp.
- **Chưa làm trong lượt này**: G2P, installer, chọn giọng trong app, định tuyến phát, đóng gói ORT, lifecycle/cache. Lý do: không có Java/Gradle/Dart/Flutter trong sandbox; Maven Central và Google không kết nối được; không có tệp graph. Các phần này cần môi trường có mạng và SDK, hoặc CI.
- Turbo vẫn là mặc định. Nano chưa có trong beta.

## 12. Xác minh model trên head PR — 2026-12-31

- Nhánh PR đã merge base `0d54fc01` (workflow `verify-nano.yml` và manifest `tools/nano_graphs.txt`), head hiện tại `cf3d56a6`.
- Workflow `VieNeu Nano — kiểm model ghim`, run `53083156863` trên head PR: **success**. Đã tải bản chính chủ và đối chiếu bytes, SHA-256 (4 graph + `constants.npz`) và Git blob ID của `config.json`.
- Run này được xác nhận trên head PR, không chỉ trên base.
- Chưa làm: G2P (sea-g2p), installer trong app (consent, dung lượng, tiến độ, hủy), chọn giọng `nano/Adam`, định tuyến phát, đóng gói ORT theo ABI, lifecycle/cache. Các phần này cần test Flutter/Android trong CI và chưa bắt đầu.
- Nano chưa có trong beta; Turbo vẫn là mặc định.

## 13. Lát installer và mặc định Adam — 2026-12-31 (SHA `55d4b8d4`)

- **Installer thuần** (`packages/in4up_stt/lib/tts/vieneu_nano_install_plan.dart`): quyết định consent → manifest → checksum ghim → dung lượng (kèm biên 64 MiB); kiểm SHA-256 và Git blob ID; tiến độ kẹp [0,1]; token hủy. Không mạng, không ghi tệp.
- **Mặc định Adam**: `parseVieneuNanoCatalog(source, preferredDefault: 'Adam')` ghi đè `default_voice` upstream; nếu Adam không có trong catalog thì ném lỗi, không rơi về Minh Quân.
- **Test**: `test/tts/vieneu_nano_install_plan_test.dart` (mới) và `test/tts/vieneu_nano_catalog_test.dart` (thêm 3 ca Adam). Vector băm lấy từ `sha256sum` và `git hash-object`.
- **CI trên `55d4b8d4`**: bước `VIENEU-NANO-001 — parser catalog regression` **success** (chạy `vieneu_nano_catalog_test.dart`, kể cả ca Adam). Bước agent-kit **success**.
- **Chưa được CI chạy**: `vieneu_nano_install_plan_test.dart`. Gate chỉ chạy đúng file catalog; HUB cần thêm file này vào cổng để nó thành bằng chứng.
- Job `vocabulary-form-regressions` đỏ trên head PR. Nhánh này không đổi file nào thuộc vocabulary; nguyên nhân chưa xác định (log không tải được).
- Chưa làm: G2P, nối installer vào app, chọn giọng trong UI, định tuyến phát, ORT theo ABI, lifecycle/cache.

## 14. Theo phản hồi HUB 2026-01-01 — merge 251e và chạy lại CI (SHA `438055f1`)

- Merge base `251e` tại `f6154441` (cổng Nano chạy cả parser và installer; bản sửa đồng hồ vocabulary). Nhánh PR ở `438055f1`.
- Run `53139074316` trên `438055f1`: **success**, gồm: `VIENEU-NANO-001 — parser catalog regression` (chạy cả `vieneu_nano_catalog_test.dart` và `vieneu_nano_install_plan_test.dart`), bước agent-kit, và `vocabulary-form-regressions` (trước đó đỏ, nay xanh).
- `Docs stats guard` (run `53139078075`) **đỏ** trên head mới; thuộc cổng README, chưa đụng tới. HUB xử.
- Bằng chứng chỉ cho lát thuần (installer, parser). Chưa có APK, synth thật, G2P, chọn giọng UI, định tuyến phát, ORT theo ABI, lifecycle/cache.

## 15. Phạm vi đã chốt: Nano tách rời, chỉ tiếng Việt — ghi nhận người dùng (chưa nghiệm thu)

- **Tách rời**: Nano không nằm trong APK và không nằm trong bản beta mặc định. Người dùng tải hoặc import khi cần, sau khi đồng ý. Piper vẫn là đường cho quốc tế.
- **Chỉ tiếng Việt** trong phạm vi hiện tại.
- **Trạng thái spike: chưa đạt.** Chưa có bằng chứng chạy 16 bước trên ORT arm64 và chưa đo RTF/chất lượng trên Android (WP4). Không hứa thời gian thực.
- **Cách kiểm model hiện tại**: không dùng script trên máy người dùng (điện thoại Android không chạy Python). Kiểm model được làm bởi workflow `VieNeu Nano — kiểm model ghim` (`verify-nano.yml`) trên runner CI, tải từ HF ở revision ghim và đối chiếu SHA-256/Git blob. Run `53083156863` trên `cf3d56a6`: success.
  - Kiểm trên điện thoại cần làm trong app (bước import và kiểm checksum). Logic kiểm checksum đã có dạng thuần Dart trong `vieneu_nano_install_plan.dart`, nhưng **chưa nối vào UI**, chưa có màn hình import, và chưa build APK để thử.
  - Nguồn ưu tiên (HF `pnnbao-ump/VieNeu-TTS-v3-Nano`) vẫn chưa kiểm được: cần ghi commit hash và license ở revision đó.
- **ORT**: là engine, không phải model. **Người dùng đồng ý** (ghi nhận từ tin nhắn của người dùng; chưa có xác nhận của owner/HUB): ORT đi như thành phần riêng, chỉ tải khi người dùng bật Nano, không nằm trong APK chính.
- **Chưa làm trong lượt này**: ORT theo ABI, G2P, installer trong app, chọn giọng UI, định tuyến phát, lifecycle/cache. Sandbox không có Flutter/Gradle/Android; mọi test Dart chỉ chạy được qua CI.
- **Kiểm đã chạy**: không có test mới trong lượt này. Đã gỡ `tool/vieneu_nano_verify.py` và test của nó vì `tool/*.py` là file của cổng (`tool/nam_cham.txt`), thêm file mới ở đó làm cổng Nam châm đỏ. Không khẳng định kết quả nào từ script đó.
- Không thay đổi Turbo mặc định, không thay đổi cổng gate (README, AGENT-SYNC, KANBAN, pubspec, l10n).

## 16. CI tại SHA `81fda229` — 2026-01-01

- Commit `81fda229` gỡ script `tool/*.py` mới (cổng Nam châm khóa `tool/*.py`) và sửa báo cáo. Không đổi mã app.
- Kết quả run trên `81fda229`:
  - **success**: PR danh tính, Nam châm (chỉ cổng được ghi), Design guard, Listen queue regression tests, App Analyze + Locale Test (gồm `VIENEU-NANO-001 — parser catalog regression`, `BETA-1.29.0 / L6 — VieNeu native engine contract`, `PSRC-183..186`).
  - **failure**: `Docs stats guard` — bước `Check README stats`. Đây là cổng README (file gate-owned, không sửa trong nhánh này). Lỗi này đã có trước đó; HUB xử lý.
- Kiểm model: workflow `VieNeu Nano — kiểm model ghim` (`verify-nano.yml`) đã success trên `cf3d56a6` (run `53083156863`). Chưa chạy lại trên `81fda229` vì không đổi đường dẫn nó theo dõi.
- Chưa làm: đóng gói ORT module, installer UI, import trên điện thoại, chọn giọng, routing, lifecycle/cache. Lý do: phụ thuộc quyết định đóng gói và chỉ kiểm được qua CI Android.
- Chưa đạt: spike Nano 16 bước trên ORT arm64, RTF và chất lượng trên Android. Không có bằng chứng nào cho các mục này.

## 17. Chặn đóng gói ORT theo cách tải-khi-cần — 2026-01-01

- Thiết kế đã chốt với người dùng: ORT là thành phần riêng, chỉ tải khi bật Nano, không nằm trong APK chính.
- **Vấn đề chính sách**: Google Play cấm app tải mã thực thi (dex, JAR, `.so`) từ nguồn ngoài Google Play. Ngoại lệ chỉ áp dụng cho mã chạy trong máy ảo hoặc trình thông dịch. Nguồn: Play Console Help, "Device and Network Abuse" (support.google.com/googleplay/android-developer/answer/16559646). Vì vậy **không được tải `libonnxruntime.so` từ HF/GitHub** nếu bản phát hành đi qua Play.
- **Không bị chặn**: tải tệp dữ liệu model (graph `.onnx`, JSON, npz) sau khi có consent và kiểm checksum. Chính sách ở trên nói về mã thực thi, không phải dữ liệu. Graph ONNX là dữ liệu đầu vào cho ORT; cần xác nhận lại với HUB nếu coi đây là mã.
- **Các lựa chọn** (chờ owner quyết định):
  1. ORT là **dynamic feature module** do Play giao khi người dùng bật Nano (Play Feature Delivery). Cần app bundle và Play Core. Đây là đường hợp lệ với Play.
  2. Beta phát hành ngoài Play (APK sideload). Khi đó cấm nói trên không áp dụng cho Play, nhưng phải ghi rõ đây không phải bản Play.
  3. ORT nằm trong APK chính. Vượt ngân sách size guard (+5%, khoảng 10,3 MB trên baseline arm64 205 337 122 byte). Chưa đo kích thước AAR; Maven Central không kết nối được từ sandbox.
- **Chưa làm**: không viết module ORT, không sửa Gradle, không thêm bước CI đo kích thước (thư mục `.github/workflows/` là file cổng, cần HUB/owner).
- Trạng thái spike 16 bước, RTF, chất lượng trên Android: không đổi. Chưa đạt, chưa đo.

## 18. Quyết định phát hành: ngoài Play trước — 2026-01-01

- **Người dùng chọn** (tạm thời chưa có tài khoản tải lên Google Play): beta phát hành **ngoài Play** (APK sideload). Khi lên Play, phải xem lại mục 17: tải `.so` khi cần không được phép trên Play. Ghi nhận từ tin nhắn của người dùng; chưa có xác nhận chính thức của owner/HUB.
- **Hệ quả**: ORT tải khi bật Nano là phương án khả thi cho beta ngoài Play. Vẫn phải ghim nguồn và SHA-256 của `libonnxruntime.so` arm64. Khi có Play, phải chuyển ORT sang dynamic feature module hoặc đưa vào APK chính.
- **Điều còn thiếu để làm ORT**:
  1. Chọn nguồn `.so`: thường là AAR chính thức `com.microsoft.onnxruntime:onnxruntime-android` (phiên bản ghim), lấy `jni/arm64-v8a/libonnxruntime.so`. Sandbox không kết nối Maven Central, nên chưa tải được, chưa đo kích thước, chưa ghim SHA.
  2. Ghim SHA-256 cần CI có quyền tới Maven. Bước này là việc thêm vào workflow, thuộc file cổng (`.github/workflows/*`) nên cần HUB/owner thực hiện.
  3. Màn hình consent, tiến độ, hủy và import trên điện thoại: chưa làm.
- Trạng thái spike 16 bước, RTF, chất lượng Android: không đổi. Chưa đạt, chưa đo.

## 19. Điều chỉnh sau kết quả ORT trên base `251e` — 2026-01-01

- Đã kiểm lại trên nhánh nền: CI `53179225533` **success** trên `24809ca3` (head `251e`), workflow `VieNeu Nano — kiểm model ghim` và job kiểm AAR ORT 1.20.0. Đây là CI trên `251e`, không phải trên nhánh này.
- Tệp `docs/Bangiao/THU-46-ORT-REFERENCE-001.md` chỉ có trên `251e` (`24809ca3`), chưa có trên nhánh này. Số liệu trong đó (AAR 27.867.924 byte; `libonnxruntime.so` arm64 17.571.160 byte; `libonnxruntime4j_jni.so` 915.968 byte) do CI báo cáo; tôi chưa đối chiếu byte.
- **APK beta 1.41.1-beta.1 đã có `lib/arm64-v8a/libonnxruntime.so` (22.249.552 byte)**, theo báo cáo đó. Byte khác AAR 1.20.0.
- `packages/in4up_stt/pubspec.yaml` khai báo `sherpa_onnx: ^1.13.6`. Nguồn ORT trong APK **chưa xác định**; giả thuyết hợp lý là plugin sherpa đóng gói ORT riêng. Chưa kiểm chứng.
- Hệ quả: **mục 17–18 về "tải ORT riêng" cần xem lại.** Trước khi tải thêm runtime, phải xác định: (a) ORT trong APK từ đâu và phiên bản nào; (b) lõi Nano dùng API Java `ai.onnxruntime` (1.20.0) có tương thích với `libonnxruntime.so` của sherpa không (API C và JNI khác nhau); (c) có xung đột khi nạp hai bản ORT không.
- Đề xuất tạm thời: **không tải hay ghim `.so` mới** cho đến khi (a)–(c) được kiểm trên CI. Nếu phải thêm runtime, vẫn cần owner xác nhận lại đường phát hành.
- Trạng thái spike 16 bước, RTF, chất lượng Android: không đổi. Chưa đạt, chưa đo.

## 20. Nguồn ORT trong APK beta — kết quả đối chiếu (ghi nhận từ nhánh nền 251e) — 2026-01-01

- Tài liệu `docs/Bangiao/THU-46-ORT-REFERENCE-001.md` trên `251e` (commit `854fe987`) ghi: `pubspec.lock` khóa `sherpa_onnx_android_arm64` **1.13.8**; archive pub.dev có SHA-256 `29db5572…` khớp lockfile; sau `llvm-strip --strip-unneeded` (NDK 28.2.13676358), `libonnxruntime.so` trùng byte với APK beta.
- CMake upstream `v1.13.8` tham chiếu ORT **1.28.2**; binary chứa chuỗi phiên bản đó. **Chưa gọi API kiểm phiên bản trên Android.**
- Run CI được dẫn (`53181483862`) có trạng thái success, nhưng `headSha` của run là `b016fc6b`, không khớp head `251e` hiện tại. Cần HUB đối chiếu lại nếu dùng làm bằng chứng.
- Nhánh này **chưa** kiểm lại các số trên bằng tay (sandbox không tải được gói pub.dev hay APK).

**Kết luận cho Nano:**
- Lõi Nano hiện dùng API Java `ai.onnxruntime` của ORT 1.20.0 (`tool/vieneu_nano/android_runtime`). Runtime trong APK là ORT 1.28.2 qua Sherpa, và Sherpa không mang theo lớp Java `ai.onnxruntime` (chưa kiểm). Hai bản không tương thích cho đến khi có bằng chứng ngược lại.
- Tên `libonnxruntime.so` trùng nhau: thêm AAR 1.20.0 vào APK sẽ tạo xung đột file hoặc ghi đè runtime của Sherpa.
- Ba hướng: (a) viết lại lõi Nano bằng ORT C API dùng chung runtime Sherpa, (b) nâng AAR Java lên đúng phiên bản 1.28.x và kiểm xung đột, (c) tách Nano ra module riêng có runtime riêng. Chưa chọn; cần thử nghiệm trên CI.
- Không tải hay ghim `.so` mới cho đến khi chọn được hướng.
- Trạng thái spike 16 bước, RTF, chất lượng Android: không đổi. Chưa đạt, chưa đo.

## 21. Quyết định kiến trúc ORT: hướng (a) — dùng chung runtime Sherpa — 2026-01-01

- **Người dùng đồng ý** khuyến nghị: viết lại lõi Nano bằng ORT C API, dùng chung `libonnxruntime.so` đã có trong APK beta (Sherpa `1.13.8`, ORT `1.28.2` theo tài liệu). Không thêm AAR 1.20.0 vào APK. Ghi nhận từ tin nhắn của người dùng; chưa có xác nhận của owner/HUB.
- **Lý do**: tránh hai runtime ORT cùng tên `libonnxruntime.so`, không tăng kích thước APK, không cần tải thêm `.so`.
- **Việc còn lại (chưa bắt đầu)**, theo thứ tự có thể kiểm:
  1. Probe trên CI (cần HUB thêm bước, vì `.github/workflows/*` là file cổng): xác nhận `libonnxruntime.so` arm64 trong gói Sherpa 1.13.8 xuất `OrtGetApiBase` và chuỗi phiên bản 1.28.x (`nm -D`, `strings`). Nếu không có symbol này, hướng (a) không khả thi.
  2. Cầu nối C++ (NDK) gọi `OrtGetApiBase` qua `dlsym` trên thư viện đã nạp; không nạp lại. Cần header ORT C API đúng phiên bản; chưa có nguồn header đã ghim.
  3. Lõi Nano (16/8 bước, graph `text_encoder`, `duration_predictor`, `vector_estimator`, `codec_decoder`) chạy qua cầu nối. Test bằng graph thật trên CI, không dùng graph giả làm bằng chứng tổng hợp.
  4. Nối vào Flutter qua platform channel, consent, import, chọn giọng: chưa làm.
- **Rủi ro mở**: Sherpa có thể build ORT với tùy chọn ẩn hoặc không export C API đầy đủ; phải kiểm ở bước 1 trước khi viết mã.
- Không tải hay ghim `.so` mới. Không đổi Turbo mặc định.
- Trạng thái spike 16 bước, RTF, chất lượng Android: không đổi. Chưa đạt, chưa đo.

## 22. Probe symbol ORT trong Sherpa arm64 1.13.8 — 2026-01-01

- Probe do HUB thêm trên `251e` (head `93ca93a7`, ancestor của `251e`). Run CI `53185138657` **success**, job `Probe C API trong ORT Sherpa arm64 (chỉ tham khảo)` **success**. Được xác nhận: metadata run khớp `93ca93a7`. Chưa đối chiếu nội dung log.
- Kết quả được báo cáo: gói `sherpa_onnx_android_arm64` 1.13.8 xuất dynamic symbol `OrtGetApiBase`.
- **Chưa chứng minh**: `dlsym` chạy được trên Android; header ORT C API tương thích; Nano inference thành công; không có xung đột khi nạp.
- Không thêm `.so` vào app. Turbo vẫn là mặc định. Nano để beta sau.
- Bước tiếp theo (mục 21, bước 2): cầu nối C++ gọi `OrtGetApiBase` qua `dlsym` trên thư viện đã nạp. Cần nguồn header ORT C API đã ghim cùng phiên bản, và cần quyết định của HUB về việc ai viết cầu nối này.
- Trạng thái spike 16 bước, RTF, chất lượng Android: không đổi. Chưa đạt, chưa đo.

## 23. Cầu nối ORT C API (bước 2 của mục 21) — 2026-01-01

- Thêm `native/tts_nano_ort/`: `nano_ort_loader.{h,cpp}` lấy `OrtApi` từ `libonnxruntime.so` đã nạp (`dlopen` `RTLD_NOLOAD` + `OrtGetApiBase`). Header ORT **v1.28.2** và LICENSE (MIT) ghim bằng Git blob ID, ghi trong `native/tts_nano_ort/README.md`.
- **Test host (Linux, sandbox)**: `g++ -std=c++17 -Wall -Wextra` biên dịch sạch; `loader_test` ĐẠT ở đường lỗi; ĐẠT với `libonnxruntime.so.1.28.0` từ PyPI (runtime báo 1.28.0).
- **Chưa kiểm**: Android thật (`RTLD_NOLOAD` trong namespace app); `GetApi` trên runtime của APK (Sherpa 1.13.8); lõi Nano dùng cầu nối; synth; RTF; chất lượng.
- Lưu ý: bản test PyPI là 1.28.0, không phải 1.28.2 ghi trong tài liệu Sherpa. Không suy rộng kết quả sang 1.28.2.
- Không thêm `.so` vào app. Turbo vẫn là mặc định. Nano để beta sau.

## 24. Sửa vòng đời handle trong cầu nối ORT — 2026-01-01

- **Lỗi đã sửa** (phát hiện từ phản hồi HUB): bản trước gọi `dlclose` cả khi thành công, nên `OrtApi` trả về có thể trỏ vào thư viện đã giải phóng. Bản mới giữ handle khi thành công và chỉ `dlclose` ở các đường lỗi (GetApi trả NULL, không có symbol).
- **Test vòng đời thêm**: sau khi lấy `OrtApi`, thư viện vẫn còn nạp (`RTLD_NOLOAD` thành công), và `CreateStatus`/`GetErrorMessage`/`ReleaseStatus` vẫn gọi được.
- **Kết quả host (Linux, ORT 1.28.0 từ PyPI)**: biên dịch sạch với `-Wall -Wextra`; ĐẠT 0 lỗi, gồm cả đường lỗi và đường vòng đời. Chỉ là host, không phải Android.
- **Chưa kiểm**: Android thật; giải phóng handle khi app dừng; thời điểm `dlclose` cuối cùng trong vòng đời app.
- Bước CI kiểm loader `55754650` do HUB thêm: chưa đối chiếu được trên nhánh này (commit không nằm trong lịch sử nhánh tại thời điểm kiểm). Chưa có kết quả CI của loader đã sửa.
- Không thêm `.so` vào app. Turbo vẫn là mặc định. Spike 16 bước, RTF, chất lượng: chưa đạt, chưa đo.

## 25. Giải phóng tham chiếu ORT và test owner đóng trước — 2026-01-01

- **Sửa lỗi rò tham chiếu** (nêu trong phản hồi HUB): bản trước giữ một tham chiếu `dlopen` mỗi lần acquire thành công và không có cách giải phóng. Nay `nano_ort_acquire` trả về `NanoOrtHandle*`, và `nano_ort_release` giải phóng đúng một lần; `nano_ort_release(NULL)` an toàn.
- **Test mới**: owner nạp thư viện rồi `dlclose` handle gốc **trước** khi gọi `OrtApi`; thư viện vẫn còn và `CreateStatus`/`GetErrorMessage`/`ReleaseStatus` vẫn chạy. Thêm acquire/release lần 2: tham chiếu lần 1 vẫn giữ thư viện.
- **Kết quả host (Linux, ORT 1.28.0 từ PyPI)**: biên dịch sạch `-Wall -Wextra`; ĐẠT 0 lỗi (đường lỗi + vòng đời). Không phải Android.
- **Chưa kiểm**: thư viện thật sự được giải phóng khi release hết tham chiếu (refcount toàn tiến trình, chưa kiểm đầy đủ); Android `RTLD_NOLOAD` trong namespace app; runtime APK.
- Không thêm `.so` vào app. Turbo vẫn là mặc định. Spike 16 bước, RTF, chất lượng: chưa đạt, chưa đo.

## 26. Sửa test lifecycle làm mất handle đầu — 2026-01-01

- **Lỗi trong test** (nêu trong phản hồi): ca "API version quá cao" dùng lại `&h`; `nano_ort_acquire` đặt `*out_handle = NULL` ngay đầu hàm, nên handle của lần acquire đầu bị mất trước khi release. Test cũ vì vậy không chứng minh được release đầy đủ.
- **Sửa**: ca lỗi dùng biến riêng `h_bad`/`api_bad`; thêm kiểm tra handle lần đầu còn hợp lệ trước khi release.
- **Kết quả host (Linux, ORT 1.28.0 từ PyPI)**: biên dịch với `-Wall -Wextra -Werror` sạch; ĐẠT 0 lỗi. Không phải Android.
- **Chưa kiểm**: CI trên commit sửa này (chưa có run); giải phóng thật sự của thư viện khi refcount về 0; Android; runtime APK; graph inference; chất lượng.
- Không thêm `.so` vào app. Turbo vẫn là mặc định. Spike 16 bước, RTF, chất lượng: chưa đạt, chưa đo.

## 27. Trạng thái CI sau 24631739 — 2026-01-01

- Run `53196843911` (VieNeu Nano — kiểm model ghim) trên `24631739`: **failure**. Job `Tải bản chính chủ và đối chiếu checksum` thất bại ở bước `Đọc chữ ký tensor của bốn graph Nano đã kiểm checksum`. Hai job `Probe C API…` và `Kiểm AAR…` ghi success.
- Log job không tải được từ sandbox (URL blob không kết nối), nên **nguyên nhân chưa xác định**. HUB đã thêm chẩn đoán và sẽ chạy lại.
- Run trên `254c0074` cũng thất bại ở cùng workflow (`53195656497`).
- Chưa có tên tensor, kích thước, hay kết quả loader trên CI của commit sửa test (`24631739`) từ job này.
- Chưa có kết quả Android, graph inference, synth, RTF, chất lượng.
- Không thêm `.so` vào app. Turbo vẫn là mặc định. Spike 16 bước, RTF, chất lượng: chưa đạt, chưa đo.

## 28. Lớp session ORT trên host (việc làm trong lúc chờ CI) — 2026-01-01

- Thêm `native/tts_nano_ort/nano_ort_session.{h,cpp}`: tạo session từ `.onnx`, chạy tensor float32 có tên, kiểm kích thước, giải phóng session/env/memory info.
- **Test host** với model tổng hợp `y = x + x` (không phải graph Nano), ORT **1.28.0** từ PyPI: ĐẠT 0 lỗi (đầu ra đúng `[2,4,6,8]`; sai kích thước và buffer nhỏ báo ERR_ARG).
- `-Wall -Wextra -Werror` sạch. AddressSanitizer báo 80 byte rò bằng `operator new` trong thư viện ORT (không symbol); mã của ta dùng `calloc`/`malloc` và không nằm trong báo cáo. Chưa xác định nguyên nhân trong ORT.
- **Chưa kiểm**: graph Nano thật và tensor I/O (job CI đỏ, mục 27); Android; `GetApi` trên runtime APK; chất lượng và RTF.
- Không thêm `.so` vào app. Turbo vẫn là mặc định. Spike 16 bước, RTF, chất lượng: chưa đạt, chưa đo.

## 29. Đặc tả pipeline suy luận Nano từ mã tham chiếu — 2026-01-01

Nguồn: `pnnbao97/VieNeu-TTS` tại `2e3532fd`, tệp `src/vieneu/v3nano.py` (đọc qua GitHub API, 510 dòng). Đây là **mã tham chiếu upstream**, chưa chứng minh tương thích với bộ graph của HF `58743fbd` hay bộ release; chưa chạy được vì không có graph thật trong sandbox.

**Đồ thị và tên tensor (theo mã tham chiếu):**
- `text_encoder`: vào `ids` (int), `style` → ra `ctx`.
- `duration_predictor`: vào `ctx`, `ctx_mask`, `spk` → ra `log_s` (thời lượng = exp(log_s)/speed, giới hạn `_MAX_CHUNK_SECONDS`, tối thiểu `_MIN_FRAMES` khung).
- `vector_estimator`: vào `x` [1,144,T], `t` [1], `ctx`, `ctx_mask`, `spk`, `style` → ra `v`. Cần thêm lượt không điều kiện (`_null_ctx`, `_null_mask`, `null_spk`, `null_style`) khi cfg > 0: `v = vu + cfg·(v − vu)`.
- `codec_decoder`: vào `x` → ra wav [1,1,N], kẹp [−1,1], cắt/fade, 24 kHz.
- Lịch Euler: `u = linspace(0,1,n+1)`, `tg = u + sway·(cos(π/2·u) − 1 + u)`, `x += (tg[i+1] − tg[i])·v`. Nano 16 bước, cfg 3.0, sway 0. Phương án 8 bước + sway −1 dùng cùng đồ thị và tham số của upstream.

**Phụ thuộc cần có trên Android:**
- `config.json`: vocab, `bos_id`, `eos_id`, `pad_id`, `flow_fps`, `group`, `ref_max_frames`, `emotion_tags`.
- `constants.npz` (mã tham chiếu đọc `null_spk`, `null_style`, `latent_mean`, `latent_std`, `latent_scale`). **Bộ release dùng `constants.json`, không phải `.npz`** — không dùng được trực tiếp; bộ HF ghim thì có `.npz`.
- Phonemizer `sea-g2p` (`encode_phones`): chưa có trên Android. Đây là việc G2P trong mục 21.
- Nhiễu khởi tạo `standard_normal` theo seed: numpy `default_rng` không tái tạo được bit-for-bit trên Android. Kết quả không so sánh từng byte được; chất lượng phải đánh giá riêng.

**Chưa làm:** lõi C++ dùng cầu nối (mục 23–28), bộ đọc `.npz`, G2P, nối lõi với UI và routing, ghi WAV, kiểm tra thực tế trên graph. Không có bằng chứng synth trên bất kỳ graph Nano nào.

- Không thêm `.so` vào app. Turbo vẫn là mặc định. Spike 16 bước, RTF, chất lượng: chưa đạt, chưa đo.
