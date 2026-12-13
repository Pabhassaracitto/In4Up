# Chỉ mục ADR — số → file (sinh tự động)

> **Sinh bởi** `tool/gen_adr_index.py` — **đừng sửa tay**.
> Chạy lại sau mỗi ADR mới: `python3 tool/gen_adr_index.py`.
> **Vì sao có file này:** 127 ADR nhưng **23 số bị dùng nhiều lần** (25 file dư). Trích một số ADR là **không đủ** — phải dùng **đường dẫn file**.

**Tổng:** 127 file · 102 số · 23 số trùng

## Số bị trùng (23)

| Số | Các file cùng số |
|---|---|
| **0005** | `0005-ipa-display-and-save-source.md` · `0005-nhip-dieu-hoc-tap-su-kien-hoc-that.md` · `0005-rest-auth-firestore-linux.md` |
| **0010** | `0010-dich-man-hinh-in-app-truoc.md` · `0010-dictionary-cross-platform-import.md` |
| **0012** | `0012-dictionary-random-access-source-saf.md` · `0012-ocr-scan-crash-safety-net.md` |
| **0015** | `0015-nguon-phat-am-va-ban-tin-youglish.md` · `0015-vocab-six-axes-two-groups.md` |
| **0016** | `0016-dual-engine-sm2-vs-ema.md` · `0016-pop-tra-tu-khong-modal-va-chon-nhieu-tu-lien-ke.md` |
| **0017** | `0017-evidence-metadata-assistance-asymmetry.md` · `0017-tai-bo-tu-dien-trong-app.md` |
| **0018** | `0018-man-hinh-tu-dien-rieng-va-diem-vao-tu-ngoai-app.md` · `0018-use-axis-form-sentence-deterministic.md` |
| **0019** | `0019-archetype-null-vertex-retention-ring.md` · `0019-hang-doi-phat-nghe-theo-phien.md` |
| **0020** | `0020-karaoke-theo-dong-hien-hanh.md` · `0020-migration-append-only-session-bundler.md` |
| **0021** | `0021-doc-tab-chrome-va-tts.md` · `0021-network-policy-tiering-data-leaves-device.md` |
| **0022** | `0022-phap-thoai-drive-danh-tinh-noi-dung.md` · `0022-tts-vieneu-native-audio-cpp.md` |
| **0028** | `0028-dictionary-preserve-source-and-detail.md` · `0028-vieneu-engine-ship-audio-cpp-va-sea-g2p.md` |
| **0029** | `0029-bounded-mdd-resource-reader.md` · `0029-noi-luu-tep-mac-dinh-va-doi-tung-lan.md` |
| **0030** | `0030-dictionary-mdd-source-provenance.md` · `0030-doc-tab-cai-dat-nhom-gap-va-trang-giong-doc.md` |
| **0031** | `0031-doc-tab-doi-vai-van-ban-va-ban-dich.md` · `0031-mdd-worker-resource-lifecycle.md` |
| **0033** | `0033-mdd-batched-resources.md` · `0033-read-translation-engine-priority.md` |
| **0034** | `0034-byok-onboarding-quota-failover-va-kho-api-dung-chung.md` · `0034-dictionary-bounded-images.md` |
| **0036** | `0036-dictionary-paged-lookup-process-text.md` · `0036-thu-vien-chung-pack-storage-moderation.md` |
| **0041** | `0041-dictionary-inline-mdd-images.md` · `0041-linh-vat-ai-assistant-overlay-intent-registry.md` |
| **0049** | `0049-screen-translate-harvest-touch.md` · `0049-video-transcript-file-session.md` |
| **0069** | `0069-apple-hig-understand-remember-design2.md` · `0069-video-cue-study-actions.md` |
| **0087** | `0087-github-issues-cua-vao-kanban-so-cai.md` · `0087-translation-8020-mixed-display-mode.md` |
| **0097** | `0097-around-me-manual-photo-vocabulary-collection.md` · `0097-dictionary-db-index-va-ban-goc-co-kiem-soat.md` · `0097-dpd-pali-lookup-in-tipitaka.md` |

