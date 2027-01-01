#!/usr/bin/env python3
"""Cổng KHỚP LỆNH — máy kiểm mã việc giữa prompt, AGENT-SYNC và KANBAN.

Vì sao có file này: `docs/project/MA-VIEC-KHOP-LENH.md` quy định mỗi việc có MỘT
mã dạng `<VÙNG>-<SỐ>-<VIỆC>`, xuất hiện giống hệt từng ký tự ở nhiều nơi. Trước
bản này, "chống mã trùng" chỉ là một dòng `grep` chép trong tài liệu — không ai
chạy, nên ba tháng sau bị bỏ qua đúng lúc cần nhất. Đây là bản máy kiểm.

Nối vào `app_analyze.yml` (phương án A): job đó chạy trên MỌI push `arena/**` +
`main` và đã đọc `docs/**`, nên cổng không thể "lọt im lặng" khi thợ chỉ sửa code.
`docs_stats_guard.yml` thì KHÔNG phù hợp: nó chỉ chạy khi đổi docs/tool, nên thợ
sửa `lib/**` mà quên khai báo sẽ đi qua mà không ai biết.

Cách dùng:
    python3 tool/ma_viec_guard.py --check     # cổng CI: sai ⇒ exit 1
    python3 tool/ma_viec_guard.py             # in bảng tổng hợp, luôn exit 0
    python3 tool/ma_viec_guard.py --verbose   # in cả mã hợp lệ
    python3 tool/ma_viec_guard.py --pr        # kiểm DANH TÍNH PR (thân PR khai đúng mã + nhánh)

5 phép kiểm (đặc tả ở mục 6 của MA-VIEC-KHOP-LENH.md):

1. MÃ TRÙNG      — cùng mã ở ≥2 dòng khác nhau trong bảng AGENT-SYNC ⇒ ĐỎ.
2. MÃ MỒ CÔI     — mã có ở AGENT-SYNC nhưng không có trong file prompt ⇒ VÀNG.
3. PROMPT LỆCH   — tiêu đề `# <MÃ> —` phải khớp dòng `**Mã việc:** \\`<MÃ>\\`` ⇒ ĐỎ.
4. THIẾU BƯỚC 0  — mỗi khối prompt phải có `EM NHẬN` (luật xưng danh) ⇒ ĐỎ.
5. MÃ SAI DẠNG   — phải khớp regex vùng ⇒ ĐỎ.
6. NHÁNH KHAI    — cột `Nhánh` trong AGENT-SYNC phải trùng nhánh THẬT mà CI đang
                   chạy (`GITHUB_HEAD_REF` khi PR, `GITHUB_REF_NAME` khi push)
                   ⇒ ĐỎ. Học từ MicroView (2026-08-21): người không phải đối
                   chiếu tay nữa. Dòng còn `*(chưa cấp)*` thì bỏ qua — chưa cấp
                   nhánh là hợp lệ.

Nguyên tắc: KHÔNG BAO GIỜ đoán. File thiếu ⇒ cảnh báo rõ, không tự tạo, không
làm đỏ oan (nhiều nhánh chưa có file prompt — chúng phải xanh).
"""

from __future__ import annotations

import argparse
import os
import re
import sys
import unicodedata
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent

AGENT_SYNC = REPO / "docs/project/AGENT-SYNC.md"
PROMPT_GLOB = "docs/Bangiao/PROMPT-*.md"
KANBAN = REPO / "docs/project/KANBAN.md"

