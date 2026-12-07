#!/usr/bin/env python3
"""Sinh SVG 3 phương án thanh chức năng tab Đọc — bản khớp với preview.webp.

Khác bản đầu (đã bị bỏ):
  • alpha hex 8 ký tự (#RRGGBBAA) KHÔNG hoạt động trong SVG → "chip đang bật"
    vẽ ra jade đặc, chữ jade chìm mất. Bản này dùng fill + fill-opacity.
  • nhãn nhóm đặt chồng lên hộp bên dưới.
  • bản đồ nút sai: "Cài đặt" từng bị coi là chứa các toggle hiển thị. Đọc
    lại read_settings_sheet.dart thì nó là font/TTS/ngôn ngữ — không phải.

Mở file này bằng Figma (File → Place image, hoặc kéo thả): mỗi hình chữ nhật,
mỗi dòng chữ thành một layer sửa được.
"""

W, H, GAP = 900, 580, 40

BG, SURF, SURF_HI = "#00040D", "#0B1B2B", "#12283C"
STROKE, TEXT, TEXT_2, TEXT_3 = "#1E354A", "#FFFFFF", "#9AA8B8", "#66788C"
JADE, AMBER, TRACK = "#53D6BD", "#C38D17", "#16283C"

FONT = "Inter,SF Pro Text,-apple-system,system-ui,sans-serif"


