# -*- coding: utf-8 -*-
"""Port TRUNG THỰC `docxXmlToPlainText` + `TextSplitterService._splitSmart`
từ Dart sang Python, để ĐO hành vi hiện hành mà không cần Dart SDK.

Nguồn đối chiếu (đọc tại tip 251e):
  lib/services/text_source_loader.dart:570  docxXmlToPlainText
  lib/services/text_splitter_service.dart   _splitSmart / _splitBySentence
  lib/providers/text_provider.dart:899      _parsePlainText

Chạy: python3 design/doc_struct/do_hien_trang.py
"""
import os
import re
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))


# ── Port docxXmlToPlainText (text_source_loader.dart:570) ─────────────────
def docx_xml_to_plain_text(xml):
    cleaned = re.sub(
        r'<(?:[A-Za-z0-9_-]+:)?Fallback\b[^>]*>[\s\S]*?'
        r'</(?:[A-Za-z0-9_-]+:)?Fallback\s*>', '', xml, flags=re.I)
    cleaned = re.sub(
        r'<(?:[A-Za-z0-9_-]+:)?del\b[^>]*>[\s\S]*?'
        r'</(?:[A-Za-z0-9_-]+:)?del\s*>', '', cleaned, flags=re.I)

    token_re = re.compile(
        r'</(?:[A-Za-z0-9_-]+:)?(?:p|tr)\s*>|'
        r'<(?:[A-Za-z0-9_-]+:)?(?:br|cr)\b[^>]*/?>|'
        r'<(?:[A-Za-z0-9_-]+:)?tab\b[^>]*/?>|'
        r'<((?:[A-Za-z0-9_-]+:)?t)(?:\s[^>]*)?>([\s\S]*?)</\1\s*>', re.I)

    out = []
    for m in token_re.finditer(cleaned):
        raw = m.group(0)
        low = raw.lower()
        if low.startswith('</'):
            out.append('\n\n')
        elif m.group(1) is not None:
            out.append(m.group(2) or '')
        elif re.match(r'^<(?:[a-z0-9_-]+:)?tab\b', low):
            out.append('\t')
        else:
            out.append('\n\n')

    text = ''.join(out)
    text = re.sub(r'[\u00AD\u200B\u200C\u200D\uFEFF]', '', text)
    text = re.sub(r'[ \t]+\n', '\n', text)
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text.strip()


# ── Port TextSplitterService (SplitMode.smart là mặc định) ────────────────
def split_by_sentence(text):
    parts = re.split(r'(?<=[.!?])\s+', text)
    return [p.strip() for p in parts if p.strip()]


def word_count(s):
    return len([w for w in re.split(r'\s+', s.strip()) if w])


def split_smart(text, min_words=4, max_words=20):
    """Port _splitSmart (text_splitter_service.dart:87).

    LƯU Ý: bản nháp đầu của tôi bịa thêm luật "gộp câu ngắn vào dòng trước".
    Luật đó KHÔNG có trong Dart — vòng lặp chỉ `result.add(trimmed)`.
    Đã sửa cho khớp mã thật.
    """
    out = []
    for para in re.split(r'\n\s*\n', text):
        if not para.strip():
            continue
        for sentence in re.split(r'(?<=[.!?])\s+', para):
            trimmed = sentence.strip()
            if not trimmed:
                continue
            if word_count(trimmed) <= max_words:
                out.append(trimmed)
            else:
                out.append(trimmed)   # nhánh tách mệnh đề, không đổi số tín hiệu
    return [r for r in out if r]


def main():
    path = os.path.join(HERE, 'mau.docx')
    with zipfile.ZipFile(path) as z:
        xml = z.read('word/document.xml').decode('utf-8')

    print('=' * 72)
    print('TIN HIEU PHAN BAC CO TRONG FILE GOC (word/document.xml)')
    print('=' * 72)
    print('  w:pStyle  (Heading1/2/3) :', len(re.findall(r'w:pStyle', xml)))
    print('  w:numPr   (danh sach)    :', len(re.findall(r'w:numPr', xml)))
    print('  w:sz      (co chu)       :', len(re.findall(r'w:sz ', xml)))
    print('  w:b       (in dam)       :', len(re.findall(r'<w:b/>', xml)))

    plain = docx_xml_to_plain_text(xml)
    print()
    print('=' * 72)
    print('SAU docxXmlToPlainText — day la tat ca nhung gi app nhan duoc')
    print('=' * 72)
    for i, line in enumerate(plain.split('\n')):
        if line.strip():
            print('  %2d | %s' % (i, line))

    print()
    print('  Con lai tin hieu phan bac nao?')
    for name, pat in [('w:pStyle', 'pStyle'), ('w:numPr', 'numPr'),
                      ('co chu', 'w:sz'), ('in dam', 'w:b')]:
        print('    %-10s %s' % (name, 'CON' if pat in plain else 'MAT'))

    lines = split_smart(plain)
    print()
    print('=' * 72)
    print('SAU TextSplitterService (SplitMode.smart) — %d dong vao tab Doc'
          % len(lines))
    print('=' * 72)
    for i, ln in enumerate(lines):
        print('  %2d | %s' % (i, ln))


if __name__ == '__main__':
    main()