# Vùng hợp lệ — mở rộng được, nhưng phải có ý thức: thêm vùng là thêm chỗ để mã
# rác lọt. Giữ đúng các vùng đang có thật trong repo.
VALID_AREAS = {
    "TTS", "AI", "WEB", "DICT", "PSRC", "READ", "VOCAB", "DHRM", "MLKIT",
    "ZIPFORMER", "PIPER", "PRON", "XLAT", "OCR", "SARA", "I18N", "REL",
    "WIN", "CI", "TPI", "TIPI", "LHB", "MAIN", "ISSUE", "AUDIT", "CABIN",
    "ORCH", "NARROW", "SAVE", "VIENEU", "INTEGRATE", "SIGN", "DPD", "PARAKEET",
    "STREAM", "KARAOKE", "MERGE", "PLAN", "I4U", "LISTEN", "SAFE", "GLIB",
    "SYNC",  # THƯ-27 SYNC-OFFLINE-AUDIT-001 do HUB cấp.
    "PDF",  # THƯ-26 PDF-SPEECH-AUDIT-001 do HUB cấp.
    # THU-30 (MEMORY-REVIEW-AUDIT-001): HUB cấp mã việc mới cho lane Nhớ/SRS
    # — đăng ký vùng `MEMORY` theo đúng mục 'Bảng quyết định' của cổng.
    "MEMORY",
    # SHELL-LANDING-001 (THƯ-22): repo đã dùng mã vùng SHELL từ trước
    # (SHELL-001, SHELL-GEAR-001, SHELL-MINI-002 trong lib/ + test/) nên thiếu
    # vùng này là danh sách cũ, không phải mã rác. Thiếu nó ⇒ THƯ-22 không nhánh
    # nào xanh được (phép 5 ĐỎ ⇒ job App Analyze dừng trước khi cài Flutter).
    "SHELL",
    "SHERPA",  # THƯ-44 SHERPA-CLONE-001 do HUB cấp.
    # THƯ-37 (READER-EPUB-001): HUB cấp mã việc cho lane đọc EPUB — đăng ký
    # vùng `READER` theo đúng chỉ dẫn của cổng ("thêm vùng phải sửa chính
    # cổng này"), như tiền lệ MEMORY ở PR #382. HUB yêu cầu sửa cổng danh
    # tính PR đỏ tại phản hồi nghiệm thu vòng 1 trên #387 (2026-12-25).
    "READER",
}

# Hai dạng mã việc ĐỀU hợp lệ trong repo này (đã có sẵn cả hai từ trước):
#   (1) <VÙNG>-<SỐ>-<VIỆC>   vd TTS-001-VOICE-FOLDER   ← dạng giao thức mới
#   (2) <VÙNG>-<CHỮ>-<SỐ>    vd NARROW-OVERFLOW-001, MLKIT-LANG-001, ORCH-001
# Dạng (2) từng làm cổng "mù": mã hợp lệ bị bỏ qua im lặng, tức cổng báo "0 lỗi"
# trong khi nó KHÔNG HỀ KIỂM 4 mã đó. Đây là đúng kiểu "cổng giả" mà skill
# multi-agent-gate-protocol cảnh báo.
CODE_RE = re.compile(
    r"\b([A-Z][A-Z0-9]{1,9})-(\d{2,4})-([A-Z0-9][A-Z0-9-]*[A-Z0-9])\b"
    r"|\b([A-Z][A-Z0-9]{1,9})-([A-Z][A-Z0-9]*(?:-[A-Z0-9]+)*)-(\d{2,4})\b"
)

# Mã KHÔNG phải mã việc: ADR/PLAN là số hiệu tài liệu, PR là số pull request.
IGNORED_PREFIXES = {"ADR", "PLAN", "PR"}

RED = "ĐỎ"
YELLOW = "VÀNG"

# Giá trị cột `Nhánh` khi chưa cấp nhánh — KHÔNG phải lỗi.
UNASSIGNED = {"", "—", "-", "*(chưa cấp)*", "chưa cấp", "n/a"}

# Câu khai danh tính trong THÂN PR. Chỉ nhận đúng dạng này, và chỉ đọc thân của
# CHÍNH PR đang kiểm — không quét log agent. Lý do: log cũ của agent khác nằm
# trong merge tree sẽ làm PR mới đỏ oan (lỗi MicroGems đã gặp và đã bỏ, THƯ 3).
PR_CLAIM_RE = re.compile(
    r"CON\s+NH\u1eacN\s+`?([A-Za-z0-9][A-Za-z0-9-]*)`?\s*[\u2014\u2013-]+\s*"
    r"nh[aá]nh\s+`?([A-Za-z0-9._/-]+)`?",
    re.IGNORECASE,
)


