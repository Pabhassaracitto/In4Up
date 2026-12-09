# Khảo sát & phương án tối ưu khớp miệng linh vật In4Up (2026-12-09)

- **Nhánh:** `arena/ec1978f1-in4up` (rẽ từ `251e` @ `a120ff171fc1a275f68a2b1ce9010573435b7eab`).
- **Đầu vào nghiệm thu:** 2 video Gemini gửi sau khi nộp nhân vật nam áo/hoodie trắng
  đeo tai nghe có mic (`mittaBodhiBoy` — `design/mascot/v3_ao_trang_DANG_DUNG.webp`,
  asset chạy thật `assets/icons/mascot_bodhi_boy_headset.webp`):
  - **Audit A (36.2 s):** chính diện / khung Streamer kèm nhãn `từ · [VISEME]`.
  - **Audit B (38.8 s):** mặt cắt lưỡi «Mặt cắt lưỡi» trong `MascotChatSheet` /
    `SaraLiveStageSheet`, nút «Luyện chậm 0.65×».
- **Quyết định kiến trúc:** [`ADR-0100`](../../docs/adr/0100-mascot-articulatory-accuracy-bilingual-prosody-and-xray-anatomy.md)
  (trong phạm vi ADR-0099: **2D mặc định, 0 dependency mới, 0 asset 3D bundle**).
- **Giới hạn môi trường:** sandbox **không có `flutter` / `dart` / `ffmpeg`**
  (chỉ `python3`, `node`). Mọi suy luận bên dưới đối chiếu trực tiếp mã nguồn;
  biên dịch & chạy test dùng **CI `App Analyze`** (`flutter test test/mascot/`).

---

## 1. Kết luận chuyên môn (ngắn gọn)

Vấn đề **không nằm ở một bức ảnh chân dung riêng lẻ** mà ở **bốn lớp dùng chung
cho cả 6 diện mạo**:

1. **Từ → âm vị (G2P / song ngữ / thương hiệu):** chọn **một** mapper cho cả câu;
   `PhonemeAnalyzer` xóa dấu tiếng Việt bằng `[^\w]`; `In4Up` & `worklist` bị đọc
   máy móc hoặc rơi vào `sil`; dấu trọng âm CMU bị vứt; nguyên âm đôi đứng yên.
2. **Âm vị → cơ mặt (rig):** chỉ tra `kVisemeRigTable` 15 mục, **bỏ qua hoàn toàn
   `ArticulatoryMeta`** ⇒ `/æ/`, `/ɛ/`, `/ə/`, `/e/`, `/h/` cùng một dáng `E`;
   `/i/=/ɪ/`, `/u/=/ʊ/`, `/ɑ/=/ʌ/`; tiếng Việt `ư` bị bè môi như `i`, `d` thành
   `[d]` thay vì `[z]` Bắc, `nh` thành `[ŋ]` ngạc mềm thay vì `[ɲ]` ngạc cứng.
3. **Định thời & đồng cấu âm (timing / co-articulation):**
   - `wordAnchors` chốt **trước** khi `Coarticulator` mượn tới 60 ms;
   - nhãn đang đọc tìm `indexWhere(viseme)` ⇒ luôn trúng **âm đầu tiên** cùng loại;
   - mọi ranh giới pha `50/50` với hàng xóm trên cả 7 kênh với cùng một hệ số ramp
     ⇒ âm cạnh `sil` bị bóp nửa độ mở, còn `Coarticulator` có thể rút hàng xóm còn **1 ms**;
   - `LipSyncClock` bật `Stopwatch` nội suy nhưng **quên tạo timer sub-frame**;
     `X-Ray` không có Ticker nên nhảy bậc mỗi ~200–300 ms;
   - nút `0.65×` trả tốc độ cũ ngay trong `finally` khi `speak()` mới chỉ **bắt đầu**
     phát (`just_audio.play()` bất đồng bộ) ⇒ âm thanh và đồng hồ môi lệch tốc độ.
