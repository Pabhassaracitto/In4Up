# Artefact engine — vendor record (PLAN-065)

Engine tài liệu của [Artefact](https://github.com/ArtefactApp/Artefact) (Rust:
PDF/Word/PowerPoint/Excel đọc ở layout gốc + bảng 155 công cụ headless) được
dùng trong In4Up theo đường **submodule**, đúng khuôn `llama.cpp`/`sea-g2p`
đã có trong repo.

| Mục | Giá trị |
|---|---|
| Submodule | `third_party/artefact` → `https://github.com/ArtefactApp/Artefact.git` |
| Rev ghim | `da4a92942a02f5716d566e53705bdc7a9a6b213e` (bản đã khảo sát 2026-12-29) |
| Phần dùng | `engine/` — workspace Rust; crate tiêu thụ là `engine/mobile` (`artefact-mobile`, lib name `artefact`) |
| Lớp nối | `packages/in4up_docs/rust` (crate `in4up-doc-ffi`, C ABI thuần — không UniFFI) + package Dart `packages/in4up_docs` |

## Patch log

**Chưa có patch nào.** Submodule giữ nguyên trạng upstream tại rev ghim;
mọi thay đổi của phía In4Up nằm ngoài submodule (shim ở
`packages/in4up_docs/rust`, khai báo path-dependency tới
`third_party/artefact/engine/mobile`). Khi phải sửa engine tại chỗ, ghi
patch + lý do vào bảng này cùng commit — không sửa im lặng.

| Ngày | Commit của In4Up | Thay đổi | Lý do |
|---|---|---|---|
| — | — | (chưa có) | — |

## Đổi rev

1. `git -C third_party/artefact fetch origin && git -C third_party/artefact checkout <rev-mới>`
2. `git add third_party/artefact` (cập nhật gitlink) + ghi rev mới vào bảng trên.
3. Chạy lại CI `in4up_docs_build.yml` (host test + Android) và spike đo dung
   lượng trước khi merge — rev mới là một thay đổi có thể phá build.

## Giấy phép (đọc trước khi phân phối gói)

- Lõi engine: **MIT OR Apache-2.0** (có `LICENSE-MIT`/`LICENSE-APACHE` ở gốc
  repo submodule; `NOTICE`/`ATTRIBUTION.md` đi kèm — nguồn của mọi ghi công).
- Điểm phải tránh: **model OCR của rust-ocrs là CC-BY-SA-4.0** (share-alike).
  Trước khi phát hành gói engine, phải xác minh model data có bị nhúng vào
  `.so` không và loại trừ/thay thế nếu có (phương án đã ghi ở PLAN-065 §6:
  OCR qua ML Kit ở tầng trên). Các thành phần khác (UniFFI MPL-2.0, JNA…) —
  đường C-ABI tự viết không dùng UniFFI nên không kéo theo MPL runtime;
  kiểm kê đầy đủ khi đóng gói lần đầu (S5).

## Build

```bash
# Host tests của shim (cần submodule đã init + Rust theo rust-toolchain của họ)
cargo test --manifest-path packages/in4up_docs/rust/Cargo.toml

# Android arm64-v8a (như CI)
cargo ndk -t arm64-v8a build --release --manifest-path packages/in4up_docs/rust/Cargo.toml
```

Số đo spike tham chiếu: `libartefact.so` arm64 đã strip = 36,8 MB tại rev
này (run `52663011345`); dung lượng của `libin4up_doc_ffi.so` đo ở workflow
`in4up_docs_build.yml`.
