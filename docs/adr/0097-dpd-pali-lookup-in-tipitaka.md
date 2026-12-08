# ADR-0097 — Tra Digital Pāḷi Dictionary trong Tipiṭaka reader

- Ngày: 2026-12-08
- Trạng thái: **triển khai bước đầu trên nhánh topic; chờ Flutter CI, kiểm tra DB phát hành thật và nghiệm thu thiết bị**.
- Phạm vi: tra Pāḷi cục bộ theo lựa chọn người dùng; không thay đổi dữ liệu kinh, engine dịch hay từ điển MDX hiện hữu.

## Bối cảnh

Tipiṭaka đã có lựa chọn văn bản Pāḷi và menu thao tác vùng chọn, nhưng chưa có kết nối tra cứu DPD. Hạ tầng dictionary pack hiện chỉ import MDX/SQLite thành dạng headword-definition chung; làm phẳng DB DPD sẽ bỏ mất quan hệ `lookup` → headword IDs → các nghĩa. DPD mobile DB cần adapter chuyên biệt.

Bản upstream được kiểm tra là [`v0.4.20261124`](https://github.com/digitalpalidictionary/dpd-db/releases/tag/v0.4.20261124): `dpd-mobile-db.zip`, SHA-256 `3f37f523b79c055d4c171a8d3cfa1f54731012041343e3a1c199b580cf304f09`. Release ghi giấy phép [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Kích thước tải khoảng 196 MiB; DB sau giải nén xấp xỉ 1.1 GB theo [tài liệu upstream](https://github.com/digitalpalidictionary/dpd-koreader). Những con số này là ước tính theo release/tài liệu đã xem, không phải benchmark trên thiết bị In4Up.

## Quyết định

1. **Tải tự chọn, không đóng gói DB.** Người dùng có thể tra từ đang chọn trong reader hoặc tra một token từ ô tìm kiếm Tipiṭaka; nếu chưa cài thì cùng một sheet giải thích dung lượng, yêu cầu lưu trữ, nguồn và license trước khi cho tải. Không auto-download và không khóa việc đọc khi không có mạng. Không thêm một tab từ điển độc lập vào thư viện vì lookup nên bám theo ngữ cảnh.
2. **Dùng adapter SQLite DPD riêng, chỉ đọc.** Xác minh các bảng/cột cần thiết trước khi thay DB hoạt động; kiểm SHA-256 trước giải nén; chỉ chấp nhận entry `dpd-mobile.db`; staging → kiểm schema → thay file có rollback. Gỡ từ điển chỉ xóa dữ liệu DPD đã tải, không đụng Tipiṭaka.
3. **Tra chính xác theo key DPD.** Dùng `lookup.lookup_key`, giải mã ID trong `lookup.headwords`, rồi lấy các sense từ `dpd_headwords`. Tra cứu bước đầu hỗ trợ dạng key chính xác và biến thể niggahīta `ṃ/ṁ`; chưa tuyên bố hỗ trợ đầy đủ fuzzy, phân tích compounds, root/family, paradigm hoặc mọi dạng Unicode chuẩn hóa.
4. **Tôn trọng nguồn và giới hạn ý nghĩa.** Nghĩa DPD hiện hiển thị bằng tiếng Anh, có nhãn lemma/part of speech; không tự dịch chúng sang tiếng Việt. Giữ attribution và license trong UI. DB chỉ ở app storage của người dùng; bản hiện tại không gửi từ được tra ra mạng.
5. **Phiên bản được ghim có kiểm soát.** Mỗi lần cập nhật DPD cần cập nhật URL, release version và checksum đã xác minh. Không theo URL `latest` mutable một cách mù quáng; chưa có kiểm tra cập nhật runtime hay resume download.

## Các pha

- **Pha 1 — dữ liệu offline:** downloader, checksum, extraction an toàn, schema validation, thay thế có rollback và tra key/senses.
- **Pha 2 — reader:** thêm mục tra DPD vào sheet của từ được chọn trong khối Pāḷi; cài đặt chỉ sau hành động rõ ràng; sheet quản lý có hiển thị phiên bản, xóa và cài lại khi version khác.
- **Pha 3 — glossary Pāḷi→Việt:** pipeline glossary/protect-token đã tồn tại. Trước khi sửa nghĩa phải rà từng mục có nguồn, ngữ cảnh và người duyệt; không coi một gloss tiếng Anh của DPD là bản dịch tiếng Việt chuẩn. Những nghĩa đáng ngờ trong seed hiện được ghi nhận ở `docs/dictionary/PALI_GLOSSARY_REVIEW.md`; chưa tự đổi/xóa dữ liệu người dùng trong Hive.
- **Pha 4 — DharmaMitra/MITRA:** để riêng như nghiên cứu trực tuyến. Chưa có xác nhận đủ về API production Pāḷi→Việt, SLA, privacy và điều khoản; không đưa vào luồng reader mặc định.

## Chưa hoàn thành / cổng nghiệm thu

- **i18n handoff cho cổng 251e:** nhãn UI tĩnh và progress message gọi `context.uiText`, nhưng chưa có mục trong bảng dịch `AppUITranslations`; lỗi kỹ thuật hiện hiển thị nguyên văn. Theo `AGENT-SYNC.md`, không tự sửa ARB/catalogues hoặc generated files trong nhánh này. Cần gửi source strings để cổng tích hợp bổ sung đủ locale: `Look up in the Pāḷi dictionary`; `Pāḷi dictionary`; `Digital Pāḷi Dictionary by Bodhirasa Bhikkhu · CC BY-NC-SA 4.0. Attribution, non-commercial and share-alike terms apply.`; `Get offline Pāḷi lookup with the Digital Pāḷi Dictionary. Nothing downloads until you choose to install it.`; `Download: about 196 MiB. Allow about 1.3 GB free for a first install; the installed database is about 1.1 GB. Updates need extra temporary space.`; `Download and install DPD`; `Installed version: {version}` (placeholder); `Install current DPD release`; `Remove dictionary`; `Remove the Pāḷi dictionary?`; `The downloaded DPD database will be deleted from this device. The Tipiṭaka text will stay available.`; `No exact DPD entry found. Try another Pāḷi form.`; `Dictionary data stays on this device; lookup works offline after installation.`; `Preparing download…`; `Connecting to the official DPD release…`; `Downloading DPD… {received}/{total} MiB`; `Verifying the download…`; `Extracting the dictionary…`; `Checking the DPD database…`; `DPD is ready for offline lookup.`. Cancel action is not implemented yet.
- Chạy Flutter analyze/test và cổng Rule 5/i18n; sandbox hiện không có Flutter/Dart SDK.
- Test download/extract/checksum/schema bằng archive phát hành thật; xác nhận `lookup.headwords` và query nghĩa với các dạng Pāḷi được chọn.
- QA trên Android và ít nhất một desktop/iOS target: thời gian giải nén DB lớn, dung lượng tạm cần thiết, hủy/đứt mạng, cập nhật khi DB đang mở, xóa sidecar SQLite và rollback nếu cài mới lỗi.
- Kiểm tra license phù hợp với hình thức phân phối của app trước khi phát hành; sheet hiện chỉ dẫn tải release chính thức nhưng vẫn cần review sản phẩm/pháp lý.
- Bổ sung catalog/check cập nhật và resume tải sau khi chốt hợp đồng nguồn, không dùng giá trị size ước tính thay benchmark.