class Finding:
    def __init__(self, level: str, check: str, where: str, message: str) -> None:
        self.level = level
        self.check = check
        self.where = where
        self.message = message

    def __str__(self) -> str:
        icon = "❌" if self.level == RED else "⚠️ "
        return f"{icon} [{self.check}] {self.where}: {self.message}"


def is_valid_code(code: str) -> bool:
    """Mã đúng một trong hai dạng, với VÙNG nằm trong danh sách cho phép."""
    match = CODE_RE.fullmatch(code)
    if not match:
        return False
    area = match.group(1) or match.group(4)
    return area in VALID_AREAS


def code_area(code: str) -> str:
    match = CODE_RE.fullmatch(code)
    if not match:
        return ""
    return match.group(1) or match.group(4)


def normalize_codes(text: str) -> list[str]:
    """Rút mọi mã việc trong một chuỗi, chuẩn hoá về `<VÙNG>-...`."""
    out: list[str] = []
    for m in CODE_RE.finditer(text):
        code = m.group(0).strip()
        # Regex mới có thể khớp chuỗi rác kiểu "--" (vùng rỗng). Bỏ mọi mã
        # không có chữ/số thật ở vùng.
        if not code or not re.search(r"[A-Z]", code.split("-")[0] or ""):
            continue
        if code_area(code) in IGNORED_PREFIXES:
            continue
        if not is_valid_code(code):
            continue
        out.append(code)
    return out


def first_cell(row: str) -> str:
    """Ô đầu tiên của một dòng bảng markdown (đã bỏ dấu ` và khoảng trắng)."""
    parts = row.split("|")
    if len(parts) < 3:
        return ""
    return parts[1].strip().strip("`").strip()


def read_text(path: Path, findings: list[Finding], check: str) -> str | None:
    if not path.exists():
        findings.append(
            Finding(YELLOW, check, str(path.relative_to(REPO)), "file không tồn tại trên nhánh này — bỏ qua phép kiểm")
        )
        return None
    try:
        return path.read_text(encoding="utf-8")
    except OSError as exc:  # pragma: no cover - chỉ khi file bị khoá/hỏng
        findings.append(Finding(YELLOW, check, str(path.relative_to(REPO)), f"không đọc được: {exc}"))
        return None


def collect_prompt_codes(findings: list[Finding]) -> dict[str, str]:
    """Mã việc khai báo trong các file prompt → đường dẫn file.

    Một khối prompt bắt đầu bằng tiêu đề `# <MÃ> — …`. Ta lấy mã từ tiêu đề và
    kiểm luôn dòng `**Mã việc:**` bên dưới + luật xưng danh `EM NHẬN`.
    """
    codes: dict[str, str] = {}
    files = sorted(REPO.glob(PROMPT_GLOB))
    if not files:
        findings.append(
            Finding(YELLOW, "PROMPT", PROMPT_GLOB, "không có file prompt nào — bỏ qua phép kiểm prompt")
        )
        return codes

    for path in files:
        text = read_text(path, findings, "PROMPT")
        if text is None:
            continue
        rel = str(path.relative_to(REPO))

        # Tách theo tiêu đề cấp 1: "# MÃ — mô tả".
        blocks = re.split(r"(?m)^#\s+", text)
        for block in blocks[1:]:
            heading, _, body = block.partition("\n")
            # KANBAN/README có thể lọt vào nếu file prompt nhúng trích dẫn; chỉ
            # nhận khối có tiêu đề bắt đầu bằng một mã đúng dạng.
            head_code = heading.strip().split()[0].strip("`") if heading.strip() else ""
            if not is_valid_code(head_code):
                continue
            if head_code in codes and codes[head_code] != rel:
                findings.append(
                    Finding(RED, "MÃ TRÙNG", rel, f"mã `{head_code}` cũng khai báo ở {codes[head_code]}")
                )
            codes.setdefault(head_code, rel)

            # 3. dòng khai báo mã phải khớp tiêu đề.
            declared = re.search(r"\*\*Mã việc:\*\*\s*`([^`]+)`", body)
            if not declared:
                findings.append(
                    Finding(RED, "PROMPT LỆCH", rel, f"khối `{head_code}` thiếu dòng khai báo `**Mã việc:**`")
                )
            elif declared.group(1).strip() != head_code:
                findings.append(
                    Finding(
                        RED,
                        "PROMPT LỆCH",
                        rel,
                        f"tiêu đề `{head_code}` nhưng khai báo `{declared.group(1).strip()}` — sai một ký tự là hỏng khớp lệnh",
                    )
                )

            # 4. luật xưng danh.
            if "EM NHẬN" not in body:
                findings.append(
                    Finding(
                        RED,
                        "THIẾU BƯỚC 0",
                        rel,
                        f"khối `{head_code}` không có câu xưng danh `EM NHẬN` ⇒ thợ sẽ không khai nhánh",
                    )
                )
    return codes


