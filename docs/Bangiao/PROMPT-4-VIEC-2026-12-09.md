# 4 prompt giao thợ — có MÃ VIỆC để khớp lệnh (2026-12-09)

Đọc `docs/project/MA-VIEC-KHOP-LENH.md` trước. Mỗi prompt tự chứa — copy nguyên
khối.

| Mã việc | Vùng | Ưu tiên | Vì sao đứng ở đây |
|---|---|---|---|
| `TTS-001-VOICE-FOLDER` | VieNeu | **1 — khuyến nghị làm trước** | Có 2 lỗi đo được, người dùng nghe thấy ngay; không chờ ai |
| `AI-001-CHAT-DEPTH` | Chat AI | **2** | Chạm trải nghiệm hằng ngày; nửa sau (fallback) đã có sẵn hạ tầng |
| `WEB-001-RECENT-SITES` | Web | 3 | Nhỏ, độc lập, không đụng file nóng |
| `DICT-002-EUDIC-PARITY` | Từ điển | 4 | Chỉ là **so màu + bố cục**, không phải làm lại renderer |

**Khuyến nghị:** chạy **1 và 2 song song** (khác vùng file hoàn toàn), rồi 3, 4.
Lý do: 1 và 2 là hai chỗ người dùng phàn nàn nặng nhất; 3–4 là cải thiện.

---

# TTS-001-VOICE-FOLDER — VieNeu: mẫu thu âm đọc sai, thư mục nhiều mẫu chỉ hiện 1 dòng

**Mã việc:** `TTS-001-VOICE-FOLDER`

Bạn làm trên nhánh Arena cấp, **rebase lên `arena/01a0251e-in4up` trước khi viết
dòng code đầu tiên**. Đọc `AGENTS.md`, `docs/project/AGENT-SYNC.md`,
`docs/project/MA-VIEC-KHOP-LENH.md`.

## Bước 0 — KHAI BÁO DANH TÍNH (bắt buộc, làm trước cả khớp lệnh)

Câu ĐẦU TIÊN trong báo cáo gửi owner của bạn phải đúng mẫu này, nguyên văn:

> **EM NHẬN `TTS-001-VOICE-FOLDER` — nhánh `{TEN_NHANH}`**

Trong đó `{TEN_NHANH}` là nhánh Arena cấp cho bạn, dạng `arena/<sha>-in4up`.
**Lý do:** owner không nhớ được chuỗi hex `arena/ab12cd34-in4up` ứng với prompt
nào. Không có câu này, owner không biết đóng nhánh nào sau khi nghiệm thu. Mọi
báo cáo tiếp theo mở đầu bằng `{MA_VIEC}`, không lặp lại tên nhánh.

## Bước 0b — khớp lệnh

```bash
grep 'TTS-001-VOICE-FOLDER' docs/project/AGENT-SYNC.md
git log --oneline --all --grep='TTS-001-VOICE-FOLDER' | head -5
```

Không có dòng nào ⇒ commit ĐẦU TIÊN chỉ thêm dòng của bạn vào AGENT-SYNC
(trạng thái `🟡 mới nhận — chưa có commit`), rồi mới code.

## Vùng cấm

`README.md`, `README.vi.md`, `pubspec.yaml`, `lib/l10n/app_*.arb`,
`lib/core/language/generated_*`, `lib/screens/main_shell.dart`,
`docs/project/KANBAN.md`, và mọi dòng khác trong `docs/project/AGENT-SYNC.md`.

## Lỗi 1 — mẫu THU ÂM đọc ra âm thanh rất kỳ (mẫu gốc thì đúng)

Owner báo: *giọng mẫu gốc đọc tạm ổn, nhưng mẫu tự thu âm thì đọc không đúng,
phát ra âm thanh rất kỳ.*

Đây là **giả thuyết cần kiểm bằng số, không được sửa mù**. Thứ tự kiểm tra:

1. **Định dạng WAV của bản thu.** Đường import CHỈ nhận `.wav`
   (`vieneuSupportedSampleExtensions` = `{'.wav'}`,
   `packages/in4up_stt/lib/tts/vieneu_tts_paths.dart:63`) nhưng **không kiểm
   sample rate / số kênh / bit depth**. Bản thu từ Android có thể là 44.1 kHz
   stereo 16-bit, trong khi speaker encoder của model cần mono 16 kHz (hoặc
   22.05/24 kHz — **xác nhận bằng cách đọc code native + model card, không
   đoán**). Ghi rõ con số bạn tìm được vào PR.
