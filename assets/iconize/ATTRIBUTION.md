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
- Giấy phép: **WordNet 3.0 License** (BSD-style, cho phép dùng/sao chép/phân
  phối bản dẫn xuất với điều kiện giữ ghi chú). Ghi chú bắt buộc:
  > WordNet 3.0 Copyright 2006 by Princeton University. All rights reserved.
  > THIS SOFTWARE AND DATABASE IS PROVIDED "AS IS" AND PRINCETON UNIVERSITY
  > MAKES NO REPRESENTATIONS OR WARRANTIES, EXPRESS OR IMPLIED.
- Dạng đóng gói: byte POS trong `concreteness.bin` dẫn xuất từ tần suất
  sense (`tagsense_cnt`) của index.noun/index.verb/index.adj.

## 4. Unicode CLDR — map từ → emoji (CHỈ DÙNG LÚC BUILD, không bundle)

- Nguồn: <https://github.com/unicode-org/cldr-json>
  (cldr-annotations-full, en).
- Giấy phép: **Unicode License v3** — <https://www.unicode.org/license.txt>.
- Annotations chỉ dùng lúc build để chọn icon cho từ; không có dữ liệu CLDR
  nào được đóng gói trong app.

## 5. wordfreq — xếp hạng tần suất (CHỈ DÙNG LÚC BUILD, không bundle)

- Nguồn: thư viện Python `wordfreq` (Robyn Speer) — pip, bản ghi trong
  `tool/iconize/README.md`.
- Chỉ dùng THỨ TỰ tần suất lúc build để cắt `--max-icons`; không giá trị
  tần suất nào được đóng gói trong app.

## 6. Ảnh người dùng gán cho từ vựng

- Là tài sản của người dùng, chỉ lưu cục bộ trên máy (Hive/local storage),
  không thuộc phạm vi ghi công này.

## Bảng tóm tắt

| Nguồn | Giấy phép | Vai trò | Bundle? |
|---|---|---|---|
| Twemoji (jdecked) | CC-BY 4.0 | SVG icon | ✔ `icons_bundle.bin` |
| Lancaster Sensorimotor Norms 2020 | CC BY 4.0 | điểm cụ thể (dẫn xuất) | ✔ `concreteness.bin` |
| Princeton WordNet 3.0 | WordNet License | từ loại (dẫn xuất) | ✔ byte POS |
| Unicode CLDR annotations | Unicode License v3 | map từ→emoji lúc build | ✘ |
| wordfreq | (thư viện build) | thứ tự tần suất lúc build | ✘ |
| Ảnh người dùng | của người dùng | icon ưu tiên tầng 1 | cục bộ |