def collect_agent_sync_rows(findings: list[Finding]) -> dict[str, list[int]]:
    """Mã việc → danh sách số dòng trong bảng AGENT-SYNC (chỉ cột đầu tiên)."""
    rows: dict[str, list[int]] = {}
    text = read_text(AGENT_SYNC, findings, "AGENT-SYNC")
    if text is None:
        return rows
    for lineno, line in enumerate(text.splitlines(), start=1):
        if not line.lstrip().startswith("|"):
            continue
        cell = first_cell(line)
        if not cell or cell.startswith("—") or cell.startswith("-"):
            continue  # dòng cũ chưa có mã, đã đánh dấu bằng "—"
        for full in normalize_codes(cell):
            rows.setdefault(full, []).append(lineno)
    return rows


def collect_kanban_codes(findings: list[Finding]) -> set[str]:
    """Mã việc có card trong KANBAN (bảng Tổng quan + danh sách mục lục)."""
    codes: set[str] = set()
    text = read_text(KANBAN, findings, "KANBAN")
    if text is None:
        return codes
    for line in text.splitlines():
        if not line.lstrip().startswith("|"):
            continue
        cell = first_cell(line)
        codes.update(normalize_codes(cell))
    return codes



def check_declared_branch(findings: list[Finding]) -> tuple[str | None, int]:
    """Phép 6 — cột `Nhánh` trong AGENT-SYNC phải trùng nhánh CI đang chạy.

    Nguồn "nhánh thật":
      * PR       → `GITHUB_HEAD_REF` (nhánh NGUỒN của PR). `GITHUB_REF_NAME` ở
                   context PR là `123/merge` nên KHÔNG dùng được.
      * push     → `GITHUB_REF_NAME` (đúng tên nhánh vừa push).
    Không có biến nào (chạy tay) ⇒ bỏ qua, không làm đỏ.

    Vì sao chỉ kiểm dòng ĐÃ CẤP nhánh: dòng `*(chưa cấp)*` là trạng thái hợp lệ
    (việc đã khai nhưng chưa giao), làm đỏ nó sẽ khiến cả đội tắt cổng.
    """
    actual = (
        os.environ.get("GITHUB_HEAD_REF", "").strip()
        or os.environ.get("GITHUB_REF_NAME", "").strip()
        or os.environ.get("PR_HEAD", "").strip()
    )
    if not actual:
        return None, 0

    # Mã việc của CHÍNH lần chạy này, đọc từ câu khai trong thân PR
    # (`CON NHẬN <MÃ> — nhánh <nhánh>`). Không có thì only-check-own là bất khả:
    # AGENT-SYNC là bảng dùng chung, không có cột nào nói "dòng này của ai".
    own: set[str] = set()
    for m in PR_CLAIM_RE.findall(os.environ.get("PR_BODY", "") or ""):
        own.add(m[0].strip())
    if not own:
        # Không biết dòng nào của mình ⇒ KHÔNG kiểm. Bắt tất cả các dòng trùng nhánh
        # CI là bắt điều không thể đúng (xem giải thích ở trên) — và cổng đỏ vô lý
        # sẽ bị bỏ qua, tệ hơn không có cổng.
        return None, 0

    # ⚠️ LỖ HỔNG THIẾT KẾ ĐO ĐƯỢC (2026-12-10, PR #349): cổng bắt MỌI dòng AGENT-SYNC
    # khai nhánh phải trùng nhánh CI đang chạy. Nhưng AGENT-SYNC là bảng DÙNG CHUNG:
    # trên nhánh của agent A luôn có dòng của agent B khai nhánh B ⇒ câu "mọi dòng
    # phải trùng nhánh này" không bao giờ đúng khi có ≥2 người làm song song. Kết quả:
    # MỌI PR của agent con đều đỏ ở phép này, vĩnh viễn, không liên quan tới code của
    # họ. Cổng đỏ vô lý = cổng bị bỏ qua (đúng câu tool/nam_cham.txt tự cảnh báo).
    #
    # Đo thật: repo đầy đủ, chạy `--check` trên nhánh đích ⇒ 0 ĐỎ. Cùng lệnh trên
    # nhánh PR (GITHUB_REF_NAME=arena/dict002-v2) ⇒ 1 ĐỎ "READ-GRAM-001 khai nhánh
    # arena/01a0251e-in4up nhưng CI đang chạy trên arena/dict002-v2" — dòng đó KHÔNG
    # phải của PR này.
    #
    # Luật đúng: chỉ kiểm dòng khai CHÍNH nhánh đang chạy. Dòng của người khác là
    # chuyện của nhánh họ, và nó sẽ được kiểm khi chính nhánh đó chạy CI.
    text = AGENT_SYNC.read_text(encoding="utf-8") if AGENT_SYNC.exists() else ""
    checked = 0
    for lineno, line in enumerate(text.splitlines(), start=1):
        if not line.lstrip().startswith("|"):
            continue
        cells = [c.strip() for c in line.split("|")]
        if len(cells) < 4:
            continue
        code = cells[1].strip("`").strip()
        if not code or not is_valid_code(code):
            continue
        declared = cells[2].strip().strip("`").strip()
        if declared.lower() in {u.lower() for u in UNASSIGNED}:
            continue  # chưa cấp nhánh — hợp lệ
        if code not in own:
            continue  # dòng của việc KHÁC — nhánh họ sẽ kiểm khi nhánh họ chạy
        checked += 1
        if declared != actual:
            findings.append(
                Finding(
                    RED,
                    "NHÁNH KHAI",
                    f"AGENT-SYNC.md:{lineno}",
                    f"`{code}` khai nhánh `{declared}` nhưng CI đang chạy trên "
                    f"`{actual}` — thợ đang làm trên nhánh khác nhánh đã khai, "
                    "nghiệm thu sẽ đóng nhầm nhánh",
                )
            )
    return actual, checked


