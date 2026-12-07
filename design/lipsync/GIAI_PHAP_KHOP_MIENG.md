# Làm khuôn miệng mẫu và chuyển động nhép miệng hoà vào nhau

Mọi con số dưới đây **đo bằng cách chạy lại đúng công thức trong
`sara_portrait_mesh.dart`**, không ước lượng. Bộ mô phỏng ở `warp_sim.py` đã được
kiểm chứng: dựng tư thế nghỉ ra ảnh lệch **0/255** so với ảnh gốc.

## Trước hết: chỗ nào ĐANG TỐT (đừng sửa)

Tầng thời gian đã làm rất kỹ — `coarticulateTimelineRig` có đồng cấu âm
smoothstep C¹, vùng nhân ổn định `[0.34..0.66]`, vòm âm tiết cho nguyên âm ngân
dài, điều biến theo năng lượng âm thật từ PCM. **Cảm giác "không uyển chuyển"
không đến từ nhịp.** Nó đến từ hình dạng.

## Đo được gì

### 1. Khóe miệng gần như đứng yên

Sara, `jawOpen = 1.0` (âm "AA"):

| | dịch chuyển |
|---|---|
| Giữa miệng hé ra | **41,42 px** |
| Khóe miệng trôi xuống | **3,24 px** |
| Tỉ lệ | **7,8 %** |

Miệng người thật khi há to, hai khóe trôi xuống đáng kể cùng xương hàm. Ở đây
chúng gần như bị ghim. Mắt người đọc ngay ra: *"một cái lỗ phồng lên giữa hai
cái đinh ghim"*.

Nguyên nhân trong mã: `inMouth = c > kMouthLeftCol && c < kMouthRightCol` —
**loại trừ chính hai cột khóe**. Nên tại đó `envUpper = envLower = 0`, và
`dyUpperSeam = dyLowerSeam = 0`. Khóe chỉ nhúc nhích nhờ `cornerRelaxNorm`.

### 2. Khóe tạo góc nhọn

Độ hé nhảy từ **0 px → 13,56 px** chỉ trong **9,6 px** ngang (cột 5 → cột 6).
Độ dốc 1,41 — một chữ V sắc. Môi thật thon dần dài hơn nhiều.

Hai lý do cộng lại:
- Số mũ bao hình `(1-t²)^1.25` và `^1.08` tắt quá nhanh ở hai đầu.
- 10 cột chia **đều nhau** trong lòng miệng ⇒ chỗ cong gắt nhất lại ít điểm nhất.

### 3. Đường bao khoang miệng là đường gấp khúc

`aperturePath` chỉ dùng `lineTo` qua 11 điểm. Mép khoang miệng bị gãy khúc thấy
rõ khi phóng to.

### 4. Gốc rễ: ảnh mẫu vẽ sẵn một nụ cười KHÉP

Đây mới là nguyên nhân sâu nhất của chữ "không hoà quyện". Lưới chỉ **kéo giãn**
texture; nét môi cười đã vẽ sẵn luôn còn đó và bị kéo theo. Mọi âm vị đều phải
"đánh nhau" với một nụ cười cố định.

Quy ước trong Live2D / rig nhân vật: **ảnh gốc phải có miệng TRUNG TÍNH, hơi hé,
thả lỏng** — rồi rig biến dạng từ đó. Ảnh gốc cười khép là nền tệ nhất cho nhép
miệng.

## Giải pháp, xếp theo hiệu quả trên chi phí

### A. Cho khóe miệng DỊCH CHUYỂN (không phải hé ra) — rẻ nhất, hiệu quả nhất

Khóe vẫn khép kín (đúng giải phẫu: hai môi gặp nhau ở khóe) nhưng **cả hai mép
rãnh cùng trôi**, nên khóe di chuyển mà không hở.

```
cornerW  = tSq^1.6                       // ≈0 ở giữa, =1 tại khóe
dyCorner = apertureNorm * 0.30 * eff * cornerW * lớp
dxCorner = -sign(t) * mWidth * (0.085*lipRound - 0.055*lipSpread
                                + 0.030*eff) * cornerW * lớp
// lớp: hàng 8 = 0.55 · rãnh trên = 1.0 · rãnh dưới = 1.0 · hàng 11 = 0.70
```