4. **Kết xuất (mesh chính diện & mặt cắt X-Ray):**
   - Chính diện: mọi âm `tongueTip > .32` vẽ một oval hồng lớn gần như giống nhau;
     khóe trái `mouthAperturePath` bị cắt bằng dây cung thẳng (bất đối xứng trái/phải);
     chớp mắt kéo **chân mày xuống** (`+0.004*blink`), chu kỳ chớp cố định 3.6 s
     bắt đầu lại từ `elapsed=0` mỗi lần nói; xoay/phóng cả canvas làm nhòe mắt & mic tai nghe;
     dừng câu reset tức khắc về `rest` rồi **đứng hình hoàn toàn**.
   - X-Ray: chỉ có **2 đường ngang + 2 khối chữ nhật + 1 dải lưỡi phẳng**, bị thu nhỏ
     thêm `10%` padding mỗi cạnh; không môi, răng cửa, lợi/lồi lợi, ngạc cứng/mềm.

**Phương án tối ưu:** giữ nguyên hợp đồng `i4u.viseme.v1` & bảng 15 viseme đã khóa
test, mở rộng **tùy chọn tương thích ngược** (`phonemeIndex`, `wordIndex`, `stress`,
meta `voiced/labialized/glide`), tinh chỉnh rig theo **chính âm vị IPA**
(`refineRigForPhoneme`), đồng cấu âm theo **ms & độ trội từng kênh**, router song ngữ
**theo từng từ** + từ điển phát âm thương hiệu `In4Up` tại **một điểm nghẽn**
`TtsService.speechTextFor`, đồng hồ sub-frame thật + neo từ **sau** co-articulation,
và dựng lại mặt cắt giải phẫu tham số (môi – răng cửa – lợi/lồi lợi – ngạc cứng –
ngạc mềm/lưỡi gà – hầu – hàm dưới – khối lưỡi 3D) lái bằng cùng một rig liên tục.

---

## 2. Ma trận truy vết Audit A (chính diện / Streamer)

