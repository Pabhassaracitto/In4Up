# PLAN-062 S0 Audit — Bảng `TtsLipSyncCapability` thực tế (LS-S0-1)

> Ngày audit: 2026-11-30. Phương pháp: đọc code thật trên branch
> `arena/b88f963c-in4up` (không chạy device). Sandbox không có Flutter SDK
> ⇒ test/analyze chạy ở CI; S0 chỉ kết luận từ source.

## 1. Số ADR chính thức

ADR lớn nhất trên nhánh đích `arena/01a0251e-in4up` sau rebase: **0063** (`0063-vieneu-v132-voice-data-and-saf.md`).
4 ADR mới cho lip-sync dùng: **0065, 0066, 0067, 0068**.

| Số | File | Nội dung (theo V6 §5.3) |
|---|---|---|
| 0065 | `docs/adr/0065-sara-lipsync-architecture-amend-0041-d7.md` | Amend D7: Lottie giữ cho idle/listening/thinking + fallback; `speaking` dùng `SaraLipSyncStage` (R0-Vector 0 dep + R1-3D sau spike) |
| 0066 | `docs/adr/0066-viseme-v1-schema-and-tiered-timing-contract.md` | Schema `i4u.viseme.v1` + Timing 4 tầng + `LipSyncClock` theo epoch; phân định với GOP (ADR-0047) |
| 0067 | `docs/adr/0067-mascot-renderer-tiers-and-on-demand-model-gate.md` | R0-Vector mặc định 0 MB/5 nền tảng; cổng spike R1-3D + `OfflineModelGate` |
| 0068 | `docs/adr/0068-contextual-mascot-lipsync-ux-and-zero-occlusion-docking.md` | Cổng cha `mascot_bubble_visible_v1` + 3 công tắc ngữ cảnh + Inline Docked Slot |

## 2. Bảng `TtsLipSyncCapability` (engine × PCM × đồng hồ)

Luồng phát chung (`lib/features/tts/tts_service.dart`): Piper/VieNeu/Online đi qua
`_speakPreparedChunks` → `_playFile` (just_audio `setFilePath`) hoặc `_playUrl`
(`setUrl`); Offline đi qua `_trySpeakOffline` → `OfflineTtsEngine.speakDirect`
(`flutter_tts`, không qua just_audio). Đồng hồ vị trí: just_audio `positionStream`
đã dùng ở `lib/audio/audio_player_service.dart:117` và `lib/main_web.dart:666`.

| Engine | PCM bytes trước phát? | Phát qua | Đồng hồ vị trí? | Tầng lip-sync khả thi |
|---|---|---|---|---|
| **Piper** (`piper_tts`) | ✅ Có — `synthesize` trả WAV bytes (`encodeWavBytes` từ `samples`), cache file, `_playFile` | just_audio file | ✅ `positionStream` + duration từ file | **A `pcm_anchored`** (A1 ngay; A2 qua cổng LS-P0-6) |
| **VieNeu** (`vieneu_tts`) | ✅ Có — `synthesize` trả `wavBytes` (`VieneuTtsResult`), cache file, `_playFile` | just_audio file | ✅ `positionStream` | **A `pcm_anchored`** |
| **Edge / Google / OpenAI-compat** | ✅ Có — `synthesize` trả `successBytes` | just_audio file | ✅ `positionStream` | **A `pcm_anchored`** |
| **FPT / Zalo** | ⚠️ Có khi tải được bytes; khi chỉ có URL thì `_playUrl` stream (không PCM trước phát) | just_audio file hoặc URL | ✅ `positionStream` (URL: duration có thể chưa biết tới lúc load) | **A khi có bytes; C khi stream URL** |
| **Offline** (`offline_tts`, `flutter_tts`) | ❌ Không — `speakDirect` phát trực tiếp, không trả bytes/file | flutter_tts | ❌ Không có `positionStream`; chỉ `awaitSpeakCompletion` | **C `clause_illustrative` duy nhất**; Tầng B **không khả thi** (flutter_tts Dart API không có word callback) |

**Hệ quả cho `LipSyncClock`:** File/URL (just_audio) → đồng hồ `positionStream`
đồng bộ theo media time (kèm `visualLeadMs` bù trễ hình, giá trị `[K]` kiểm ở LS-P0-6).
Offline (`flutter_tts`) → không có đồng hồ ⇒ timeline ước lượng theo mệnh đề,
gắn nhãn minh bạch + bật Scrubber ở chế độ luyện từ (đúng V6 Tầng C).

## 3. Các điểm `[K]` còn lại

- **VieNeu G2P:** `lib/features/tts/vieneu_g2p_dictionary.dart` là **bộ cài
  `sea_g2p.bin`** (tải + sha256 v0.10.0), **không phải API phoneme**. Đầu ra phoneme
  nằm ở **native audio.cpp (SEA-G2P)** ⇒ LS-P0-2 phải kiểm native, không chỉ Dart.
- **Layout `PdfTtsBar`:** `lib/features/pdf_reader/widgets/pdf_tts_bar.dart` đã có
  5–6 nút (wordlist/OCR/trang trước/câu trước/play/câu kế) + progress ⇒ slot
  `44×44 dp` Inline Docked phải kiểm **không tràn ở 320 dp** ở LS-P0-5 (có thể thay
  nút phụ, không thêm hàng).
- **WebView (R1-3D):** Android/iOS (`webview_flutter`) + Windows
  (`webview_win_floating`, `WinWebViewController`) có sẵn; **Linux** dùng
  `LinuxExternalBrowserScreen` (trình duyệt ngoài, không webview) và **Web** không có
  webview ⇒ R1-3D khóa ở Android/iOS/Win, Linux/Web giữ R0 (đúng cổng spike LS-P1-2).
- **i18n:** `tool/priority_native_pack.json` + `context.uiText(...)` đã có sẵn;
  nhãn mới phải đủ `en/hi/zh/zh_TW/si` cùng PR (ADR-0002).

## 4. Cổng S0

- ✅ Bảng capability chốt (mục 2). ✅ Số ADR chốt (mục 1).
- ✅ Không phát hiện High mới cần hội đồng: mọi `[K]` đều có fallback tất định
  (Tầng C + Scrubber; R0 khi không có webview; layout kiểm ở P0-5).
- → **Đủ điều kiện vào P0** (LS-P0-1 trước).
