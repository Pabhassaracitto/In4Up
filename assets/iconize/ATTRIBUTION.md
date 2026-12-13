# Ghi công & giấy phép — assets/iconize (ICONIZE-001)

Nội dung ghi công hiển thị TRONG APP tại sheet "Mật độ icon hóa" →
"Nguồn icon & giấy phép" (widget `IconizeAttributionBody` — nhúng lại được
ở màn About khi màn đó ra đời). File này là bản đầy đủ phía repo.

## 1. Twemoji — đồ họa icon (BUNDLE trong app)

- Nguồn: <https://github.com/jdecked/twemoji> (fork duy trì cộng đồng).
- © 2020 Twitter, Inc và cộng đồng đóng góp; duy trì bởi Jdecked.
- Giấy phép đồ họa: **CC-BY 4.0** — <https://creativecommons.org/licenses/by/4.0/>.
- Dạng đóng gói: SVG gốc, không sửa đổi, gói trong `icons_bundle.bin`.

## 2. Lancaster Sensorimotor Norms — điểm cụ thể từ vựng (DẪN XUẤT, bundle)

- Nguồn: Lynott, D., Connell, L., Brysbaert, M., Brand, J., & Carney, J.
  (2020). *The Lancaster Sensorimotor Norms: multidimensional measures of
  perceptual and action strength for 39,707 English words.* Behavior
  Research Methods, 52, 1271–1291.
- Phát hành chính thức: <https://osf.io/7emr6/> — giấy phép **CC BY 4.0**
  (cho phép phân phối bản dẫn xuất kèm ghi công).
- Dạng đóng gói: `concreteness.bin` lưu điểm DẪN XUẤT = max cường độ
  5 giác quan ngoại cảm (Visual/Haptic/Auditory/Gustatory/Olfactory),
  map affine về thang ngưỡng engine (xem `tool/iconize/build_icon_assets.py`),
  kèm bảng hiệu chỉnh biên tập tự soạn
  (`tool/iconize/data/concreteness_overrides.json`).
- **Lịch sử nguồn**: bản build trước dùng Brysbaert, Warriner & Kuperman
  (2014) — xác minh vòng nghiệm thu 10/2026 cho thấy giấy phép gốc là
  **CC BY-NC-ND 3.0** (crr.ugent.be/archives/1330): điều khoản ND không cho
  phân phối bản dẫn xuất → đã thay nguồn theo quyết định owner. Không còn
  dữ liệu Brysbaert 2014 hay SUBTLEX nào trong asset đóng gói.

## 3. Princeton WordNet 3.0 — từ loại (DẪN XUẤT, bundle)

- Nguồn: WordNet 3.0, Princeton University — <https://wordnet.princeton.edu/>.
- Giấy phép: **WordNet 3.0 License**. Điều kiện: notice + điều khoản +
  disclaimer phải xuất hiện trên MỌI bản sao của database/bản sửa đổi đem
  phân phối → vì byte POS trong `concreteness.bin` là bản dẫn xuất, TOÀN VĂN
  giấy phép được chép dưới đây; `pubspec.yaml` khai báo kèm thư mục
  `assets/iconize/`, nhưng cần kiểm file trong từng artifact và cách người
  nhận tiếp cận. Giấy phép không yêu cầu một UI riêng.
- Dạng đóng gói: byte POS trong `concreteness.bin` dẫn xuất từ tần suất
  sense (`tagsense_cnt`) của index.noun/index.verb/index.adj.
- Toàn văn (verbatim từ file LICENSE trong bản phân phối WordNet 3.0):

```text
WordNet Release 3.0

This software and database is being provided to you, the LICENSEE, by
Princeton University under the following license.  By obtaining, using
and/or copying this software and database, you agree that you have
read, understood, and will comply with these terms and conditions.:

Permission to use, copy, modify and distribute this software and
database and its documentation for any purpose and without fee or
royalty is hereby granted, provided that you agree to comply with
the following copyright notice and statements, including the disclaimer,
and that the same appear on ALL copies of the software, database and
documentation, including modifications that you make for internal
use or for distribution.

WordNet 3.0 Copyright 2006 by Princeton University.  All rights reserved.

THIS SOFTWARE AND DATABASE IS PROVIDED "AS IS" AND PRINCETON
UNIVERSITY MAKES NO REPRESENTATIONS OR WARRANTIES, EXPRESS OR
IMPLIED.  BY WAY OF EXAMPLE, BUT NOT LIMITATION, PRINCETON
UNIVERSITY MAKES NO REPRESENTATIONS OR WARRANTIES OF MERCHANT-
ABILITY OR FITNESS FOR ANY PARTICULAR PURPOSE OR THAT THE USE
OF THE LICENSED SOFTWARE, DATABASE OR DOCUMENTATION WILL NOT
INFRINGE ANY THIRD PARTY PATENTS, COPYRIGHTS, TRADEMARKS OR
OTHER RIGHTS.

The name of Princeton University or Princeton may not be used in
advertising or publicity pertaining to distribution of the software
and/or database.  Title to copyright in this software, database and
any associated documentation shall at all times remain with
Princeton University and LICENSEE agrees to preserve same.
```

