# tool/iconize — Build tool asset cho ICONIZE-001 (lane 001a)

Sinh core bundle `assets/iconize/` cho Iconize Engine (ADR-0101, blueprint
`docs/iconize_visual_context_blueprint.md`). Loader Dart (lane ICONIZE-001b)
**phải đọc đúng đặc tả dưới đây** — file này là hợp đồng format.

## Chạy

```bash
# 1. Tải nguồn (KHÔNG commit vào repo — để ngoài, ví dụ /tmp/iconize_src):
#    - Lancaster Sensorimotor Norms (CC BY 4.0): bản chính thức osf.io/7emr6
#        → Lancaster_sensorimotor_norms_for_39707_words.csv
#    - WordNet 3.0 (Princeton): ví dụ wordnet.zip trong nltk/nltk_data
#        (packages/corpora) — cần index.noun / index.verb / index.adj
#    - CLDR en annotations: github.com/unicode-org/cldr-json
#        → cldr-json/cldr-annotations-full/annotations/en/annotations.json
#    - Twemoji SVG: git clone --depth 1 --filter=blob:none --sparse \
#        https://github.com/jdecked/twemoji && git sparse-checkout set assets/svg
#    - pip install wordfreq   (bản dùng cho asset hiện tại: 3.1.1)
# 2. Build (từ gốc repo):
python3 tool/iconize/build_icon_assets.py \
  --lancaster /tmp/iconize_src/lancaster_norms.csv \
  --wordnet   /tmp/iconize_src/wordnet \
  --cldr      /tmp/iconize_src/cldr_annotations_en.json \
  --twemoji   /tmp/iconize_src/twemoji/assets/svg \
  --out       assets/iconize --max-icons 2000
```

Tool tự `verify()` sau khi ghi (đọc lại, binary-search "cat", kiểm SVG payload).
Chạy lại cho output **tất định** (sort ổn định mọi bước) — diff git sạch.

## Luật chọn từ (ADR-0101 hiệu chỉnh theo nguồn Lancaster — 10/2026)

- Điểm "concreteness" = **max cường độ 5 giác quan ngoại cảm** Lancaster
  (Visual/Haptic/Auditory/Gustatory/Olfactory, thang 0–5; loại Interoceptive
  vì đẩy từ cảm xúc lên cao). Map affine về thang lưu:
  `stored = 4.0 + (raw − 3.6) × 1.0/1.4` → ngưỡng build raw 3.6 ≡ ngưỡng
  engine 4.0 (engine Dart GIỮ NGUYÊN 4.0/4.5, không đổi code).
- Từ loại: **WordNet 3.0** `tagsense_cnt` trội (hòa → synset_cnt → ưu tiên
  NOUN > ADJ > VERB) + bảng hiệu chỉnh biên tập
  `tool/iconize/data/concreteness_overrides.json` (tự soạn, kèm lý do).
- CHỈ danh từ vào index (`raw ≥ 3.6`). Tính từ KHÔNG vào index ở bản nguồn
  này: thang ngoại cảm không tách được màu sắc/thuộc tính (red 4.56 sẽ lọt
  ngưỡng 4.5 cũ) — giữ chữ toàn bộ, engine không đổi vì index không cấp
  key `|ADJ`. Động từ: KHÔNG vào index v1 (chốt #1 — default giữ chữ).
- Xếp hạng: điểm match (tts exact 100 > "X face" 90 > keyword 60) →
  tần suất `wordfreq` (zipf) giảm dần → alphabet. Cắt tại `--max-icons`.
  wordfreq chỉ dùng THỨ TỰ lúc build, không bundle giá trị.
- **Lịch sử nguồn**: Brysbaert et al. 2014 (+cột SUBTLEX) bị thay 10/2026
  sau khi xác minh giấy phép CC BY-NC-ND 3.0 (ND cấm phân phối dẫn xuất) —
  chi tiết trong `assets/iconize/ATTRIBUTION.md`.
- Loại emoji da (skin-tone) + cờ quốc gia (regional indicator) từ gốc.

## Đặc tả format (little-endian, mọi file .bin)

### Header chung (16 byte)

| offset | size | nội dung |
|---|---|---|
| 0 | 8 | magic ASCII `ICNB0001` |
| 8 | 4 | u32 version = 1 |
| 12 | 4 | u32 count |

### concreteness.bin — word → (concreteness, POS)

Chỉ chứa từ đơn điểm raw Lancaster ≥ 3.5 (engine chỉ cần quyết định quanh
ngưỡng stored 4.0/4.5 — từ dưới đó chắc chắn giữ chữ, khỏi tra). Byte
`conc10` lưu điểm ĐÃ map affine (xem Luật chọn từ) × 10.

```
header(16) · u32 offsets[count] (relative vào blob) · blob
record: u16 wordLen · word utf8 · u8 conc10 (điểm stored × 10) · u8 pos
pos: 0=NOUN 1=VERB 2=ADJ 3=OTHER
Sắp xếp theo word (byte order) → binary search qua offsets.
```

### icon_index.bin — "lemma|POS" → iconId

```
header(16) · u32 offsets[count] · blob
record: u16 keyLen · key utf8 ("cat|NOUN") · u16 iconId
Sắp xếp theo key (byte order). iconId = chỉ số TOC trong icons_bundle.bin.
```

### icons_bundle.bin — SVG Twemoji đóng gói

```
header(16)
TOC: count × 14 byte: u32 dataOff · u32 dataLen · u32 nameOff · u16 nameLen
name blob (ASCII, tên = codepoint Twemoji, vd "1f431")
data blob (SVG bytes thô)
dataOff/nameOff relative vào blob tương ứng; data blob bắt đầu ngay sau
name blob (= 16 + 14×count + tổng nameLen).
```

### irregular_lemmas.json

Map `dạng biến đổi → lemma` (JSON phẳng), nguồn curated tại
`tool/iconize/data/irregular_lemmas.json`. Lemmatizer lane 001b: tra bảng này
TRƯỚC, rồi mới áp luật đuôi (-s/-es/-ies/-ed/-ing).

## Giấy phép nguồn (attribution trong assets/iconize/ATTRIBUTION.md)

| Nguồn | Giấy phép | Vai trò |
|---|---|---|
| Twemoji (jdecked/twemoji) | CC-BY 4.0 | SVG icon (bundle) |
| Lancaster Sensorimotor Norms 2020 | CC BY 4.0 | điểm cụ thể dẫn xuất (bundle) |
| Princeton WordNet 3.0 | WordNet License | từ loại dẫn xuất (bundle) |
| Unicode CLDR annotations | Unicode License v3 | map emoji→keyword lúc build (không bundle) |
| wordfreq (pip) | thư viện build | thứ tự tần suất lúc build (không bundle) |

Lưu ý dung lượng: blueprint ước tính core ~2.1 MB; số thật in ra khi build —
ghi nhận chênh lệch (nếu có) vào lịch sử card KANBAN, không sửa ước tính cũ.