| Phát hiện Gemini (mốc ~) | Nguyên nhân gốc trong mã nguồn | Sửa theo ADR-0100 | Kiểm chứng |
|---|---|---|---|
| `Creator [OH]` (~2.0 s), `cause [AA]` (~10.6 s), `point [OH]` (~7.6 s) ra dáng cười/ngạc nhiên giống nhau | `eɪ` tĩnh `E`; `ɔ` dùng chung `oh`; `coarticulateTimelineRig` pha `0.5*(prev+curr)` với hàng xóm bè mở; `ɑ/ʌ` gộp `aa`; nhãn lấy viseme đầu tiên cùng loại | Tách `eɪ→e+ɪ`, `ɔɪ→ɔ+ɪ`, `oʊ→o+ʊ`; `refineRigForPhoneme` tách `/æ, ɛ, ə, e/`, `/ɔ, o/`, `/ɑ, ʌ/`; co-articulation bảo vệ `lipRound` & chỉ giảm nhẹ khi thật sự chuyển âm | `test/mascot/lipsync/bilingual_articulatory_test.dart` + `sara_portrait_mesh_test.dart` (độ tròn `OH/OU`, độ mở `AA`, bè `E/IH`) |
| `bài` (0.8–1.4 s), `be` (9.8 s), `bạn` (13.8–14.0 s), `một` (26.4–26.6 s) thiếu khép hai môi rõ | Câu song ngữ bị ép một mapper; khi rơi EN `bài→bi`, `một→mt`, `bạn→ban`; `PP` bị làm nhòe hai đầu & có thể mượn hàng xóm còn 1 ms | Router từng từ VI/EN; `PP` tấn công nhanh ~24–32 ms, giữ plateau `lipPress=1`; sàn hiến thời gian nguyên âm ≥45 ms / pause ≥80 ms; tách `iê/uô/ươ` & offglide ở `mapText` | Test VI `bài, be, bạn, một`: có `PP` đầu/cuối đúng vị trí, `một`: `PP → OH(ô) → DD(t)`, `bạn`: `PP → AA(a) → NN(n)`; test `PP` giữ ≥60 ms & hàng xóm không còn 1 ms |
| `of` (2.2 s, 11.0 s), `view` (8.2–8.8 s, 17.2–17.6 s), `suffering` (11.2–11.6 s) thiếu răng trên chạm môi dưới | G2P không có CMU sớm cho `of→ɑ` (bỏ `f`? `o→ɑ, f→f` cuối quá ngắn bị pha); `view`: G2P `v→v`, `ie→i` rồi `w` thiếu; `biteSlit` & răng trên bị oval lưỡi/môi che | Lexicon lõi khi CMU chưa nạp: `of→[ʌ, v]`, `view→[v, j, u]`, `suffering→[ˈs, ʌ, f, ɚ, ɪ, ŋ]`; trọng số `j/w/h` ngắn hơn nguyên âm thật; `FF` bảo vệ `lipBite=1`, vẽ răng cửa trên đặt lên đệm môi dưới | Test `of/view/suffering` có `FF` đúng thứ tự, không có `sil` giữa từ; `FF` ≥60 ms; mesh `biteSlit` mở khe mảnh & painter vẽ răng–môi |
| `this` (7.4 s), `s/z`, `ch/tr` thiếu khe răng hẹp / xát | Front vẽ cùng oval hồng cho mọi `tongueTip > .32`; `SS` & `CH` chỉ khác nhau chút ít ở bảng cơ sở | `SS`: hai hàm răng gần khép + khe ngang mảnh + căng khóe; `CH`: môi chúm tròn đẩy trước + lưỡi vùng sau lồi lợi; `TH`: đầu lưỡi hé giữa răng | Test hình học/tham số rig `SS` (hàm hẹp, răng trên+dưới) vs `CH` (`lipRound≥.55`) vs `TH` (`tongueTip=1`) + paint smoke 15 viseme |
| Giật đóng–mở từng từ/âm tiết (`chế [E]`, `độ [OH]`, `bài [OH]`, `bị [SIL]`) | Ramp tỷ lệ cố định `.34` mỗi event (event ngắn → dao động nhanh; event dài → kéo dài vô lý); IPA lạ → `sil` giữa từ; VI bỏ glide nên nhảy từ âm đầu sang coda | Cửa sổ chuyển tiếp tính bằng **ms** kẹp theo độ dài event; âm đầu/cuối nguyên âm đôi chuyển liên tục; không sinh `sil` giữa từ từ ký tự lạ; lò xo `smoothArticulatoryRigDt` theo từng kênh | Test bước nhảy tối đa mỗi 16 ms trên câu EN/VI thật của audit (< ngưỡng), không có `sil` nội từ |
| `[SIL]` đứt quãng gắt (8.4–8.8 s, 13.0–13.4 s, 20.8–21.2 s, 28.8–29.0 s, 33.4–33.8 s) | `Coarticulator` mượn cả từ `sil`; `onPaused` gán thẳng `_currentEvent = sil`; kết thúc câu reset tức khắc | Không rút khoảng nghỉ dưới 80 ms; thả hàm êm 60–95 ms khi vào nghỉ thật; khi dứt câu stage/avatar ease ~160–240 ms về `sil/rest` rồi mới tắt Ticker | `sara_lip_sync_stage_test.dart` + `sara_live_stage_sheet` settle test: về `sil` mượt rồi `debugHasActiveTicker == false` |
| Đứng hình 34.0–36.0 s (không chớp mắt / hơi thở) | Ràng buộc «0 Ticker khi idle» được hiểu thành đóng băng ảnh tĩnh mãi mãi | Trên khung lớn (`≥76 dp`): **one-shot Timer thưa** (3.6–6.0 s, lệch pha theo skin) đánh thức Ticker ~170 ms cho chớp mắt + hơi thở rất nhẹ rồi tắt lại ⇒ 0 Ticker thường trực, `pumpAndSettle` không treo | Widget test: idle `hasScheduledFrame == false`; đến hẹn one-shot thì `blinkAmount > 0` rồi về nghỉ & tắt Ticker; slot 44 dp không bật idle timer |
| Lệch nhịp/nhãn EN: `point` ~7.6–8.0 s; `creator` ~13.0–13.6 s nằm trong `[SIL]` rồi nhảy `[PP]` | `wordAnchors` ghi trước `Coarticulator.apply`; `_currentWord` không xóa ở khe nghỉ; `creator` không có trong mini-dict nên G2P đoán sai (`c→k, r→r, e→ɛ, a→æ, t→t, ore→ɔr`) | Neo từ chốt **sau** co-articulation từ chính span event cuối; lexicon `creator→[k, r, i, ˈeɪ→e+ɪ, t, ɚ]`; xóa `_currentWord` khi vào khoảng nghỉ mệnh đề; `updateTimeline` giữ tỉ lệ tiến độ | Test `wordAnchors` khớp `[min(start), max(end))` của event thuộc từ sau `Coarticulator`; `creator` không rơi `sil`; test `updateTimeline` giữ ratio |
| `"tạo một giáo viên tổng quát work list trong ứng dụng IN4UV"` (~19–21 s) | `_detectLang` thấy **bất kỳ** dấu Việt → `vi-VN` cả câu; VI mapper bóp `worklist` & `In4Up`; TTS nhận nguyên `In4Up` không có chuẩn hóa thương hiệu | `SpeechBrandLexicon` tại `TtsService.speechTextFor`: EN `In four Up` / VI `In bốn áp`; `worklist→work list`; `BilingualLipSyncMapper` tách VI (`tạo một … tổng quát … trong ứng dụng`) vs EN (`worklist`, `In4Up` theo ngữ cảnh); `MascotVoiceWiring` chuẩn hóa ASR `in4uv→In4Up`; giữ nhãn hiển thị `In4Up` | Test câu nguyên văn audit: `worklist` ra `RR/kk … SS/DD` không `sil`; `In4Up` có âm `four/bốn` & `PP` cuối `Up/áp`, nhãn từ vẫn `In4Up`; `speechTextFor` EN/VI không bao giờ tạo `IN4UV` |
| Ngữ điệu phẳng; cần nhấn `suffering`, `not creator`, `In4Up` & nghỉ giữa mệnh đề EN – VI | `stripStress` vứt `ˈ/ˌ`; mọi nguyên âm cùng `84 ms`, `weight=1`; dấu câu không cộng nghỉ chuyển ngôn ngữ | Giữ `primary/secondary` từ CMU + trọng tâm đối lập (`not`) & brand; nguyên âm mang trọng âm dài hơn ~12–16%, `weight` cao hơn từ hư từ (`of, the, a, will, be, …`); pause `,` ~150 ms, `.?!/xuống dòng` ~250 ms + ~70 ms khi đổi lớp ngôn ngữ EN↔VI; mày/gật đầu nhấn theo `stress` | Test prosody: nguyên âm trọng âm dài & weight cao hơn hư từ; có `sil` tại dấu phẩy/chấm & ranh giới EN→VI; `not` có `primary` |
| Nheo mắt / cau mày vô cớ (3.6–3.8 s, 23.2 s, 25.4 s, 30.4 s); há to mà mắt/mày không tương xứng | Chu kỳ chớp cố định 3,600 ms reset `elapsed=0` mỗi lần chạy Ticker; mesh hàng 2 `dy += .004*blink` hạ chân mày khi chớp + `asym 1.08/0.92`; `browLift = .22 + .58*jawOpen` nhấc mày đều đều | Bỏ hạ chân mày khi chớp; `asym ≤ 1.02/0.98`; `browLift` nền thân thiện thấp + tăng theo `stress`/`lipRound`; offset pha theo skin & không chớp trong 400 ms đầu câu; siết hộp mắt sát khe mí thật | Test `sara_portrait_mesh_test`: `blink=1, browLift=0` không làm hàng chân mày đi xuống; test stress làm tăng `browLift`; chu kỳ mặc định vẫn pass test hiện hữu |
| Nhòe/méo quanh mắt, bờ môi, tai nghe khi chuyển nhanh (3.0–4.6 s, 16.0–17.8 s) | Xoay tới ±0.066 rad & scale tới ~1.023 **cả canvas** (gồm mic cần & viền) + `FilterQuality.medium` khi xoay; `mouthAperturePath` cắt dây cung khóe trái; `_buildExpandedAperturePath` đa giác `lineTo`; hàng 7/8 kéo mỏng môi trên | Giảm tilt ≤0.024 rad & scale ≤1.010, đưa biến dạng vào mesh cục bộ; spline đóng neo **cả hai khóe môi** đối xứng; pad mở rộng tắt dần về 0 ở khóe; hàng 7/8 theo `0.18/0.72` có suy giảm perioral giữ độ dày môi trên | Test đối xứng khóe trái/phải `mouthAperturePath` trên cả 6 skin; `sil` vẫn khít `0.0 px`; `aa/ou/e/pp` giữ bất biến mesh |