## 4. Unicode CLDR — map từ → emoji (dùng lúc build; LỰA CHỌN map là dẫn xuất)

- Nguồn: <https://github.com/unicode-org/cldr-json>
  (cldr-annotations-full, en).
- Giấy phép: **Unicode License v3** (SPDX `Unicode-3.0`) —
  <https://www.unicode.org/license.txt>.
- File annotations KHÔNG được đóng gói; tuy nhiên LỰA CHỌN cặp từ→emoji
  trong `icon_index.bin` dẫn xuất từ annotations lúc build. Unicode-3.0 điều
  kiện (a)/(b): "this copyright and permission notice" phải xuất hiện kèm
  bản sao HOẶC trong associated Documentation → chép NGUYÊN VĂN dưới đây
  (từ file `LICENSE` của đúng bản cldr-json đã dùng); KHÔNG yêu cầu UI.
- Phiên bản nguồn đã dùng: repo `unicode-org/cldr-json`, commit
  `7d2b9cb11cec` (main, 2026-10-26); file
  `cldr-json/cldr-annotations-full/annotations/en/annotations.json`
  git-blob `e8c3ab09106c18940475c5e9d3d370e5170170f6`,
  sha256 `6b6b6e0e5f211bc31cf3fa39f385d80dea6cd19ee19bbc6db9071fce3ae5d360`.
- Toàn văn notice (verbatim `LICENSE`, cùng commit):

```text
UNICODE LICENSE V3

COPYRIGHT AND PERMISSION NOTICE

Copyright © 2015-2024 Unicode, Inc.

NOTICE TO USER: Carefully read the following legal agreement. BY
DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

Permission is hereby granted, free of charge, to any person obtaining a
copy of data files and any associated documentation (the "Data Files") or
software and any associated documentation (the "Software") to deal in the
Data Files or Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, and/or sell
copies of the Data Files or Software, and to permit persons to whom the
Data Files or Software are furnished to do so, provided that either (a)
this copyright and permission notice appear with all copies of the Data
Files or Software, or (b) this copyright and permission notice appear in
associated Documentation.

THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
THIRD PARTY RIGHTS.

IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
FILES OR SOFTWARE.

Except as contained in this notice, the name of a copyright holder shall
not be used in advertising or otherwise to promote the sale, use or other
dealings in these Data Files or Software without prior written
authorization of the copyright holder.

SPDX-License-Identifier: Unicode-3.0
```

## 5. wordfreq — xếp hạng tần suất (CHỈ DÙNG LÚC BUILD, không bundle)

- Nguồn: thư viện Python `wordfreq` 3.1.1 (Robyn Speer) — pip.
- Vai trò danh nghĩa: thứ tự tần suất để cắt `--max-icons`. Quan sát
  (phạm vi GIỚI HẠN ở đúng bộ đầu vào/phiên bản ghi ở mục "Tái lập" dưới):
  rebuild đối chứng với stub `zipf_frequency ≡ 0` cho ra 3 file .bin sha256
  giống hệt — nhất quán với code (`pick_icons` chỉ dùng freq để sort ứng
  viên; 1.227 ứng viên < trần 2.000 nên không có cắt; mọi writer sort theo
  khóa chữ cái). KHÔNG khái quát thành khẳng định pháp lý tuyệt đối cho
  mọi đầu vào; nếu số ứng viên vượt trần hoặc đổi nguồn, mục này phải xem
  lại. HUB **chưa tái lập độc lập** thí nghiệm (trạng thái 12/2026).

### Tái lập thí nghiệm + định danh đầu vào/đầu ra (build 12/2026)

Đầu vào (sha256, Python 3.11.2, wordfreq 3.1.1):

| File | sha256 / định danh |
|---|---|
| `lancaster_norms.csv` (mirror `julianeugarten/Lancaster-Sensorimotor-Norms`, git-blob `54e012a6c642…`; gốc osf.io/7emr6) | `b827794ad4e2a4f3f985aa755b1fca0a4b4bba28b2f6900d7444cddc79a2cbb5` |
| `wordnet.zip` (nltk/nltk_data gh-pages, packages/corpora, git-blob `3c68cd207844…`) | `cbda5ea6eef7f36a97a43d4a75f85e07fccbb4f23657d27b4ccbc93e2646ab59` |
| `cldr_annotations_en.json` (cldr-json commit `7d2b9cb11cec`) | `6b6b6e0e5f211bc31cf3fa39f385d80dea6cd19ee19bbc6db9071fce3ae5d360` |
| Twemoji `assets/svg` | commit `b6b55fef1e8636b540a6d016a4729ca8cdf2e60b` |

Đầu ra cam kết trong repo (sha256):

| File | sha256 |
|---|---|
| `concreteness.bin` | `710034ddba65b122828d6f947ab59e67cbf018ad6a9ac5e021372dad1935e162` |
| `icon_index.bin` | `16cae6f72e138eaf8cf004e2d503a7dbba3af892c05157f85c7d973ba12d4e89` |
| `icons_bundle.bin` | `2c39e79acbc293c8ca7cffb89787e117a029c43fbcf498f00e854e9c7765f382` |

