#!/usr/bin/env python3
"""GLASS-TAB-001 — di cư màu tab cũ sang bảng TabPalette, theo CHỦ SỞ HỮU.

Vì sao cần script thay vì sed: sáu mã hex cũ không cùng một nghĩa. `#6C63FF`
xuất hiện ở ba vai khác nhau — màu của tab Nghe, màu nút hành động chung, và
màu "đang chọn" của chip. `sed` mù sẽ biến cả ba thành một, rồi lại đẻ ra
đúng cái lỗi đang muốn dọn.

Cách làm:
  1. Đoạn mã thuộc thư mục của tab nào ⇒ nhận màu tab đó.
  2. Màu trạng thái (đỏ/xanh lá/vàng cảnh báo) ⇒ AppColors.danger/success/warning.
  3. Còn lại (bề mặt toàn cục: settings, AB loop dùng chung) ⇒ jade.

Dùng:
    python3 tool/migrate_tab_colors.py                # chạy thật
    python3 tool/migrate_tab_colors.py --dry-run      # chỉ in kế hoạch
    python3 tool/migrate_tab_colors.py --report       # in bảng phân bổ
"""

from __future__ import annotations

import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

#: Sáu mã hex cũ cần di cư. Đây là danh sách ĐÓNG — màu mới thêm không có
#: trong đây thì để cổng `check_screaming` bắt, không đoán hộ.
OLD_HEX = {
    "6C63FF",  # accentPrimary / accentListen — tím lam
    "2196F3",  # accentRead — xanh dương
    "26C6DA",  # accentWrite — xanh ngọc lam
    "FFB300",  # accentUnderstand / warning — vàng hổ phách
    "4CAF50",  # accentRemember — xanh lá
    "B388FF",  # accentSpeak — tím nhạt
}

#: (tiền tố đường dẫn, chủ sở hữu). Thứ tự quan trọng: khớp trước thắng.
OWNERS: list[tuple[str, str]] = [
    ("lib/screens/read_mode/", "read"),
    ("lib/features/pdf_reader/", "read"),
    ("lib/features/web_reader/", "read"),
    ("lib/features/grammar/", "read"),
    ("lib/features/dictionary/", "read"),
    ("lib/features/ocr/", "read"),
    ("lib/features/tipitaka/", "read"),
    ("lib/screens/tools/word_list/", "read"),
    ("lib/screens/tools/youglish/", "read"),
    ("lib/screens/listen_mode/", "listen"),
    ("lib/features/youtube/", "listen"),
    ("lib/features/shadowing/", "listen"),
    ("lib/features/cabin/", "listen"),
    ("lib/screens/tools/sound_list/", "listen"),
    ("lib/features/learn_by_heart/", "remember"),
    ("lib/features/understand_mode/", "understand"),
]

#: Mỗi chủ sở hữu → biểu thức Dart thay thế.
OWNER_COLOR = {
    "home": "TabPalette.home.color",
    "listen": "TabPalette.listen.color",
    "read": "TabPalette.read.color",
    "understand": "TabPalette.understand.color",
    "remember": "TabPalette.remember.color",
    "global": "AppColors.jade",
}

#: Màu nào là MÀU TAB, màu nào là MÀU TRẠNG THÁI.
#:
#: `#4CAF50` là cái bẫy: ở tab Nhớ nó là màu tab, nhưng ở màn Đọc nó là dấu
#: "đã lưu / thành công". Đổi nó thành tím của tab Đọc thì mất nghĩa. Vì vậy
#: nó chỉ được đổi khi thư mục chủ là Nhớ; nơi khác giữ nguyên và để cổng
#: `check_screaming` nhắc dần.
MEANING: dict[str, set[str]] = {
    # Tím lam / xanh dương / ngọc lam / tím nhạt: trong màn nào cũng là màu
    # "của tab này", không mang nghĩa trạng thái.
    "6C63FF": {"*"},
    "2196F3": {"*"},
    "26C6DA": {"*"},
    "B388FF": {"*"},
    # Xanh lá chỉ là màu tab ở tab Nhớ.
    "4CAF50": {"remember"},
}
TAB_MEANING_HEX = set(MEANING)

CODEX = re.compile(r"Color\(0x[Ff][Ff]([0-9A-Fa-f]{6})\)")


def owner_of(rel: str) -> str:
    for prefix, owner in OWNERS:
        if rel.startswith(prefix):
            return owner
    return "global"


def migrate(dry_run: bool) -> int:
    changes: Counter[str] = Counter()
    per_file: Counter[str] = Counter()
    unchanged: Counter[str] = Counter()

    for f in sorted((ROOT / "lib").rglob("*.dart")):
        rel = f.relative_to(ROOT).as_posix()
        if rel.startswith("lib/core/theme/"):
            continue
        owner = owner_of(rel)
        replacement = OWNER_COLOR[owner]
        text = f.read_text(encoding="utf-8")
        out_lines = []
        touched = 0

        for line in text.splitlines(keepends=True):
            stripped = line.lstrip()
            if stripped.startswith("//") or "design-lint:ignore" in line:
                out_lines.append(line)
                continue

            def sub(m: re.Match) -> str:
                nonlocal touched
                hexv = m.group(1).upper()
                if hexv not in OLD_HEX:
                    return m.group(0)
                if hexv not in TAB_MEANING_HEX:
                    unchanged[hexv] += 1
                    return m.group(0)
                allowed = MEANING[hexv]
                if "*" not in allowed and owner not in allowed:
                    unchanged[hexv] += 1
                    return m.group(0)
                touched += 1
                changes[hexv] += 1
                return replacement

            out_lines.append(CODEX.sub(sub, line))

        if touched:
            per_file[rel] = touched
            if not dry_run:
                f.write_text("".join(out_lines), encoding="utf-8")

    print(f"{'[dry-run] ' if dry_run else ''}đã đổi {sum(changes.values())} chỗ "
          f"trong {len(per_file)} file")
    for hexv, n in changes.most_common():
        print(f"  #{hexv} → {n} chỗ")
    if unchanged:
        print("\nĐể lại (màu trạng thái, không phải màu tab):")
        for hexv, n in unchanged.most_common():
            print(f"  #{hexv} → {n} chỗ")
    return 0


def report() -> int:
    """In bảng phân bổ trước khi đổi — để biết mình đang làm gì."""
    by_owner: Counter[str] = Counter()
    by_owner_hex: Counter[tuple[str, str]] = Counter()
    for f in sorted((ROOT / "lib").rglob("*.dart")):
        rel = f.relative_to(ROOT).as_posix()
        if rel.startswith("lib/core/theme/"):
            continue
        owner = owner_of(rel)
        for line in f.read_text(errors="ignore").splitlines():
            if line.lstrip().startswith("//"):
                continue
            for m in CODEX.finditer(line):
                hexv = m.group(1).upper()
                if hexv in TAB_MEANING_HEX:
                    by_owner[owner] += 1
                    by_owner_hex[(owner, hexv)] += 1
    print("Phân bổ màu tab cũ theo chủ sở hữu:")
    for owner, n in by_owner.most_common():
        detail = ", ".join(
            f"#{h}×{c}" for (o, h), c in by_owner_hex.items() if o == owner
        )
        print(f"  {owner:11s} {n:4d}  ({detail})")
    print(f"\nTổng: {sum(by_owner.values())} chỗ")
    return 0


def main() -> int:
    if "--report" in sys.argv:
        return report()
    return migrate(dry_run="--dry-run" in sys.argv)


if __name__ == "__main__":
    sys.exit(main())