2. **Độ dài mẫu.** Quá ngắn (<2 s) hoặc quá dài (>30 s) thường làm hỏng
   reference codes. Ghi ngưỡng thật của model.
3. **Nhiễu / khoảng lặng đầu-cuối / clipping.** Nếu file có 1–2 s im lặng ở đầu,
   encoder sẽ mã hoá cả khoảng lặng.
4. **Đường thu âm trong app** (`_startRecording`, `voice_clone_section.dart:259`)
   — kiểm nó ghi ra sample rate / kênh nào, và có khớp thứ model cần không.

**Yêu cầu:** viết một hàm chuẩn hoá mẫu (chuyển mono, resample về đúng rate
model cần, trim khoảng lặng, chuẩn hoá đỉnh) **trước** khi copy vào
`<voiceId>/samples/`, áp cho **cả** đường thu âm **và** đường import. Không có
thư viện resample sẵn? Nói rõ trong PR và đề xuất phương án (native đã có
audio.cpp — kiểm xem nó có API convert không trước khi thêm dependency).

## Lỗi 2 — thư mục nhiều mẫu nhưng dòng giọng đọc chỉ hiện 1

Owner báo: *thêm thư mục có nhiều âm thanh mẫu, đặt tên xong tạo mẫu, thì dòng
giọng đọc chỉ hiển thị 1 dòng chứ không tương ứng số giọng trong đó.*

**Đã đo được nguyên nhân, hãy xác nhận rồi sửa:** `TtsService
.importVieneuSamplesFromDirectory` (`lib/features/tts/tts_service.dart:1307-1319`)
gộp **TOÀN BỘ** file `.wav` trong thư mục (đệ quy) vào **MỘT** vùng tạm
`_temp_samples`, rồi `_createClonedVoice` tạo **ĐÚNG MỘT** giọng từ tất cả file
đó. Rồi `_loadClonedVoices` (`voice_clone_section.dart:216-253`) chỉ đếm số file
trong `samples/` — nên danh sách giọng chỉ có 1 dòng dù thư mục có nhiều giọng.

**Cần owner quyết định — hỏi trong PR, đừng tự chọn:** một thư mục nhiều mẫu là
**một giọng** (nhiều mẫu của cùng người nói) hay **nhiều giọng** (mỗi thư mục
con là một người nói khác)? Ghi rõ cả hai cách bạn đã cân nhắc.

## Lỗi 3 — thiết kế chỗ đặt tên / tạo giọng / thêm mẫu: owner yêu cầu "nếu chưa tối ưu thì làm"

Hiện trạng đã đọc: một ô tên (`_newVoiceId`) + một nút tạo giọng + nút thu âm +
nút import thư mục + danh sách mẫu tạm. Owner thấy chưa tối ưu.

Làm tối thiểu 4 việc sau, mỗi việc nêu rõ trước/sau trong PR:

- **Tên giọng là tên thư mục** (`sanitizeVieneuVoiceId`) ⇒ nói rõ cho người dùng
  biết luật đặt tên NGAY TRÊN UI (ký tự nào bị đổi), không để họ gõ xong mới
  thấy tên khác đi.
- **Hiện số mẫu trước khi bấm tạo** (đã có `getVieneuSampleCount`) + cảnh báo
  khi 0 mẫu, khi mẫu quá ngắn, khi sai định dạng — hiện ngay tại chỗ, không chỉ
  SnackBar.
- **Nghe thử từng mẫu** trước khi tạo giọng (owner không có cách nào biết mẫu
  nào bị rè trước khi clone).
- **Không mất mẫu khi clone lỗi** — PSRC-184 đã làm đúng (chỉ dọn tạm sau khi
  thành công); **giữ nguyên hành vi này**, đừng "dọn cho gọn".

## Nghiệm thu

Test + PR. **Không tuyên bố đã nghe thử trên máy thật nếu chưa nghe** — owner sẽ
nghe và đối chiếu. Nếu cần quyết định thuộc owner (mục Lỗi 2), ghi
`🚫 chờ owner` trong AGENT-SYNC thay vì tự chọn.

---

# AI-001-CHAT-DEPTH — Chat AI: kiệm lời, 3 chế độ trả lời, chuyển model trong cùng API

