# BÀN GIAO `DICT-MULTI-AUDIT-001` — Khảo sát tra từ Anh → ngôn ngữ người dùng

> **Việc:** THƯ-61 / `DICT-MULTI-AUDIT-001` · **Trạng thái:** khảo sát xong, chờ HUB duyệt
> **Nhánh:** `arena/5f5baa16-in4up` · **Cây khảo sát:** commit gốc `3590e7b540d72d68a9c072a0a79aeb26e7afcb64` (trùng tip `origin/arena/01a0251e-in4up` khi fetch ngày 2027-01-02)
> **Phạm vi:** CHỈ khảo sát + đo fixture tự tạo. Không sửa production, không đổi schema, không import/tải dữ liệu, không xóa tệp, không thêm dependency. Không đưa dữ liệu bên thứ ba vào Git (DB fixture sinh tạm ở `/tmp`, script fixture là tệp nguồn tự viết).
> **Chống trùng đã chạy:** `hop_thu.py --trang-thai` (mã còn `proposed`), `gh pr list --search` rỗng trước khi mở PR, `git log --all --grep` chỉ có commit giao việc HUB. PR khai báo: **#430**.

---

## 0. Tóm tắt điều hành (5 dòng)

1. Owner đúng: dự án **không chỉ có MDX/MDD** — có importer SQLite (`DICT-SQLITE-001`), pack tải trong app (`ADR-0017`), `DictViewMode` auto/fast/original (`ADR-0097`), cleaner/merge đa nguồn (`ADR-0014`). Toàn bộ đã có test thuần; **nhưng chưa mục nào có QA máy thật nghiệm thu** (các card KANBAN ghi rõ "chờ nghiệm thu máy").
2. Luồng "Anh → native" hiện tại là: chạm từ → **local-first hiển thị ngay** (`resolveLocal`: MDX → offline IPA) → **nâng cấp mạng** (`resolve`: dictionaryapi.dev chỉ tiếng Anh → dịch sang ngôn ngữ đích) → tra **tất cả** bộ đang bật theo thứ tự manifest (người dùng sắp). **Không có bước lọc ngôn ngữ** ở tầng lookup: ngôn ngữ chỉ là nhãn metadata của bộ.
3. **Lemma chưa nối vào đường tra từ.** Đã tồn tại `EnglishLemmaResolver` + từ điển ngữ pháp (bất quy tắc + hậu tố, chỉ tiếng Anh, hợp đồng "chỉ là gợi ý") dùng cho **lưu từ/ghép form** — chưa dùng làm fallback khi tra headword không thấy.
4. Unicode: `COLLATE NOCASE` của SQLite **chỉ gập ASCII** (đo bằng fixture) — Đ/Ê/Pāli và NFC↔NFD không khớp; code đã có chủ đích đường lùi cho cụm từ (thử nguyên văn → lowercase) nhưng **không có chuẩn hóa NFC** ở tầng index. Đây là khe lớn nhất nếu mở rộng đa ngữ, và là điểm schema mẫu owner (`word_lower`) giải được **nếu** app tự chuẩn hóa NFC.
5. Import staging/rollback của index **đã tốt** (build file riêng, rename có backup, lỗi không mất bản cũ; đo đỉnh đĩa = cũ + mới). Khe: JSONL/CSV chưa có, SQLite importer phân trang `LIMIT/OFFSET` (rủi ro O(N²) với nguồn rất lớn), tiến trình import SQLite chấm theo mốc 1.000.000 dòng (chặn ở 90% nếu nguồn lớn hơn).

---

## 1. Đối chiếu claim của owner (trong thư)

| Claim owner | Kết quả | Bằng chứng |
|---|---|---|
| "Dự án không chỉ có MDX/MDD: có `dict_sqlite_importer.dart` / `DICT-SQLITE-001`, `dict_db_service.dart`, `dictionary_service.dart`, `dict_import_service.dart`, pack và `DictViewMode`" | ✅ **Xác nhận đủ** | `dict_db_service.dart` `1b305b555945` · `dictionary_service.dart` `22b8504a8c3e` · `dict_sqlite_importer.dart` `57b3affa51e0` · `dict_import_service.dart` `667386dfc172` · `dict_pack_service.dart` `5d2fc852046e` · `dict_info.dart` `c0cefc0e3454` (enum `DictViewMode`) · ADR-0017, ADR-0096, ADR-0097 |
| "Có `dict_text_cleaner`, quản lý nguồn/pack và lưu Wordlist ở nhiều cửa vào" | ✅ Xác nhận | `dict_text_cleaner.dart` `ba2b1704fc75` (`plain/parse/merge`) · `dict_manager_screen.dart` `ea430f1bb602` · lưu từ: `word_mini_pop.dart` `e0bb70d86847`, `word_actions_sheet.dart` `fe96028e6c37`, `pdf_word_tap_sheet.dart`, `web_word_tap_sheet.dart`, `selection_save_sheet.dart`, `cabin_vocab_action.dart` |
| "Chỉ là điểm bắt đầu, không giả định tất cả hoạt động đúng hay đã nghiệm thu thiết bị" | ✅ Đúng như vậy | KANBAN: DICT-SQLITE-001/DICT-HUB-001/DICT-VIEW-001/DICT-SCREEN-001/DICT-PACK-001 đều ghi "chờ nghiệm thu máy thật". Báo cáo này không chứng minh hành vi trên thiết bị |
| Mẫu schema `entries(id, word, word_lower, lemma, ipa, pos, meaning, example, source, lang)` + chỉ mục `(word_lower, lang)`, `(lemma, lang)` | ⚠️ **Khác hiện trạng** (mẫu, không bắt buộc) — thấy §5 | Hiện trạng: `dict_entries(id, headword, definition, phonetic, audio_path, part_of_speech, dict_id)` + `idx_headword` NOCASE + `idx_dict_id` — nghĩa đa nghĩa/IPA/ví dụ nằm **trong** `definition` (markup), không tách dòng |
| "Không đề xuất đổi qua online trước như mặc định" | ℹ️ Ghi nhận: code **đã** là mạng-trước ở tầng `resolve()` theo ADR-0014 (yêu cầu owner trước đây), nhưng UI **hiển thị local trước** (`resolveLocal` trả ngay) rồi nâng cấp mạng — không đề xuất đảo lại | `online_dictionary_source.dart` `dd239997626a` header + `word_insight_service.dart` `04fd5bf10b52` (`resolveLocal`, `resolve`) |

