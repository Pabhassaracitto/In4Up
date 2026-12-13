# GLIB-CONTRIBUTOR-001 — kiểm kê và bàn giao (THƯ-23)

**Trạng thái 2026-12-13: CHỜ Owner.** Chưa nhận tài liệu cụ thể hoặc xác nhận quyền; chưa tạo, kiểm hay công bố pack. Mọi con số về pack mới, hash, lệnh build và kết quả kiểm đều **chưa có**, không phải bằng 0. Không coi hướng dẫn này là chấp thuận phát hành.

## Owner gửi gì?

1. File hoặc vị trí chính xác của tài liệu; giữ bản gốc. Xin cho biết cặp ngôn ngữ và tên/chủ đề pack mong muốn.
2. Nguồn từng phần, tác giả, giấy phép/điều kiện ghi nguồn và bằng chứng hoặc xác nhận có quyền **chia sẻ công khai, cho mọi người tải và sử dụng**. Xác nhận riêng nếu có thông tin cá nhân, tài liệu bên thứ ba hoặc nội dung bị hạn chế bản quyền. Nêu phạm vi phần được phép và phần phải loại. Nếu chưa rõ, dừng hỏi, không tự gán CC0.
3. Cho biết tên tác giả được phép hiển thị, phiên bản/tên nếu đã có; chỉ cung cấp cấp độ nếu có căn cứ. Không gửi mật khẩu hay token.

Sau khi nhận: kiểm kê số dòng/mục, thiếu `word`/`meaning`, mục trùng hoặc cần quyết định, media và nguồn từng phần; lưu bản gốc và bản làm sạch riêng tại nơi Owner cho phép, **không đưa nội dung riêng vào repo công khai**. Không tự bịa nghĩa, IPA, ví dụ, cấp độ hay attribution. Mục thiếu trường bắt buộc phải hỏi Owner hoặc loại khỏi bản phát hành theo quyết định được ghi lại; không âm thầm tạo nội dung. Bổ sung chỉ từ nguồn kiểm chứng được và có quyền sử dụng, lưu nguồn và điều kiện. Trình Owner bảng số mục đầu vào/đưa vào/bỏ/thiếu/trùng, metadata và quyền để duyệt trước khi công bố.

## Kiểm kê hệ thống và giới hạn đã đo

- `tool/pack_builder/build_pack.py` tạo ZIP `.i4upack` và `catalog_docs.json`; vocab dùng `data/entries.json` là mảng trần. Builder kiểm một số kiểu metadata, mảng không rỗng và tham chiếu audio nhưng **không** kiểm đủ hợp lệ app: không yêu cầu `word`/`meaning`, không kiểm tham chiếu `image` của vocab, không kiểm đủ giới hạn/giá trị manifest, quyền hay ý nghĩa. Xem `pack_manifest.dart`, `pack_content.dart`, `pack_file.dart`. `mixed` là giá trị được chấp nhận, không mặc định dùng nó để che cấp độ không rõ.
- `payloadSha256` trong manifest là SHA-256 trên các file `data/` và `media/` theo thứ tự tên, nối `tên\nđộ_dài_bytes\n` UTF-8 rồi bytes; `fileSha256` là hash **toàn bộ ZIP** cho catalog. Hai hash khác mục đích. Builder có thể thay doc cùng ID trong `catalog_docs.json` đầu ra; dùng thư mục output riêng, không coi file đó là catalog production.
- App thử catalog release `gl-seed-v1` trước, rồi raw branch `gl-seed`, rồi jsDelivr; **nguồn HTTP 200 đầu tiên thắng**, không gộp ba bản static. Sau đó gộp với Firestore, nếu cùng ID thì Firestore thắng. Cache mặc định 6 giờ; làm mới có thể yêu cầu fetch nhưng lỗi mạng dùng cache cũ, CDN/mirror cũng có thể trễ. Offline không chứng minh được pack mới xuất hiện.
- GitHub API ngày 2026-12-13 xác nhận release `gl-seed-v1` công khai có asset `catalog_seed.json` (28.272 bytes; digest API `sha256:34dd638a37ac5d1978d4d1af24a29e15bbe1c236f3def5a09d7bdc0b1b343d85`) và 22 asset `.i4upack`. Đây là **số asset**, không chứng minh 22 catalog entries, nội dung, quyền hay hash tải thực tế. `gh release view gl-seed-v1` exit 0; tải catalog qua `gh release download` exit 1 vì redirect đến release-assets bị EOF trong sandbox. Chưa đọc được catalog production hoặc xác minh URL tải trên thiết bị.
- GitHub API `branches/gl-seed` trả 404 ngày 2026-12-13; `git ls-remote origin gl-seed` không có dòng. Không kết luận raw/jsDelivr hoạt động hoặc không hoạt động trên máy người dùng: hai host này không truy cập được từ sandbox. Workflow hiện có ghi mirror vào `dist/catalog_seed.json` trong khi app yêu cầu `/catalog_seed.json` ở root. Phải kiểm cả sự tồn tại lẫn đường dẫn thực trước khi dựa vào fallback.
- `glib_seed_release.yml` dùng `--clobber`, rebuild seed catalog và force-push mirror; **không chạy workflow này**, không tự ghi đè release/catalog, không force-push, không sửa rules/Firebase, workflow, file cổng hay nhánh khác. Hướng dẫn cũ `pack_authoring_guide.md` §4 khuyên chạy workflow; không làm theo lời khuyên đó cho việc này.