**Mã việc:** `AI-001-CHAT-DEPTH`

Rebase `arena/01a0251e-in4up` trước. Đọc `AGENTS.md`, `AGENT-SYNC`,
`MA-VIEC-KHOP-LENH.md`.

## Bước 0 — KHAI BÁO DANH TÍNH (bắt buộc, làm trước cả khớp lệnh)

Câu ĐẦU TIÊN trong báo cáo gửi owner của bạn phải đúng mẫu này, nguyên văn:

> **EM NHẬN `AI-001-CHAT-DEPTH` — nhánh `{TEN_NHANH}`**

Trong đó `{TEN_NHANH}` là nhánh Arena cấp cho bạn, dạng `arena/<sha>-in4up`.
**Lý do:** owner không nhớ được chuỗi hex `arena/ab12cd34-in4up` ứng với prompt
nào. Không có câu này, owner không biết đóng nhánh nào sau khi nghiệm thu. Mọi
báo cáo tiếp theo mở đầu bằng `AI-001-CHAT-DEPTH`, không lặp lại tên nhánh.

## Bước 0b — khớp lệnh


## Vùng cấm

Như trên. Thêm: **không sửa `lib/core/orchestrator/*`** (ORCH-001 đã nghiệm thu,
có ràng buộc riêng).

## Việc 1 — vì sao trả lời kiệm lời (đã đo, hãy sửa đúng chỗ)

`packages/in4up_ai/lib/src/facade/ai_service_facade.dart:771-775` —
`_remoteChatSystemPrompt` hiện là:

> "Trả lời **ngắn gọn**, rõ ràng, thân thiện…"

Đây là chỉ thị duy nhất điều khiển độ dài, và nó **ép ngắn** ở mọi câu hỏi. Cộng
thêm `chat_context_policy.dart` có **trần `maxTokens`** cho chat — kiểm xem trần
đó có cắt cụt câu trả lời dài không (đọc `minTokens`/`maxTokens`, ghi con số
thật vào PR).

## Việc 2 — 3 chế độ trả lời (owner yêu cầu, giống các hãng lớn)

Thêm **đúng 3 chế độ**, lưu vào prefs, áp vào system prompt:

| Chế độ | Chỉ thị | Ghi chú |
|---|---|---|
| **Ngắn** (mặc định giữ nguyên hành vi cũ) | như hiện tại | không phá người dùng đang quen |
| **Cân bằng** | trả lời đủ ý, có ví dụ khi cần | |
| **Chuyên sâu** | phân tích kỹ, nêu giả định, phản biện, ví dụ phản hồi | **phải nới `maxTokens`** tương ứng, nếu không sẽ bị cắt cụt |

Chỉ dùng **một** chỗ chứa 3 prompt (hằng số), không rải chuỗi rời rạc. Chuỗi UI
mới ⇒ **ghi danh sách key + 8 locale vào PR**, đừng sửa `arb`/`generated`.

## Việc 3 — chuyển MODEL trong cùng API trước, hết mới chuyển API

Owner: *"khi model trong 1 API lỗi thì chuyển qua model khác, khi không được nữa
mới chuyển qua API khác (có thể lựa chọn cách chuyển nếu lỗi)"*.

**Hiện trạng đã đọc — trả lời thẳng câu hỏi của owner:**

- **Chuyển qua API khác: ĐÃ CÓ.** `_processChatRemote`
  (`ai_service_facade.dart:787-830`) lặp `_providerFallback.maxAttempts`, gọi
  `resolveProvider(excludeIds: attempted + cooling)`, đánh dấu "lạnh"
  (`markFailed` / `markQuotaExceeded` cho 429). **Nhưng** chỉ fallback khi
  **CHƯA thu được token nào** — đã có chữ trên màn hình thì dừng, để không trùng
  nội dung. Đây là hành vi đúng, giữ nguyên.
- **Chuyển MODEL trong cùng API: CHƯA CÓ.** `AiProviderConfig`
  (`packages/in4up_ai/lib/src/provider/ai_provider_config.dart:65-90`) chỉ có
  **một** `chatModel` cho mỗi API (`translationModel`/`sttModel`/`ttsModel` là
  model của năng lực KHÁC, không phải dự phòng). Không có danh sách model dự
  phòng, không có vòng thử model kế.

