# Soạn pack cho Thư Viện Chung — hướng dẫn đầy đủ (+ prompt mẫu cho AI Agent)

> Mục tiêu: bất kỳ ai (hoặc AI Agent như Arena Agent) cũng tự soạn được một pack
> `.i4upack`, đưa lên **GitHub Releases** hoặc **HuggingFace**, rồi đăng ký vào
> catalog để toàn bộ người dùng Thư Viện Chung thấy và tải về.
>
> Công cụ dựng pack: `tool/pack_builder/build_pack.py` (Python thuần, không cần
> cài gì). Ví dụ nội dung mẫu có sẵn: `tool/great_library_seed/` (22 pack seed).

---

## 1. Pack `.i4upack` là gì?

Một file ZIP có đuôi `.i4upack` bên trong gồm:

```
manifest.json        # metadata (bảng dưới)
data/
  entries.json       # pack VOCAB  — mảng JSON TRẦN [...]
  tracks.json        # pack AUDIO  — mảng JSON TRẦN [...]
  items.json         # pack IMAGE  — mảng JSON TRẦN [...]
media/               # tùy chọn: mp3/lrc/ảnh — tên file khớp đúng trường trong data
```

⚠️ `data/*.json` phải là **mảng JSON trần** — KHÔNG bọc `{"schema": ...}`.

### 1.1 `manifest.json`

| Trường          | Kiểu   | Ghi chú |
|-----------------|--------|---------|
| `schemaVersion` | int    | Đặt `1` |
| `id`            | string | Chữ/số/`_`/`-`, duy nhất, vd `vocab_toeic_unit1` |
| `type`          | string | `vocab` \| `audio` \| `image` |
| `title`         | string | ≤ 120 ký tự |
| `description`   | string | ≤ 4000 ký tự |
| `srcLang`       | string | Mã ngôn ngữ nguồn, vd `en` |
| `dstLang`       | string | Ngôn ngữ dịch, vd `vi` |
| `tags`          | list   | ≤ 20 tag, mỗi tag ≤ 32 ký tự |
| `level`         | string | `A1 A2 B1 B2 C1 C2 mixed` |
| `author`        | object | `{"uid": "...", "displayName": "...", "verified": false}` |
| `license`       | string | `cc0` \| `cc-by` \| `cc-by-nc` \| `self-made` \| `permission-granted` |
| `version`       | int    | Bắt đầu từ `1`; tăng khi cập nhật nội dung |
| `payloadSha256` | string | Tool tự điền (hash data/ + media/, xem §2) |
| `sizeBytes`     | int    | Tool tự điền (tổng bytes data/ + media/) |
| `entryCount`    | int    | Tool tự điền (số phần tử mảng data) |
| `stats`         | object | `{"downloads": 0, "rating": 0, "ratings": 0}` |
| `status`        | string | `published` |
| `storage`       | object | `{"backend": "https", "path": "<tên file HOẶC URL tuyệt đối>"}` |

### 1.2 Schema `data/`

**Vocab — `data/entries.json`** (mỗi mục: `word` + `meaning` bắt buộc):

```json
[
  {
    "word": "resilient",
    "meaning": "kiên cường, bền bỉ",
    "phonetic": "/rɪˈzɪliənt/",
    "example": "Resilient people recover fast.",
    "audio": "resilient.mp3",
    "image": "resilient.png"
  }
]
```

**Audio — `data/tracks.json`** (`file` bắt buộc; `lrc` đặt trong `data/`):

```json
[
  {"file": "bai-01.mp3", "title": "Bài 01 — Chào hỏi", "lrc": "bai-01.lrc", "durationSec": 214}
]
```

**Image — `data/items.json`** (`image` bắt buộc):

```json
[
  {"image": "dog.png", "caption": "A dog running in the park", "word": "dog"}
]
```

Trường `audio`/`image`/`file` phải khớp ĐÚNG tên file trong `media/`; `lrc`
khớp file trong `data/` — tool builder kiểm tra giúp và báo lỗi nếu thiếu.

---

## 2. Dựng pack bằng tool (30 giây)

Tạo thư mục nguồn:

```
mypack/
├── manifest.meta.json   # như bảng §1.1 nhưng KHÔNG cần payloadSha256/sizeBytes/entryCount
├── data/entries.json
└── media/resilient.mp3  (tùy chọn)
```

Chạy:

```bash
python3 tool/pack_builder/build_pack.py --dir mypack/ --out dist/
```

Tool xuất:
- `dist/<pack_id>.i4upack` — pack hoàn chỉnh, đã nhúng `payloadSha256`
  (app verify đúng thuật toán này khi tải về — sai là từ chối);
- `dist/catalog_docs.json` — doc catalog trải phẳng kèm `fileSha256` +
  `fileBytes` (dùng để đăng ký catalog ở §4).

---

## 3. Đưa pack lên host

App tải pack qua backend `https` — chỉ cần host hỗ trợ GET + Range. **Từ bản
này, `storage.path` nhận cả URL TUYỆT ĐỐI** nên host ở đâu cũng được.

### 3.1 GitHub Releases (khuyến nghị)

1. Trên repo, vào **Releases → Draft a new release**, đặt tag vd `packs-v1`.
2. Upload file `.i4upack` vào release, **Publish**.
3. URL tải có dạng:
   `https://github.com/<user>/<repo>/releases/download/<tag>/<file>.i4upack`