---

## 3. Ma trận truy vết Audit B (Mặt cắt lưỡi & «Luyện chậm 0.65×»)

| Phát hiện Gemini (mốc ~) | Nguyên nhân gốc | Sửa theo ADR-0100 | Kiểm chứng |
|---|---|---|---|
| Chỉ thấy đường lưỡi hồng + 2 khối xám bên phải; không thấy răng trên/dưới, lợi, lồi lợi, ngạc cứng/mềm, môi | `_paintSagittal` (khoảng dòng 979–1026) vẽ `drawLine` tại `0.22h` & `0.78h+J*.12h`, 2 `RRect` tại `x=.68..92w`, 1 ribbon quadratic dày cố định `.08h`; view còn padding `size*.10` | Dựng mặt cắt dọc tham số quay sang phải: hộp sọ/hàm trên + vòm **ngạc cứng**, gờ **lồi lợi & lợi** sau **răng cửa trên** (thân răng + chân răng), **ngạc mềm + lưỡi gà** & cổng mũi, thành **hầu sau**, **hàm dưới + răng cửa dưới + cằm** quay/hạ quanh khớp thái dương hàm theo `jawOpen`, **môi trên/dưới** (khép `PP`, chu `OH/OU`, thu môi dưới dưới răng trên `FF`), **khối lưỡi có sáng–tối** (gốc–lưng–mặt–đầu), điểm sáng jade/vàng tại chỗ tiếp xúc/thu hẹp | Paint smoke 15 viseme × mọi `TonguePlace` (Dark/Light, `textScale 2.0`); unit test hình học tọa độ điểm chạm `SagittalOralGeometry` cho `interdental / alveolar / palatal / retroflex / velar / labiodental / bilabial` |
| Nhảy bậc 0.2–0.3 s (16–18 s `muốn [NN] → tìm [IH] → tìm [E] → hiểu [IH] → cách [AA] → cách [DD] → tạo [PP]`; 21.6–22.0 s `dụng [OU] → dụng [IH]`) | `SaraLiveStageSheet` đọc trực tiếp `_coord.targetRig` chỉ khi `_onCoordChanged` (đổi event) — **không Ticker, không `smoothArticulatoryRigDt`**; `LipSyncClock` không có timer sub-frame; `_activeIndexFromEvent` dùng `indexWhere(viseme)` nên nhãn `tìm [E]` / `cách [DD]` trỏ nhầm âm đầu tiên | Thêm Ticker có điều kiện trong Live Stage khi live/settling + `smoothArticulatoryRigDt`; `LipSyncClock` phát tick sub-frame 16–33 ms thật; dùng `currentPhonemeIndex` (từ `phonemeIndex` của event); `dụng → DD(d) + OU(u) + KK(ŋ labialized)` | Widget test: giữa hai mốc `positionStream` 200 ms, rig X-Ray đổi liên tục & bước nhỏ; `activeIdx` trỏ đúng âm đang phát trong `tìm/cách/dụng` |
| Đổi gắt giữa dốc lưỡi cao (0.3, 1.3, 8.6, 9.0, 14.3, 17.6 s) và đường cong nhỏ (0.6, 1.0, 5.6, 11.0, 13.0 s) | Công thức `tipY = upperY + .06h + (1-tip)*.28h` kẹp lưỡi theo đường thẳng `upperY`, không theo vòm ngạc & hàm dưới; `tongueTip` nhảy bậc giữa `.60` (`nn`) ↔ `.00` (`aa/kk/oh/ou`) | Vòm lưng lưỡi liên tục theo `jawOpen`, `tongueTip`, `tongueBack` + độ cao/trước–sau từ `meta` (nguyên âm trước `i/ê`, thấp `a/ă/æ`, sau `u/ô/o`, sau không tròn `ư/ơ/â`); lò xo kênh lưỡi 21–28/s | Test liên tục `SagittalOralGeometry` khi nội suy `nn↔aa↔kk`: không đảo dốc tức thời, mũi lưỡi không xuyên vòm ngạc/răng ngoài âm `TH` |
| Lệch đồng bộ với «Luyện chậm 0.65×» | `speak()` trả về lúc `play()` bắt đầu; `finally` gọi `tts.configure(speed: prevSpeed)` đổi tốc AudioPlayer ngay giữa câu, trong khi clock vẫn `playbackSpeed=.65` | Chỉ khôi phục `prevSpeed` sau `await tts.awaitLineFinished()`, khóa bằng `_speakRequestGen` (Stop / Đọc mới / dispose hủy quyền khôi phục của lượt cũ) | Test mô phỏng lượt chậm chưa xong → `speed` vẫn `0.65`; xong → về `prevSpeed`; bấm Stop/Đọc mới → lượt cũ không ghi đè |
| Nhãn sai: `have` @9.0 s `[DD]`, `tạo` @18.0 s `[PP]`, `worklist` @20.6 s `[CH]`, `In4Up` @22.3–23.0 s `[SIL]` | `indexWhere` trùng viseme đầu tiên của cả câu (`have`: `h→E` nhưng nếu mapper VI/neo lệch thì lấy `DD` trước đó); `tạo` bị G2P EN `t→DD, ao→ɔ` / neo lệch; `worklist` qua VI/G2P sai; `In4Up` mất số `4` & rơi `sil` | Bilingual mapper + brand lexicon + `phonemeIndex` + neo từ hậu co-articulation | Test đúng 4 cụm này trong câu ghép của audit: `have` bắt đầu `E(æ)` kết thúc `FF(v)`; `tạo` = `DD(t) + AA(a) + OU(u)`; `worklist` không `[CH]` đầu; `In4Up` không `[SIL]` |
| Cuối video (35.6–38.7 s) tiêu đề về «Khung Streamer & Khẩu hình 3D» nhưng lưỡi & 2 khối kẹt ở dáng nghiêng cố định | Khi `_coord.isActive` tắt, `_SaraLiveStageBody` trả `ArticulatoryRig7.sil` tức thì trong `build`, nhưng nếu `_manualScrubIndex` sót / không repaint đúng hoặc `targetRig` giữ rig cũ khi `_isPaused`, không có pha thu hồi; painter cũ vẽ dốc lớn ngay cả với rig nhỏ | Live Stage giữ `_xrayDisplayRig` & luôn ease về `sil` khi không còn live & không scrub tay, rồi dừng Ticker; `_manualScrubIndex` reset khi bắt đầu/kết thúc phát; `_paintSagittal(sil)` về tư thế nghỉ trung tính cân đối | Widget test: phát → dừng → X-Ray giảm dần về `isSilentArticulatoryRig` trong ≤300 ms rồi `0 Ticker`, không kẹt dốc lưỡi |