def esc(s):
    return (s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"))


def rect(x, y, w, h, r=12, fill=None, stroke=None, sw=1, opacity=None):
    a = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"'
    a += f' fill="{fill}"' if fill else ' fill="none"'
    if opacity is not None:
        a += f' fill-opacity="{opacity}"'
    if stroke:
        a += f' stroke="{stroke}" stroke-width="{sw}"'
    return a + "/>"


def text(x, y, s, size=13, fill=TEXT_2, weight=400, anchor="start", ls=None):
    a = f'<text x="{x}" y="{y}" font-family="{FONT}" font-size="{size}"'
    a += f' font-weight="{weight}" fill="{fill}"'
    if anchor != "start":
        a += f' text-anchor="{anchor}"'
    if ls:
        a += f' letter-spacing="{ls}"'
    return a + f'>{esc(s)}</text>'


def label(x, y, s, size=8.5, fill=TEXT_3):
    return text(x, y, s.upper(), size, fill, 600, ls="0.09em")


def icon(cx, cy, kind, color, size=16):
    s = size / 2
    sw = 1.7
    if kind == "type":
        return (f'<path d="M{cx-s:.1f} {cy-s*0.6:.1f}H{cx+s:.1f}'
                f'M{cx:.1f} {cy-s*0.6:.1f}V{cy+s*0.75:.1f}" stroke="{color}" '
                f'stroke-width="{sw}" stroke-linecap="round" fill="none"/>')
    if kind == "palette":
        o = (f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{s*0.85:.1f}" stroke="{color}" '
             f'stroke-width="{sw}" fill="none"/>')
        for dx, dy in ((-0.28, -0.28), (0.28, -0.28), (0, 0.35)):
            o += (f'<circle cx="{cx+dx*s:.1f}" cy="{cy+dy*s:.1f}" r="1.8" fill="{color}"/>')
        return o
    if kind == "list":
        o = ""
        for i in range(3):
            yy = cy - s*0.55 + i*s*0.55
            o += f'<circle cx="{cx-s*0.55:.1f}" cy="{yy:.1f}" r="1.6" fill="{color}"/>'
            o += (f'<path d="M{cx-s*0.1:.1f} {yy:.1f}H{cx+s:.1f}" stroke="{color}" '
                  f'stroke-width="{sw}" stroke-linecap="round"/>')
        return o
    if kind == "book":
        return (f'<rect x="{cx-s*0.85:.1f}" y="{cy-s*0.7:.1f}" width="{s*1.7:.1f}" '
                f'height="{s*1.45:.1f}" rx="1.5" stroke="{color}" stroke-width="{sw}" fill="none"/>')
    if kind == "grid":
        o = ""
        for dx in (-1, 1):
            for dy in (-1, 1):
                o += rect(cx + dx*s*0.42 - s*0.32, cy + dy*s*0.42 - s*0.32,
                          s*0.64, s*0.64, 1.5, color)
        return o
    if kind == "chevron":
        return (f'<path d="M{cx-s*0.32:.1f} {cy-s*0.45:.1f}L{cx+s*0.18:.1f} {cy:.1f}'
                f'L{cx-s*0.32:.1f} {cy+s*0.45:.1f}" stroke="{color}" stroke-width="{sw}" '
                f'fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
    if kind == "dots":
        o = ""
        for dx in (-1, 0, 1):
            o += f'<circle cx="{cx+dx*s*0.55:.1f}" cy="{cy:.1f}" r="1.7" fill="{color}"/>'
        return o
    return ""


def chip(x, y, w, h, name, on, icon_kind=None):
    """BẬT: nền jade 18% + viền jade + chữ jade. TẮT: nền chìm + chữ xám."""
    o = rect(x, y, w, h, h/2, JADE if on else TRACK,
             JADE if on else STROKE, 1.2, opacity=0.18 if on else None)
    col = JADE if on else TEXT_2
    tx = x + 24 if icon_kind else x + 11
    t = text(tx, y + h/2 + 3.5, name, 10, col, 700)
    if icon_kind:
        return o + icon(x + 13, y + h/2, icon_kind, col, 12) + t
    return o + t


def phone(x, y, w=360, h=402):
    return rect(x, y, w, h, 26, SURF, STROKE)


def panel_head(px, idx, title, sub):
    return "\n".join([
        label(px+26, 30, f"PHƯƠNG ÁN {idx}", 10, JADE),
        text(px+26, 52, title, 19, TEXT, 700),
        text(px+26, 74, sub, 11.5, TEXT_3),
    ])


def notes_block(cx, ny, items):
    o, y = [], ny
    for head_, lines in items:
        o.append(text(cx, y, head_, 12, TEXT, 700))
        for j, ln in enumerate(lines):
            o.append(text(cx, y+17+j*15, ln, 11, TEXT_3))
        y += 17 + len(lines)*15 + 18
    return "\n".join(o), y


def tradeoff(cx, ny, lines, w=452):
    h = 44 + len(lines)*15
    o = [rect(cx, ny, w, h, 12, SURF_HI), label(cx+14, ny+17, "ĐÁNH ĐỔI", 8.5, AMBER)]
    for j, ln in enumerate(lines):
        o.append(text(cx+14, ny+34+j*15, ln, 11, TEXT_2))
    return "\n".join(o), ny + h


def state_legend(cx, ny):
    o = [label(cx, ny, "HAI TRẠNG THÁI, CẠNH NHAU"),
         chip(cx, ny+12, 108, 30, "Đang bật", True, "palette"),
         chip(cx+118, ny+12, 104, 30, "Đang tắt", False, "palette"),
         text(cx, ny+56, "Bật: nền jade 18% + viền jade + chữ jade.", 10, TEXT_3),
         text(cx, ny+70, "Tắt: nền chìm hơn, chữ xám. Khác nhau cả 3 tín hiệu, không chỉ màu.",
              10, TEXT_3)]
    return "\n".join(o)


# ── A ────────────────────────────────────────────────────────────────────
def panel_a(px):
    o = [panel_head(px, "A", "Ba tầng",
                    "Trạng thái · 5 nút hiển thị · phần còn lại gom có nhãn"),
         phone(px+26, 116)]
    for i, wid in enumerate([312, 292, 316, 244, 304, 186]):
        o.append(rect(px+46, 140+i*19, wid, 6, 3, JADE if i == 2 else TRACK))

    # TẦNG 1 — trạng thái
    o += [rect(px+46, 272, 314, 36, 11, SURF_HI),
          icon(px+64, 290, "palette", JADE, 14),
          text(px+76, 281, "Tô màu theo từ loại", 11, TEXT, 700),
          text(px+76, 293, "12 từ đã đánh giá · 3 đang học", 9, TEXT_3),
          icon(px+344, 290, "chevron", TEXT_3, 15)]

    o.append(label(px+46, 326, "CÁCH CHỮ HIỆN RA"))
    o.append(rect(px+46, 334, 314, 66, 14, SURF_HI))
    for i, (k, nm) in enumerate([("palette", "Từ loại"), ("type", "Nhãn"),
                                 ("grid", "Box từ"), ("palette", "IPA"), ("book", "Bố cục")]):
        cx = px + 46 + 31.4 + i*62.8
        o.append(icon(cx, 355, k, TEXT_2, 15))
        o.append(text(cx, 380, nm, 9.5, TEXT_2, 600, "middle"))

    o += [rect(px+46, 412, 314, 46, 14, SURF_HI, "#53D6BD", 1.3),
          icon(px+68, 435, "dots", TEXT_2, 14),
          text(px+82, 424, "Tám nút còn lại", 11, TEXT, 700),
          text(px+82, 438, "Từ vựng · Tách dòng · Đọc lên · Đồng bộ · Cài đặt", 9, TEXT_3),
          icon(px+344, 435, "chevron", TEXT_2, 15)]

    nb, ny = notes_block(px+424, 150, [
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
    o.append(nb)
    tr, y2 = tradeoff(px+424, ny, ["Thêm 1 lần bấm cho 8 nút ít dùng. Đổi lại hàng nút",
                                   "gọn một nửa, và 5 nút hiển thị nằm cạnh nhau."])
    o.append(tr)
    o.append(state_legend(px+424, y2+18))
    return "\n".join(o)


# ── B ────────────────────────────────────────────────────────────────────
def panel_b(px):
    o = [panel_head(px, "B", "Một nút + ngăn kéo",
                    "Chữ là nhân vật chính; mọi nút sau một cửa"),
         phone(px+26, 116)]
    for i, wid in enumerate([312, 292, 316, 244, 304, 282, 312, 236, 146]):
        o.append(rect(px+46, 140+i*23, wid, 6, 3, TRACK))

    o += [rect(px+284, 286, 76, 44, 22, SURF_HI, JADE, 1.5),
          icon(px+306, 308, "palette", JADE, 15),
          text(px+320, 301, "Aa", 13, TEXT, 700)]

    o += [rect(px+32, 344, 348, 146, 18, SURF_HI, STROKE),
          rect(px+186, 352, 40, 4, 2, "#2B4157"),
          label(px+48, 378, "CÁCH CHỮ HIỆN RA")]
    for i, (nm, on) in enumerate([("Từ loại", True), ("Nhãn", False),
                                  ("IPA", False), ("Box từ", False)]):
        o.append(chip(px+48+i*82, 386, 74, 26, nm, on))
    o.append(label(px+48, 428, "CÔNG CỤ & HỆ THỐNG"))
    for i, nm in enumerate(["Từ vựng", "Bố cục", "Cài đặt"]):
        o.append(chip(px+48+i*100, 436, 92, 26, nm, False))

    nb, ny = notes_block(px+424, 150, [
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
    o.append(nb)
    tr, y2 = tradeoff(px+424, ny, ["Mọi thứ phải mở ra mới thấy. Người mới chưa biết app",
                                   "có gì sẽ không tự tìm ra tính năng."])
    o.append(tr)
    o.append(state_legend(px+424, y2+18))
    return "\n".join(o)


# ── C ────────────────────────────────────────────────────────────────────
def panel_c(px):
    o = [panel_head(px, "C", "Thích ứng theo việc",
                    "Thanh đổi theo ngữ cảnh: đang đọc / vừa chạm một từ"),
         phone(px+26, 116),
         label(px+46, 140, "KHI ĐANG ĐỌC")]
    for i in range(2):
        o.append(rect(px+46, 150+i*18, [312, 284][i], 6, 3, TRACK))

    o.append(rect(px+46, 198, 314, 58, 14, SURF_HI))
    for i, (k, nm, on) in enumerate([("palette", "Từ loại", True),
                                     ("type", "Aa", False), ("list", "Từ vựng", False)]):
        cx = px + 46 + 314/6 + i*314/3
        if on:
            o.append(rect(cx-26, 204, 52, 24, 12, JADE, JADE, 1.1, opacity=0.18))
        o.append(icon(cx, 216, k, JADE if on else TEXT_2, 15))
        o.append(text(cx, 240, nm, 9.5, TEXT if on else TEXT_2, 600, "middle"))

    o.append(label(px+46, 284, "KHI VỪA CHẠM MỘT TỪ", 8.5, JADE))
    for i in range(2):
        o.append(rect(px+46, 294+i*18, [312, 296][i], 6, 3, TRACK))
    o += [rect(px+184, 292, 62, 13, 4, JADE, None, 1, opacity=0.2),
          text(px+215, 295, "hiểu", 8, JADE, 700, "middle")]

    o.append(rect(px+46, 342, 314, 58, 14, SURF_HI, "#53D6BD", 1.2))
    for i, (k, nm, on) in enumerate([("list", "Nghĩa", True), ("book", "Lưu", False),
                                     ("palette", "Độ khó", False), ("type", "Đọc lên", False)]):
        cx = px + 46 + 314/8 + i*314/4
        if on:
            o.append(rect(cx-24, 348, 48, 24, 12, JADE, JADE, 1.1, opacity=0.18))
        o.append(icon(cx, 360, k, JADE if on else TEXT_2, 14))
        o.append(text(cx, 382, nm, 9, TEXT if on else TEXT_2, 600, "middle"))

    o.append(text(px+46, 422, "Thanh đổi theo việc đang làm — không phải menu cố định.",
                  10, TEXT_3))

    nb, ny = notes_block(px+424, 150, [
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
    o.append(nb)
    tr, y2 = tradeoff(px+424, ny, ["Mạnh nhất về ngữ cảnh, nhưng thay đổi hành vi nhiều",
                                   "nhất. Người quen vị trí cũ sẽ mất chỗ dựa."])
    o.append(tr)
    o.append(state_legend(px+424, y2+18))
    return "\n".join(o)


def main():
    total = W*3 + GAP*2
    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{total}" height="{H}" '
        f'viewBox="0 0 {total} {H}">',
        rect(0, 0, total, H, 0, "#050A12"),
    ]
    for i, fn in enumerate([panel_a, panel_b, panel_c]):
        px = i * (W + GAP)
        parts.append(f'<g id="phuong-an-{"ABC"[i]}">')
        parts.append(rect(px, 0, W, H, 18, BG, STROKE))
        parts.append(fn(px))
        parts.append('</g>')
    parts.append('</svg>')
    svg = "\n".join(parts)
    open("design/read_toolbar/read_toolbar_options.svg", "w", encoding="utf-8").write(svg)
    print("Wrote SVG", len(svg), "bytes")


if __name__ == "__main__":
    main()