4. Điền vào doc catalog:
   `"storage": {"backend": "https", "path": "https://github.com/<user>/<repo>/releases/download/<tag>/<file>.i4upack"}`

> Repo chính của app còn có workflow `glib_seed_release.yml` — xây 22 pack seed
> tự động và upload vào release `gl-seed-v1`; đồng thời push `catalog_seed.json`
> lên branch `gl-seed` làm mirror (raw.githubusercontent + jsDelivr) đề phòng
> CDN release bị nghẽn mạng.

### 3.2 HuggingFace (Datasets/Model repo đều được)

1. Tạo repo dataset, vd `<user>/in4up-packs`, upload file `.i4upack` vào.
2. URL tải trực tiếp (không cần LFS token, public repo):
   `https://huggingface.co/datasets/<user>/<repo>/resolve/main/<file>.i4upack`
3. Điền `"path"` với URL tuyệt đối đó — app dùng nguyên URL, không nối gì thêm.

---

## 4. Đăng ký vào catalog để người dùng thấy pack

Catalog = danh sách doc `gl_packs` trải phẳng. Có 3 đường:

| Đường | Dành cho | Cách làm |
|-------|----------|----------|
| **catalog_seed.json** | pack công cộng của owner | Thêm doc vào mảng `catalog_seed.json` (đang nằm ở release `gl-seed-v1` + branch `gl-seed`), chạy lại workflow `glib_seed_release.yml`. Đóng góp bên ngoài: mở PR thêm doc. |
| **Firestore `gl_packs/<id>`** | owner có quyền Console | Tạo doc theo `catalog_docs.json` tool xuất ra (dán qua Firestore Console hoặc `seed_publish.py`). |
| **Wizard đóng góp trong app** | mọi người dùng | Thư Viện Chung → nút ⬆ "Đóng góp" — pack chờ admin duyệt (`pending`), duyệt xong thành `published`. |

Các trường bắt buộc của doc catalog: toàn bộ metadata §1.1 (không cần
`payloadSha256` — nó nằm trong manifest bên trong pack) + `fileSha256` +
`fileBytes` + `publishedAt`.

---

## 5. Prompt mẫu dán cho AI Agent (Arena Agent / Claude / …)

> Copy nguyên khối dưới đây, thay phần **«...»**, dán cho agent. Agent tự làm
> hết: sinh nội dung → dựng pack → kiểm chứng → hướng dẫn bước upload.

```
Bạn là agent soạn pack cho app I4U (repo Pabhassaracitto/In4Up, nhánh hiện tại).
Hãy soạn MỘT pack Thư Viện Chung theo đúng spec trong
docs/great_library/pack_authoring_guide.md.

Tham số:
- Loại pack: «vocab|audio|image»
- Chủ đề: «vd: 60 từ vựng TOEIC chủ đề Kinh doanh — nghĩa Việt + phiên âm + 1 câu ví dụ»
- Ngôn ngữ: nguồn «en» → đích «vi», level «B1»
- License: «cc0|self-made|...»
- Tác giả hiển thị: «Tên của tôi»

Yêu cầu công việc:
1. Đọc docs/great_library/pack_authoring_guide.md và
   lib/features/great_library/services/pack_content.dart để bám đúng schema.
2. Tạo thư mục tool/pack_builder/work/<pack_id>/ với:
   manifest.meta.json + data/entries.json (hoặc tracks.json/items.json) + media/ nếu cần.
   Nội dung phải THẬT, có giá trị học tập, không placeholder, không lặp từ.
3. Chạy: python3 tool/pack_builder/build_pack.py --dir ... --out tool/pack_builder/dist
   — phải in [OK]; nếu báo lỗi thì sửa cho tới khi qua.
4. Kiểm chứng lại: giải nén .i4upack, so manifest payloadSha256 với hash tự tính,
   đối chiếu số entryCount với số phần tử data.
5. Viết ra tool/pack_builder/dist/HOW_TO_PUBLISH.md ngắn gọn: URL host dự kiến
   (GitHub Releases «...» hoặc HuggingFace «...»), giá trị storage.path chuẩn
   (URL tuyệt đối), và bước đăng ký catalog còn lại cho owner.
KHÔNG tự push/commit. Trình bày kết quả: số mục, dung lượng, đường dẫn file.
```

---

## 6. Kiểm tra nhanh khi pack "không vào" app

| Hiện tượng | Nguyên nhân thường gặp |
|---|---|
| Catalog hiện "Chưa có pack nào" | Bản cũ có lỗi ghi đè cache rỗng (đã sửa GLIB-EMPTY-001). Bấm **Làm mới / kéo xuống để refresh**; nếu vẫn trống, xem banner cam "Chưa tải được danh mục mới" — lỗi mạng tới GitHub Release CDN, app sẽ tự dùng mirror raw/jsDelivr. |
| Tải xong báo checksum sai | `fileSha256` trong catalog không khớp file — rebuild bằng tool (không re-zip tay). |
| "Không xem trước được / Nhập thất bại" | `data/*.json` bị bọc object thay vì mảng trần, hoặc thiếu media được tham chiếu. |
| Bấm tải mà 404 | `storage.path` sai (đường dẫn tương đối chỉ hợp với file nằm ngay trong release `gl-seed-v1`; host khác phải dùng URL tuyệt đối). |