---

## 4. Thiết kế khẩu hình & mặt cắt theo nhóm âm (chuẩn ngữ âm học)

| Nhóm | Âm đại diện | Chính diện (môi – hàm – răng) | Mặt cắt dọc (lưỡi – chỗ cấu âm) |
|---|---|---|---|
| Đôi môi tắc/mũi | `/p, b, m/`, VI `-p/-m` | Hai môi khép kín, ép nhẹ; hàm không mở; `m` giữ khép | Vành môi trên/dưới chạm kín; lưỡi trung tính; cổng mũi mở ở `m` |
| Răng–môi | `/f, v/`, VI `ph, v` | Răng cửa trên đặt lên bờ trong môi dưới, khe xát mảnh | Môi dưới thu nhẹ chạm bờ cắn răng cửa trên; lưỡi thấp tự do |
| Kẽ răng | `/θ, ð/` | Đầu lưỡi hé giữa mép răng cửa trên/dưới, hàm hé vừa | Mũi lưỡi đặt giữa hai hàm răng cửa, khe thổi mỏng |
| Chân răng / lồi lợi | `/t, d, n, l/`, VI `t, đ [ɗ], th [tʰ], -n, -t` | Hàm hé nhẹ; đầu lưỡi phần lớn khuất sau răng trên (không vẽ cục hồng lớn) | Đỉnh lưỡi chạm lồi lợi ngay sau răng cửa trên (`l` hở hai bên; `n` mở cổng mũi; `tʰ` tách kèm xả hơi) |
| Rìa răng / xát răng | `/s, z/`, VI `x [s], d/gi [z]` | Hai hàm răng gần khít tạo khe ngang mảnh, khóe hơi căng | Rãnh hẹp dọc giữa mặt/đỉnh lưỡi và lồi lợi; không chạm kín |
| Sau lồi lợi / ngạc cứng | `/ʃ, ʒ, tʃ, dʒ/`, VI `ch/tr [tɕ], nh [ɲ], -ch [c], -nh [ɲ]` | `/ʃ, tʃ/`: môi chúm tròn đẩy trước; VI `nh/-ch/-nh`: môi không tròn | Mặt lưỡi nâng tới vùng sau lồi lợi – ngạc cứng trước; `tɕ` chặn rồi xả xát; `ɲ` mở cổng mũi |
| Uốn lưỡi / r-color | `/r, ɝ, ɚ/`, VI `r`, `s [ʂ]` | Môi hơi tròn nhẹ (`/r/` EN), hàm hé vừa | Đầu lưỡi cong lên–lùi **không chạm** ngạc cứng (hoặc bó lưng lưỡi ở `ɝ`) |
| Ngạc mềm | `/k, ɡ, ŋ/`, VI `c/k/q, g/gh, ng/ngh, kh [x], -c/-ng` | Hàm hé vừa, môi trung tính; riêng `ung/ong/ông/uc/oc/ôc` môi tròn nhẹ cuối | Gốc/lưng sau lưỡi chạm lưỡi gà–ngạc mềm (`k/g/ŋ`) hoặc thu hẹp xát (`kh [x]`); `ŋ` mở cổng mũi; coda labial hóa thêm tròn môi |
| Nguyên âm trước | `/i, ɪ, e, eɪ, ɛ, æ/`, VI `i/y, ê, e` | `i`: bè cao, hàm hẹp → `ɪ` lỏng hơn; `e/ê` vừa; `ɛ` mở hơn; `æ` hạ hàm rõ + căng | Thân trước lưỡi nâng cao về ngạc cứng (`i` cao nhất → `æ` thấp nhất), gốc lưỡi không nâng |
| Nguyên âm giữa / thấp | `/ə, ʌ, ɜ, ɑ/`, VI `ơ [ɤː], â [ɤ̆], a [aː], ă [a]` | `ə` thư giãn hé nhỏ; `ʌ/ơ` mở vừa không tròn; `â/ă` ngắn, hàm thấp hơn `ơ/a`; `ɑ/a` hạ hàm rộng | `ə` giữa trung tính; `ʌ/ơ/â` lưng giữa–sau không tròn; `a/ɑ` lưỡi hạ thấp phẳng |
| Nguyên âm sau tròn & `ư` | `/u, ʊ, oʊ, ɔ/`, VI `u, ô, o`, `ư [ɯ]` | `u`: lỗ tròn nhỏ chúm ra; `ʊ` lỏng hơn; `ô/o` tròn mở vừa; `ɔ` tròn mở hơn; **`ư` hàm hé nhưng môi phẳng–không tròn** | `u/ô/o`: lưng sau nâng về ngạc mềm theo độ cao giảm dần; `ư [ɯ]`: lưng sau cao **môi không tròn** (phân biệt rõ `u` vs `ư` và `i` vs `ư`) |
| Nguyên âm đôi / âm lướt | EN `aɪ, aʊ, eɪ, oʊ, ɔɪ`; VI `iê, uô, ươ, ai, ao, …` | Di chuyển liên tục từ âm đầu sang âm cuối (vd `point`: tròn `ɔ` → hẹp/bè `ɪ`; `view`: `j` → tròn `u`) | Quỹ đạo lưng lưỡi trượt liên tục, không nhảy bậc; âm lướt ngắn hơn âm hạt nhân |

