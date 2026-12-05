#!/usr/bin/env python3
"""Design lint — chặn tái phát "màu/font có vấn đề" (DESIGN-TOKENS-001).

Vì sao cần: đã đo được 333 chỗ `Colors.grey[600..900]` nằm trên nền
`#06121E`. Trong đó `grey[800]` chỉ đạt 1.88:1 và `grey[900]` 1.17:1 —
dưới ngưỡng đọc được (WCAG AA cần 4.5:1 cho chữ, 3:1 cho icon). Không có
gì bắt lỗi này vì nó vẫn là Dart hợp lệ.

Script này là cổng CI: sai màu ⇒ đỏ, chứ không phải "trông hơi tối".

Dùng:
    python3 tool/design_lint.py            # chế độ CI (exit 1 nếu có lỗi)
    python3 tool/design_lint.py --report   # chỉ in báo cáo
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# ── Bảng màu thật của app (đồng bộ với lib/core/theme/app_colors.dart) ──────
BG_BASE = "#06121E"
SURFACE_ELEVATED = "#0B1B2B"
SURFACE_MODAL = "#12283C"

#: Ngưỡng WCAG. Chữ cần 4.5; icon/viền cần 3.0.
TEXT_MIN = 4.5
GRAPHIC_MIN = 3.0

#: Màu Material không thuộc bảng màu app — cấm dùng trực tiếp.
#: Mỗi mục kèm lý do để thông báo lỗi tự giải thích được.
FORBIDDEN = [
    (re.compile(r"Colors\.grey\[\s*[6-9]00\s*\]"),
     "Colors.grey[600-900] tối trên nền tối — dùng AppColors.textMuted"),
    (re.compile(r"Colors\.grey\.shade[6-9]00"),
     "Colors.grey.shade600-900 — dùng AppColors.textMuted"),
    (re.compile(r"Colors\.black(?!\d)(?!54)"),
     "Colors.black trần — dùng AppColors.bgBase / glassDeep"),
    (re.compile(r"Colors\.red\b"),
     "Colors.red trần — dùng AppColors.danger"),
    (re.compile(r"Colors\.green\b"),
     "Colors.green trần — dùng AppColors.success"),
    (re.compile(r"Colors\.blue\b"),
     "Colors.blue trần — dùng AppColors.accentRead"),
    (re.compile(r"Colors\.amber\b"),
     "Colors.amber trần — dùng AppColors.gold / warning"),
]

#: File được miễn: chính bảng màu, và các file đang trong lộ trình dọn.
ALLOW = {
    "lib/core/theme/app_colors.dart",
    "lib/core/theme/design_tokens.dart",
    "lib/core/theme/tab_palette.dart",
}

#: ── Màu "gào thét" (GLASS-TAB-001) ────────────────────────────────────────
#: Chủ dự án nghe ra trước khi đo: tab đã dịu xuống chroma 0.135, nhưng nút
#: «Tạo tự động» và FAB micro vẫn là `#6C63FF` — hue chỉ cách tab Nghe 20°
#: nhưng CHROMA 0.224, tức bão hoà gần gấp đôi. Đứng cạnh nhau thì nó hét,
#: và vì nó nằm trên bề mặt của tab Nghe nên mắt đọc nó là "màu của tab này"
#: trong khi nó không thuộc bảng tab nào.
#:
#: Ngưỡng 0.16 = bảng tab 0.135 + 0.025 sai số. Mọi màu vượt ngưỡng đều nói
#: "bấm tôi" to hơn màu tab — đó là định nghĩa của "trỗi".
SCREAM_CHROMA = 0.16


def _oklch_chroma(hex_color: str) -> float:
    """Chroma OKLCH — đo độ bão hoà theo cách mắt người cảm nhận.

    Không dùng HSV `saturation`: nó phóng đại các màu tối (một xanh navy
    đậm có S=1.0 nhưng gần như không gào). OKLCH chroma mới khớp cảm giác.
    """
    h = hex_color.lstrip("#")
    if len(h) == 8:
        h = h[2:]
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

    def lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = lin(r), lin(g), lin(b)
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b

    def cbrt(x: float) -> float:
        return -(-x) ** (1 / 3) if x < 0 else x ** (1 / 3)

    l, m, s = cbrt(l), cbrt(m), cbrt(s)
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return (a * a + bb * bb) ** 0.5


#: Màu đã được CHỦ DỰ ÁN duyệt và được phép vượt ngưỡng chroma, kèm lý do.
#: Rỗng nghĩa là: chưa ai được phép gào.
SCREAM_ALLOW: dict[str, str] = {}


def check_screaming() -> list[str]:
    """Tìm mã màu literal bão hoà hơn bảng tab (màu "gào thét").

    Chỉ xét mã hex viết trực tiếp trong lib/ — token đã đặt tên thì đã qua
    một lần suy nghĩ, và bảng tab đã được đo riêng.
    """
    problems: list[str] = []
    seen: set[str] = set()
    for f in sorted((ROOT / "lib").rglob("*.dart")):
        rel = f.relative_to(ROOT).as_posix()
        if rel in ALLOW:
            continue
        for i, line in enumerate(f.read_text(errors="ignore").splitlines(), 1):
            if line.lstrip().startswith("//") or "design-lint:ignore" in line:
                continue
            for m in re.finditer(r"Color\(0x[Ff][Ff]([0-9A-Fa-f]{6})\)", line):
                hexv = "#" + m.group(1).upper()
                if hexv in SCREAM_ALLOW:
                    continue
                c = _oklch_chroma(hexv)
                if c > SCREAM_CHROMA:
                    problems.append(
                        f"{rel}:{i}: {hexv} chroma {c:.3f} > {SCREAM_CHROMA} "
                        f"— gào to hơn màu tab (0.135); dùng TabPalette hoặc "
                        f"hạ bão hoà")
                    seen.add(hexv)
    return problems

#: ── Baseline (ratchet) ───────────────────────────────────────────────────
#: DESIGN-TOKENS-001 đã sửa 108 chỗ grey tối ở 45 file. 239 + 73 chỗ còn lại
#: nằm trong ~150 màn chưa rà — không thể sửa mù trong một PR mà không có
#: thiết bị để nhìn. Baseline chặn SỐ LƯỢNG TĂNG LÊN: mỗi chỗ mới thêm là
#: đỏ, còn dọn được chỗ cũ thì con số này chỉ được phép giảm.
BASELINE_FILE = ROOT / "tool" / "design_lint_baseline.json"


def _luminance(hex_color: str) -> float:
    h = hex_color.lstrip("#")
    if len(h) == 8:
        h = h[2:]
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

    def ch(c: float) -> float:
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def contrast(a: str, b: str) -> float:
    la, lb = _luminance(a), _luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


#: Cặp (màu chữ, nền) BẮT BUỘC đạt ngưỡng — kiểm bằng số, không bằng mắt.
PALETTE = {
    "textPrimary": "#F8F4EA",
    "textSecondary": "#CBD5E1",
    "textMuted": "#94A3B8",
    "jade": "#53D6BD",
    "gold": "#F4C95D",
    "accentListen": "#6C63FF",
    "accentRead": "#2196F3",
    "accentUnderstand": "#FFB300",
    "accentRemember": "#4CAF50",
    "danger": "#EF5350",
}


def check_palette() -> list[str]:
    """Kiểm tương phản thật của bảng màu hiện tại."""
    problems: list[str] = []
    surfaces = {"bgBase": BG_BASE, "surfaceElevated": SURFACE_ELEVATED,
                "surfaceModal": SURFACE_MODAL}

    # 3 mức chữ phải đạt AA trên MỌI bậc nền.
    for tone in ("textPrimary", "textSecondary", "textMuted"):
        for sname, s in surfaces.items():
            r = contrast(PALETTE[tone], s)
            if r < TEXT_MIN:
                problems.append(
                    f"tương phản: {tone} trên {sname} chỉ {r:.2f}:1 (cần {TEXT_MIN})")

    # Accent dùng làm chữ phải đạt AA trên nền THẤP NHẤT.
    worst = max(surfaces.values(), key=lambda s: _luminance(s))
    for name, hexv in PALETTE.items():
        if name.startswith("text"):
            continue
        r = contrast(hexv, worst)
        if r < TEXT_MIN:
            level = "graphic" if r >= GRAPHIC_MIN else "KHÔNG ĐẠT CẢ HÌNH"
            problems.append(
                f"tương phản: {name} trên nền sáng nhất chỉ {r:.2f}:1 "
                f"({level}) — chỉ dùng làm icon/viền, không làm chữ")

    return problems


def check_sources() -> list[str]:
    """Tìm màu Material ngoài bảng màu trong toàn bộ lib/."""
    problems: list[str] = []
    for f in sorted((ROOT / "lib").rglob("*.dart")):
        rel = f.relative_to(ROOT).as_posix()
        if rel in ALLOW:
            continue
        text = f.read_text(errors="ignore")
        for i, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("//"):
                continue
            # Opt-out minh bạch: dùng khi chuỗi màu là DỮ LIỆU tài liệu
            # (trang preview in ra tên token cũ để so sánh), không phải
            # màu được vẽ. Mỗi chỗ opt-out phải nêu lý do ngay trên dòng.
            if "design-lint:ignore" in line:
                continue
            for rx, why in FORBIDDEN:
                if rx.search(line):
                    problems.append(f"{rel}:{i}: {why}")
                    break
    return problems


def check_symbols_exist() -> list[str]:
    """Bắt lỗi "Member not found" trước khi CI biên dịch.

    Đã từng lọt: design_tokens.dart dùng `AppColors.textTertiary` nhưng
    AppColors chỉ có `textMuted` — Dart hợp lệ về cú pháp, chỉ đỏ khi biên
    dịch. Kiểm ở đây thì biết ngay, không phải chờ 6 phút CI.
    """
    problems: list[str] = []
    colors = (ROOT / "lib/core/theme/app_colors.dart").read_text()
    have = set(re.findall(r"static const Color (\w+)", colors))
    # Quét MỌI file dùng AppColors — không chỉ bốn file "quan trọng". Lý do:
    # GLASS-TAB-001 thêm `success`/`warning`/`category*` và refactor chạm 200+
    # file; một cái tên sai ở file thứ 180 vẫn làm đỏ CI biên dịch.
    missing_by_file: dict[str, set[str]] = {}
    for f in (ROOT / "lib").rglob("*.dart"):
        if f.name == "app_colors.dart":
            continue
        used = set(re.findall(r"AppColors\.(\w+)", f.read_text(errors="ignore")))
        miss = used - have
        if miss:
            rel = f.relative_to(ROOT).as_posix()
            missing_by_file[rel] = miss
    for rel, miss in sorted(missing_by_file.items()):
        problems.append(f"{rel}: AppColors không có {', '.join(sorted(miss))}")
    return problems


def check_token_imports() -> list[str]:
    """File dùng token màu phải import đúng file định nghĩa CHÚNG.

    Đã từng lọt qua 200+ file trong GLASS-TAB-001: `TabPalette` được thêm
    vào một file không import `tab_palette.dart`. Dart hợp lệ về cú pháp khi
    đọc file đó, nhưng CI biên dịch đỏ — và với 200 file thì rất khó chỉ ra.
    """
    problems: list[str] = []
    pairs = (
        ("TabPalette.", "lib/core/theme/tab_palette.dart"),
        ("AppColors.", "lib/core/theme/app_colors.dart"),
        # GLASS-TAB-003 — thêm sau khi một lần rebase làm MẤT import này ở
        # understand_mode_screen.dart (10 chỗ dùng, 0 import). Cổng cũ không
        # bắt được vì nó chỉ biết hai token trên, và đây đúng là lớp lỗi mà
        # nó sinh ra để chặn. `check_token_imports` cũng không phát hiện khi
        # import bị XOÁ (chỉ phát hiện khi import chưa từng có).
        ("AppSurfaceTone.", "lib/core/theme/surface_tone.dart"),
    )
    for f in sorted((ROOT / "lib").rglob("*.dart")):
        rel = f.relative_to(ROOT).as_posix()
        if rel.startswith("lib/core/theme/"):
            continue
        src = f.read_text(errors="ignore")
        for token, target in pairs:
            if token not in src:
                continue
            stem = target.rsplit("/", 1)[-1]
            if stem in src:
                continue
            problems.append(f"{rel}: dùng {token} nhưng không import {stem}")
    return problems


def check_const_token() -> list[str]:
    """Bắt mọi chỗ `TabPalette.x.color|glow` nằm trong ngữ cảnh HẰNG.

    Vì sao cần cổng riêng: `TabPalette.listen.color` là truy cập TRƯỜNG
    instance trên một `static const`, nên nó KHÔNG phải biểu thức hằng. Bọc nó
    trong `const Icon(...)` thì Dart báo "Constant evaluation error" — nhưng
    chỉ khi BIÊN DỊCH, không phải khi phân tích cú pháp. Đã lọt qua CI ba lần
    liên tiếp trong GLASS-TAB-001/002.

    Ba dạng ngữ cảnh đã gây lỗi thật trên CI:
      1. `const Icon(..., color: TabPalette.x.color)`
      2. `const AlwaysStoppedAnimation<Color>(TabPalette.x.color)`  ← generic
      3. `const cs = [TabPalette.x.color, ...]` / `const kX = {0: …}` ← ngầm

    Cách làm: quét TUYẾN TÍNH mọi `const` KHÔNG kèm `<` (để tránh bắt nhầm
    `const <T>[]`), rồi lấy *câu lệnh* kết thúc ở `;`/`)`/`,` cùng cấp và xét
    xem câu lệnh đó có chứa token hay không. Cố tình KHÔNG phân tích ngoặc —
    cách đó đã bỏ sót lỗi generic và khai báo có dấu `=`.
    """
    token = re.compile(
        r"(?:TabPalette\.\w+\.(?:color|glow)"
        r"|AppSurfaceTone\.(?:base|elevated|modal|glass\w*))")
    problems: list[str] = []

    def _expr_span(src: str, const_end: int) -> tuple[int, int] | None:
        """Trả (đầu, cuối) của biểu thức hằng bắt đầu sau chữ `const`.

        Đi tiếp cho tới ký tự ngoặc MỞ đầu tiên (`(` `[` `{`), chịu được tiền
        tố tuỳ ý: `Icon(`, `_x = Icon(`, `AlwaysStoppedAnimation<Color>(`,
        `cs = [`, `kMap = <int, Color>{`. Sau đó trả về cặp ngoặc cân bằng.
        Dừng (trả None) nếu gặp `;` `,` `}` trước ngoặc — nghĩa là `const` này
        không mở một biểu thức (vd `final x = cond ? const A() : B()`).
        """
        i = const_end
        while i < len(src):
            c = src[i]
            if c in "([{":
                open_ch, close_ch = c, {"(": ")", "[": "]", "{": "}"}[c]
                depth = 0
                j = i
                while j < len(src):
                    if src[j] == open_ch:
                        depth += 1
                    elif src[j] == close_ch:
                        depth -= 1
                        if depth == 0:
                            return (i, j)
                    elif src[j] in "'\"":
                        q = src[j]
                        j += 1
                        while j < len(src) and src[j] != q:
                            if src[j] == "\\":
                                j += 1
                            j += 1
                    elif src[j] == "\n" and src.startswith("//", j - 1):
                        pass
                    j += 1
                return None
            if c in ";,}":
                return None
            if src.startswith("//", i):
                i = src.find("\n", i)
                if i < 0:
                    return None
                continue
            i += 1
        return None

    for f in sorted((ROOT / "lib").rglob("*.dart")):
        src = f.read_text(errors="ignore")
        # Cả hai họ token đều phải xét: `TabPalette.x.color` (trường instance
        # của `static const`) và `AppSurfaceTone.x` (getter). Thiếu vế thứ hai
        # thì file chỉ dùng AppSurfaceTone bị bỏ qua hoàn toàn — đã thử bằng
        # lỗi giả và cổng không bắt được.
        if "TabPalette." not in src and "AppSurfaceTone." not in src:
            continue
        rel = f.relative_to(ROOT).as_posix()
        if rel == "lib/core/theme/tab_palette.dart":
            continue
        # Dạng 4: khai báo `const Color _x = TabPalette.y.color;` — Dart suy ra
        # biểu thức hằng từ chính giá trị khởi tạo, không cần chữ `const` ở
        # nơi dùng. Đây là dạng đã làm sập read_display_controls.dart.
        for d in re.finditer(
                r"^\s*(?:static\s+)?const\s+[\w<>?]+(?:\s*,\s*\w+)*\s+\w+\s*=",
                src, re.M):
            # CHỈ xét phần còn lại của CÙNG DÒNG: `const Color a = TabPalette…;`
            # (bản trước quét 200 ký tự nên bắt nhầm sang khối `const` kế tiếp).
            eol = src.find("\n", d.end())
            tail = src[d.end():eol if eol >= 0 else len(src)]
            if token.search(tail):
                line = src[:d.start()].count("\n") + 1
                problems.append(
                    f"{rel}:{line}: khai báo `const` có giá trị "
                    f"TabPalette.x.color|glow — không phải hằng; đổi sang "
                    f"`final`")
        # Dạng 5: giá trị MẶC ĐỊNH của tham số — Dart buộc phải là hằng.
        # `this.accentColor = TabPalette.read.color,` đã làm sập
        # dict_definition_view.dart và 2 file khác.
        # Dạng 6: biến `final` có nguồn gốc TabPalette rồi dùng trong `const`.
        #   `static final Color _accent = TabPalette.read.color;`
        #   … `const Icon(Icons.tune, color: _accent)`  ← sập CI
        # Cổng trên chỉ soi token trực tiếp nên KHÔNG thấy dạng này. Đã làm sập
        # dictionary_screen.dart ở 8 chỗ sau khi đổi khai báo sang `final`.
        for d in re.finditer(
                r"^(\s*)(?:static\s+)?final\s+[\w<>?, ]+\s+(\w+)\s*=\s*([^;]*);",
                src, re.M):
            var, init = d.group(2), d.group(3)
            if not token.search(init):
                continue
            for c in re.finditer(r"\bconst\b", src):
                span = _expr_span(src, c.end())
                if span is None:
                    continue
                if re.search(r"(?<![.\w])" + re.escape(var) + r"(?![\w])",
                             src[span[0]:span[1] + 1]):
                    line = src[:c.start()].count("\n") + 1
                    problems.append(
                        f"{rel}:{line}: `const` dùng biến `{var}` — biến này "
                        f"là `final` (nguồn TabPalette) nên không phải biểu "
                        f"thức hằng; bỏ `const` ở đây")
        # (không neo đầu dòng: `_Probe({this.x = …})` trên một dòng vẫn bị bắt)
        # Dạng 5b: tham số tuỳ chọn KHÔNG có `this.` — `Color color =
        # TabPalette.read.color` trong chữ ký hàm. CI bắt ở
        # word_list_models.dart:140 sau khi đã sửa dạng `this.x`.
        # Chỉ tính là tham số khi đứng trong DANH SÁCH THAM SỐ: sau dấu `(`
        # hoặc `,` (không phải `;`), và phía sau là `,` hoặc `)` / `}` chứ
        # không phải `;`. Nhờ vậy `color = TabPalette.listen.color;` (gán biến
        # trong switch) và `static final Color _accent = …;` không bị bắt nhầm.
        for d in re.finditer(
                r"(?<=[(,])\s*[\w<>?]+(?:\s*,\s*[\w<>?]+)*\s+\w+\s*=\s*"
                r"(?=TabPalette\.\w+\.(?:color|glow))", src):
            after = src[d.end():d.end() + 160]
            # giá trị mặc định kết thúc ở `,` `)` `}` trong cùng biểu thức
            if ";" in after.split("\n")[0]:
                continue
            line = src[:d.start()].count("\n") + 1
            problems.append(
                f"{rel}:{line}: giá trị mặc định của tham số dùng "
                f"TabPalette.x.color|glow — Dart đòi hằng; đổi tham số thành "
                f"nullable rồi gán `?? TabPalette...`")
        for d in re.finditer(r"\bthis\.\w+\s*=\s*", src):
            tail = src[d.end():d.end() + 120]
            if token.match(tail):
                line = src[:d.start()].count("\n") + 1
                problems.append(
                    f"{rel}:{line}: giá trị mặc định của tham số dùng "
                    f"TabPalette.x.color|glow — Dart đòi hằng; đổi tham số "
                    f"thành nullable và gán `?? TabPalette...` trong "
                    f"khởi tạo")
        for c in re.finditer(r"\bconst\b", src):
            span = _expr_span(src, c.end())
            if span is None:
                # Dạng `const Color _x = AppSurfaceTone.modal;` — KHÔNG có ngoặc,
                # `_expr_span` dừng ở `;` và trả None. Lấy tới hết câu lệnh.
                eol = src.find(";", c.end())
                span = (c.end(), eol if eol > 0 else min(len(src), c.end() + 200))
            block = src[span[0]:span[1] + 1]
            if token.search(block):
                line = src[:c.start()].count("\n") + 1
                problems.append(
                    f"{rel}:{line}: `const` bọc TabPalette.x.color|glow "
                    f"hoặc AppSurfaceTone.* — trường instance / getter, "
                    f"không phải biểu thức hằng; bỏ `const` ở đây hoặc đổi "
                    f"khai báo sang `final`")
    return problems


def _oklch_hue(r: float, g: float, b: float) -> float:
    """Hue OKLCH (độ) từ sRGB 0..1. Bản mini để lint không cần thư viện màu."""
    def lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    lr, lg, lb = lin(r), lin(g), lin(b)
    l = 0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb
    m = 0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb
    ss = 0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb

    def cbrt(x: float) -> float:
        return -abs(x) ** (1 / 3) if x < 0 else x ** (1 / 3)

    l3, m3, s3 = cbrt(l), cbrt(m), cbrt(ss)
    a = 1.9779984951 * l3 - 2.4285922050 * m3 + 0.4505937099 * s3
    bb = 0.0259040371 * l3 + 0.7827717662 * m3 - 0.8086757660 * s3
    import math
    h = math.degrees(math.atan2(bb, a)) % 360
    return h


def check_dead_zone() -> list[str]:
    """Cấm hex rơi vào VÙNG CHẾT 188°–206° (OKLCH).

    Vì sao cần cổng riêng, và vì sao nó ở ĐÂY chứ không chỉ ở test:

    Khe giữa jade (H=178°) và tab Đọc (H=245°) trông rộng 67° nên ai cũng
    tưởng còn chỗ đặt màu mới. Nhưng mọi màu ở đó CHIA SẺ CHROMA với tab Đọc
    (C≈.13), nên mắt đọc thành "tab Đọc sai tông" chứ không phải màu mới.
    Người dùng gọi đúng hiện tượng này là «màu xanh lạc quẻ».

    `check_screaming` KHÔNG bắt được: `#66CCCC` có chroma thấp, không gào.
    `check_palette` cũng không: nó chỉ đo tương phản. Đã kiểm chứng bằng cách
    cài lỗi giả `Color(0xFF66CCCC)` — design_lint cũ exit 0, lọt hoàn toàn.

    Bỏ qua `lib/core/theme/` (nơi ĐỊNH NGHĨA bảng màu) và `grammar_palette`
    (bảng màu người dùng tự chọn — là dữ liệu, không phải accent hệ thống).
    """
    problems: list[str] = []
    import re as _re
    hex_re = _re.compile(r"0xFF([0-9A-Fa-f]{6})")
    for f in sorted((ROOT / "lib").rglob("*.dart")):
        rel = f.relative_to(ROOT).as_posix()
        if rel.startswith("lib/core/theme/") or "grammar_palette" in rel:
            continue
        src = f.read_text(errors="ignore")
        for m in hex_re.finditer(src):
            hx = m.group(1)
            r = int(hx[0:2], 16) / 255
            g = int(hx[2:4], 16) / 255
            b = int(hx[4:6], 16) / 255
            hue = _oklch_hue(r, g, b)
            if 188 < hue < 206:
                line = src[:m.start()].count("\n") + 1
                problems.append(
                    f"{rel}:{line}: 0xFF{hx} H={hue:.0f}° — nằm trong VÙNG "
                    f"CHẾT 188–206° (giữa jade 178° và tab Đọc 245°); mọi màu "
                    f"ở đây đọc thành 'tab Đọc sai tông'. Dùng "
                    f"AppColors.success (#14A9CA, H=219°) hoặc màu tab")
    return problems


def check_text_theme() -> list[str]:
    """TextTheme phải đủ 15 slot — thiếu slot nào là slot đó rơi về Material."""
    src = (ROOT / "lib/core/theme/design_tokens.dart").read_text()
    slots = ["displayLarge", "displayMedium", "displaySmall",
             "headlineLarge", "headlineMedium", "headlineSmall",
             "titleLarge", "titleMedium", "titleSmall",
             "bodyLarge", "bodyMedium", "bodySmall",
             "labelLarge", "labelMedium", "labelSmall"]
    missing = [s for s in slots if f"{s}:" not in src]
    return [f"TextTheme thiếu slot: {', '.join(missing)}"] if missing else []


def load_baseline() -> dict[str, int]:
    import json
    if not BASELINE_FILE.exists():
        return {}
    return json.loads(BASELINE_FILE.read_text())


def count_by_kind(problems: list[str]) -> dict[str, int]:
    """Đếm vi phạm theo NHÓM, không theo dòng — để sửa 1 chỗ không làm lệch."""
    out: dict[str, int] = {}
    for p in problems:
        if "grey" in p:
            kind = "grey_dark"
        elif "Colors.black" in p:
            kind = "black"
        elif "Colors.amber" in p:
            kind = "amber"
        elif "Colors.green" in p:
            kind = "green"
        elif "Colors.blue" in p:
            kind = "blue"
        elif "Colors.red" in p:
            kind = "red"
        else:
            kind = "other"
        out[kind] = out.get(kind, 0) + 1
    return out


def main() -> int:
    report = "--report" in sys.argv
    write_baseline = "--write-baseline" in sys.argv
    groups = {
        "bảng màu (tương phản đo bằng số)": check_palette(),
        "màu Material ngoài bảng màu": check_sources(),
        "TextTheme đủ 15 slot": check_text_theme(),
        "symbol màu có tồn tại": check_symbols_exist(),
        "màu gào thét (chroma > bảng tab)": check_screaming(),
        "import token màu": check_token_imports(),
        "const bọc token động (lỗi biên dịch)": check_const_token(),
        "vùng chết 188–206° (xanh lạc quẻ)": check_dead_zone(),
    }

    # Ratchet: chỉ báo lỗi khi số vi phạm TĂNG so với baseline đã chốt.
    counts = count_by_kind(groups["màu Material ngoài bảng màu"])
    base = load_baseline()
    if write_baseline:
        import json
        counts_out = dict(counts)
        counts_out["screaming"] = len(groups["màu gào thét (chroma > bảng tab)"])
        BASELINE_FILE.write_text(json.dumps(counts_out, indent=2, sort_keys=True) + "\n")
        print(f"đã ghi baseline: {counts_out} → {BASELINE_FILE.relative_to(ROOT)}")
        return 0

    regressions = []
    for kind, n in counts.items():
        allowed = base.get(kind, 0)
        if n > allowed:
            regressions.append(f"{kind}: {n} chỗ, baseline cho phép {allowed} (+{n - allowed})")

    # Ratchet riêng cho "màu gào thét": không thể về 0 trong một PR vì có
    # ~130 chỗ nằm rải ở màn chưa rà, và một số (danger) PHẢI gào. Chốt số
    # hiện tại: thêm chỗ mới là đỏ, dọn được thì phải hạ số trong file
    # baseline.
    scream = groups["màu gào thét (chroma > bảng tab)"]
    scream_allowed = base.get("screaming", 0)
    if len(scream) > scream_allowed:
        regressions.append(
            f"screaming: {len(scream)} chỗ, baseline cho phép {scream_allowed} "
            f"(+{len(scream) - scream_allowed})")

    # Ba nhóm dưới đây KHÔNG có baseline: chúng phải sạch TUYỆT ĐỐI. Trước
    # bản này chúng chỉ được in ra mà không vào `regressions`, nên exit vẫn 0
    # — đã kiểm chứng bằng lỗi giả `0xFF66CCCC`: in "✗ 1 lỗi" nhưng exit 0.
    # Một cổng in đỏ mà không chặn thì không phải cổng.
    for strict in (
        "const bọc token động (lỗi biên dịch)",
        "vùng chết 188–206° (xanh lạc quẻ)",
        "import token màu",
        "symbol màu có tồn tại",
        "TextTheme đủ 15 slot",
    ):
        if groups[strict]:
            regressions.append(
                f"{strict}: {len(groups[strict])} chỗ (phải bằng 0)")

    total = sum(len(v) for v in groups.values())
    for title, items in groups.items():
        mark = "✓" if not items else "✗"
        print(f"{mark} {title}: {len(items)} lỗi")
        for it in items[:40]:
            print(f"    {it}")
        if len(items) > 40:
            print(f"    … và {len(items) - 40} mục nữa")

    if regressions:
        print("\n✗ TÁI PHÁT (nhiều hơn baseline):")
        for r in regressions:
            print(f"    {r}")

    if report:
        return 0
    if regressions:
        print("\nSửa về token trong lib/core/theme/design_tokens.dart, "
              "hoặc giải thích vì sao cần ngoại lệ.")
        return 1
    if base:
        done = sum(base.values()) - sum(counts.values())
        print(f"\ndesign_lint: không tái phát. "
              f"(đã dọn {done}/{sum(base.values())} chỗ so với baseline)"
              if done else "\ndesign_lint: không tái phát")
    return 0


if __name__ == "__main__":
    sys.exit(main())