**Việc phải làm:**

1. Thêm **danh sách model dự phòng** cho từng API (additive, cấu hình cũ vẫn
   chạy: chỉ có `chatModel` ⇒ không có dự phòng).
2. Vòng lặp: **model 1 lỗi ⇒ model 2 cùng API ⇒ hết model mới sang API kế.**
   Chỉ áp cho lỗi **thuộc về model** (model không tồn tại, 400 model_not_found,
   context quá dài) — lỗi **thuộc về API** (401 sai key, 429 hết quota, mất
   mạng) thì **nhảy API ngay**, thử model khác trong cùng API là vô ích.
   Ghi rõ bảng phân loại lỗi này trong PR.
3. **"Chọn cách chuyển khi lỗi"**: thêm 1 lựa chọn trong cài đặt AI —
   *Tự động* (như trên) hay *Hỏi tôi* (hiện hộp thoại "Model A lỗi, dùng model B
   / API C?" trước khi chuyển). Mặc định **Tự động** để không phá luồng hiện tại.
4. **Không được nuốt lỗi**: khi đã thử hết mà vẫn lỗi, UI phải nói rõ đã thử
   những model/API nào — hiện trạng chỉ có `_lastChatApiError` cuối cùng.

## Nghiệm thu

Test cho: phân loại lỗi model-vs-API, thứ tự model-trước-API, chế độ "Hỏi tôi",
và `maxTokens` của chế độ Chuyên sâu. Không tuyên bố đã QA máy thật.

---

# WEB-001-RECENT-SITES — Web: chọn web gần đây / đang mở để thêm vào thư mục

**Mã việc:** `WEB-001-RECENT-SITES`

Rebase `arena/01a0251e-in4up`. Vùng cấm như trên.

## Bước 0 — KHAI BÁO DANH TÍNH (bắt buộc, làm trước cả khớp lệnh)

Câu ĐẦU TIÊN trong báo cáo gửi owner của bạn phải đúng mẫu này, nguyên văn:

> **EM NHẬN `WEB-001-RECENT-SITES` — nhánh `{TEN_NHANH}`**

Trong đó `{TEN_NHANH}` là nhánh Arena cấp cho bạn, dạng `arena/<sha>-in4up`.
**Lý do:** owner không nhớ được chuỗi hex `arena/ab12cd34-in4up` ứng với prompt
nào. Không có câu này, owner không biết đóng nhánh nào sau khi nghiệm thu. Mọi
báo cáo tiếp theo mở đầu bằng `WEB-001-RECENT-SITES`, không lặp lại tên nhánh.

## Bước 0b — khớp lệnh


## Owner yêu cầu

*"Khi đã tạo thư mục riêng hay chưa thì cũng nên cho phép chọn các web gần đây,
hay đang mở, được lựa chọn thêm vào thư mục có sẵn hay tạo và thêm chính nó
vô."*

## Hiện trạng đã kiểm

`grep -rn "recentSites\|RecentWeb\|_recent" lib/features/web_reader/` ⇒ **rỗng**.
Không có danh sách web gần đây. `library_add_sheet.dart` có 8 lựa chọn nhập
(`Chọn tệp` · `Quét ảnh` · `Dán tay` · `Cloud` · `Thêm tài liệu`…) nhưng **không
có mục nào cho "web đang mở / web gần đây"**.

## Phải làm

1. **Lưu lịch sử web đã đọc** (URL + tiêu đề + lúc mở + thư mục đích nếu có) —
   kho cục bộ, có giới hạn số mục (nêu con số), có nút xoá. **Không** gửi lên
   Cloud khi chưa được owner cho phép.
2. **Sheet chọn nguồn có thêm nhóm "Web gần đây"** — chọn được nhiều mục, và
   mỗi mục có 2 hành động: *thêm vào thư mục có sẵn* hoặc *tạo thư mục mới từ
   chính nó*.
3. **"Đang mở"**: lấy tab đang đọc trong `web_reader` (nếu có nhiều phiên thì
   liệt kê) — nếu kiến trúc hiện tại chỉ giữ **một** phiên đang mở thì nói rõ
   trong PR, **đừng giả vờ** có nhiều tab.
4. Dùng lại đúng luồng nhập hiện có (đừng viết đường lưu mới song song).

## Nghiệm thu

Test cho: lịch sử ghi/đọc/xoá, chọn nhiều, thêm-vào-thư-mục-có-sẵn, tạo-mới-từ-mục.
Chuỗi UI mới ⇒ danh sách key + 8 locale vào PR.

---

# DICT-002-EUDIC-PARITY — Từ điển: đối chiếu màu + bố cục với bản gốc trong Eudic

**Mã việc:** `DICT-002-EUDIC-PARITY`

Rebase `arena/01a0251e-in4up`. Vùng cấm như trên.

## Bước 0 — KHAI BÁO DANH TÍNH (bắt buộc, làm trước cả khớp lệnh)

Câu ĐẦU TIÊN trong báo cáo gửi owner của bạn phải đúng mẫu này, nguyên văn:

> **EM NHẬN `DICT-002-EUDIC-PARITY` — nhánh `{TEN_NHANH}`**

Trong đó `{TEN_NHANH}` là nhánh Arena cấp cho bạn, dạng `arena/<sha>-in4up`.
**Lý do:** owner không nhớ được chuỗi hex `arena/ab12cd34-in4up` ứng với prompt
nào. Không có câu này, owner không biết đóng nhánh nào sau khi nghiệm thu. Mọi
báo cáo tiếp theo mở đầu bằng `WEB-001-RECENT-SITES`, không lặp lại tên nhánh.

## Bước 0b — khớp lệnh


## Owner gửi 2 ảnh chụp Eudic và nói

*"Dictionary tôi gửi hình để bạn thấy giao diện gốc khi các từ điển chạy trong
Eudic. Nó có màu đen có lẽ do hệ thống đen chứ vốn nó trắng."*

⇒ **Đừng suy ra "phải làm nền đen".** Nền đen là theme hệ thống của Eudic. Cái
cần khớp là **màu chữ / màu điểm nhấn / thứ tự khối**, không phải nền.

## Đọc 2 ảnh này, ghi ra bảng rồi mới sửa

**Ảnh 1 — LACVIET L3 (bản "cleaned"):** tiêu đề `happy` màu hổ phách đậm, phiên
âm trong hộp xám, chấm tròn mức độ, chip `S1`/`W1` viền xám; loạt nút
`WORD ORIGIN · EXAMPLES · THESAURUS · COLLOCATIONS · PHRASES · WORD FAMILY`
viền mảnh; nghĩa đánh số **1** màu cam đậm + chữ trắng; `OPP sad:` có nhãn cam;
icon loa **xanh lá** trước mỗi câu ví dụ **in nghiêng màu xám**.

**Ảnh 2 — LACVIET (bản renderer gốc):** breadcrumb `📖 » English-Vietnamese » H
» happy` trên dải đỏ; `happy` hổ phách + `ˈhæpi` trong hộp nâu; nhãn `tính từ`
nền nâu chữ trắng; số **1** cam + nghĩa trắng; câu ví dụ tiếng Anh **xám trong
khối trích dẫn viền trái xanh dương**, bản dịch tiếng Việt **trắng, thụt lề**,
có marker `▸` cam.

## Phải làm

1. Lập **bảng đối chiếu 3 cột**: `Eudic (ảnh)` | `I4U hiện tại` | `Chênh lệch`.
   Mỗi dòng là một thuộc tính cụ thể (màu tiêu đề, màu số thứ tự, màu câu ví dụ,
   màu bản dịch, khối trích dẫn, chip, breadcrumb…). **Không được ghi "ổn"** khi
   chưa có mã màu thật của I4U cạnh bên.
2. Dùng **token có sẵn** (`AppColors` / `TabPalette`) — `design_lint` chặn màu
   gào, xem `docs/skills/design-tokens/SKILL.md`. Không thêm hex mới nếu token
   hiện có đủ gần; nếu buộc thêm, nêu lý do + chứng minh tương phản ≥ 4.5:1.
3. Kiểm **cả nền sáng và nền tối** (Eudic chạy tối, nhưng app I4U có theme
   sáng). Ghi ảnh/kết quả đo cả hai.
4. **Không đổi cấu trúc dữ liệu** từ điển, chỉ đổi trình bày.

## Nghiệm thu

PR có bảng đối chiếu + trước/sau. Test widget cho màu/khối đã đổi (đừng chỉ chụp
ảnh). Không tuyên bố "khớp Eudic" — chỉ nêu đúng những gì đã đo.
