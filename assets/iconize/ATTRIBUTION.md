# Attribution — assets/iconize (ICONIZE-001, ADR-0101)

Nội dung thư mục này do `tool/iconize/build_icon_assets.py` sinh ra.
KHÔNG sửa tay — chạy lại tool để tái sinh (output tất định).

## icons_bundle.bin

SVG từ **Twemoji** (https://github.com/jdecked/twemoji)
— Copyright 2020 Twitter, Inc and other contributors; duy trì bởi Jdecked
và cộng đồng. Đồ họa phát hành theo **CC-BY 4.0**
(https://creativecommons.org/licenses/by/4.0/).
Dòng attribution này PHẢI xuất hiện trong màn About của app khi tính năng
Iconize phát hành (tiêu chí nghiệm thu Khối E, blueprint mục 7.2).

## concreteness.bin (kèm xếp hạng tần suất SUBTLEX)

Dẫn xuất từ: Brysbaert, M., Warriner, A.B., & Kuperman, V. (2014).
*Concreteness ratings for 40 thousand generally known English word lemmas.*
Behavior Research Methods, 46, 904–911. Citation bắt buộc giữ nguyên.

**Điều khoản phân phối — XÁC MINH 2026-12-11 (nghiệm thu HUB #355 vòng 2
mục 5), không còn ghi chung chung "miễn phí cho nghiên cứu":**

- Trang phát hành của nhóm tác giả (crr.ugent.be/archives/1330, bản lưu
  web.archive.org/web/20230925032140/http://crr.ugent.be/archives/1330)
  ghi giấy phép **CC BY-NC-ND 3.0 Unported**. Mirror GitHub
  `ArtsEngine/concreteness` (nguồn tải của build tool) **không có file
  LICENSE** → không cấp thêm quyền gì.
- NC-ND = phi thương mại + **không phân phối bản dẫn xuất**.
  `concreteness.bin` là bản dẫn xuất (lọc ≥3.5, làm tròn ×10, gộp POS)
  được đóng gói trong app ⇒ **trạng thái phân phối: CHỜ OWNER QUYẾT**,
  các phương án: (a) xin phép tác giả qua email — tiền lệ: wordfreq đã
  được Marc Brysbaert cho phép phân phối SUBTLEX "for any purpose" qua
  email (github.com/rspeer/wordfreq, mục License); (b) thay nguồn bằng
  Lancaster Sensorimotor Norms 2020 — **CC BY 4.0** trên OSF
  (osf.io/7emr6), cho dẫn xuất + phân phối, cần rebuild asset; (c) không
  bundle, nhận bảng do người dùng tự cung cấp.
- SUBTLEX-US: app **không bundle** giá trị tần suất — build tool chỉ dùng
  THỨ TỰ xếp hạng để cắt top icon. Giấy phép nguồn ghi không thống nhất
  (OpenLexicon: CC BY-SA; trang OSF chính thức osf.io/djpqz: "Other");
  ghi nhận ở đây để minh bạch mức phơi nhiễm (chỉ thứ tự, không dữ liệu).

## icon_index.bin

Map lemma→emoji dẫn xuất lúc build từ **Unicode CLDR** annotations
(https://github.com/unicode-org/cldr-json) — Unicode License v3
(https://www.unicode.org/license.txt). Dữ liệu CLDR chỉ dùng lúc build,
không bundle trong app.

## irregular_lemmas.json

Bảng curated của dự án In4Up (nguồn: `tool/iconize/data/irregular_lemmas.json`),
cùng giấy phép với repo.