def report_diffs(findings: list[Finding], codes_by_file: dict[str, str]) -> None:
    """Bảng đối chiếu 3 nơi — CHỈ in, không làm đỏ (chưa phải luật)."""
    if not codes_by_file:
        return
    kanban = collect_kanban_codes(findings)
    print("\nĐối chiếu 3 nơi (chỉ để nhìn, chưa bắt buộc):")
    print(f"  {'MÃ VIỆC':32} {'AGENT-SYNC':12} {'KANBAN':8} PROMPT")
    for code in sorted(codes_by_file):
        in_kanban = "có" if code in kanban else "—"
        print(f"  {code:32} {'xem dưới':12} {in_kanban:8} {Path(codes_by_file[code]).name}")
    del kanban


def run(check_only: bool, verbose: bool) -> int:
    findings: list[Finding] = []

    codes_by_file = collect_prompt_codes(findings)
    sync_rows = collect_agent_sync_rows(findings)

    # 1. MÃ TRÙNG — cùng mã ở ≥2 dòng trong bảng AGENT-SYNC.
    for code, lines in sorted(sync_rows.items()):
        if len(lines) > 1:
            findings.append(
                Finding(
                    RED,
                    "MÃ TRÙNG",
                    "docs/project/AGENT-SYNC.md",
                    f"`{code}` xuất hiện ở {len(lines)} dòng (dòng {', '.join(map(str, lines))}) — hai thợ có thể cùng nhận một việc",
                )
            )

    # 2. MÃ MỒ CÔI — có trong AGENT-SYNC nhưng không có trong file prompt.
    if codes_by_file:
        for code, lines in sorted(sync_rows.items()):
            if code not in codes_by_file:
                findings.append(
                    Finding(
                        YELLOW,
                        "MÃ MỒ CÔI",
                        "docs/project/AGENT-SYNC.md",
                        f"`{code}` (dòng {lines[0]}) không có trong file prompt — có thể là việc cũ đã xong",
                    )
                )

    # 5. MÃ SAI DẠNG — mã trong cột đầu AGENT-SYNC nhưng vùng không hợp lệ.
    text = AGENT_SYNC.read_text(encoding="utf-8") if AGENT_SYNC.exists() else ""
    for lineno, line in enumerate(text.splitlines(), start=1):
        if not line.lstrip().startswith("|"):
            continue
        cell = first_cell(line)
        for m in CODE_RE.finditer(cell):
            full = m.group(0).strip()
            if not full or not re.search(r"[A-Z]", full.split("-")[0] or ""):
                continue            # "--" hoặc rỗng: không phải mã
            area = m.group(1) or m.group(4) or ""
            if area in IGNORED_PREFIXES:
                continue
            if not is_valid_code(full):
                findings.append(
                    Finding(
                        RED,
                        "MÃ SAI DẠNG",
                        f"AGENT-SYNC.md:{lineno}",
                        f"`{full}` — vùng `{area}` không có trong VALID_AREAS; thêm vùng phải sửa chính cổng này",
                    )
                )

    # 6. NHÁNH KHAI — cột `Nhánh` phải trùng nhánh CI đang chạy.
    actual_branch, branch_rows = check_declared_branch(findings)

    if verbose:
        if actual_branch:
            print(f"Nhánh CI đang chạy: {actual_branch} · {branch_rows} dòng đã cấp nhánh được đối chiếu")
        else:
            print("Không có GITHUB_HEAD_REF/GITHUB_REF_NAME — bỏ qua phép kiểm nhánh khai")
        print("Mã việc khai báo trong prompt:")
        for code, path in sorted(codes_by_file.items()):
            print(f"  {code:32} {path}")
        print("\nMã việc trong bảng AGENT-SYNC:")
        for code, lines in sorted(sync_rows.items()):
            print(f"  {code:32} dòng {', '.join(map(str, lines))}")
        report_diffs(findings, codes_by_file)

    reds = [f for f in findings if f.level == RED]
    yellows = [f for f in findings if f.level == YELLOW]

    print()
    for finding in findings:
        print(finding)
    if not findings:
        print("✅ Không phát hiện gì.")

    print(
        f"\nTổng: {len(codes_by_file)} mã trong prompt · {len(sync_rows)} mã ở AGENT-SYNC "
        f"· {len(reds)} lỗi ĐỎ · {len(yellows)} cảnh báo VÀNG"
    )

    if reds:
        print("\nCách sửa: xem mục 'Bảng quyết định' + mục 6 trong docs/project/MA-VIEC-KHOP-LENH.md.")
        return 1 if check_only else 0
    print("OK: mã việc khớp lệnh (không trùng, đúng dạng, prompt có xưng danh"
          + (f", nhánh khai trùng nhánh thật `{actual_branch}`" if actual_branch else "")
          + ").")
    return 0


