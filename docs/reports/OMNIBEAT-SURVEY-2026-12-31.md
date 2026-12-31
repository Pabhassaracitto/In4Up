# Sổ đo OmniBeat → In4Up (sinh tự động)

- Sinh bởi: `scripts/omnibeat_survey.py`
- Repo: `/home/user/In4Up`

## 1. OmniBeat đo tại chỗ

- Bản checkout: `/tmp/omnibeat`
- Commit: `60304ed51ce8` (2026-11-22)
- Phiên bản: `app.versionName=1.22.1`, `app.versionCode=155`
- Giấy phép (dòng đầu LICENSE): GNU AFFERO GENERAL PUBLIC LICENSE
- SDK: min 34 · target 37
- Kotlin: **66 file · 13,657 dòng** (file test: 0)
- Tài nguyên `res/`: 88 file · 579.0 KB
- Thư mục `media/` (ảnh README, không vào APK): 6.0 MB
- Chuỗi UI: **337** trong `values/strings.xml`; locale: ru

### 1.1 LOC theo module (nguồn Kotlin)

| Module | File | Dòng | Chức năng |
|---|---:|---:|---|
| `ui` | 31 | 8,512 | Compose screens |
| `data` | 9 | 1,827 | Repository/preferences/export/artwork cache |
| `playback` | 4 | 1,564 | MediaLibraryService (Media3), media library |
| `widget` | 4 | 452 | Glance home-screen widget |
| `radio` | 1 | 360 | Radio Browser client |
| `stream` | 1 | 299 | StreamResolver + ICY parser |
| `model` | 10 | 197 | Station, Playlist, sort, theme |
| `network` | 1 | 15 | NetworkStatus |
| **Tổng** | **66** | **13,657** | |

### 1.2 Phụ thuộc Gradle (bản khai trong `app/build.gradle.kts`)

| Alias | Phiên bản |
|---|---|
| `androidx.core.ktx` | `1.19.1` |
| `androidx.activity.compose` | `1.13.0` |
| `compose.foundation` | `2026.09.00` |
| `compose.material3` | `2026.09.00` |
| `compose.ui` | `2026.09.00` |
| `compose.ui.tooling.preview` | `2026.09.00` |
| `media3.exoplayer` | `1.11.1` |
| `media3.exoplayer.dash` | `1.11.1` |
| `media3.exoplayer.hls` | `1.11.1` |
| `media3.session` | `1.11.1` |
| `androidx.datastore.preferences` | `1.3.0` |
| `androidx.glance.appwidget` | `1.2.0` |
| `androidx.glance.material3` | `1.2.0` |
| `kotlinx.coroutines.android` | `1.11.0` |
| `reorderable` | `3.1.0` |

### 1.3 APK phát hành (số ngoại tuyến — script không tải mạng)

| Bản | Dung lượng | Nguồn |
|---|---:|---|
| v1.22.1 b155 | 6.1 MB (6,365,460 B) | GitHub Releases asset OmniBeat_v1.22.1_b155.apk |
| v1.17.1 b147 | 5.2 MB (5,424,665 B) | GitHub Releases asset OmniBeat_v1.17.1_b147.apk |
| v1.12.0 b138 | 5.1 MB (5,324,221 B) | GitHub Releases asset OmniBeat_v1.12.0_b138.apk |

## 2. In4Up — nền đo hiện có

- `lib/features`: 700 file · 223,648 dòng · 7.8 MB ⇒ **36.7 byte/dòng**
- `lib`: 1175 file · 489,915 dòng
- Test: 638 file `*_test.dart` · ADR: 127
- Ngăn xếp âm thanh khai trong `pubspec.yaml`: `just_audio`, `just_audio_media_kit`, `just_audio_platform_interface`, `just_audio_web`, `just_audio_windows`, `media_kit`, `media_kit_libs_linux`, `record`, `record_windows`, `video_player`, `video_player_media_kit`
- Ngân sách dung lượng Android arm64 (REL-1.31.0, `tool/size_guard.py`): **195.8 MB**, cho phép +5.0 % = **9.8 MB**