---

## 2. Sơ đồ dữ liệu thực tế (đã đọc code, SHA từng file ở §3)

```
                        ┌────────────── Nguồn vào ──────────────┐
 .mdx(+.mdd+.css)       .db/.sqlite          thư mục/SAF        packs.json (catalog tự host)
      │                     │                    │                   │
      │ MdxParser.parse/    │ importSqlite-      │ DictImportService │ DictPackService
      │ parseSafDocument    │ Dictionary         │ (walk + SAF)      │ (tải, sha256, zip an toàn)
      │ (isolate, stream)   │ (read-only,        │                   │ (staging, chỉ mở khi user bấm)
      │                     │  LIMIT/OFFSET)     │                   │
      ▼                     ▼                    ▼                   ▼
   ┌────────────────── DictEntry (headword, definition, phonetic, audio_path,
   │                    part_of_speech, dictId) ── đối tượng trung gian duy nhất
   │                        │ batch 2000/4000
   │                        ▼
   │        SQLite nội bộ  dict_entries  (index đầy đủ, KHÔNG chỉ-index)
   │        build vào *.rebuilding-* → promote rename + backup *.previous-*
   │                        │
   │                        ▼
   │   manifest.json (DictInfo: nguồn, lang-pair nhãn, mode imported/linked,
   │   viewMode auto/fast/original, packId, thứ tự = thứ tự tra)
   │                        │
   │   ┌────────────────────┴──────────────────────────────────────┐
   ▼   ▼                                                           ▼
[Tra] DictionaryService.lookup/suggest (mọi bộ enabled, thứ tự manifest,      [Bản gốc]
      LRU 8 kết nối, timeout 6s/12s, redirect resolver)            DictSourceOriginal
      │                                                            (WebView CSP, MDD ảnh/
      ▼                                                             âm thanh ≤8MiB/batch)
WordInsightService.resolveLocal (MDX→offline IPA, cache 80, revision-gated)
      → resolve (mạng dictionaryapi.dev EN-only → TranslationService → native)
      │
      ▼
[chạm từ] word_mini_pop / pdf_word_tap_sheet / web_word_tap_sheet /
      yt_word_panel / dictionary_screen(suggest+history) / process_text /
      deep link in4up://dict    (cụm 2–3 từ: dictionaryPhraseCandidates,
                                xác thực bằng containsHeadword từng bộ)
      │
      ▼
[Lưu] VocabQuickSaveSheet (lemma gợi ý EnglishLemmaResolver) → VocabularyProvider
      → WordEntry (Hive, JSON mỗi entry + journal form-link/topic-op)
```

**Đường lùi (fallback) thực tế:**
- Tra: mạng lỗi/timeout → giữ kết quả MDX (`withDictionaryFallback`); bộ hỏng → `failedSources` báo tên, bộ khác vẫn tra; index mất → manifest vẫn giữ entry, tra báo lỗi nguồn.
- Import: parse lỗi giữa chừng → xóa `.rebuilding`, bản cũ còn nguyên; copy companion lỗi → không thay bundle đang dùng; SAF thu hồi → `needsReselect`, index SQLite giữ lại.
- Bản gốc: thiếu MDD/CSS → văn bản sạch vẫn có (`DictTextCleaner`), badge "thiếu file phụ". **Sau khi user xóa nguồn ở mode linked, không có đường lùi nào phục hồi bản gốc** — index văn bản sạch vẫn tra được.
- Offline: IPA rơi xuống CMU → G2P; nghĩa rơi xuống `OfflineDictionary`/lexicon nội bộ.

---

## 3. Bảng yêu cầu → hiện trạng → thiếu/rủi ro → đề xuất (6 giả thuyết)

Định dạng: `tệp` (SHA 12) · `hàm`. SHA tính bằng `git hash-object` trên cây khảo sát.

### 3.1 Luồng Anh → native