def check_pr_identity(body: str, head: str) -> list[Finding]:
    """Phép 7 — danh tính PR: thân PR phải khai đúng MỘT mã việc + ĐÚNG nhánh nguồn.

    Vì sao đọc THÂN PR chứ không quét log agent: log của agent khác nằm trong
    merge tree, quét nó sẽ làm PR mới đỏ oan. Câu khai trong thân PR luôn gắn
    với đúng một PR, nên không có chuyện đó (MicroGems THƯ 3, đã chạy thật với
    3 PR song song #5/#6/#7 — cả 3 xanh).

    Giá trị `body`/`head` do workflow truyền qua BIẾN MÔI TRƯỜNG, không nội suy
    `${{ }}` vào chuỗi lệnh — nội suy thẳng là lỗ hổng chèn lệnh qua thân PR.
    """
    findings: list[Finding] = []
    claims = PR_CLAIM_RE.findall(body or "")
    if not claims:
        findings.append(
            Finding(
                RED,
                "DANH TÍNH PR",
                "thân PR",
                "thiếu câu khai danh tính. Thêm vào thân PR: "
                'CON NHẬN `<MÃ VIỆC>` — nhánh `<nhánh>`',
            )
        )
        return findings
    if len(claims) > 1:
        codes = ", ".join(c[0] for c in claims)
        findings.append(
            Finding(
                RED,
                "DANH TÍNH PR",
                "thân PR",
                f"khai {len(claims)} lần ({codes}) — mỗi PR chỉ MỘT việc. "
                "Tách PR hoặc bỏ bớt câu khai.",
            )
        )
        return findings

    code, declared = claims[0]
    if not is_valid_code(code):
        findings.append(
            Finding(
                RED,
                "DANH TÍNH PR",
                "thân PR",
                f"`{code}` không phải mã việc hợp lệ (dạng `<VÙNG>-<SỐ>-<VIỆC>` hoặc "
                "`<VÙNG>-<CHỮ>-<SỐ>`, VÙNG phải có trong danh sách cho phép)",
            )
        )
    if head and declared != head:
        findings.append(
            Finding(
                RED,
                "DANH TÍNH PR",
                "thân PR",
                f"khai nhánh `{declared}` nhưng PR từ nhánh `{head}` — nghiệm thu sẽ "
                "đọc nhầm nhánh",
            )
        )
    return findings