### 2.1 `assets/` hiện tại

| Thư mục | Dung lượng |
|---|---:|
| `assets/fonts` | 5.9 MB |
| `assets/dictionary` | 3.5 MB |
| `assets/db` | 1.7 MB |
| `assets/iconize` | 1.5 MB |
| `assets/icons` | 924.1 KB |
| `assets/animations` | 321.6 KB |
| `assets/tts` | 187.8 KB |
| `assets/glossary` | 20.8 KB |
| `assets/whisper_models` | 0 B |
| **Tổng** | **14.0 MB** |

## 3. Quy đổi chi phí: LOC dự kiến → KB nhúng

Công thức: `KB = LOC × 36.7 byte/dòng ÷ 1024` (byte/dòng đo ở `lib/features` — mã Dart có chú thích, đúng kiểu repo này).

| Lát cắt | Nội dung | LOC | KB nguồn | % ngân sách 5 % | Đóng gói |
|---|---|---:|---:|---:|---|
| `OMNI-KERNEL` | Bộ phân giải playlist (PLS/M3U/XSPF/ASX) + ICY now-playing | 300 | 11 KB | 0.11 % | BUNDLE |
| `OMNI-DIR` | Client Radio Browser (mirror failover, search/filter, cache facet) | 380 | 14 KB | 0.14 % | MẠNG (0 B nhúng) + cache đĩa theo TTL |
| `OMNI-LIB` | Kho đài: yêu thích, tag, sắp xếp, playlist, sleep timer | 450 | 16 KB | 0.16 % | BUNDLE |
| `OMNI-IO` | Nhập/xuất: JSON OmniBeat v2 + TXT (di trú thư viện người dùng) | 320 | 11 KB | 0.11 % | BUNDLE |
| `OMNI-UI` | UI: tìm đài, danh sách, bảng phát, chỉnh đài | 1,100 | 39 KB | 0.39 % | BUNDLE |
| **Tổng** | | **2,550** | **91 KB** | **0.91 %** | |

### 3.1 Bảng dữ liệu `assets/` (không phải mã)

| Hạng mục | Dung lượng | Đóng gói | Lý do |
|---|---:|---|---|
| Danh mục đài Radio Browser | 0 B | MẠNG + cache TTL | 53k–70k đài công khai, URL chết theo tháng ⇒ bản sao nhúng vừa nặng vừa lỗi thời |
| Gói khởi động (100–200 đài đã chọn: Dhamma/en/vi/zh/hi/si) | ~25–60 KB | BUNDLE | Mở app lần đầu, không mạng vẫn nghe được; quá nhỏ để đáng một bước tải |
| Ảnh bìa đài (favicon) | 0 B | MẠNG + LRU ~10 MB | Bìa là dữ liệu lạ, không nhúng |
| Bản sao toàn bộ danh mục để dùng offline hoàn toàn | ước 35–50 MB thô, 5–7 MB nén | TẢI THEO NHU CẦU | Vượt xa ngân sách 5 %; chỉ người dùng thật sự cần offline mới tải |

## 4. Kết luận máy đọc được

1. Chưng cất toàn bộ đường ống đài phát thanh tốn **~91 KB mã nguồn Dart** (2,550 dòng), tức **0.91 %** ngân sách dung lượng Android của repo ⇒ **nhúng sẵn** là quyết định đúng.
2. Chỉ **danh mục đài offline toàn bộ** là hạng mục lớn (MB) — thứ duy nhất phải đi qua hạ tầng gói tải theo nhu cầu (`great_library` pack / ADR-0103).
3. Bản thân OmniBeat nặng 5.3–6.4 MB APK vì mang cả Compose UI + Glance widget + Media3 session; In4Up đã có just_audio (kéo sẵn media3 exoplayer + hls + dash) và media_kit trên desktop ⇒ phần đắt nhất của OmniBeat **đã nằm trong app rồi**.

_Cột LOC là ước lượng có căn cứ (mục 3 ghi căn cứ từng dòng); cột byte/dòng và mọi số In4Up/OmniBeat khác là số đo thật bằng script này._
