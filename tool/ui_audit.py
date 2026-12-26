# -*- coding: utf-8 -*-
"""Quét lib/ đo các vấn đề UI/UX mà CỔNG CI HIỆN TẠI CHƯA CANH.

Cổng đã có — KHÔNG đo lại ở đây:
  * `test/read_mode/read_listen_understand_owner_requests_test.dart`
    chặn `fontSize < 11`, `BoxConstraints < 40`, tiếng Việt trong
    `tooltip`/`labelText`/`hintText`.
  * `tool/design_lint.py` canh import token màu, `const` bọc token động,
    vùng hue chết, và TextTheme đủ 15 slot.

Công cụ NÀY đo phần còn lại, và chỉ ra SỐ để xếp ưu tiên — không phán xét
thẩm mỹ. Mọi phép đo đều có thể tái lập.

    python3 tool/ui_audit.py                 # bảng tổng hợp
    python3 tool/ui_audit.py --chi-tiet ROW-TRAN
    python3 tool/ui_audit.py --thang-chu     # phân bố cỡ chữ
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from collections import Counter, defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(ROOT, 'lib')
# Nơi ĐỊNH NGHĨA token — hex cứng ở đây là đúng, không tính là vi phạm.
MIEN_TRU = ('lib/core/theme/',)


def dart_files(bo_mien_tru=False):
    for base, dirs, names in os.walk(LIB):
        dirs[:] = [d for d in dirs if d not in {'.dart_tool', 'build'}]
        for n in sorted(names):
            if not n.endswith('.dart') or n.endswith('.g.dart'):
                continue
            p = os.path.join(base, n)
            rel = os.path.relpath(p, ROOT)
            if bo_mien_tru and rel.startswith(MIEN_TRU):
                continue
            yield p, rel


def strip_comments(src: str) -> str:
    src = re.sub(r'/\*[\s\S]*?\*/', '', src)
    src = re.sub(r'(?m)^\s*//.*$', '', src)
    return src


def _than(src: str, start: int, mo='(', dong=')', gioi_han=6000) -> str:
    """Lấy thân ngoặc bắt đầu NGAY SAU `start` (đã ăn dấu mở).

    `gioi_han` chặn chi phí khi gặp file hỏng. CHÚ Ý: hàm `build` dài hàng trăm
    dòng vượt xa 6.000 ký tự — gọi với `gioi_han` lớn, nếu không thân hàm bị cắt
    và phép đếm dòng ra 0 (đã mắc đúng lỗi này một lần).
    """
    depth, j = 1, start
    while j < len(src) and depth:
        if src[j] == mo:
            depth += 1
        elif src[j] == dong:
            depth -= 1
        j += 1
        if j - start > gioi_han:
            break
    return src[start:j]


# ── Phép đo ───────────────────────────────────────────────────────────────
def do_row_tran(src, rel):
    """RỦI RO CAO NHẤT: chữ ĐỘNG nằm trực tiếp trong Row, KHÔNG bọc
    Expanded/Flexible, KHÔNG có overflow/maxLines ⇒ RenderFlex overflow khi
    dịch sang tiếng dài hơn hoặc khi người dùng bật cỡ chữ hệ thống lớn."""
    out = []
    for m in re.finditer(r'\bRow\s*\(', src):
        rb = _than(src, m.end())
        for t in re.finditer(r'\bText\s*\(', rb):
            tb = _than(rb, t.end())
            dong = ('$' in tb) or re.search(r'^\s*[a-z_][\w.]*\s*[,)]', tb)
            if not dong or 'overflow:' in tb or 'maxLines:' in tb:
                continue
            truoc = rb[max(0, t.start() - 120):t.start()]
            if re.search(r'(Expanded|Flexible)\s*\(\s*(child\s*:\s*)?$', truoc):
                continue
            out.append((rel, m.start()))
    return out


def do_spinner_khong_loi(src, rel):
    """Màn có vòng xoay nhưng KHÔNG có BẤT KỲ xử lý lỗi nào ⇒ xoay vĩnh viễn.

    Phép dò cố ý NỚI RỘNG (bắt cả `catch`, `SnackBar`, `onError`) để con số
    báo ra là cận DƯỚI — thà bỏ sót còn hơn thổi phồng. Bản hẹp hơn từng báo
    oan `cabin_sessions_screen.dart` (file đó có 11 tín hiệu lỗi).
    """
    if 'CircularProgressIndicator' not in src:
        return []
    if re.search(r'hasError|errorBuilder|_buildError|showError|_error\b'
                 r'|catchError|\bcatch\s*\(|\bon \w*Exception|SnackBar'
                 r'|onError|errorText', src):
        return []
    return [(rel, 0)]


def do_chu_tho(src, rel):
    return [(rel, m.start()) for m in re.finditer(r'\bTextStyle\s*\(', src)]


def do_chu_token(src, rel):
    return [(rel, m.start())
            for m in re.finditer(r'AppTypography\.\w+|textTheme\.\w+', src)]


def do_mau_tho(src, rel):
    return [(rel, m.start()) for m in re.finditer(
        r'Color\(\s*0x[0-9A-Fa-f]{8}\s*\)|Colors\.[a-z]+\d*', src)]


def do_mau_token(src, rel):
    return [(rel, m.start()) for m in re.finditer(
        r'AppColors\.\w+|TabPalette\.\w+|AppSurfaceTone\w*|colorScheme\.\w+', src)]


def do_le_tho(src, rel):
    return [(rel, m.start()) for m in re.finditer(
        r'EdgeInsets\.(all|symmetric|only|fromLTRB)\([^)]*\d', src)]


def do_le_token(src, rel):
    return [(rel, m.start()) for m in re.finditer(r'AppSpacing\.\w+', src)]


def do_cham_duoi_48(src, rel):
    """Vùng chạm 40–47: QUA cổng (<40) nhưng dưới HIG 44 / Material 48."""
    return [(rel, m.start()) for m in re.finditer(
        r'(?:minWidth|minHeight)\s*:\s*4[0-7](?:\.0)?\b', src)]


def do_build_dai(src, rel):
    """Hàm build > 300 dòng — rebuild cả khối, khó const hoá, khó đọc."""
    out = []
    for m in re.finditer(r'\n\s*Widget build\(BuildContext \w+\)\s*\{', src):
        than = _than(src, m.end(), '{', '}', gioi_han=400000)
        n = than.count('\n')
        if n > 300:
            out.append((rel, n))
    return out


def do_co_chu_he_thong(src, rel):
    """Có nghĩ tới cỡ chữ hệ thống (đối chứng — càng nhiều càng tốt)."""
    return [(rel, m.start())
            for m in re.finditer(r'textScaler|textScaleFactor', src)]


PHEP_DO = [
    ('ROW-TRAN',   '🔴 Chữ động trong Row, không Expanded/overflow', do_row_tran),
    ('SPIN-NO-ERR', '🔴 Có vòng xoay nhưng KHÔNG có nhánh lỗi', do_spinner_khong_loi),
    ('CHU-THO',    '🟠 TextStyle( viết thẳng', do_chu_tho),
    ('CHU-TOKEN',  '   ↳ đối chứng: dùng AppTypography/textTheme', do_chu_token),
    ('MAU-THO',    '🟠 Màu viết thẳng (Color(0x…) / Colors.*)', do_mau_tho),
    ('MAU-TOKEN',  '   ↳ đối chứng: dùng AppColors/TabPalette/…', do_mau_token),
    ('LE-THO',     '🟡 EdgeInsets số thẳng', do_le_tho),
    ('LE-TOKEN',   '   ↳ đối chứng: dùng AppSpacing', do_le_token),
    ('CHAM-40-47', '🟡 Vùng chạm 40–47 dp (qua cổng, dưới HIG 44/M3 48)', do_cham_duoi_48),
    ('BUILD-300',  '🟡 Hàm build > 300 dòng', do_build_dai),
    ('CO-CHU-HT',  '   ↳ đối chứng: có xử lý cỡ chữ hệ thống', do_co_chu_he_thong),
]

DOI_CHUNG = {'CHU-TOKEN', 'MAU-TOKEN', 'LE-TOKEN', 'CO-CHU-HT'}
CAP_TY_LE = [('CHỮ', 'CHU-TOKEN', 'CHU-THO'),
             ('MÀU', 'MAU-TOKEN', 'MAU-THO'),
             ('LỀ', 'LE-TOKEN', 'LE-THO')]


def quet():
    kq = defaultdict(list)
    n_file = 0
    for path, rel in dart_files(bo_mien_tru=True):
        n_file += 1
        try:
            src = strip_comments(open(path, encoding='utf-8').read())
        except Exception:
            continue
        for ma, _mo, fn in PHEP_DO:
            kq[ma].extend(fn(src, rel))
    return kq, n_file


def thang_chu():
    dem = Counter()
    for path, rel in dart_files(bo_mien_tru=True):
        src = strip_comments(open(path, encoding='utf-8').read())
        for m in re.finditer(r'fontSize:\s*(\d+(?:\.\d+)?)', src):
            dem[float(m.group(1))] += 1
    print('PHÂN BỐ CỠ CHỮ viết thẳng trong lib/ (ngoài lib/core/theme/)\n')
    print(f'  {len(dem)} giá trị khác nhau · {sum(dem.values())} khai báo\n')
    tong = sum(dem.values())
    for size, n in sorted(dem.items()):
        if n < 10:
            continue
        thanh = '█' * max(1, round(n * 46 / max(dem.values())))
        print(f'  {size:>5}  {n:>5} ({n*100/tong:4.1f}%)  {thanh}')
    print('\n  Thang bậc CHÍNH THỨC (design_tokens.dart): labelSmall 11 ·'
          ' labelMedium 12 · bodySmall/labelLarge 13 · bodyMedium 14 ·'
          ' bodyLarge/titleSmall 15 · titleMedium 16')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--chi-tiet', metavar='MA')
    ap.add_argument('--thang-chu', action='store_true')
    ap.add_argument('--top', type=int, default=12)
    args = ap.parse_args()

    if args.thang_chu:
        thang_chu()
        return 0

    kq, n_file = quet()

    if args.chi_tiet:
        ma = args.chi_tiet.upper()
        if ma not in kq:
            print('Mã không có:', ', '.join(m for m, _, _ in PHEP_DO))
            return 2
        dem = Counter(r for r, _ in kq[ma])
        print(f'{ma} — {len(kq[ma])} ca trong {len(dem)} file\n')
        for rel, n in dem.most_common(args.top):
            print(f'  {n:5d}  {rel}')
        return 0

    print(f'QUÉT {n_file} file Dart (bỏ qua {", ".join(MIEN_TRU)})\n')
    print(f'{"MÃ":<13}{"CA":>7}{"FILE":>7}  MÔ TẢ')
    print('-' * 78)
    for ma, mo_ta, _ in PHEP_DO:
        hits = kq[ma]
        print(f'{ma:<13}{len(hits):>7}{len({r for r, _ in hits}):>7}  {mo_ta}')

    print('\nMỨC ÁP DỤNG HỆ THIẾT KẾ')
    print('-' * 78)
    for ten, ma_tok, ma_tho in CAP_TY_LE:
        tok, tho = len(kq[ma_tok]), len(kq[ma_tho])
        pct = tok * 100 / (tok + tho) if tok + tho else 0
        thanh = '█' * round(pct / 2) + '░' * (50 - round(pct / 2))
        print(f'  {ten:<5} {thanh} {pct:4.1f}%   ({tok} token / {tok+tho})')
    return 0


if __name__ == '__main__':
    sys.exit(main())
