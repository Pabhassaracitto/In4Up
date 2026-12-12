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
  giấy phép được chép dưới đây và file này được đóng gói kèm app
  (`assets/iconize/` nằm trong `pubspec.yaml`). Giấy phép KHÔNG yêu cầu
  hiển thị trong UI.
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
  trong `icon_index.bin` dẫn xuất từ annotations lúc build. Unicode-3.0
  cho phép notice nằm "in associated Documentation" → notice dưới đây trong
  file đóng gói kèm app là đủ; KHÔNG yêu cầu hiển thị UI:
  > Copyright © 1991-2026 Unicode, Inc. All rights reserved.
  > Distributed under the Terms of Use in
  > <https://www.unicode.org/copyright.html>. UNICODE LICENSE V3 — toàn văn:
  > <https://www.unicode.org/license.txt>. Dữ liệu được cung cấp "AS IS",
  > không kèm bảo đảm dưới bất kỳ hình thức nào.

## 5. wordfreq — xếp hạng tần suất (CHỈ DÙNG LÚC BUILD, không bundle)

- Nguồn: thư viện Python `wordfreq` 3.1.1 (Robyn Speer) — pip.
- Vai trò danh nghĩa: thứ tự tần suất để cắt `--max-icons`. **Đã chứng minh
  bằng rebuild đối chứng (12/2026): với asset hiện tại wordfreq KHÔNG ảnh
  hưởng byte nào** — số ứng viên match (1.227) < trần 2.000 nên không có
  cắt xếp hạng, và mọi bảng đầu ra sort theo khóa chữ cái. Rebuild với stub
  `zipf_frequency ≡ 0` cho ra 3 file .bin sha256 GIỐNG HỆT. Kết luận:
  không có nội dung dẫn xuất từ wordfreq trong bản phân phối; chỉ ghi nhận
  nguồn tại đây. (Nếu sau này số ứng viên vượt trần, xem lại mục này.)

## 6. Ảnh người dùng gán cho từ vựng

- Là tài sản của người dùng, chỉ lưu cục bộ trên máy (Hive/local storage),
  không thuộc phạm vi ghi công này.

## Bảng tóm tắt + phân loại nghĩa vụ notice (theo prompt HUB 12/2026)

Phân loại: **[A] phải kèm bản phân phối** · **[B] phải hiện trong app** ·
**[C] chỉ cần lưu nguồn** · **[D] chưa xác định**. File này nằm trong
`assets/iconize/` nên ĐƯỢC đóng gói theo app → mọi nghĩa vụ [A] thỏa mãn
không cần đổi UI. Sheet ghi công trong app (đã có, đã test) là mức
"reasonable manner" vượt yêu cầu cho CC-BY — giữ nguyên, không thêm UI mới.

| Nguồn | Giấy phép | Bundle? | Nghĩa vụ | Đáp ứng |
|---|---|---|---|---|
| Twemoji (jdecked) | CC-BY 4.0 | ✔ `icons_bundle.bin` | [A] ghi công + link giấy phép, "reasonable manner" (CC BY 4.0 §3(a)) | file này + sheet in-app |
| Lancaster Norms 2020 | CC BY 4.0 (trang OSF 7emr6 ghi "CC-By Attribution 4.0 International") | ✔ `concreteness.bin` (dẫn xuất) | [A] như trên + ghi rõ có sửa đổi | file này (mục 2) + sheet in-app |
| Princeton WordNet 3.0 | WordNet License | ✔ byte POS (dẫn xuất) | [A] toàn văn notice trên mọi bản sao | toàn văn ở mục 3, đóng gói |
| Unicode CLDR | Unicode-3.0 | ✘ data; ✔ lựa chọn map (dẫn xuất) | [A] notice trong "associated Documentation" | notice ở mục 4, đóng gói |
| wordfreq 3.1.1 | thư viện build | ✘ (chứng minh 0 ảnh hưởng byte) | [C] | mục 5 |
| Ảnh người dùng | của người dùng | cục bộ | — | mục 6 |

Không nguồn nào thuộc [B] (bắt buộc hiện UI) — sheet in-app hiện có là tự
nguyện/thiện chí, đồng thời gánh luôn nghĩa vụ [A] của CC-BY ở mức cao.
