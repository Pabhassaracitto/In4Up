# Ghi nhận: cổng README ghi **thiếu**, không phải đọc `KANBAN` của base

> **Trạng thái:** tài liệu ghi nhận. **Không** yêu cầu sửa README tay (file nam châm).
> Việc sửa **cổng** thuộc HUB.

## 1. Thu hồi khai sai của tôi

Tôi từng viết trong PR body: *"cổng `refresh_readme_stats.py` đọc `KANBAN.md` của **base**"*.
**Rút lại — không có bằng chứng, và bằng chứng thật đi ngược lại:**

| Kiểm | Kết quả |
|---|---|
| Workflow checkout | `github.ref_name` — **cây head**, không phải base |
| Parent của `406a1ca` | **`ba791b86`** = commit merge (cây hợp) |
| Diff thật của `406a1ca` | đổi **308 → 324** và **117 → 15** — tức nó **đọc KANBAN 324** |

⇒ Cổng **đọc đúng cây**. Khai của tôi là **khai bừa**.

## 2. Lỗi thật: cổng ghi **một phần**, im lặng phần còn lại

`tool/readme_stats_fix.py` sửa README bằng **bảng (số dòng, mẫu cứng)** — không dò lại (có chủ ý:
bản đầu dò lại đã khớp nhầm phần tài liệu nhúng ở cuối README, diff 657 dòng). Hệ quả:

| Dòng | Mẫu trong `readme_stats_fix.py` | README thật | Kết quả |
|---|---|---|---|
| **12** | (mẫu cả dòng) | — | ✅ sửa đúng |
| **87** | (mẫu cả dòng) | — | ✅ sửa đúng |
| **616** | `**118** cards in flight, **34** proposed` | `**117** … **29** …` | ❌ **không khớp → bỏ qua im lặng** |
| **16** | *(không có mục)* | `**117** cards in flight` | ❌ **không ai sửa** |
| **89** | *(không có mục)* | `1.40.0+45` + `versionCode 44` | ❌ **không ai sửa** |

### Vì sao `--check` vẫn xanh

`refresh_readme_stats.py:check()` chỉ kiểm **giá trị đúng có xuất hiện không**:

```python
"version": f"{s['version']}",                       # chỉ tìm chuỗi "1.40.0+45"
"roadmap in flight": f"**{doing}** cards in flight",
```

Nó **không** kiểm *"có chỗ nào còn số cũ / mâu thuẫn không"*. Nên khi README có **cả**
`1.40.0+45` **và** `versionCode 44` trên cùng một dòng (dòng 89), cổng vẫn **exit 0**.

### Chỗ tôi đã vi phạm nam châm

Dòng 16/89/616 **tôi tự `sed` sửa** ở một vòng trước, không phải cổng ghi. `README.md` /
`README.vi.md` là **file nam châm** — *"chỉ cổng ghi sau khi đo lại"*. Tôi đã đi đường tắt.
HUB nhắc đúng. **Vòng này trở đi tôi không sửa tay README.**

## 3. Đề nghị (thuộc HUB — cổng là nam châm)

1. **Nâng `--check` thành kiểm mâu thuẫn**, không chỉ kiểm hiện diện. Cụ thể: dòng 89 có
   `versionCode N` phải khớp `+N` của `pubspec.yaml`; đọc **cả dòng**, không chỉ tìm chuỗi con.
2. **Cho `readme_stats_fix` xử lý sạch mẫu không khớp**: hiện `--ci` trả 1 nhưng **vẫn commit
   phần đã sửa** ⇒ cây ở trạng thái **nửa vời** — đây chính là cách dòng 16/616 sống sót.
3. **Bổ sung mục cho dòng 16 và dòng 89** vào `THAY_SO_EN` / `THAY_SO_VI`.
4. Thêm **test** cho phần *"số/nhãn chưa được cập nhật"* — `test_readme_stats_fix.py` hiện
   không phủ trường hợp **mẫu không khớp**.

**Nguyên tắc rút ra:** một cổng *"kiểm có mặt"* không phải cổng *"kiểm đúng"*. Nó xanh trên cây
**tự mâu thuẫn** — đúng loại lỗi tệ nhất, vì nó làm người ta tin.

---

*Tệp này từng được tham chiếu trong PR body **trước khi nó tồn tại** (HUB bắt ở nghiệm thu
`1c0cd383`). Nay đã có thật trên nhánh.*