| Yêu cầu | Hiện trạng | Thiếu / rủi ro | Đề xuất | Việc/PR liên quan |
|---|---|---|---|---|
| Kiểm từng entrypoint chạm từ | `word_mini_pop.dart` `e0bb70d86847` (`_loadInsight`: resolveLocal → resolve) · `pdf_word_tap_sheet.dart` · `web_word_tap_sheet.dart` · `yt_word_panel.dart` `1059` dòng · `dictionary_screen.dart` `b40d45656dca` (`suggest`+`dict_history.dart` `9c3a3650256b`) · `dict_deep_link.dart`/`dict_deep_link_router.dart` · `process_text_router.dart` (1 từ→Từ điển, cụm→Dịch) · Tipiṭaka: `dpd_dictionary_service.dart` `fa367234b6f8` (DPD riêng, opt-in) | Mỗi entrypoint tự gọi WordInsightService; DPD là luồng riêng không qua manifest (tra Pāli ngoài luồng chung) — đúng thiết kế ADR-0097-dpd | Giữ nguyên kiến trúc; nếu sau này cần "tra mọi nguồn Pāli" thì đưa DPD vào tầng nguồn chung — việc riêng, chờ cấp | THƯ-52/#415 (tap Tipiṭaka — không đụng), THƯ-50/#411 (bong bóng) |
| Phân biệt ngôn ngữ nguồn/đích | Metadata per-bộ: `DictInfo.sourceLang/targetLang` (`dict_info.dart` `c0cefc0e3454`); MDX: `mdx_parser.dart` `18af5e00772c` `detectLanguageFromSource` regex tên file `^(\w{2})_(\w{2})`; SQLite: `detectLangPairFromFileName` (`dict_sqlite_importer.dart`, bảng anh/viet/pháp…). **`lookupSources` KHÔNG lọc theo lang** — tra mọi bộ enabled | Nếu cài bộ Nga–Việt + Anh–Việt, tra "study" vẫn đục cả hai; ngược lại tra từ tiếng Nga phiênLatin không thấy. Không có lỗi chức năng, chỉ thiếu định hướng | Không tự đổi cách chọn nguồn. Nếu HUB muốn: lọc nguồn theo ngôn ngữ nguồn của tài liệu đang đọc (metadata có sẵn) — trình đề xuất ở §7-G2 | — |
| Chọn bộ đang bật + thứ tự ưu tiên | `enabledDictionaries` theo thứ tự manifest; user kéo thả đổi (`reorderDicts`); gộp nghĩa theo đúng thứ tự đó (`DictTextCleaner.merge`); LRU 8 handle (`dict_db_service.dart` `1b305b555945`, ADR-0096); timeout 6s/bộ, 12s tổng; cache WordInsight 80 entry, xoá theo `resourceRevision` | — | Giữ | — |
| Cache/online/offline | `resolveLocal` (local-first hiển thị) → `resolve` (mạng → MDX → offline; ADR-0014). Mạng: dictionaryapi.dev, chỉ EN, không key, UA khai báo, timeout ngắn, lỗi→null | API mạng chỉ EN: từ không-EN luôn bỏ bước mạng (không lỗi, chỉ lãng phí 1 call khi gốc không phải EN — thực tế `word` đã normalize thường là EN trong luồng đọc EN) | Giữ; không đề xuất đổi mặc định online (đúng ranh giới thư) | — |
| Xem bản gốc | `DictViewMode {auto, fast, original}` lưu manifest per-bộ; WebView kiểm soát (CSP `default-src 'none'`, img/media data:, không JS); MDD ảnh+audio batch ≤8 MiB, audio .wav/.mp3 ≤2 MiB/30s (ADR-0097) | Codec .ogg/.spx chưa phát; giới hạn 4 ảnh/4 audio/2048 ký tự style — ADR-0097 nói sẽ nâng riêng nếu QA cần | Giữ | DICT-VIEW-001 (KANBAN, đang làm) |
| Unicode chuẩn hóa | `WordInsightService.normalizeWord`: trim, lowercase, bỏ dấu câu **đầu/cuối**, gập khoảng trắng (giữ `-`, `'` trong từ). Tầng DB: `= ? COLLATE NOCASE` (ASCII-only) | **Chứng minh bằng fixture:** lưu `Đà` tra `đà` → 0 dòng; `Ésprit` tra `esprit` → 0; NFC↔NFD → 0. Code đã tự ghi nhận ("NOCASE is ASCII-only", `dictionary_phrase_candidates.dart` `1ae001155b4f` `findDictionaryPhraseQuery`) và chỉ có đường lùi lowercase cho cụm từ | Xem §7-G1: chuẩn hóa NFC khi ghi index + khi tra (thêm cột `word_lower` hoặc chuẩn hóa headword lúc import) — **phải kèm chiến lược DB cũ** | — |
| Dấu nháy/gạch nối/cụm từ | Cụm 2–3 từ: `dictionaryPhraseCandidates` (`1ae001155b4f`): ≤5 ứng viên, ≤64 rune, mọi thành phần là chữ, xác thực `containsHeadword` từng bộ, chỉ 1 scanner cùng lúc; từ có `'`/`-` giữ nguyên (không tách) | Không có đường lùi de-hyphen ("well-known" không thấy → không thử "well known"); cụm ≥4 từ không thử | Ghi nhận; nếu làm, thêm vào đúng hàm candidate (việc riêng, ưu tiên thấp) | — |
| Nguyên văn trước, lemma sau; `studied→study`, `running→run`, `apples→apple`, bất quy tắc, trùng dạng | **Chưa có lemma trong đường tra**: `DictDbService.lookup` chỉ `headword = ?`. Nhưng hạ tầng lemma đã có: `english_lemma_resolver.dart` `a08d81578601` (`suggest`: irregular map — was→be, ran→run, went→go, children→child…; hậu tố ies/ied/ed/ing/es/s; hợp đồng "Suggestions only. Never used as an identity, a write key"; chặn `^[a-z]+$` + ngôn ngữ≠en trả rỗng) + `grammar_lexicon_service.dart` `8c81e83ef249` (`_deriveCandidates`, `_lookupInflected` trả null khi nhiều gốc — chính sách trùng dạng có sẵn) | Tra `studied` không thấy ⇒ hiện trống dù resolver biết `study` | §7-G1: nối resolver vào `resolveLocal` **chỉ khi** tra nguyên văn rỗng, ứng viên phải qua `containsHeadword` xác thực (giống cụm từ), giữ hợp đồng "gợi ý". Không áp cho ngôn ngữ khác (đã gate) | test mẫu có sẵn: `test/vocabulary/vocab_linguistics_test.dart` `b75d92eee104` (studied→study, saw→[see,saw], dhammā→∅) |

### 3.2 Kho/index

