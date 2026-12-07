#!/usr/bin/env python3
"""Render 3 phương án thanh chức năng tab Đọc — bản đã sửa lỗi.

LỖI ĐÃ SỬA SO VỚI BẢN ĐẦU (tự soát bằng mắt trên preview.webp):
  1. Trạng thái "đang chọn" vẽ icon jade TRÊN nền pill jade → icon biến mất.
     Đây đúng là lỗi người dùng vừa phàn nàn ở công tắc YouTube (1,27×
     tương phản). Sửa: nền jade 20% + viền jade + chữ/icon jade. Không bao
     giờ đặc-trên-đặc cùng màu.
  2. Nhãn nhóm "THAY ĐỔI CÁCH ĐỌC" đè lên hộp bên dưới (đặt y sai).
  3. Panel C: pill "hiểu" jade đặc + chữ jade → vô hình.
  4. Panel B: pill "Từ loại" chữ jade trên nền jade → vô hình.

BẢN ĐỒ 12 NÚT THẬT (đọc từ read_top_bar.dart, không phỏng đoán):
  Cách chữ hiện ra (5): chế độ tô màu · thông tin màu · box từng từ ·
                        màu IPA · bố cục đọc
  Việc với văn bản (2): tách dòng tự động · tạo bản đọc
  Từ vựng (1)         : từ vựng (thống kê + đánh giá hàng loạt)
  Hệ thống/trợ giúp (3): đồng bộ tự động · hướng dẫn đọc · cài đặt
  Tư thế đọc (1)      : chế độ Focus

5/12 nút cùng trả lời MỘT câu hỏi ("chữ trông thế nào"). Đó là trục chính,
nên gom chúng lại là thay đổi có cơ sở, không phải sở thích.
"""

from PIL import Image, ImageDraw, ImageFont

W, H, GAP = 900, 580, 40
S = 2

BG, SURF, SURF_HI = "#00040D", "#0B1B2B", "#12283C"
STROKE, TEXT, TEXT_2, TEXT_3 = "#1E354A", "#FFFFFF", "#9AA8B8", "#66788C"
JADE, AMBER, DARK = "#53D6BD", "#C38D17", "#00040D"


def font(size, bold=False):
    p = ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold
         else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf")
    try:
        return ImageFont.truetype(p, int(size * S))
    except Exception:
        return ImageFont.load_default()


def hexc(h, a=255):
    """Hex → RGBA. Hỗ trợ CẢ 8 ký tự (#RRGGBBAA).

    Lỗi cũ: chỉ đọc 6 ký tự nên "#53D6BD2E" (jade 18%) vẽ ra jade ĐẶC —
    biến chip "đang bật" thành một viên jade không đọc được chữ. Đúng loại
    lỗi vừa sửa ở công tắc YouTube: một giá trị trông đúng nhưng bị bỏ qua.
    """
    h = h.lstrip("#")
    if len(h) == 8:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def rr(d, x, y, w, h, r, fill=None, stroke=None, sw=1):
    d.rounded_rectangle([x*S, y*S, (x+w)*S, (y+h)*S], radius=int(r*S),
                        fill=hexc(fill) if fill else None,
                        outline=hexc(stroke) if stroke else None,
                        width=int(sw*S))


def txt(d, x, y, s, size=13, fill=TEXT_2, bold=False, anchor="l"):
    f = font(size, bold)
    if anchor == "m":
        x -= d.textlength(s, font=f) / (2*S)
    elif anchor == "r":
        x -= d.textlength(s, font=f) / S
    d.text((x*S, y*S), s, font=f, fill=hexc(fill))