## Quy trình build và kiểm sau khi nhận tài liệu

Dùng ID ASCII duy nhất, ổn định và version tăng theo thay đổi; đối chiếu catalog sống và mọi nguồn hợp nhất trước, tránh va chạm ID/tên file. Chọn license từ enum app chỉ khi phản ánh quyền thật; nếu quyền không biểu diễn chính xác hoặc bắt buộc metadata không có, dừng hỏi HUB/Owner thay vì đoán. Ghi nguồn, attribution và điều kiện đầy đủ trong metadata thích hợp và hồ sơ bàn giao; kiểm app có hiển thị/giữ được thông tin cần thiết. Đặt `storage.path` đúng URL dự kiến và kiểm hợp lệ manifest; nguồn và file chỉ chuyển ra công khai sau khi duyệt.

Sau khi Owner duyệt nội dung để dựng, trên máy có tài liệu, thay các biến bằng đường dẫn thực được phép (không dùng file nguồn chưa duyệt như dữ liệu công khai):

```sh
python3 tool/pack_builder/build_pack.py --dir "$PACK_SOURCE" --out "$PACK_OUTPUT"
python3 -m zipfile -t "$PACK_OUTPUT/$PACK_ID.i4upack"
sha256sum "$PACK_OUTPUT/$PACK_ID.i4upack"
flutter test test/great_library/pack_manifest_test.dart test/great_library/pack_file_test.dart test/great_library/pack_content_test.dart test/great_library/pack_import_service_test.dart
```

Ghi từng lệnh, exit code, phiên bản công cụ, số mục, số thiếu/trùng/loại, kích thước, file SHA-256 và payload SHA-256. Kiểm độc lập hash payload theo thuật toán trên, `entryCount` so với mảng, dữ liệu từng mục, tất cả media và `PackManifest.validate`/`PackContent.parse`/`PackFile.verify` với **chính file đó**. Các test Flutter trên là test hồi quy chung, **không tự kiểm pack cụ thể**; cần harness/test đọc pack thật hoặc kiểm qua app, ghi rõ nếu chưa làm được. Không nói builder exit 0 là đã qua validator app. Thử preview/download/import trên app trước khi kết luận tương thích. Hiện sandbox chưa có Flutter/Dart; không có kết quả các lệnh pack mới hay test thiết bị.

## Đề xuất cho HUB: xuất bản an toàn, chưa được phép thực hiện

**Chặn hiện tại:** app cũ hard-code catalog chính và chỉ thử mirror nếu nguồn trước lỗi; thêm file pack mới đơn lẻ không làm pack hiện trong catalog. Việc thay asset `catalog_seed.json` hiện hữu xung đột lệnh không ghi đè; mirror chưa được xác minh; workflow seed có thể xóa mất bổ sung. Không có đường đã chứng minh vừa cập nhật catalog app cũ vừa tuân thủ các hạn chế. Cần HUB/Owner phê duyệt thiết kế, quyền và xử lý client cũ; không tự sửa app/cổng hay vượt quyền nhánh.

Phương án để HUB đánh giá và triển khai sau khi được duyệt:

1. Từ máy được phép, tải **catalog production thật**, xác minh hash/JSON, sao lưu nguyên bản và tất cả doc/asset/URL, thống kê ID, so với Firestore và mirror; chặn khi không đọc được bất kỳ nguồn cần bảo toàn, trùng ID hoặc có cập nhật đồng thời. Xác nhận điều kiện cấp quyền và tính public trước mọi upload.
2. Dựng pack trong output riêng, validate và duyệt. Upload dưới **tên/version mới chưa tồn tại** vào release/host được duyệt; không `--clobber`. GET lại từ mạng ngoài, kiểm SHA-256/fileBytes và khả năng tải. Giữ nguyên các pack/URL cũ và số liệu tải; tuyệt đối không tái sinh từ seed hoặc lấy `catalog_docs.json` của builder làm catalog tổng.
3. HUB tạo snapshot catalog mới bằng cách thêm đúng một doc vào bản live vừa sao lưu, giữ nguyên mọi doc và dữ liệu cũ; kiểm diff, số lượng, ID duy nhất, URL, file hash, `publishedAt`, quyền và metadata. Phát hành bản snapshot bất biến, byte-identical lên primary **và** mirror mới; kiểm GET, parse và SHA-256 cả hai trước khi chuyển client. Không giả định việc thay hai nguồn là atomic; lập quy trình staging, kiểm sau chuyển và dừng khi nguồn lệch. Snapshot cũ và pack cũ vẫn tồn tại.
4. HUB thay cấu hình/code app qua PR được duyệt để dùng các URL snapshot mới theo đúng thứ tự và giữ fallback cũ; test trường hợp primary lỗi, mirror lỗi, Firestore cùng ID, cache cũ và dữ liệu cũ. Chỉ nói app thấy pack trên phiên bản được nâng cấp sau khi kiểm thực tế. Client cũ vẫn dùng URL cũ và **không được hứa** thấy pack; muốn hỗ trợ client cũ cần một quyết định/phương án cập nhật catalog cũ riêng, phù hợp ràng buộc không ghi đè, hiện chưa có.
5. Rollback bằng bản app/cấu hình trỏ về snapshot cũ đã kiểm hoặc triển khai snapshot phục hồi mới từ backup, không xóa pack/dữ liệu tải. Lưu lại URL, hash, version, lịch sử duyệt; nếu một nguồn chưa đồng bộ, tạm dừng chuyển, thông báo HUB và giữ bản cũ. Kiểm lại từng nguồn và Firestore, không giả định cache cập nhật tức thì. Đây là đề xuất kỹ thuật, **chưa triển khai hoặc chứng minh khả thi end-to-end**.

Firestore là nguồn app có thể gộp, không phải đường vòng được tự ý dùng: cần xác minh quyền, schema, rules hiện hành, UID và khả năng công khai; không thay thiết lập hay ghi doc nếu chưa có thẩm quyền và kế hoạch HUB.

## Nghiệm thu sau công bố (chưa thực hiện)

Ghi URL pack + catalog primary/mirror, thời gian, HTTP status, số doc và hash tải thực tế; so bản mới với backup và đối chiếu các asset cũ. Trên **hai thiết bị**, ghi phiên bản app, online/offline, thời điểm làm mới, pack hiển thị/preview, tải, checksum và nhập thành công; kiểm lại sau restart/offline. Nếu không có máy ghi **chưa kiểm thiết bị**, không suy diễn từ CI hay API. Nêu TTL 6 giờ, fallback/cache/CDN và độ trễ quan sát được; không cam kết đồng bộ tức thì hoặc tiến độ học giữa máy.

Tự động được: builder đóng gói/tính hash và các test có sẵn; không tự động chứng minh quyền, nguồn, nghĩa, bản dịch, hiển thị thiết bị hay quyết định công bố. Owner/HUB duyệt các phần đó và điều phối cập nhật/khôi phục. Nơi dự kiến lưu công khai sau duyệt là asset có version tại host được HUB chọn và snapshot catalog tương ứng; bản gốc/quyền chứng minh lưu riêng theo chỉ dẫn Owner, không mặc định commit vào Git.

## Chặn cổng tiếp nhận cần HUB xử lý

Đã chạy `hop_thu.py --kiem-thu` và `--nhan` cho mã trong THƯ-23: exit 0; dấu nhận commit `e22de1f`, PR nháp #367. Tuy nhiên `tool/ma_viec_guard.py --pr` với câu khai đúng mã/nhánh của THƯ-23 exit 1: vùng `GLIB` không nằm trong `VALID_AREAS`. Đây là lỗi tương thích cổng/mã, không tự đổi mã thư hoặc sửa file cổng. Xin HUB xử lý cổng và theo dõi CI. `python3 tool/test_hop_thu.py` exit 0, 24/24; không phải kiểm thử pack.