def run_pr(body: str, head: str) -> int:
    """Chế độ `--pr`: chỉ kiểm danh tính PR, không đụng tới tệp trong repo."""
    for finding in check_pr_identity(body, head):
        print(finding)
    reds = check_pr_identity(body, head)
    if reds:
        print(f"\nTổng: {len(reds)} lỗi ĐỎ ở phần khai danh tính PR.")
        return 1
    print(f"OK: danh tính PR khớp lệnh (nhánh `{head}`)." if head else "OK: danh tính PR khớp lệnh.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Cổng kiểm mã việc khớp lệnh cho In4Up.")
    parser.add_argument("--check", action="store_true", help="exit 1 nếu có lỗi ĐỎ (dùng trong CI)")
    parser.add_argument("--verbose", action="store_true", help="in danh sách mã và bảng đối chiếu")
    parser.add_argument(
        "--pr",
        action="store_true",
        help="kiểm DANH TÍNH PR: đọc PR_BODY/PR_HEAD từ biến môi trường (dùng trong pr-identity.yml)",
    )
    args = parser.parse_args()
    if args.pr:
        return run_pr(os.environ.get("PR_BODY", ""), os.environ.get("PR_HEAD", "").strip())
    return run(args.check, args.verbose)


if __name__ == "__main__":
    sys.exit(main())