Áp cho cả `_kUpperSeamRowIdx` và `_kLowerSeamRowIdx` **bằng nhau** ⇒ khe tại khóe
vẫn = 0. Khóe trôi từ 3,24 px lên **15,95 px** (38 % độ hé giữa) — đúng tầm sinh học.

Chi phí: ~15 dòng, một tệp, **không đổi asset, không đổi mốc khuôn mặt**.

### B. Thon mềm hai khóe

- Hạ số mũ: `1.25 → 0.95` (môi trên), `1.08 → 0.82` (môi dưới).
- Chia cột theo cosin thay vì đều:
  `frac' = 0.5 - 0.5*cos(π*frac)` ⇒ cột dồn về hai khóe, đúng chỗ cong gắt.

Chi phí: 3 dòng. `kMouthCenterCol = 10` vẫn là tâm nên không ảnh hưởng chỗ khác.

### C. Bo cong đường bao khoang miệng

Thay chuỗi `lineTo` bằng `quadraticBezierTo` qua trung điểm (Catmull-Rom rời rạc).
Hết gãy khúc. Chi phí: ~8 dòng.

### D. Giữ bề dày môi trên khi há

Hiện hàng 7 và 8 nhấc theo 25 % / 65 % của rãnh trên. Tăng chênh lệch giữa hai
hàng này để dải môi đỏ không bị nuốt mất khi há to.

### E. Ảnh gốc miệng trung tính — cho nhân vật MỚI

Bạn nam vừa làm cũng đang cười khép. **Vẽ lại với miệng thả lỏng, hơi hé** thì
mọi âm vị chỉ còn là một sai lệch nhỏ quanh trạng thái nghỉ, thay vì phải phá một
nụ cười. Đây là thay đổi có đòn bẩy lớn nhất về chất lượng — và với nhân vật mới
thì **miễn phí**, vì chưa căn mốc gì cả.

Với 5 nhân vật cũ: **để nguyên**. Vẽ lại là phải căn lại toàn bộ mốc (xem ghi chú
về toạ độ chuẩn hoá theo khung ảnh).

### F. Hai texture chồng mờ — chất lượng cao nhất, tốn nhất

Mỗi diện mạo thêm một ảnh "miệng hé thả lỏng", chồng mờ theo `jawOpen` phía dưới
lưới. Đây là cách Live2D làm. Tốn ~25 KB mỗi nhân vật và một ít mã trộn, nhưng
không cần đổi mốc nếu khung hình giữ y hệt.

## Thứ tự nên làm

1. **A + B + C** — một lần sửa, một tệp, không đụng asset. Thấy khác ngay.
2. **E** cho bạn nam mới (và mọi nhân vật sau này).
3. **D** tinh chỉnh sau khi nhìn A–C trên máy thật.
4. **F** chỉ khi vẫn muốn đẹp hơn nữa.

## Tôi KHÔNG kiểm được gì

- Sandbox không có Flutter ⇒ đây là mô phỏng Python, không phải ảnh từ máy thật.
- Bản mô phỏng **chưa vẽ răng và lưỡi**, trong khi painter thật có vẽ. Nên khoang
  miệng trong ảnh của tôi trông tối và trống hơn thực tế.
- Các hệ số (0.30, 0.085, 0.055...) là điểm khởi đầu hợp lý, **phải chỉnh bằng mắt
  trên thiết bị thật**.

## Tệp

| Tệp | Nội dung |
|---|---|
| `warp_sim.py` | Port trung thực mã Dart + bộ rasterise lưới; nghỉ = lệch 0/255 |
| `sim_mouth.py` | Đo số khe miệng theo cột |
| `render_thuc_te.webp` | 4 âm × (hiện tại / đề xuất) trên mặt Sara thật |
| `so_sanh_khe_mieng.webp` | Đường rãnh chồng lên ảnh — *xem cảnh báo bên dưới* |

> `so_sanh_khe_mieng.webp` vẽ đường lưới đã biến dạng chồng lên ảnh **chưa** biến
> dạng, nên gây hiểu nhầm là nét môi vẽ sẵn đứng yên. Thực tế texture bị kéo theo
> lưới. Giữ lại để đối chiếu, nhưng hãy tin `render_thuc_te.webp`.