def icon(d, cx, cy, kind, color, size=16):
    s = size / 2
    c = hexc(color)
    lw = max(1, int(1.7*S))
    if kind == "type":
        d.line([((cx-s)*S, (cy-s*0.6)*S), ((cx+s)*S, (cy-s*0.6)*S)], fill=c, width=lw)
        d.line([(cx*S, (cy-s*0.6)*S), (cx*S, (cy+s*0.75)*S)], fill=c, width=lw)
    elif kind == "palette":
        d.ellipse([((cx-s*0.85)*S), ((cy-s*0.85)*S), ((cx+s*0.85)*S), ((cy+s*0.85)*S)],
                  outline=c, width=lw)
        for dx, dy in ((-0.28, -0.28), (0.28, -0.28), (0, 0.35)):
            d.ellipse([((cx+dx*s-1.8)*S), ((cy+dy*s-1.8)*S),
                       ((cx+dx*s+1.8)*S), ((cy+dy*s+1.8)*S)], fill=c)
    elif kind == "list":
        for i in range(3):
            yy = cy - s*0.55 + i*s*0.55
            d.ellipse([((cx-s*0.55-1.6)*S), ((yy-1.6)*S),
                       ((cx-s*0.55+1.6)*S), ((yy+1.6)*S)], fill=c)
            d.line([((cx-s*0.1)*S, yy*S), ((cx+s)*S, yy*S)], fill=c, width=lw)
    elif kind == "book":
        d.rounded_rectangle([((cx-s*0.85)*S), ((cy-s*0.7)*S),
                             ((cx+s*0.75)*S), ((cy+s*0.75)*S)],
                            radius=1.5*S, outline=c, width=lw)
        d.line([((cx+s*0.75)*S, (cy-s*0.7)*S), ((cx+s*0.75)*S, (cy+s*0.75)*S)],
               fill=c, width=lw)
    elif kind == "grid":
        for dx in (-1, 1):
            for dy in (-1, 1):
                rr(d, cx + dx*s*0.42 - s*0.32, cy + dy*s*0.42 - s*0.32,
                   s*0.64, s*0.64, 1.5, color)
    elif kind == "chevron":
        d.line([((cx-s*0.32)*S, (cy-s*0.45)*S), ((cx+s*0.18)*S, cy*S),
                ((cx-s*0.32)*S, (cy+s*0.45)*S)], fill=c, width=lw, joint="curve")
    elif kind == "dots":
        for dx in (-1, 0, 1):
            d.ellipse([((cx+dx*s*0.55-1.7)*S), ((cy-1.7)*S),
                       ((cx+dx*s*0.55+1.7)*S), ((cy+1.7)*S)], fill=c)


def chip(d, x, y, w, h, label, on, icon_kind=None):
    """Chip trạng thái. BẬT = nền jade 20% + viền jade + chữ jade (không đặc)."""
    rr(d, x, y, w, h, h/2,
       fill="#53D6BD2E" if on else "#16283C",
       stroke=JADE if on else STROKE, sw=1.2)
    col = JADE if on else TEXT_2
    tx = x + 11
    if icon_kind:
        icon(d, x + 13, y + h/2, icon_kind, col, 12)
        tx = x + 24
    txt(d, tx, y + h/2 - 6, label, 10, col, True)


def phone(d, x, y, w=360, h=402):
    rr(d, x, y, w, h, 26, SURF, STROKE)


def head(d, px, idx, title, sub):
    txt(d, px+26, 30, f"PHƯƠNG ÁN {idx}", 10, JADE, True)
    txt(d, px+26, 52, title, 19, TEXT, True)
    txt(d, px+26, 74, sub, 11.5, TEXT_3)


def notes(d, cx, ny, items):
    for h_, lines in items:
        txt(d, cx, ny, h_, 12, TEXT, True)
        for j, ln in enumerate(lines):
            txt(d, cx, ny+17+j*15, ln, 11, TEXT_3)
        ny += 17 + len(lines)*15 + 18
    return ny


def tradeoff(d, cx, ny, lines, w=452):
    h = 44 + len(lines)*15
    rr(d, cx, ny, w, h, 12, SURF_HI)
    txt(d, cx+14, ny+17, "ĐÁNH ĐỔI", 8.5, AMBER, True)
    for j, ln in enumerate(lines):
        txt(d, cx+14, ny+34+j*15, ln, 11, TEXT_2)
    return ny + h


def state_legend(d, cx, ny):
    """Hai trạng thái cạnh nhau để thấy rõ khác biệt — không phải đoán."""
    txt(d, cx, ny, "HAI TRẠNG THÁI, CẠNH NHAU", 8.5, TEXT_3, True)
    chip(d, cx, ny+12, 108, 30, "Đang bật", True, "palette")
    chip(d, cx+118, ny+12, 104, 30, "Đang tắt", False, "palette")
    txt(d, cx, ny+56, "Bật: nền jade 20% + viền jade + chữ jade.", 10, TEXT_3)
    txt(d, cx, ny+70, "Tắt: nền chìm hơn, chữ xám. Khác nhau cả 3 tín hiệu, không chỉ màu.", 10, TEXT_3)