| Yêu cầu | Hiện trạng | Thiếu / rủi ro | Đề xuất | Việc/PR liên quan |
|---|---|---|---|---|
| So schema với mẫu owner | `dict_db_service.dart` `createDb`: `dict_entries(id, headword, definition, phonetic, audio_path, part_of_speech, dict_id)`; index `headword COLLATE NOCASE` + `dict_id`. `definition` lưu **nguyên markup** (ADR-0097 quyết giữ SQLite làm nguồn tra duy nhất, bản gốc là renderer) | Thiếu so mẫu: `word_lower` (giải Unicode), `lemma` (đã dùng cho tra), `lang` per-row, `example` tách, `source` provenance per-row (provenance hiện là `dict_id` → manifest + `packId`) | **Không đổi schema ngay.** §7-G1 thêm `word_lower` (NFC) bằng cách rebuild index khi reimport + đọc song song DB cũ; `lang` dùng metadata bộ trước, per-row chỉ khi có nhu cầu thật | ADR-0097, ADR-0096 |
| Nhiều nghĩa/POS/IPA/ví dụ | Nằm trong `definition`; `DictTextCleaner.parse` tách `DictDefinition` (POS group, senses, examples); IPA bóc bằng `IpaDefinitionExtractor`; `phonetic` cột riêng nullable | Thiếu IPA của nguồn ⇒ không phải lỗi (nếu nguồn không có) — không hứa | Giữ; `dict_multilang_pos_test.dart` `867f811d38f9` đã khóa Sinhala/Trung/Hindi POS | DICT-CLEAN-001 |
| Trùng headword khác nguồn | Cùng headword từ 2 bộ trả về 2 entry, giữ thứ tự manifest, merge khử trùng lặp nghĩa (`mergeDictionaryEntrySnapshots` `dict_entry.dart` `c593c1a6a8ec`) | — | Giữ | — |
| Unicode/collation | Xem 3.1 — fixture đã đo query plan: **4/4 query dùng index** (`SEARCH … USING INDEX idx_headword` cho exact và LIKE-prefix; `idx_entries_word_lang`/`idx_entries_lemma_lang` cho mẫu owner) | NOCASE gỉa an toàn cho ASCII; cho đa ngữ phải chuẩn hóa ở app | §7-G1 | — |
| Migration + tương thích DB hiện có | Manifest không có version per-DB; reimport thay index bằng staging+backup; DB cũ ≤1.17.0 được sửa tên ngay khi nạp (`DictTitleCleaner.needsClean`) | Nếu thêm cột/đổi collation phải rebuild toàn bộ; DB cũ phải đọc được trong lúc chuyển | Đề xuất thêm `schema_version` vào manifest khi có thay đổi đầu tiên (việc cấp riêng) | — |
| Query plan thật trên fixture | ✅ Đã đo (§5): N=100k/500k/1M, exact p50 0.017–0.019 ms, prefix p50 0.035→0.154 ms (prefix tăng theo N — nhiều entry cùng prefix), import 100k = 0.62 s / 12.2 MB | **Không suy**: RAM thấp/tốc độ tức thì trên điện thoại — đây là Linux sandbox, không phải sqflite/Android | — | — |

### 3.3 Phễu nhập

| Yêu cầu | Hiện trạng | Thiếu / rủi ro | Đề xuất | Việc/PR liên quan |
|---|---|---|---|---|
| Adapter → object trung gian → SQLite | MDX: `MdxParser.parse*` (isolate, stream DictEntry) → batch 4000; SQLite: `pickDefinitionMapping` (hàm thuần chấm điểm bảng/cột, confidence ≥60) → `importSqliteDictionary` batch 2000; SAF: copy tạm cho SQLite (cần path thật), stream document URI cho MDX; Pack: zip an toàn (`_safeEntryName` chặn `..`, absolute; magic PK check; allowlist đuôi) | Điểm yếu 1: `LIMIT $batchSize OFFSET $offset` — OFFSET mỗi lần quét lại n dòng bỏ (O(N²) cho nguồn rất lớn; 1M dòng = ~500 lượt quét cộng dồn). Điểm yếu 2: tiến trình `0.1+0.8*(scanned/1_000_000)` clamp — nguồn >1M dòng chặn thanh ở ~90%. Cả hai là rủi ro UX/hiệu năng, không phải lỗi dữ liệu | §7-G3: keyset pagination (`WHERE rowid > ?` khi bảng có rowid) + tiến trình theo COUNT(*) thật (COUNT đã đọc sẵn) — chỉ làm khi cấp việc | DICT-SQLITE-001 (done, chờ QA máy) |
| JSONL / JSON / CSV / StarDict | **Chưa có.** Khe thật. Cơ sở để thêm đã đủ (DictEntry trung gian + `createDb/insertBatch` + staging) | JSONL stream được theo dòng; JSON array/CSV trích dẫn nhiều dòng và `.dz` **không** stream tự nhiên ⇒ cần giới hạn bytes/entry/độ sâu, giải nén an toàn | §7-G3 thứ tự: **JSONL trước → CSV/TSV sau → StarDict chỉ khi có nhu cầu**; schema/mapping phiên bản In4Up viết rõ (headers, UTF-8, optional, lỗi có số dòng), dùng fixture tự tạo; không tuyên bố "chuẩn quốc tế"; không khẳng định dataset nào được cấp phép | — |
| Nhập sai có lỗi rõ | Đã có khuôn: `warning: 'no_table'|'empty'|'read_failed'` → `_sqliteWarningText` câu chrome; `DictImportOutcome.missingParts/strayCompanions/needsReselect`; MDX copy lỗi companion không thay bundle | CSV quote/newline lệch chuẩn, JSONL dòng hỏng giữa chừng — chưa có khuôn riêng (vì chưa có format) | Khi làm G3: mỗi dòng lỗi một thông báo có số dòng; lỗi giữa batch ⇒ hủy transaction, giữ bản cũ | — |
| Batch/transaction có thể hủy, kiểm toàn vẹn, staging/rollback, không block UI | Staging+rollback: `_indexAndRegister` build `.rebuilding-*`, lỗi xóa tạm; `_promoteBuiltIndex` rename có backup `.previous-*` + rollback rename ngược; import serialize qua `_mutate`; MDX parse chạy isolate (không block UI) | **Chưa chạy `PRAGMA integrity_check` sau import**; hủy import giữa chừng (user bấm hủy) chưa có nút — chỉ hủy qua lỗi; batch flush mỗi 2000 mở/đóng DB 2 lần (chi phí nhỏ nhưng nhân theo nguồn lớn) | §7-G3: thêm integrity_check + đếm dòng đối chiếu trước promote; nút hủy là việc riêng nếu HUB muốn | ADR-0096 (serialize ghi) |
| Fixture nhỏ tự tạo | ✅ `docs/Bangiao/fixtures/bench_dict_fixture.py` (tự viết, pseudo-words seed 42, DB sinh ở /tmp không commit) | — | — | — |