---

## 5. Phạm vi & ranh giới tuân thủ

- **Áp dụng chung cả 6 `MascotSkin`**: mọi sửa đổi nằm ở domain/service/painter/mesh
  dùng chung; mốc riêng theo `MascotSkin` vẫn tôn trọng tỷ lệ miệng thật từng mẫu
  (kể cả `sunnyBodhiSprout` hẹp ~10.6% và `kalyanaLotusKid` rộng ~20.2%).
- **Không đụng file do cổng `251e` sở hữu:** `KANBAN.md`, `README*.md`,
  `pubspec.yaml`, `lib/l10n/app_*.arb`, `lib/core/language/generated_*`,
  `lib/screens/main_shell.dart` (trong `AGENT-SYNC.md` chỉ sửa dòng của nhánh này
  sau khi đã push).
- **i18n:** tái dùng khóa `uiText` đã dịch đủ 8 locale; chú thích trong mặt cắt dùng
  ký hiệu IPA quốc tế (`/θ ð/`, `/t d n l s/`, `/ʃ tʃ/`, `/k ɡ ŋ/`, `/f v/`) bên ngoài
  painter nên không phát sinh chuỗi chrome mới chưa dịch.
- **Không chạm:** `lib/ffi/` (`UltraTimeStretch`), 3 skill SM-2, vị trí mở lại
  Evidence/PDF/Web/Audio, giao thức `[[action:<id>]]` & ranh giới GOP (ADR-0047/0066).
- **Nợ thị giác còn lại cần máy thật:** ảnh gốc 5 diện mạo cũ vẫn là miệng cười khép
  (mục E của `GIAI_PHAP_KHOP_MIENG.md` — cần ảnh gốc miệng trung tính nếu muốn mở rộng
  biên độ chu môi tối đa); hệ số trôi khóe `dyCorner = 0.30` và độ dày môi trên mới
  cần owner ngắm trên Android/Windows thật cùng chế độ dual-texture (mục F).