# ── A ────────────────────────────────────────────────────────────────────
def draw_a(d, px):
    head(d, px, "A", "Ba tầng", "Trạng thái · 5 nút hiển thị · phần còn lại gom có nhãn")
    phone(d, px+26, 116)
    for i, wid in enumerate([312, 292, 316, 244, 304, 186]):
        rr(d, px+46, 140+i*19, wid, 6, 3, JADE if i == 2 else "#16283C")

    # TẦNG 1 — trạng thái (đọc được, không phải nút)
    rr(d, px+46, 272, 314, 36, 11, SURF_HI)
    icon(d, px+64, 290, "palette", JADE, 14)
    txt(d, px+76, 281, "Tô màu theo từ loại", 11, TEXT, True)
    txt(d, px+76, 293, "12 từ đã đánh giá · 3 đang học", 9, TEXT_3)
    icon(d, px+344, 290, "chevron", TEXT_3, 15)

    # nhãn nhóm — đặt ĐÚNG phía trên hộp, không đè
    txt(d, px+46, 326, "CÁCH CHỮ HIỆN RA", 8.5, TEXT_3, True)
    rr(d, px+46, 334, 314, 66, 14, SURF_HI)
    labels = [("palette", "Từ loại"), ("type", "Nhãn"), ("grid", "Box từ"),
              ("palette", "IPA"), ("book", "Bố cục")]
    for i, (k, nm) in enumerate(labels):
        cx = px + 46 + 31.4 + i*62.8
        icon(d, cx, 355, k, TEXT_2, 15)
        txt(d, cx, 380, nm, 9.5, TEXT_2, True, "m")

    # TẦNG 3 — cửa gom phần còn lại, NÓI NỘI DUNG ngay trên mặt
    rr(d, px+46, 412, 314, 46, 14, SURF_HI, "#53D6BD66", 1.3)
    icon(d, px+68, 435, "dots", TEXT_2, 14)
    txt(d, px+82, 424, "Tám nút còn lại", 11, TEXT, True)
    txt(d, px+82, 438, "Từ vựng · Tách dòng · Đọc lên · Đồng bộ · Cài đặt", 9, TEXT_3)
    icon(d, px+344, 435, "chevron", TEXT_2, 15)

    ny = notes(d, px+424, 150, [
        ("Năm nút trả lời CÙNG một câu hỏi", [
            "Trong 12 nút, 5 nút đều nói về \"chữ trông thế nào\": tô màu,",
            "nhãn, box, IPA, bố cục. Chúng nên nằm cạnh nhau — hiện nay",
            "bị xen với \"Đồng bộ\" và \"Hướng dẫn\"."]),
        ("Tầng 1 là CHỮ, không phải nút", [
            "Muốn biết đang đọc ở chế độ nào, hiện nay phải suy từ màu",
            "icon. Một dòng chữ nói thẳng, và trả lời được câu \"tôi đã",
            "đánh giá bao nhiêu từ\" mà không phải mở gì."]),
        ("Phần còn lại: cửa tự giải thích", [
            "Không giấu sau icon \"⋯\" trống nghĩa. Ngay trên mặt nút có",
            "liệt kê nội dung bên trong — người mới biết có gì mà không",
            "phải mở thử."]),
    ])
    y2 = tradeoff(d, px+424, ny, ["Thêm 1 lần bấm cho 8 nút ít dùng. Đổi lại hàng nút",
                                  "gọn một nửa, và 5 nút hiển thị nằm cạnh nhau."])
    state_legend(d, px+424, y2+18)


# ── B ────────────────────────────────────────────────────────────────────
def draw_b(d, px):
    head(d, px, "B", "Một nút + ngăn kéo", "Chữ là nhân vật chính; mọi nút sau một cửa")
    phone(d, px+26, 116)
    for i, wid in enumerate([312, 292, 316, 244, 304, 282, 312, 236, 146]):
        rr(d, px+46, 140+i*23, wid, 6, 3, "#16283C")

    # nút nổi duy nhất
    rr(d, px+284, 286, 76, 44, 22, SURF_HI, JADE, 1.5)
    icon(d, px+306, 308, "palette", JADE, 15)
    txt(d, px+320, 301, "Aa", 13, TEXT, True)

    # ngăn kéo
    rr(d, px+32, 344, 348, 146, 18, SURF_HI, STROKE)
    rr(d, px+186, 352, 40, 4, 2, "#2B4157")
    txt(d, px+48, 378, "CÁCH CHỮ HIỆN RA", 8.5, TEXT_3, True)
    for i, (nm, on) in enumerate([("Từ loại", True), ("Nhãn", False),
                                  ("IPA", False), ("Box từ", False)]):
        chip(d, px+48+i*82, 386, 74, 26, nm, on)
    txt(d, px+48, 428, "CÔNG CỤ & HỆ THỐNG", 8.5, TEXT_3, True)
    for i, nm in enumerate(["Từ vựng", "Bố cục", "Cài đặt"]):
        chip(d, px+48+i*100, 436, 92, 26, nm, False)

    ny = notes(d, px+424, 150, [
        ("Văn bản là nhân vật chính", [
            "Không còn hàng nút chiếm chỗ. Người đọc sâu vào chương",
            "sách thấy gần như chỉ có chữ."]),
        ("Một nút, luôn ở một chỗ", [
            "Nút \"Aa\" ở góc phải dưới — nơi ngón cái với tới trên điện",
            "thoại. Nó mở ra mọi thứ về cách hiển thị."]),
        ("Nhóm theo Ý ĐỊNH, không theo thứ tự cài đặt", [
            "\"Chữ trông thế nào\" tách khỏi \"làm được gì\". Hai câu hỏi",
            "khác nhau, nên hai nhóm khác nhau."]),
    ])
    y2 = tradeoff(d, px+424, ny, ["Mọi thứ phải mở ra mới thấy. Người mới chưa biết app",
                                  "có gì sẽ không tự tìm ra tính năng."])
    state_legend(d, px+424, y2+18)