Lệnh tái lập stub (từ gốc repo, nguồn ở `/tmp/iconize_src`):

```bash
mkdir -p /tmp/nofreq_stub /tmp/out_nofreq
printf 'def zipf_frequency(word, lang): return 0.0\n' \
  > /tmp/nofreq_stub/wordfreq.py
PYTHONPATH=/tmp/nofreq_stub python3 tool/iconize/build_icon_assets.py \
  --lancaster /tmp/iconize_src/lancaster_norms.csv \
  --wordnet   /tmp/iconize_src/wordnet \
  --cldr      /tmp/iconize_src/cldr_annotations_en.json \
  --twemoji   /tmp/iconize_src/twemoji/assets/svg \
  --out       /tmp/out_nofreq --max-icons 2000
for f in concreteness.bin icon_index.bin icons_bundle.bin; do
  cmp -s assets/iconize/$f /tmp/out_nofreq/$f && echo "$f IDENTICAL"
done
```

## 6. Ảnh người dùng gán cho từ vựng

- Là tài sản của người dùng, chỉ lưu cục bộ trên máy (Hive/local storage),
  không thuộc phạm vi ghi công này.

## Bằng chứng đóng gói file này vào bản phân phối

- Khai báo: `pubspec.yaml` mục `assets:` có dòng `- assets/iconize/` → theo
  dự kiến file `ATTRIBUTION.md` được đóng gói theo cơ chế Flutter. Đây là
  **khai báo**, chưa phải bằng chứng file có trong từng artifact thật.
- Trạng thái kiểm trên artifact: **chưa kiểm** (12/2026) — kiểm khi QA beta
  gộp kế tiếp, không build nhánh lẻ. Lệnh kiểm theo nền:
  - Android APK: `unzip -l app.apk | grep "assets/iconize/ATTRIBUTION.md"`
    (đường dẫn đầy đủ `assets/flutter_assets/assets/iconize/…`).
  - iOS IPA: `unzip -l app.ipa | grep "flutter_assets/assets/iconize/ATTRIBUTION.md"`.
  - Windows/Linux: kiểm file `data/flutter_assets/assets/iconize/ATTRIBUTION.md`
    trong thư mục bản dựng hoặc gói đã giải nén.
  - Web: kiểm file dưới `assets/assets/iconize/…` và manifest của bản build.
- Đường tiếp cận cho người nhận ("associated documentation"): **chưa kiểm**
  cách người nhận tìm/đọc toàn văn trong từng nền tảng. Sheet trong app ghi
  công Twemoji, Lancaster, WordNet và CLDR, có link Twemoji và CC-BY; sheet
  không hiển thị toàn văn các notice. Bản sao file này có trong repo nguồn;
  chưa suy ra từ đó rằng mỗi bản phân phối đã đáp ứng mọi nghĩa vụ.

## Bảng tóm tắt + phân loại nghĩa vụ notice (theo prompt HUB 12/2026)

Phân loại: **[A] phải kèm bản phân phối** · **[B] phải hiện trong app** ·
**[C] chỉ cần lưu nguồn** · **[D] chưa xác định**. Đây là phân loại làm
việc, chưa phải kết luận hoàn tất tuân thủ. `pubspec.yaml` khai báo file này;
phải kiểm artifact và khả năng tiếp cận của người nhận trên từng nền tảng.
Sheet ghi công đã có trong app; chưa đề xuất thêm UI, nhưng việc có sheet
không thay thế kiểm tra các notice bắt buộc kèm bản phân phối.

| Nguồn | Giấy phép | Bundle? | Nghĩa vụ | Đáp ứng |
|---|---|---|---|---|
| Twemoji (jdecked) | CC-BY 4.0 | ✔ `icons_bundle.bin` | [A] ghi công + link giấy phép, "reasonable manner" (CC BY 4.0 §3(a)) | file này + sheet in-app |
| Lancaster Norms 2020 | CC BY 4.0 (trang OSF 7emr6 ghi "CC-By Attribution 4.0 International") | ✔ `concreteness.bin` (dẫn xuất) | [A] như trên + ghi rõ có sửa đổi | file này (mục 2) + sheet in-app |
| Princeton WordNet 3.0 | WordNet License | ✔ byte POS (dẫn xuất) | [A] toàn văn notice trên mọi bản sao | toàn văn ở mục 3; đóng gói chưa kiểm |
| Unicode CLDR | Unicode-3.0 | ✘ data; ✔ lựa chọn map (dẫn xuất) | [A] notice trong "associated Documentation" | notice ở mục 4; đóng gói chưa kiểm |
| wordfreq 3.1.1 | thư viện build | ✘ (quan sát 0 ảnh hưởng byte với đầu vào đã pin — mục 5) | [C] | mục 5 |
| Ảnh người dùng | của người dùng | cục bộ | — | mục 6 |

Theo phân loại hiện tại không nguồn nào cần bổ sung UI riêng; không suy ra
rằng mọi nghĩa vụ [A] đã hoàn tất khi chưa kiểm bản phân phối và cách tiếp cận.