### 3.4 Nguồn gốc, dung lượng, xem bản gốc

| Yêu cầu | Hiện trạng | Thiếu / rủi ro | Đề xuất | Việc/PR liên quan |
|---|---|---|---|---|
| Copy/index/link/tải gì | imported: copy mdx+mdd+css vào `dictionaries/<id>.bundle-<unique>/`; linked: KHÔNG copy, index từ nguồn (SAF URI/path); SQLite: chép dữ liệu sang index nội bộ, **không lưu path nguồn** (xóa nguồn vẫn tra được); pack: tải khi user bấm, staging, sha256 | — | Giữ | ADR-0012 (random access SAF), ADR-0030 (provenance) |
| Index và MDD/HTML/âm thanh phục vụ gì | Index = tra nhanh (toàn bộ nội dung, không chỉ-index); MDD/CSS/HTML = bản gốc (`DictSourceOriginal`, WebView CSP), ảnh/âm thanh (`dict_mdd_resources`, batch ≤8 MiB; `dict_audio_policy` phát âm từ entry) | MDD là phần lớn dung lượng của bộ có ảnh/audio; xóa MDD = mất ảnh/âm thanh + bản gốc | Giữ; không đề xuất xóa tự động | ADR-0029/0031/0033/0034/0043/0044/0089 |
| Đo kích thước nguồn/index/staging/đỉnh | `dict_storage_size_io.dart` `9d9066ef57b2`: chỉ file index (loại WAL/SHM/bundle/nguồn) — trung thực từng tệp, **không có tổng**. Fixture đã đo đỉnh đĩa khi reimport theo mô hình code: đỉnh = cũ + mới trong lúc build; sau rename = mới + backup; sau dọn = mới (§5-staging) | RAM riêng **chưa đo** (không có thiết bị; RSS của harness Python không đại diện app) | Không suy RAM từ kích thước tệp; nếu HUB cần số, làm trên thiết bị ở giai đoạn QA | — |
| Giữ source hay xóa sau chuyển đổi | Không có nút xóa source đã chuyển đổi; `deleteDict` chỉ xóa DB + bundle app-owned (guard `isOwned` chống leak Windows), **không bao giờ** xóa thư mục linked (thông báo "Thư mục nguồn của bạn sẽ KHÔNG bị xoá" trong xác nhận) | Xóa bundle imported = mất bản gốc/ảnh/audio/link folder; không có khôi phục | Nếu làm nút "xóa bản gốc giữ index": phải per-file user chọn, xác nhận hậu quả ghi rõ mất gì, khôi phục bằng import lại — chờ HUB cấp; **không làm là an toàn** | — |
| Gói theo source/cặp ngôn ngữ, không bundle mọi ngôn ngữ | `packs.json` catalog 2 bộ: `en-vi-ovdp` (OVDP, "see distributor NOTICE and source") và `en-en-simple-wiktionary` (CC BY-SA 3.0+/4.0 & GFDL) — license ghi trong danh mục; DPD Pāli opt-in riêng, pin version+sha256, khai báo dung lượng 205 MB tải / ~1.1 GB cài | — | Giữ; không thêm nguồn link mới nếu không qua HUB | ADR-0017, ADR-0097-dpd, THƯ-57 |

### 3.5 Lưu Wordlist