## Toàn bộ — số → file

| Số | File | Tiêu đề |
|---|---|---|
| 0001 | `0001-sm2-canonical-formula.md` | ADR-0001: Chuẩn hóa SM-2 về MỘT hàm duy nhất — chọn bản "SkillReviewData" |
| 0002 | `0002-language-rollout-tiers.md` | ADR-0002: Lộ trình phủ ngôn ngữ theo bậc — vi (nguồn) → en (chuẩn fallback) → hi/zh/zh_TW/ |
| 0003 | `0003-pdf-reader-he-toa-do-va-dinh-danh-file.md` | ADR-0003: PDF Reader — hệ toạ độ rect (giữ quy ước PDF y-up) và định danh file làm khoá dữ |
| 0004 | `0004-pdf-reader-dieu-huong-dung-api-pdfrx.md` | ADR-0004: PDF Reader Wave 1 — điều hướng & tìm kiếm đứng trên API của pdfrx, không tự xây |
| 0005 ⚠️ | `0005-ipa-display-and-save-source.md` | ADR-0005: IPA toàn văn — lớp phiên âm RIÊNG + waterfall nguồn IPA 1 chiều |
| 0005 ⚠️ | `0005-nhip-dieu-hoc-tap-su-kien-hoc-that.md` | ADR-0005: "Nhịp điệu học tập" — sự kiện học thật theo ngày, một kho duy nhất (HOME-STREAK- |
| 0005 ⚠️ | `0005-rest-auth-firestore-linux.md` | ADR-0005: Linux auth + sync qua Firebase REST API (fallback khi FlutterFire không có plugi |
| 0006 | `0006-dong-bo-thuoc-long-da-thiet-bi.md` | ADR-0006: Đồng bộ lưu trữ Learn by Heart đa thiết bị (LHB-006) |
| 0007 | `0007-cau-truc-cau-lop-rieng-line-first.md` | ADR-0007: Cấu trúc câu — lớp RIÊNG, tái dùng service sẵn có, line-first + side-table, luật |
| 0008 | `0008-server-api-layer.md` | ADR-0008: Tầng Server API cho AI (cloud + LAN) — OpenAI-compatible, BYOK, offline-first |
| 0009 | `0009-mlkit-text-recognition-ocr.md` | ADR-0009: Tích hợp ML Kit Text Recognition v2 (OCR) + Document Scanner làm nguồn văn bản m |
| 0010 ⚠️ | `0010-dich-man-hinh-in-app-truoc.md` | ADR-0010: Dịch màn hình — in-app trước (text pipeline), system-wide sau (native lane riêng |
| 0010 ⚠️ | `0010-dictionary-cross-platform-import.md` | ADR-0010 — Dictionary import across Windows and Android |
| 0011 | `0011-dich-man-hinh-toan-he-thong-lane-native.md` | ADR-0011: Dịch màn hình TOÀN HỆ THỐNG — lane native Android riêng, não dịch vẫn ở Dart |
| 0012 ⚠️ | `0012-dictionary-random-access-source-saf.md` | ADR-0012 — Dictionary random-access sources and Android SAF linking |
| 0012 ⚠️ | `0012-ocr-scan-crash-safety-net.md` | ADR-0012: Lớp an toàn cho máy quét tài liệu (precheck GMS + trọng tài phiên quét + crash s |
| 0013 | `0013-vocab-hai-anh-moi-tu-additive.md` | ADR-0013: Mỗi từ có 1 HOẶC 2 ảnh/animation — thêm `imageUrl2` additive, không migration |
| 0014 | `0014-word-insight-va-lam-sach-tu-dien.md` | ADR-0014: Tra nghĩa/IPA ưu tiên mạng + chuẩn hoá nội dung từ điển |
| 0015 ⚠️ | `0015-nguon-phat-am-va-ban-tin-youglish.md` | ADR-0015: Nguồn phát âm thống nhất (TTS · audio từ điển · YouGlish) và phạm vi dùng YouGli |
| 0015 ⚠️ | `0015-vocab-six-axes-two-groups.md` | ADR-0015: Từ vựng 6 trục / 2 nhóm (Input + Output) + ranh giới chống đếm trùng |
| 0016 ⚠️ | `0016-dual-engine-sm2-vs-ema.md` | ADR-0016: Hai engine tách bạch — SM-2 (lịch ôn) vs EMA (Mastery Vector) |
| 0016 ⚠️ | `0016-pop-tra-tu-khong-modal-va-chon-nhieu-tu-lien-ke.md` | ADR-0016: Pop tra từ nhanh KHÔNG modal + chọn nhiều từ liền kề (tab Đọc) |
| 0017 ⚠️ | `0017-evidence-metadata-assistance-asymmetry.md` | ADR-0017: EvidenceMetadata + assistance asymmetry (patch A′) |
| 0017 ⚠️ | `0017-tai-bo-tu-dien-trong-app.md` | ADR-0017: Tải bộ từ điển trong app bằng danh mục JSON tự host |
| 0018 ⚠️ | `0018-man-hinh-tu-dien-rieng-va-diem-vao-tu-ngoai-app.md` | ADR-0018: Một màn hình Từ điển riêng + 4 đường vào từ ngoài app |
| 0018 ⚠️ | `0018-use-axis-form-sentence-deterministic.md` | ADR-0018: Trục Dùng — form + sentence, deterministic Phase 1 (collocation Phase 2) |
| 0019 ⚠️ | `0019-archetype-null-vertex-retention-ring.md` | ADR-0019: Archetype (level) + null-vertex + retention ring |
| 0019 ⚠️ | `0019-hang-doi-phat-nghe-theo-phien.md` | ADR-0019: Hàng đợi phát theo phiên cho tab Nghe |
| 0020 ⚠️ | `0020-karaoke-theo-dong-hien-hanh.md` | ADR-0020 — Đồng hồ và vùng nhìn karaoke dùng chung |
| 0020 ⚠️ | `0020-migration-append-only-session-bundler.md` | ADR-0020: Migration append-only + Session Bundler |
| 0021 ⚠️ | `0021-doc-tab-chrome-va-tts.md` | ADR-0021 — Tab Đọc: chrome theo nhóm và một cửa vào TTS |
| 0021 ⚠️ | `0021-network-policy-tiering-data-leaves-device.md` | ADR-0021: Network policy — Settings + cheap/expensive (simplified, KHÔNG phân loại model) |
| 0022 ⚠️ | `0022-phap-thoai-drive-danh-tinh-noi-dung.md` | ADR-0022: Pháp thoại từ Drive — danh tính nội dung tách khỏi tiến độ nghe |
| 0022 ⚠️ | `0022-tts-vieneu-native-audio-cpp.md` | ADR-0022: TTS VieNeu-TTS Native Audio C++ (GGUF) |
| 0023 | `0023-nut-khai-niem-da-ngu-additive.md` | ADR-0023: Nút Khái niệm đa ngữ (ConceptNode) — kho mới additive + `conceptId` tuỳ chọn trê |
| 0024 | `0024-doc-tab-khoi-phuc-thanh-cong-cu-va-tu-cuon.md` | ADR-0024 — Tab Đọc: khôi phục thanh công cụ, nhãn IPA và tự cuộn theo dòng đọc |
| 0025 | `0025-six-skill-read-only-projection.md` | ADR-0025 — Gắn chế độ xem sáu kỹ năng mà không chuyển đổi lịch sử |
| 0026 | `0026-cong-cu-media-tren-ffmpeg-co-san.md` | ADR-0026 — Công cụ media (chuyển đổi · cắt · tách · nối) trên FFmpeg CÓ SẴN, không thêm th |
| 0027 | `0027-cham-diem-khong-can-lat-the.md` | ADR-0027 — Chấm điểm flashcard khi chưa lật thẻ |
| 0028 ⚠️ | `0028-dictionary-preserve-source-and-detail.md` | ADR-0028 — I4U Dictionary: giữ nguồn, tra nhanh và xem theo từng bộ |
| 0028 ⚠️ | `0028-vieneu-engine-ship-audio-cpp-va-sea-g2p.md` | ADR-0028 — Đưa engine native VieNeu-TTS vào bản cài: pin audio.cpp + SEA-G2P, model vẫn do |
| 0029 ⚠️ | `0029-bounded-mdd-resource-reader.md` | ADR-0029 — Đọc tài nguyên MDD có giới hạn trước khi tích hợp renderer |
| 0029 ⚠️ | `0029-noi-luu-tep-mac-dinh-va-doi-tung-lan.md` | ADR-0029 — Nơi lưu tệp: mặc định theo hồ sơ + đổi được từng lần xuất |
| 0030 ⚠️ | `0030-dictionary-mdd-source-provenance.md` | ADR-0030 — Gắn tài nguyên MDD với đúng bộ từ điển |
| 0030 ⚠️ | `0030-doc-tab-cai-dat-nhom-gap-va-trang-giong-doc.md` | ADR-0030 — Tab Đọc: Cài đặt thành nhóm gập, trang «Giọng đọc & engine», «Tách dòng tự động |
| 0031 ⚠️ | `0031-doc-tab-doi-vai-van-ban-va-ban-dich.md` | ADR-0031 — Tab Đọc: «Đổi vai» văn bản ⇄ bản dịch để dùng IPA / tô màu / tra từ trên bản dị |
| 0031 ⚠️ | `0031-mdd-worker-resource-lifecycle.md` | ADR-0031 — Worker MDD và vòng đời nguồn |
| 0032 | `0032-doc-tab-mot-quy-uoc-dieu-khien-cum-tuy-bien-chu.md` | ADR-0032 — Tab Đọc: một quy ước điều khiển trong cụm «Tùy biến chữ» |
| 0033 ⚠️ | `0033-mdd-batched-resources.md` | ADR-0033 — Tài nguyên MDD theo lô có giới hạn |
| 0033 ⚠️ | `0033-read-translation-engine-priority.md` | ADR-0033 — Tab Đọc: kết quả dịch hiện ngay, một thứ tự engine dùng chung |
| 0034 ⚠️ | `0034-byok-onboarding-quota-failover-va-kho-api-dung-chung.md` | ADR-0034 — BYOK: dẫn đường lấy key + failover theo hạn mức + kho API dùng chung (admin) |
| 0034 ⚠️ | `0034-dictionary-bounded-images.md` | ADR-0034 — Ảnh MDD thử nghiệm trong nội dung theo bộ |
| 0035 | `0035-whisper-runtime-desktop.md` | ADR-0035 — Bộ chạy Whisper trên desktop: app tự cài + chẩn đoán thiếu DLL |
| 0036 ⚠️ | `0036-dictionary-paged-lookup-process-text.md` | ADR-0036 — Tra theo từng đợt và chọn chữ từ ứng dụng Android khác |
| 0036 ⚠️ | `0036-thu-vien-chung-pack-storage-moderation.md` | ADR-0036 — Thư Viện Chung I4U: gói `.i4upack`, catalog Firestore REST, storage pluggable,  |
| 0037 | `0037-safe-dictionary-copy-reimport.md` | ADR-0037 — Bảo toàn bundle khi nhập lại từ điển |
| 0038 | `0038-dictionary-in-process-write-order.md` | ADR-0038 — Xếp hàng các thay đổi bộ từ điển trong tiến trình |
| 0039 | `0039-cabin-system-audio.md` | ADR-0039 — Live Cabin: nguồn âm thanh hệ thống |
| 0040 | `0040-home-screen-widgets-va-action-deeplink.md` | ADR-0040: Kiến trúc Home Screen Widgets «Snapshot Mirror» & Hợp đồng Điều hướng Hành động  |
| 0041 ⚠️ | `0041-dictionary-inline-mdd-images.md` | ADR-0041 — Ảnh MDD tại vị trí trong bài từ điển |
| 0041 ⚠️ | `0041-linh-vat-ai-assistant-overlay-intent-registry.md` | ADR-0041 — Linh vật AI In4Up: lớp trợ lý nổi trong shell + một registry hành động, tái dùn |
| 0042 | `0042-dictionary-css-typography.md` | ADR-0042 — Tập con kiểu chữ CSS từ bộ từ điển |
| 0043 | `0043-dictionary-mdd-audio.md` | ADR-0043 — Âm thanh MDD theo thao tác người dùng |
| 0044 | `0044-dictionary-audio-exclusive.md` | ADR-0044 — Chỉ một lượt phát MDD trong một isolate |
| 0045 | `0045-dictionary-bubble-read-only.md` | ADR-0045 — Tra cứu chỉ đọc cho bong bóng từ điển Android |
| 0046 | `0046-dictionary-bubble-android.md` | ADR-0046 — Bong bóng tra từ Android (thử nghiệm) |
| 0047 | `0047-shadowing-shared-pronunciation-engine.md` | ADR-0047 — Shadowing: hai vỏ UI, một động cơ chẩn đoán phát âm dùng chung |
| 0048 | `0048-widget-offline-grading-journal-va-ambient-spotlight.md` | ADR-0048: Nhật ký Chấm điểm Ngoại tuyến từ Widget (`WidgetActionJournal`) & Cơ chế «Từ Đập |
| 0049 ⚠️ | `0049-screen-translate-harvest-touch.md` | ADR-0049 — Chạm bong bóng dịch để thu hoạch từ vựng (D1 / XLAT-SCR-006) |
| 0049 ⚠️ | `0049-video-transcript-file-session.md` | ADR-0049 — Lời thoại video local và phiên Whisper độc lập |
| 0050 | `0050-dictionary-phrase-case-fallback.md` | ADR-0050 — Tra cụm chữ hoa có dấu trong tab Đọc |
| 0051 | `0051-dictionary-vietnamese-phrase-suggestions.md` | ADR-0051 — Gợi ý cụm từ khi chạm trong tab Đọc |
| 0052 | `0052-dictionary-selected-phrases.md` | ADR-0052 — Tra nguyên đoạn được chọn trong PDF, Web và từ app khác |
| 0053 | `0053-cabin-recall-source-links.md` | ADR-0053 — Cabin text snapshots into existing recall with portable source links |
| 0054 | `0054-unified-library-and-pdf-intent-import.md` | ADR-0054 — Hợp nhất luồng nhập tài liệu/âm thanh, Smart PDF Intent và điều hướng thư viện  |
| 0055 | `0055-apple-hig-read-listen-5-slot-controls.md` | ADR-0055 — Quy hoạch 5 Cụm Nút Chức năng Tĩnh chuẩn Apple HIG cho Tab Đọc & Tab Nghe |
| 0056 | `0056-cabin-vocabulary-and-segment-ends.md` | ADR-0056 — Cabin vocabulary provenance and optional STT segment ends |
| 0057 | `0057-cabin-exact-vocabulary-word-focus.md` | ADR-0057 — Exact Cabin word focus on vocabulary source reopening |
| 0058 | `0058-cabin-storage-failure-state.md` | ADR-0058 — Cabin storage failure is sticky and visible |
| 0059 | `0059-cabin-practice-tts-playback-lease.md` | ADR-0059 — Global TTS playback lease for Cabin recording practice |
| 0060 | `0060-stt-owned-scratch-and-file-job-cancellation.md` | ADR-0060 — Exact STT scratch ownership and file-job cancellation |
| 0061 | `0061-cabin-local-record-and-replay.md` | ADR-0061 — Cabin local record/replay without automatic assessment |
| 0062 | `0062-apple-hig-voice-and-engine-studio.md` | ADR-0062 — Kiến trúc 5 Tầng Inset-Grouped chuẩn Apple HIG cho Trang «Giọng đọc & engine» |
| 0063 | `0063-vieneu-v132-voice-data-and-saf.md` | ADR-0063 — VieNeu v1.32: giữ dữ liệu từng giọng, preset thật và import SAF |
| 0064 | `0064-unified-sara-jade-glass.md` | ADR-0064 — Hợp nhất «Hiệu ứng gương» về một bảng màu Sara (Jade · Deep Ocean) |
| 0065 | `0065-sara-lipsync-architecture-amend-0041-d7.md` | ADR-0065 — Sara Lip-Sync Architecture (Amending ADR-0041 D7) |
| 0066 | `0066-viseme-v1-schema-and-tiered-timing-contract.md` | ADR-0066 — `i4u.viseme.v1` Schema, 4-Tier Timing Contract, and GOP Boundary |
| 0067 | `0067-mascot-renderer-tiers-and-on-demand-model-gate.md` | ADR-0067 — Mascot Lip-Sync Renderer Tiers and On-Demand 3D Model Gate |
| 0068 | `0068-contextual-mascot-lipsync-ux-and-zero-occlusion-docking.md` | ADR-0068 — Contextual Mascot Lip-Sync UX and Zero-Occlusion Docking |
| 0069 ⚠️ | `0069-apple-hig-understand-remember-design2.md` | ADR-0069 — I4U Design 2: Tái quy hoạch Tab Hiểu & Tab Nhớ chuẩn Apple HIG Calm Bento |
| 0069 ⚠️ | `0069-video-cue-study-actions.md` | ADR-0069 — Học câu từ phụ đề video local |
| 0070 | `0070-video-subtitle-translation-session.md` | ADR-0070 — Dịch song ngữ tạm thời cho phụ đề video local |
| 0071 | `0071-video-bilingual-overlay-session.md` | ADR-0071 — Bản dịch tạm trên player video local |
| 0072 | `0072-video-shared-word-status.md` | ADR-0072 — Trạng thái từ YouTube cho lựa chọn trong video local |
| 0073 | `0073-video-cue-listen-and-repeat.md` | ADR-0073 — Nghe câu mẫu để tự nhại trong video local |
| 0074 | `0074-optional-mlkit-language-identification.md` | ADR-0074 — Nhận dạng ngôn ngữ ML Kit như tầng hỗ trợ Auto |
| 0075 | `0075-ocr-scripts-and-immutable-study-sources.md` | ADR-0075 — OCR theo hệ chữ và nguồn học nhiều trang bất biến |
| 0076 | `0076-sara-action-receipts-and-cancellation.md` | ADR-0076 — Sara action receipts, cancellation and conservative commands |
| 0077 | `0077-sara-reopen-recent-pdf.md` | ADR-0077 — Sara: conservative recent-PDF context |
| 0078 | `0078-sara-named-pdf-and-validated-page-requests.md` | ADR-0078 — Named PDF requests and validated page targets |
| 0079 | `0079-sara-live-pdf-source-capabilities.md` | ADR-0079 — Sara: session-scoped live PDF capabilities |
| 0080 | `0080-dictionary-media-compatibility.md` | ADR-0080 — Sửa ghép phần MDD và chẩn đoán tài nguyên từ điển |
| 0081 | `0081-sara-source-citations-and-reviewed-micro-study.md` | ADR-0081 — Sara source citations and reviewed micro-study |
| 0082 | `0082-admin-curated-feed.md` | ADR-0082 — Đề xuất từ quản trị (thư mục web, kênh & playlist YouTube) |
| 0083 | `0083-vieneu-speed-and-pre-render.md` | ADR-0083 — VieNeu-TTS: đo tốc độ thật + «Tạo bản đọc» (render trước) |
| 0084 | `0084-design2-source-first-recall-goals.md` | ADR-0084 — Design 2 P0: quote-first Sara, recall reuse, local goals |
| 0085 | `0085-confirmed-vocabulary-forms-and-phrase-subtypes.md` | ADR-0085 — Biến thể từ vựng có xác nhận, phân loại cụm tái sử dụng grammar |
| 0086 | `0086-offline-vocabulary-inventory-and-senses.md` | ADR-0086 — Rà soát kho từ, nghĩa riêng và gợi ý cụm từ cục bộ |
| 0087 ⚠️ | `0087-github-issues-cua-vao-kanban-so-cai.md` | ADR-0087 — GitHub Issues là CỬA VÀO, KANBAN.md là SỔ CÁI; Linear chỉ còn để đọc |
| 0087 ⚠️ | `0087-translation-8020-mixed-display-mode.md` | ADR-0087 — Trộn 80/20: chế độ hiển thị xen từ khóa ngôn ngữ mới vào nền quen |
| 0088 | `0088-muc-luc-trang-thai-kanban-tu-sinh.md` | ADR-0088 — Mục lục trạng thái tự sinh ở đầu KANBAN.md (thay cho board kéo–thả) |
| 0089 | `0089-dictionary-original-reader-and-large-mdd.md` | ADR-0089 — Đọc MDD lớn có chỉ mục che, và chế độ bản gốc có CSS |
| 0090 | `0090-remember-six-skill-output-bridge-and-atlas.md` | ADR-0090 — Đồng bộ chiều về Vườn Nhớ, kho bằng chứng Đầu ra 6 kỹ năng và Bản đồ Năng lực h |
| 0091 | `0091-ban-doc-moi-engine-va-goi-vieneu-theo-nhu-cau.md` | ADR-0091 — «Tạo bản đọc» cho mọi engine + gói VieNeu theo nhu cầu + engine VieNeu cho Wind |
| 0092 | `0092-sara-streamer-cam-and-expressive-realtime-lipsync.md` | ADR-0092 — Sara Streamer Cam PiP, Natural Prosody Sync & Offline Companion Rig |
| 0093 | `0093-live2d-split-seam-facial-mesh-and-coarticulation.md` | ADR-0093 — Live2D-Style Split-Seam GPU Facial Mesh, Dominance Coarticulation & Acoustic En |
| 0094 | `0094-dang-nhap-trong-khung-doc-web-popup-that.md` | ADR-0094 — Đăng nhập ngay trong khung đọc web (popup thật + chế độ tương thích Google tùy  |
| 0095 | `0095-tts-doc-noi-dung-dung-lai-cache-va-doc-truoc.md` | ADR-0095 — TTS đọc NỘI DUNG, «Tạo bản đọc» dùng lại cache, đọc trước cho engine trên máy |
| 0096 | `0096-dictionary-lookup-connection-reuse-and-single-tools-hub.md` | ADR-0096 — Tra từ nhanh: dùng lại kết nối SQLite + một cửa Từ điển trong Tools |
| 0097 ⚠️ | `0097-around-me-manual-photo-vocabulary-collection.md` | ADR-0097 — Around-me photo vocabulary collection, basic manual flow |
| 0097 ⚠️ | `0097-dictionary-db-index-va-ban-goc-co-kiem-soat.md` | ADR-0097 — Từ điển: SQLite là index, bản gốc là renderer có kiểm soát |
| 0097 ⚠️ | `0097-dpd-pali-lookup-in-tipitaka.md` | ADR-0097 — Tra Digital Pāḷi Dictionary trong Tipiṭaka reader |
| 0098 | `0098-around-me-api-and-optional-offline-labels.md` | ADR-0098 — Photo vocabulary suggestions: existing API + optional offline labels |
| 0099 | `0099-linh-vat-render-2d-default-3d-ondemand.md` | ADR-0099 — Chiến lược render linh vật: 2D mặc định + 3D on-demand phân lớp (không bundle) |
| 0100 | `0100-mascot-articulatory-accuracy-bilingual-prosody-and-xray-anatomy.md` | ADR-0100 — Mascot Articulatory Accuracy, Bilingual Prosody & Anatomical X-Ray (Amending 00 |
| 0101 | `0101-iconize-visual-context.md` | ADR-0101 — Iconize Visual Context: tầng render ephemeral cho học từ vựng qua ngữ cảnh thị  |
| 0102 | `0102-nobel-g-formula-eta-va-in4up-pipeline.md` | ADR-0102 — Công thức g = η·λ·n·ln(γ) làm bộ não phát triển In4Up |