# ── C ────────────────────────────────────────────────────────────────────
def draw_c(d, px):
    head(d, px, "C", "Thích ứng theo việc", "Thanh đổi theo ngữ cảnh: đang đọc / vừa chạm một từ")
    phone(d, px+26, 116)

    txt(d, px+46, 140, "KHI ĐANG ĐỌC", 8.5, TEXT_3, True)
    for i in range(2):
        rr(d, px+46, 150+i*18, [312, 284][i], 6, 3, "#16283C")

    rr(d, px+46, 198, 314, 58, 14, SURF_HI)
    for i, (k, nm, on) in enumerate([("palette", "Từ loại", True),
                                     ("type", "Aa", False), ("list", "Từ vựng", False)]):
        cx = px + 46 + 314/6 + i*314/3
        if on:
            rr(d, cx-26, 204, 52, 24, 12, "#53D6BD2E", JADE, 1.1)
        icon(d, cx, 216, k, JADE if on else TEXT_2, 15)
        txt(d, cx, 240, nm, 9.5, TEXT if on else TEXT_2, True, "m")

    txt(d, px+46, 284, "KHI VỪA CHẠM MỘT TỪ", 8.5, JADE, True)
    for i in range(2):
        rr(d, px+46, 294+i*18, [312, 296][i], 6, 3, "#16283C")
    # từ được chạm: nền jade 20% + chữ jade (KHÔNG đặc-trên-đặc)
    rr(d, px+184, 292, 62, 13, 4, "#53D6BD33")
    txt(d, px+215, 295, "hiểu", 8, JADE, True, "m")

    rr(d, px+46, 342, 314, 58, 14, SURF_HI, "#53D6BD66", 1.2)
    for i, (k, nm, on) in enumerate([("list", "Nghĩa", True), ("book", "Lưu", False),
                                     ("palette", "Độ khó", False), ("type", "Đọc lên", False)]):
        cx = px + 46 + 314/8 + i*314/4
        if on:
            rr(d, cx-24, 348, 48, 24, 12, "#53D6BD2E", JADE, 1.1)
        icon(d, cx, 360, k, JADE if on else TEXT_2, 14)
        txt(d, cx, 382, nm, 9, TEXT if on else TEXT_2, True, "m")

    txt(d, px+46, 422, "Thanh đổi theo việc đang làm — không phải menu cố định.", 10, TEXT_3)

    ny = notes(d, px+424, 150, [
        ("Không bao giờ thấy nút không dùng được", [
            "Đang đọc thì đâu cần \"Lưu từ\". Chạm một từ rồi, thanh đổi",
            "ngay sang những việc làm được với TỪ ĐÓ."]),
        ("Số nút luôn ≤ 4 dù tính năng có 12", [
            "Thêm tính năng không làm thanh dài ra — nó chỉ xuất hiện",
            "ở đúng ngữ cảnh dùng."]),
        ("Rủi ro: người dùng phải HỌC lại", [
            "\"Lúc nãy có nút đó, giờ đâu rồi?\" — nút không mất, chỉ đổi",
            "theo ngữ cảnh, nhưng phải học mới biết."]),
    ])
    y2 = tradeoff(d, px+424, ny, ["Mạnh nhất về ngữ cảnh, nhưng thay đổi hành vi nhiều",
                                  "nhất. Người quen vị trí cũ sẽ mất chỗ dựa."])
    state_legend(d, px+424, y2+18)


def main():
    total_w = W*3 + GAP*2
    img = Image.new("RGB", (total_w*S, H*S), hexc("#050A12")[:3])
    d = ImageDraw.Draw(img, "RGBA")
    for i, fn in enumerate([draw_a, draw_b, draw_c]):
        px = i * (W + GAP)
        rr(d, px, 0, W, H, 18, BG, STROKE)
        fn(d, px)
    img = img.resize((total_w, H), Image.LANCZOS)
    img.save("design/read_toolbar/preview.webp", "WEBP", quality=92, method=6)
    for i, nm in enumerate(["A", "B", "C"]):
        px = i*(W+GAP)
        img.crop((px, 0, px+W, H)).resize((1350, int(H*1.5)), Image.LANCZOS)\
           .save(f"design/read_toolbar/panel_{nm}.webp", "WEBP", quality=92, method=6)
    print("ok", img.size)


if __name__ == "__main__":
    main()