| Yêu cầu | Hiện trạng | Thiếu / rủi ro | Đề xuất | Việc/PR liên quan |
|---|---|---|---|---|
| `word`, lemma, IPA, nghĩa, ngữ cảnh vs hợp đồng | `word_entry.dart` `1906d1f81def`: `word`, `surfaceForms` (ADR-0085 — chính tả xác nhận, không phải gốc đoán), `phonetic`+`phoneticSource` ('mdx'|'cmu'|'g2p'|'user', invariant không ghi đè khi đã có), `meaning`, `example`+`contexts`/`tipitakaContexts`, `partOfSpeech` (ADR-0086 user-confirmed), `languages[]`/`topics[]`. Lưu bền: Hive `Box<String>` JSON mỗi entry + journal form-link/topic-op; `_persistWord` có trường lỗi ghi gần nhất (PR #380) | — | Giữ hợp đồng; không đổi `WordInsight` tùy tiện | THƯ-29 (audit lưu từ), #388, #415 |
| Chống nhập nhầm hai ngôn ngữ | `VocabQuickSaveSheet.language` mặc định **'en'** (`vocab_quick_save_sheet.dart` `923d22048090` dòng 61/72); gọi không truyền `language`: `word_actions_sheet.dart` (dòng 1214), `pdf_word_tap_sheet.dart` (1082), `web_word_tap_sheet.dart` (42); chỉ `selection_save_sheet.dart` (372) và `cabin_vocab_action.dart` (42) truyền thật. `VocabularyProvider.addWithAutoClassify` mặc định `'en'` | **Khe thật:** lưu từ từ PDF/Web/Read không mang ngôn ngữ nguồn ⇒ entry dán nhãn 'en' dù từ có thể là ngôn ngữ khác. Lemma resolver bị gate 'en' nên ít nhất không sinh gợi ý sai ngôn ngữ | §7-G4: truyền ngôn ngữ nguồn của tài liệu vào save sheet ở các cửa vào — sửa nhỏ, nhưng **đụng luồng đang do PR khác phụ trách** ⇒ chỉ làm khi cấp việc riêng | #388, #415 (không sửa nhánh ấy) |
| Chỉ smart-fill theo chính sách hiện tại | `_suggestMissingFields` chỉ điền khi ô **rỗng** và target không đổi giữa chừng; MDX→CMU→G2P→AI tuần tự, AI optional; `VocabularyReconciliation.preview` (`5361def24918`) chỉ **đề xuất** ghép form (English-only gate, POS/sense tương thích, không tự tạo lemma, exact ưu tiên) | — | Giữ đúng chính sách | — |
| RAM vs bền vững | Update in-RAM trước, `_persistWord` sau; lỗi ghi được giữ vào trường báo lỗi (không mất âm thầm) | — | Giữ | — |

### 3.6 Nguồn và ưu tiên sản phẩm

| Yêu cầu | Hiện trạng | Đề xuất | Việc/PR liên quan |
|---|---|---|---|
| Khuôn mẫu rõ + user nhập chủ động | Đúng hiện trạng: import folder/multi-file/SAF (link khuyến nghị) + pack catalog user-initiated + DPD opt-in | Giữ; JSONL/CSV là khuôn **người dùng chủ động tạo từ dữ liệu của họ** — hợp với ưu tiên owner hơn danh sách link cứng | — |
| JSONL trước, CSV sau, StarDict khi có nhu cầu | Chưa có cả ba | Đồng ý thứ tự này (§7-G3); KHÔNG triển khai cả ba một lúc | — |
| Không xóa/ẩn/đổi mặc định danh mục tải hiện có | packs.json + DictPackScreen còn nguyên | Giữ nguyên | THƯ-57 (proposed, chưa ai nhận — kiểm 2027-01-02: không PR/nhánh) |
| Quyền sử dụng/nguồn/phân phối | Dữ kiện có sẵn: pack catalog ghi license từng bộ (`en-vi-ovdp` = OVDP kèm NOTICE nhà phân phối; `en-en-simple-wiktionary` = CC BY-SA + GFDL); DPD CC BY-NC-SA; THƯ-57 ghi nhận Skypedia tự công bố CC BY-SA + ATTRIBUTION | **Không kết luận pháp lý.** Khi thêm nguồn nào, template liệt kê: nguồn, license tự công bố, attribution bắt buộc, hash bản pin — HUB/owner quyết | THƯ-57 |

---

## 4. Bảng đối chiếu 4 tiêu chí owner

| # | Tiêu chí | Đánh giá | Lý do (bằng chứng) |
|---|---|---|---|
| 1 | Anh → native / IPA / hiệu năng | **Đạt phần lớn (code), chưa kiểm thiết bị** | Waterfall đầy đủ (mạng EN → MDX đa bộ → offline CMU/G2P), IPA có nguồn chứng minh (`phoneticSource`), hiệu năng có LRU+prewarm+timeout+cache. **Chưa:** lemma khi tra, Unicode NFC. Hiệu năng trên điện thoại: **chưa đo** |
| 2 | DB + xem bản gốc | **Đạt theo thiết kế ADR-0097 (chưa QA máy)** | SQLite giữ markup + `DictViewMode` per-bộ + WebView kiểm soát + MDD media. Schema thiếu `word_lower`/`lemma`/`lang` per-row — có giải pháp không phá DB cũ (§7-G1); thiếu IPA là do nguồn, không phải lỗi |
| 3 | Thêm định dạng qua pipeline + streaming/batch | **Chưa đạt (chưa có JSONL/CSV/StarDict), pipeline nền đã sẵn** | Adapter → DictEntry → batch → staging đã chuẩn hóa; thêm định dạng = thêm adapter, không đổi phần tra cứu. JSONL dễ nhất (stream theo dòng); CSV/TSV cần quy tắc quote/newline; `.dz` cần giải nén có giới hạn |
| 4 | Quản lý dung lượng / xóa an toàn | **Đạt cơ bản (code), thiếu tổng hợp** | Xóa có xác nhận + guard app-owned + không đụng linked; import không ghi đè bản cũ (staging+backup, đo được đỉnh đĩa); size hiển thị theo tệp. **Thiếu:** tổng dung lượng theo bộ (index+bundle+WAL), không có "xóa bản gốc giữ index" (và không nên tự làm) |

Ghi chú trung thực: "đạt" = có code + test thuần khóa hành vi; **không mục nào đã qua QA thiết bị** (KANBAN ghi "chờ nghiệm thu máy" cho DICT-HUB/VIEW/SCREEN/PACK/SQLITE). Không suy thiếu IPA là lỗi nếu nguồn không có; không hứa fallback bản gốc sau khi user xóa nguồn linked.

---

## 5. Bằng chứng đo (fixture tự tạo — KHÔNG phải điện thoại)

**Môi trường:** Linux 6.1.158+ (sandbox e2b) · Python 3.11.2 · SQLite 3.40.1 (thư viện C cùng họ mà sqflite_common_ffi dùng) · CPU Intel Xeon 2.60 GHz (VM).
**Lệnh:** `python3 docs/Bangiao/fixtures/bench_dict_fixture.py {plan,unicode,bench,staging} --dir /tmp/dictbench [--n N]` (script commit tại `docs/Bangiao/fixtures/`; DB sinh tạm ở `/tmp`, không vào Git).
**Dữ liệu:** pseudo-words sinh PRNG seed 42, không chứa dữ liệu cá nhân/bên thứ ba.
**Số lần chạy:** mỗi probe lặp 3× trên ~60–150 từ mẫu; kết quả p50/p95/max. Mỗi cỡ N chạy 1 lần (không nói về phương sai giữa các máy).
**Giới hạn:** sandbox không có Flutter/Dart SDK/Android ⇒ **chưa đo** thời gian mở kết nối sqflite, RAM app, hiệu năng UI, thời gian parse MDX, và không chứng minh hiệu năng điện thoại. Số dưới đây chỉ chứng minh *hành vi SQLite* (query plan, collation) và *hạng of magnitude*.

**5.1 EXPLAIN QUERY PLAN** (bảng fixture trống, kiểm trước khi đo):
- APP exact `= ? COLLATE NOCASE ORDER BY id LIMIT 11` → `SEARCH dict_entries USING INDEX idx_headword (headword=?)` — không sort bước nào.
- APP prefix `LIKE 'kav%' COLLATE NOCASE LIMIT 12` → `SEARCH … USING INDEX idx_headword (headword>? AND headword<?)` — LIKE-prefix dùng được index NOCASE.
- OWNER exact `word_lower=? AND lang=?` → `USING INDEX idx_entries_word_lang`; OWNER `lemma=? AND lang=?` → `USING INDEX idx_entries_lemma_lang`.

**5.2 Unicode (SQLite thật):** lưu `Đà`/tra `đà` = 0 dòng; `Ésprit`/`esprit` = 0; NFC `pāḷi`/NFD = 0 (cả BINARY lẫn NOCASE); cột `word_lower` chuẩn hóa NFC + tra đã chuẩn hóa = 1 dòng; `LIKE 'đà%'` trên `Đà` = 0. ⇒ khẳng định đúng comment trong `findDictionaryPhraseQuery` và đoán của thư: NOCASE không giải được Đ/Ê/Pāli, NFC/NFD phải do app tự làm.

**5.3 Import + tra (N dòng):**

| N | APP import | APP file (gồm WAL) | APP exact p50 | APP prefix p50 | OWNER import* | OWNER file | OWNER exact p50 | OWNER lemma p50 |
|---|---|---|---|---|---|---|---|---|
| 100 000 | 0.62 s | 12.2 MB | 0.017 ms | 0.035 ms | 1.09 s (120k dòng) | 21.9 MB | 0.012 ms | 0.024 ms |
| 500 000 | 5.40 s | 43.6 MB | 0.018 ms | 0.088 ms | 10.70 s (600k dòng) | 81.6 MB | 0.017 ms | 0.024 ms |
| 1 000 000 | 15.76 s | 79.1 MB | 0.019 ms | 0.154 ms | 32.35 s (1.2M dòng) | 153.0 MB | 0.024 ms | 0.024 ms |

\* OWNER tạo 120% dòng (80% EN + 20% VI + 20% biến hình có lemma khác word) cho mẫu tương đồng. Peak RSS in ra (57→426 MB) là **RSS cả process harness** (giữ list row trong Python) — **không** đại diện RAM của SQLite hay của app; không dùng để suy RAM điện thoại. Đọc: exact tra gần như phẳng theo N (index); prefix tăng theo N (nhiều entry cùng prefix); schema mẫu tốn file hơn vì cột thừa + nhiều dòng hơn, không phải vì "index nặng RAM".

**5.4 Staging reimport (mô hình `_indexAndRegister`→`_promoteBuiltIndex`, N=50k cũ + 55k mới):** đỉnh đĩa = 7.3 MB (cũ 3.5 + mới 3.8) trong lúc build — **user vẫn tra trên bản cũ**; sau rename = 3.8 mới + 3.5 backup; sau dọn backup = 3.8 MB. Chứng minh mô hình staging của app giữ đúng "không mất bản cũ khi import lỗi" và đỉnh đĩa ≈ 2× bộ trong lúc reimport.

---

## 6. Thiết kế bộ test (cho giai đoạn triển khai sau — KHÔNG viết trong nhánh khảo sát này)

- **Unicode/đa ngữ:** headword `Đà/đà`, `Pāḷi` NFC↔NFD, Sinhala `නාම පදය`, dấu mềm `\u0301`, ký tự CJK; kỳ vọng qua `word_lower` NFC. Khóa hồi quy: `dict_multilang_pos_test.dart`.
- **Lemma:** `studied/running/apples/studies` → base đúng; `saw` (trùng dạng) → **không** tự chọn một gốc; `news/species` giữ nguyên; `dhammā`/`pi` → rỗng (không áp quy tắc EN); lemma không thấy trong DB ⇒ trả nguyên văn, không tự đặt. Mở rộng `vocab_linguistics_test.dart` + test mức `WordInsightService` (seam có sẵn).
- **Nhiều nghĩa/nguồn:** 2 bộ cùng headword khác lang; thứ tự manifest giữ nguyên sau toggle/reorder; redirect entry (see → x) có vòng lặp phải dừng theo budget redirect hiện có.
- **Nhập sai/malicious/giới hạn:** JSONL dòng hỏng giữa chừng (lỗi có số dòng, hủy sạch, giữ bản cũ); CSV quote lồng `"` / newline trong quote (RFC-style) — một trường nghĩa chứa `,` và xuống dòng thật; JSON array > giới hạn bytes (chặn trước khi bloat); `.dz` giải nén bomb (giới hạn ratio/bytes); zip pack `../` path (đã có test khuôn ở pack); SQLite nguồn có bảng `room_master_table`/`sqlite_%` bị bỏ qua (đã có).
- **Mất mạng / đĩa đầy / gián đoạn / hủy / khôi phục:** offline → `resolveLocal` vẫn có nghĩa; timeout mạng → `withDictionaryFallback`; đĩa đầy lúc import → `.rebuilding` dọn, bản cũ còn; kill app giữa import → lần sau không thấy "bộ ma" (đã có: inserted==0 ⇒ xóa); hủy (nếu làm nút) → transaction hủy, index cũ dùng được.
- **Dữ liệu cũ + bảo toàn xem gốc:** manifest ≤1.17.0 (tên HTML bẩn); DB không có `word_lower` sau khi thêm cột mới ⇒ vẫn tra được (đọc 2 nhánh); viewMode auto với bộ thiếu MDD ⇒ văn bản sạch, không lỗi.
- **i18n/a11y:** mọi chuỗi mới qua catalog (`uiText`) — KANBAN ghi DICT-SCREEN-001 đã có 12 chuỗi en/hi/zh/zh_TW/si; cổng hiện có `dict_pack_and_word_pop_i18n_test.dart` quét mã nguồn: literal tiếng Việt phải có bản `en` trong catalog; sheet đúng SafeArea/màn hẹp; TalkBack nhãn nút.
- **Hồi quy:** reader (mini pop + curtain + multi-select), lyrics/transcript (yt_word_panel), PDF tap sheet, Wordlist (add/undo/reconcile) — chạy bộ test dictionary + vocabulary hiện có trên CI.

---

## 7. Đề xuất thứ tự giai đoạn (tất cả **chờ HUB duyệt/cấp việc riêng** — không thực hiện trong nhánh này)

**Phương án "KHÔNG làm"** (hợp lệ, nêu trước): giữ nguyên hiện trạng — mọi định dạng chỉ MDX/SQLite/pack; tra không lemma; Unicode giữ đường lùi lowercase per-cụm. App hiện phục vụ được luồng Anh–Việt chính mà owner dùng; các khe dưới đây là chất lượng/mở rộng, không phải lỗi chặn. Nếu HUB chọn không làm, chỉ nên nhận G2 (đo trên thiết bị) trước khi quyết.

| Giai đoạn | Phạm vi | Giải quyết | Xung đột cần chú ý | Công sức tương đối | UX/đường cũ | Tiêu chí nghiệm thu |
|---|---|---|---|---|---|---|
| **G0 — QA beta gom chung** | Cho các card DICT đang "chờ nghiệm thu máy" vào beta tổng hợp (không code mới) | Xác nhận hiện trạng trước khi đầu tư thêm | Không — chỉ QA | (QA thiết bị) | Không đổi | KANBAN 5 card DICT chuyển nghiệm thu; không lỗi beta mới về tra từ |
| **G1 — Unicode + lemma khi tra** | (a) chuẩn hóa NFC + thêm `word_lower` khi build index (đọc song song DB cũ); (b) nối `EnglishLemmaResolver` vào `resolveLocal` khi headword không thấy, ứng viên xác thực `containsHeadword`, giữ hợp đồng "gợi ý, không phải identity" | Đ/Ê/Pāli tra được; studied→study tra được khi DB có lemma | Không sửa nhánh #411/#415/#388; không đổi WordInsight contract — chỉ thêm trường hợp dùng | Trung bình (2–3 phiên) | Kết quả tra nhiều hơn; pop có thể hiện "tra từ dạng gốc study" | Test Unicode + lemma §6; query plan vẫn dùng index; DB cũ vẫn tra |
| **G2 — Đo trên thiết bị + tổng dung lượng** | Benchmark trên máy thật (thời gian tra, RAM LRU 8, import 200k entry); hiển thị tổng dung lượng bộ (index+bundle+WAL) | Trả lời "hiệu năng/RAM" bằng số thật; user thấy tổng | size_guard/import hiện có | Nhỏ–trung | Màn quản lý thêm 1 dòng dung lượng | Số liệu ghi trong PR (phần cứng, N, lần chạy); không suy RAM từ file |
| **G3 — JSONL import (rồi CSV/TSV nếu cần)** | Adapter JSONL → DictEntry → pipeline sẵn; schema/mapping phiên bản In4Up (headword, definition, phonetic, part_of_speech, lang optional; lỗi per-dòng; UTF-8; caps); integrity_check trước promote; sửa tiến trình + keyset pagination của sqlite importer trong cùng việc | Khuôn người-dùng-chủ-động mạnh nhất | Thêm format không đụng MDX/SAF; dependency: không cần thêm (parse thuần) | Trung bình (2–4 phiên) | Import nhận thêm đuôi `.jsonl`/`.csv`; không đổi mặc định khác | Fixture JSONL/CSV §6 xanh; import lỗi giữ bản cũ; 100k dòng import ≤ giới hạn đo được trên máy thật |
| **G4 — Ngôn ngữ khi lưu từ** | Truyền `language` nguồn tài liệu vào `VocabQuickSaveSheet` ở word_actions_sheet/pdf/web | Không dán nhầm 'en' cho từ không-EN | **Đụng luồng đang do #388/#415 phụ trách** ⇒ cần HUB xếp thứ tự sau khi các PR ấy land | Nhỏ | Không thay đổi UI | Test seam language per-entrypoint; Wordlist lọc theo ngôn ngữ đúng |
| **G5 — (chỉ khi nhu cầu thật) StarDict .ifo/.idx/.dict/.dz** | Adapter + giải nén `.dz` có giới hạn + keyset | Hỗ trợ nguồn cũ phổ biến | `.dz` không stream ⇒ cap bytes; phụ thuộc giải nén zlib có sẵn | Lớn | Import nhận thêm set StarDict | Fixture StarDict nhỏ tự tạo; không bundle dữ liệu |

Không đề xuất: đổi default qua online; thêm danh sách link bên thứ ba mới; xóa source tự động; đổi schema phá DB cũ; thêm dependency mới.

---

## 8. Ranh giới đã giữ & phần chưa kiểm

**Không đụng (đã kiểm trạng thái 2027-01-02):** THƯ-57 `DICT-SKYPEDIA-001` (proposed, chưa ai nhận — không nhánh/PR) · THƯ-50 / PR #411 bong bóng (OPEN) · THƯ-52 / PR #415 (DRAFT) · THƯ-36 / #388 (OPEN) · THƯ-29 `VOCAB-SAVE-AUDIT-001` · đề xuất `DICT-STD-LAYER-001` (chưa cấp) · `KANBAN.md`/`MAILBOX.md`/workflow (nam châm) · `tool/*.py` (CAM).

**Chưa kiểm / không thể kiểm trong sandbox:**
1. Mọi số liệu hiệu năng/RAM trên **điện thoại** (không có Flutter/Dart SDK, không thiết bị) — ghi **chưa đo**.
2. Hành vi UI thật (mini pop, sheet, WebView bản gốc, audio MDD) — chỉ đọc code + test thuần/thuần-CI, không chạy emulator.
3. `resolve()` với mạng thật (dictionaryapi.dev) — không gọi mạng ngoài trong khảo sát; dùng seam/đọc code.
4. Chất lượng mapping `pickDefinitionMapping` trên bộ `.db` thật (ví dụ Skypedia `dictionary_en_vi.db` nhiều bảng) — việc của THƯ-57, không làm chéo.
5. Không chạy lại bộ test Dart (CI là oracle; nhánh này không sửa code production nên không có test mới cần chạy).

**Bàn giao trong nhánh này:** `docs/Bangiao/BAN-GIAO-DICT-MULTI-AUDIT-001.md` (file này) + `docs/Bangiao/fixtures/bench_dict_fixture.py` (script đo, dữ liệu tự tạo). Không tệp dữ liệu, không model, không từ điển lớn.
