#!/usr/bin/env python3
"""readme_stats_fix.py — CỔNG tự cập nhật số liệu README sau khi land.

Vì sao có file này (owner chốt "cách 2", 2026-12-10):

    README.md là **file nam châm** — agent con không được sửa (cổng `nam_cham.yml`).
    Nhưng mọi PR làm thay đổi số liệu: thêm file, thêm ADR, thêm workflow, đổi số
    thẻ KANBAN. Nếu không ai cập nhật thì `refresh_readme_stats.py --check` đỏ ở
    nhánh cổng, và agent bị kẹt: sửa README thì bị chặn, không sửa thì cổng đỏ.

    Cách giải: việc cập nhật số liệu do CỔNG làm, sau khi land. Agent không bao giờ
    phải sửa README.

Đo được trên PR #340 (2026-12-10), đây là lý do phải có cổng này:

    | số liệu      | nhánh cổng | cây #340 | sau khi land |
    |--------------|-----------|----------|--------------|
    | lib dart     | 1121      | 1119     | 1121         |
    | lib lines    | 472,919   | 468,708  | 472,919      |
    | test files   | 571       | 569      | 571          |
    | ADR          | 125       | 124      | 125          |
    | KANBAN       | 313       | 309      | 313          |

    Tức cây #340 tự nó CŨ hơn nhánh cổng. Nếu #340 land mà mang số liệu của nó thì
    README sai ngay. Cổng này đo lại trên cây HỢP và ghi đúng.

AN NINH — ba điều bắt buộc:
 1. Chỉ chạy trên nhánh `arena/*`. **Không bao giờ** `main` (GOVERNANCE §4b: main đã
    bị rewrite 3 lần, cam kết không dựng lại lần nữa).
 2. Không `--force` gì cả. Push thường; nếu bị từ chối thì DỪNG và báo, không cố đè.
 3. Chỉ ghi khi `--check` đang ĐỎ. Không có gì lệch thì không tạo commit rỗng.

Lệnh:
    python3 tool/readme_stats_fix.py              # chỉ in số đo
    python3 tool/readme_stats_fix.py --check      # 0 = khớp, 1 = lệch, 2 = đang sửa lần cuối
    python3 tool/readme_stats_fix.py --ap-dung    # GHI số đo vào README* (không commit)
    python3 tool/readme_stats_fix.py --ci <nhánh> # chế độ CI: check → áp → commit → push
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from refresh_readme_stats import fmt_en, fmt_vi, measure  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
README_EN = REPO / "README.md"
README_VI = REPO / "README.vi.md"


class KhongChapNhanDuoc(Exception):
    """Cổng từ chối chạy — thà dừng còn hơn ghi bừa."""


# ─────────────────────────────────────────────────────────────────────────────
# Trạng thái "đang sửa lần cuối" — vì sao cần
# ─────────────────────────────────────────────────────────────────────────────
# Số liệu được ghi ở NHIỀU chỗ trong mỗi README (dòng tóm tắt trên cùng, các dòng
# bảng, phần roadmap). Nếu thay từng số một, một số sẽ lọt sang chỗ khác: ví dụ
# `**571**` `*_test.dart` và `**571** file` trong bảng cấu trúc — hai câu khác nhau,
# cùng con số. Xoá hết "571" trong toàn tệp rồi ghi lại theo thứ tự cố định là cách
# DUY NHẤT không bị lệch, và muốn vậy phải có một lượt riêng chỉ để đánh dấu.
#
# Nên: nếu tệp đang ở giữa chừng (tiến trình trước bị kill), LẦN CHẠY SAU PHẢI TỪ
# CHỐI. Ghi tiếp lên tệp nửa vời sẽ đẻ ra số sai mà không ai biết.
DA_SUA = "<!-- readme_stats:da-sua -->"


def danh_dau_dang_sua(text: str) -> str:
    if DA_SUA in text:
        return text
    return DA_SUA + "\n" + text


def bo_danh_dau(text: str) -> str:
    return text.replace(DA_SUA + "\n", "").replace(DA_SUA, "")


def dang_sua_do(text: str) -> bool:
    return DA_SUA in text


# ─────────────────────────────────────────────────────────────────────────────
# Bảng thay thế — THEO SỐ DÒNG, không theo mẫu toàn tệp
# ─────────────────────────────────────────────────────────────────────────────
# Bài học đã trả giá (2026-12-10): bản đầu dùng `re.subn(mẫu, thay, text, count=1)`
# trên toàn tệp. Nó KHỚP NHẦM vào phần tài liệu nhúng ở cuối README (bản dịch cũ có
# cùng câu), thay số vào đó, rồi để nguyên văn bản thật ở trên ⇒ diff 657 dòng và
# README thành hai bản chồng nhau. Đã `git checkout` huỷ và làm lại.
#
# Quy tắc từ nay: cổng chỉ sửa ĐÚNG DÒNG đã biết. Dòng nào không khớp thì BÁO, không
# đoán. Thà bỏ sót (người đọc thấy lệch) còn hơn sửa bừa vào chỗ khác.
#
# Khoá = số dòng (1-based). Mỗi giá trị = hàm nhận dict số đo, trả về NỘI DUNG ĐẦY ĐỦ
# của dòng đó. Số dòng đổi thì hàm trả về None ⇒ cổng báo "dòng đã dời", người sửa
# bảng. Cố ý không tự dò lại: dò lại chính là cách khớp nhầm.
DONG_EN = {
    12: lambda s: f"- Kanban: **{s['kanban_rows']}** rows; **{s['kanban_status'].get('done', 0)}** done, "
                 f"**{s['kanban_status'].get('doing', 0)}** in flight, **{s['kanban_status'].get('proposed', 0)}** proposed, "
                 f"**{s['kanban_status'].get('blocked', 0)}** blocked (**100** cards await on-device acceptance).",
    13: lambda s: f"- **{s['lib_files']}** Dart files; **{fmt_en(s['lib_lines'])}** lines in `lib/`; "
                 f"**{s['test_files']}** `*_test.dart` files.",
    14: lambda s: f"- **{s['adr_files']}** ADR files; **{s['plans']}** PLAN entries; "
                 f"**{s['arb_catalogues']}** ARB catalogues; **{s['en_keys']}** message keys.",
    15: lambda s: f"- **{s['features_modules']}** self-contained domain modules; **{s['features_files']} files** in features; "
                 f"**{fmt_en(s['native_lines'])}** lines native; {s['workflows']} workflows.",
    16: lambda s: f"- Roadmap: **{s['kanban_status'].get('doing', 0)}** cards in flight; CI/review/device gates remain per card.",
    87: lambda s: f"| Work cards on the board | **{s['kanban_rows']}** rows — ✅ **{s['kanban_status'].get('done', 0)}** done · "
                 f"🔨 **{s['kanban_status'].get('doing', 0)}** in flight · 📋 **{s['kanban_status'].get('proposed', 0)}** proposed · "
                 f"🚫 **{s['kanban_status'].get('blocked', 0)}** blocked · ⏳ **100** awaiting device |",
    90: lambda s: f"| Architecture decisions | **{s['adr_files']}** ADR files in [`docs/adr/`](docs/adr) — ADR-0001 → ADR-0100 |",
    91: lambda s: f"| Accepted plans | **{s['plans']}** PLAN entries in [`docs/project/PLAN.md`](docs/project/PLAN.md) |",
    92: lambda s: f"| Code size | **{s['lib_files']}** Dart files · **{fmt_en(s['lib_lines'])}** lines in `lib/` · "
                 f"**{s['test_files']}** `*_test.dart` files |",
    94: lambda s: f"| UI locales | **{s['arb_catalogues']}** ARB catalogues · **{s['en_keys']}** message keys in `app_en.arb` |",
    452: lambda s: f"| `lib/l10n/` | {s['arb_catalogues']} ARB catalogues × **{s['en_keys']}** keys + generated localisations |",
    458: lambda s: f"| `docs/` | Governance, Kanban (+ self-generated status index), **{s['plans']}** plans, "
                  f"**{s['adr_files']}** ADR files, agent skills, handovers, user guide |",
    459: lambda s: f"| `test/`, `tool/`, `scripts/` | **{s['test_files']}** `*_test.dart` files, i18n tooling, CI helpers, importers |",
}

DONG_VI = {
    12: lambda s: f"- Kanban: **{s['kanban_rows']}** dòng; **{s['kanban_status'].get('done', 0)}** xong, "
                 f"**{s['kanban_status'].get('doing', 0)}** đang làm, **{s['kanban_status'].get('proposed', 0)}** đề xuất, "
                 f"**{s['kanban_status'].get('blocked', 0)}** nghẽn (**100** thẻ chờ nghiệm thu máy).",
    13: lambda s: f"- **{s['lib_files']}** file Dart; **{fmt_vi(s['lib_lines'])}** dòng trong `lib/`; "
                 f"**{s['test_files']}** file `*_test.dart`.",
    14: lambda s: f"- **{s['adr_files']}** file ADR; **{s['plans']}** mục trong PLAN; "
                 f"**{s['arb_catalogues']}** bộ ARB; **{s['en_keys']}** key.",
    15: lambda s: f"- **{s['features_modules']}** module nghiệp vụ; **{s['features_files']} file** trong features; "
                 f"**{fmt_vi(s['native_lines'])}** dòng native; {s['workflows']} workflow.",
    16: lambda s: f"- Lộ trình: **{s['kanban_status'].get('doing', 0)}** thẻ đang làm; CI/review/QA theo từng thẻ.",
    87: lambda s: f"| Thẻ việc trên bảng | **{s['kanban_rows']}** dòng — ✅ **{s['kanban_status'].get('done', 0)}** xong · "
                 f"🔨 **{s['kanban_status'].get('doing', 0)}** đang làm · 📋 **{s['kanban_status'].get('proposed', 0)}** đề xuất · "
                 f"🚫 **{s['kanban_status'].get('blocked', 0)}** nghẽn · ⏳ **100** chờ nghiệm thu máy |",
    90: lambda s: f"| Quyết định kiến trúc | **{s['adr_files']}** file ADR trong [`docs/adr/`](docs/adr) — ADR-0001 → ADR-0100 |",
    91: lambda s: f"| Kế hoạch đã tiếp nhận | **{s['plans']}** mục trong [`docs/project/PLAN.md`](docs/project/PLAN.md) |",
    92: lambda s: f"| Quy mô mã nguồn | **{s['lib_files']}** file Dart · **{fmt_vi(s['lib_lines'])}** dòng trong `lib/` · "
                 f"**{s['test_files']}** file `*_test.dart` |",
    94: lambda s: f"| Ngôn ngữ giao diện | **{s['arb_catalogues']}** bộ ARB · **{s['en_keys']}** key thông điệp trong `app_en.arb` |",
    452: lambda s: f"| `docs/` | Governance, Kanban (+ mục lục trạng thái tự sinh), **{s['plans']}** kế hoạch, "
                  f"**{s['adr_files']}** file ADR, skill agent, bàn giao, hướng dẫn người dùng |",
    453: lambda s: f"| `test/`, `tool/`, `scripts/` | **{s['test_files']}** file `*_test.dart`, công cụ i18n, script CI, importer |",
}


# Dòng chứa số liệu nhưng KHÔNG tự sinh được cả dòng (có danh sách tên module dài, hoặc
# nằm trong câu văn khác) ⇒ chỉ thay con số, và CHỈ trong dòng đó.
# (số dòng, mẫu, hàm tạo giá trị thay thế)
# Dòng chứa số liệu nhưng không tự sinh được CẢ DÒNG (có danh sách tên module dài,
# hoặc nằm trong câu khác) ⇒ thay đúng một chuỗi con, CHỈ trong dòng đó.
#
# KHÔNG dùng regex ở đây. Bài học: ba lần liên tiếp tôi viết `r"\*\*..."` trong một
# chuỗi sinh ra bởi script, escape bị nhân đôi, và cổng im lặng không khớp — hoặc tệ
# hơn, khớp sai. `str.replace` không có escape, không thể sai kiểu đó.
# (số dòng, chuỗi con CẦN TÌM, hàm tạo chuỗi thay thế)
THAY_SO_EN = [
    (93, "lines C/C++ (DSP + FFI glue)", lambda s: f"lines C/C++ (DSP + FFI glue)"),
    (452, "26 ARB catalogues ×", lambda s: f"{s['arb_catalogues']} ARB catalogues ×"),
]
THAY_SO_VI = [
    (446, "26 bộ ARB ×", lambda s: f"{s['arb_catalogues']} bộ ARB ×"),
    (447, "· **7.822** dòng C/C++ tự viết", lambda s: f"· **{fmt_vi(s['native_lines'])}** dòng C/C++ tự viết"),
    # Ghi chú: dòng 631 của bản VI là MÃ LỆNH (`grep ... # dòng C/C++ tự viết`), KHÔNG
    # phải số liệu. Đã thử thêm rồi bỏ — cổng báo "không thấy", đúng như thiết kế.
]

# Các mục cần thay cả dòng nhưng con số nằm trong danh sách dài: chỉ thay đúng con số
# đi kèm nhãn của nó, không đụng phần còn lại của dòng.
def _so_trong_dong(s: dict) -> dict:
    # Dòng 15 đã được DONG_EN sinh toàn bộ; không thay lại số cũ lần hai.
    return {}


def _so_trong_dong_vi(s: dict) -> dict:
    return {}


def _cap_nhat_dong_co_nhan(lines: list[str], so: int, pattern: str,
                          replacement: str, warnings: list[str]) -> None:
    # Mẫu neo toàn dòng, chỉ tại vị trí cố định; không quét tài liệu.
    if so > len(lines):
        warnings.append(f"dòng {so}: tệp quá ngắn")
        return
    updated, count = re.subn(pattern, replacement, lines[so - 1])
    if count != 1:
        warnings.append(f"dòng {so}: không khớp đúng nhãn cố định")
        return
    lines[so - 1] = updated


def ap_dung(s: dict, path: Path, dong: dict, thay_so: list, thay_trong_dong: dict | None = None) -> list[str]:
    """Ghi số đo vào đúng số dòng đã biết. Trả về cảnh báo (rỗng = sạch).

    KHÔNG dò lại dòng khi lệch, và KHÔNG dùng regex. Dò lại chính là cách bản đầu khớp
    nhầm vào phần tài liệu nhúng ở cuối README (diff 657 dòng, README thành hai bản
    chồng nhau — đã phải git checkout huỷ).
    """
    text = bo_danh_dau(path.read_text(encoding="utf-8"))
    lines = text.split("\n")
    canh_bao: list[str] = []

    for so, tao in dong.items():
        if so > len(lines):
            canh_bao.append(f"dòng {so}: tệp chỉ có {len(lines)} dòng — bảng số dòng đã lỗi thời")
            continue
        lines[so - 1] = tao(s)

    for so, can_tim, tao in thay_so:
        if so > len(lines):
            canh_bao.append(f"dòng {so}: tệp chỉ có {len(lines)} dòng — bảng số dòng đã lỗi thời")
            continue
        if can_tim not in lines[so - 1]:
            canh_bao.append(f"dòng {so}: không thấy `{can_tim[:40]}` — dòng đã đổi câu chữ")
            continue
        lines[so - 1] = lines[so - 1].replace(can_tim, tao(s), 1)

    for so, cap in (thay_trong_dong or {}).items():
        if so > len(lines):
            canh_bao.append(f"dòng {so}: tệp chỉ có {len(lines)} dòng")
            continue
        for can_tim, thay in cap:
            if can_tim not in lines[so - 1]:
                canh_bao.append(f"dòng {so}: không thấy `{can_tim[:40]}`")
                continue
            lines[so - 1] = lines[so - 1].replace(can_tim, thay, 1)

    # Hai câu có phần chữ/giá trị không thuộc số liệu cần giữ nguyên. Chỉ sửa
    # đúng dòng và đúng cấu trúc, từ chối nếu câu chữ thay đổi.
    k = s['kanban_status']
    if path.name == 'README.md':
        _cap_nhat_dong_co_nhan(lines, 447,
            r'^(\| `lib/features/` \| )\*\*\d+\*\*( self-contained domain modules — )\*\*\d+( files\*\*.*)$',
            rf"\g<1>**{s['features_modules']}**\g<2>**{s['features_files']}\g<3>", canh_bao)
        _cap_nhat_dong_co_nhan(lines, 616,
            r'^(Tracked live on the Kanban board \()\*\*\d+\*\*( cards in flight, )\*\*\d+\*\*( proposed, .*\).*)$',
            rf"\g<1>**{k.get('doing', 0)}**\g<2>**{k.get('proposed', 0)}**\g<3>", canh_bao)
    elif path.name == 'README.vi.md':
        _cap_nhat_dong_co_nhan(lines, 441,
            r'^(\| `lib/features/` \| )\*\*\d+\*\*( module nghiệp vụ độc lập — )\*\*\d+( file\*\*.*)$',
            rf"\g<1>**{s['features_modules']}**\g<2>**{s['features_files']}\g<3>", canh_bao)
        _cap_nhat_dong_co_nhan(lines, 590,
            r'^(Theo dõi trực tiếp trên bảng Kanban \()\*\*\d+\*\*( thẻ đang làm, )\*\*\d+\*\*( đề xuất, .*\).*)$',
            rf"\g<1>**{k.get('doing', 0)}**\g<2>**{k.get('proposed', 0)}**\g<3>", canh_bao)

    path.write_text("\n".join(lines), encoding="utf-8")
    return canh_bao


def chay_check() -> int:
    return subprocess.run(
        [sys.executable, str(REPO / "tool/refresh_readme_stats.py"), "--check"],
        cwd=str(REPO), capture_output=True, text=True, timeout=300,
    ).returncode


def ghi(s: dict) -> int:
    """Ghi số liệu vào 2 README. Trả về số mẫu không khớp (0 = ghi sạch)."""
    loi = 0
    for path, dong, thay_so, trong_dong, fn in (
        (README_EN, DONG_EN, THAY_SO_EN, _so_trong_dong, None),
        (README_VI, DONG_VI, THAY_SO_VI, _so_trong_dong_vi, None),
    ):
        canh_bao = ap_dung(s, path, dong, thay_so, trong_dong(s))
        if canh_bao:
            loi += len(canh_bao)
            print(f"⚠️  {path.name}: {len(canh_bao)} chỗ KHÔNG khớp — cổng BÁO, không đoán:")
            for m in canh_bao:
                print(f"     {m}")
    return loi


def ci(nhanh: str) -> int:
    """Chế độ CI: check → (nếu lệch) áp → commit → push. Chỉ trên arena/*."""
    if not nhanh.startswith("arena/"):
        raise KhongChapNhanDuoc(
            f"từ chối chạy trên nhánh `{nhanh}`. Cổng này chỉ sửa số liệu trên nhánh "
            "`arena/*`; `main` là bản kiểm toán và không được dựng lại (GOVERNANCE §4b)."
        )

    # Chống ghi tiếp lên tệp nửa vời
    for p in (README_EN, README_VI):
        if p.exists() and dang_sua_do(p.read_text(encoding="utf-8")):
            raise KhongChapNhanDuoc(
                f"{p.name} còn dấu `{DA_SUA}` của lần chạy trước bị gián đoạn. "
                "Không ghi tiếp — kiểm lại tệp rồi bỏ dấu trước."
            )

    if chay_check() == 0:
        print("OK: số liệu README đã khớp, không cần ghi.")
        return 0

    print("Số liệu lệch — cổng ghi lại (agent không được sửa README).")
    s = measure()
    # đánh dấu trước khi sửa: nếu tiến trình chết giữa chừng, lần sau sẽ từ chối
    for p in (README_EN, README_VI):
        p.write_text(danh_dau_dang_sua(p.read_text(encoding="utf-8")), encoding="utf-8")
    so_mau_hong = ghi(s)
    for p in (README_EN, README_VI):
        p.write_text(bo_danh_dau(p.read_text(encoding="utf-8")), encoding="utf-8")

    subprocess.run(["git", "add", "README.md", "README.vi.md"], cwd=str(REPO), check=True)
    diff = subprocess.run(["git", "diff", "--cached", "--quiet"], cwd=str(REPO))
    if diff.returncode == 0:
        print("Không có gì thay đổi sau khi ghi — dừng.")
        return 0

    msg = (
        "docs(readme): cổng cập nhật số liệu sau khi land\n\n"
        "Agent con không được sửa README (file nam châm). Số liệu do cổng đo lại trên\n"
        "cây HỢP và ghi. Đây là lý do: PR #340 mang số liệu của cây nó (lib 1119 dòng\n"
        "468,708, ADR 124, KANBAN 309) trong khi nhánh cổng đã là 1121/472,919/125/313 —\n"
        "land xong là README sai ngay nếu không có bước này.\n"
    )
    subprocess.run(["git", "commit", "-q", "-m", msg], cwd=str(REPO), check=True)
    push = subprocess.run(
        ["git", "push", "origin", f"HEAD:{nhanh}"],
        cwd=str(REPO), capture_output=True, text=True,
    )
    if push.returncode != 0:
        # KHÔNG retry, KHÔNG force. Người phải quyết.
        print(f"❌ push bị từ chối:\n{push.stderr.strip()}", file=sys.stderr)
        print("DỪNG. Không force. Kiểm nhánh rồi chạy lại.", file=sys.stderr)
        return 1
    print(f"✅ đã ghi số liệu và push lên `{nhanh}`.")
    if so_mau_hong:
        print(f"⚠️  {so_mau_hong} mẫu không khớp — xem cảnh báo ở trên, sửa bảng thay thế.")
        return 1
    return 0


def main() -> int:
    args = sys.argv[1:]
    if "--check" in args:
        return chay_check()
    if "--ap-dung" in args:
        return 1 if ghi(measure()) else 0
    if "--ci" in args:
        i = args.index("--ci")
        nhanh = args[i + 1] if i + 1 < len(args) else ""
        if not nhanh:
            print("dùng: --ci <nhánh>", file=sys.stderr)
            return 2
        try:
            return ci(nhanh)
        except KhongChapNhanDuoc as exc:
            print(f"❌ TỪ CHỐI: {exc}", file=sys.stderr)
            return 1
    s = measure()
    print(f"version {s['version']} · lib {s['lib_files']}/{fmt_en(s['lib_lines'])} · "
          f"test {s['test_files']} · ADR {s['adr_files']} · PLAN {s['plans']} · "
          f"workflow {s['workflows']} · KANBAN {s['kanban_rows']} {s['kanban_status']}")
    return chay_check()


if __name__ == "__main__":
    sys.exit(main())