## Chặn sử dụng thật: nhập hai cặp cùng từ nguồn

Owner yêu cầu hai pack EN→VI và EN→Chinese và xác nhận dùng rộng rãi; nguồn được mô tả là cộng đồng Pa Auk Myanmar. Chưa xác nhận danh tính biên soạn hoặc giấy phép cụ thể; ghi rõ đây là thông tin Owner cung cấp, không tự gán CC0. Dữ liệu riêng đang xử lý, **chưa có pack phát hành**.

Kiểm code: `GlVocabPackSink.importVocab` gọi `VocabularyProvider.findByWord` chỉ theo từ (không xét `dstLang`), còn `WordEntry` có một `meaning`. Khi đã có từ với nghĩa không rỗng, sink không thêm nghĩa thứ hai; chỉ có thể thêm tag pack. `PackImportService.importPack` sau khi sink trả vẫn lưu version đã cài. Vì vậy không được khẳng định nhập hai pack thành công đồng nghĩa hai nghĩa đều dùng được. Đây là suy luận từ code, **chưa chạy trên máy thật**; không tự thay nghĩa của người dùng, không nối hai ngôn ngữ vào một chuỗi để lách lỗi.

Đề nghị HUB điều phối thay đổi tương thích ngược cho nhiều nghĩa/ngôn ngữ, bảo toàn ID, lịch sử ôn tập và sửa tay. Trước phát hành phải có regression/integration test qua **sink production** và lưu/tải lại dữ liệu: nhập EN→VI rồi EN→ZH và ngược lại, từ chưa có/đã có/đã người dùng sửa, nhập lại và nâng version, từ trùng khác nghĩa, báo cáo added/merged/skipped và installed version đúng; kiểm UI hiển thị/tra cứu được cả hai nghĩa. Test mock của `test/great_library/pack_import_service_test.dart` không chứng minh luồng sink thật này. Cũng kiểm không tự kích hoạt khóa dịch sai ngôn ngữ khi nhập pack Phật học.

Sau khi sửa và có pack hoàn chỉnh đã duyệt: build + verify từng file thực tế; giữ nguyên catalog/pack hiện có theo kế hoạch ở trên; tải lại URL và hash ở primary/mirror; kiểm app hiển thị, tải, preview, import và học được cả hai cặp trên hai thiết bị hoặc ghi **chưa kiểm thiết bị**. Catalog hiện tại chưa tải được từ sandbox và mirror chưa xác minh; không công bố chỉ vì build hoặc test mock qua. Flutter/Dart chưa có trong sandbox; chưa chạy kiểm chứng app mới.

### Bản sửa đang thử — chưa nghiệm thu / chưa phát hành

Đã chuẩn bị thay đổi additive: `WordEntry.libraryMeanings` lưu riêng từng nghĩa, ngôn ngữ đích và pack; giữ `meaning`, ID và điểm ôn cũ; danh sách/chi tiết WordList hiển thị cả nghĩa pack. Sink kiểm xung đột từ nguồn, ghi Hive có `await` trước khi báo nhập, giữ các nghĩa khác và từ chối trường hợp không phân biệt được thay vì báo thành công. Không tự đưa mục pack vào glossary bằng heuristic đoán ngôn ngữ. Bản cập nhật pack thêm nghĩa mới và không xóa nghĩa cũ; chưa có giao diện sửa/xóa riêng các nghĩa nhập từ pack.

Đã thêm `test/great_library/pack_vocab_multilingual_test.dart` (hai thứ tự nhập, lưu/tải lại, sửa cá nhân, cập nhật, trùng danh tính, ID, JSON cũ). **Chưa chạy Flutter analyze/test** do sandbox không có Flutter/Dart; parse cú pháp tree-sitter không thay thế compiler, test hay QA. Cần kiểm nguy cơ client app cũ đồng bộ rồi ghi mất trường JSON mới; chưa kiểm đa thiết bị, download/import, catalog hoặc bản mới trong app. Không kết luận sửa xong hay an toàn để phát hành. Nhánh HUB đã đi tiếp, PR #367 đang `DIRTY`; không force-push hay tự sửa cổng/nhánh HUB. Owner xác nhận dùng rộng rãi; vẫn phải trình bản nội dung, nguồn và metadata trước khi phát hành theo thư.
