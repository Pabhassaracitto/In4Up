# -*- coding: utf-8 -*-
"""Sinh .docx mẫu ĐÚNG chuẩn OOXML để đo bộ trích xuất hiện hành.

Chứa đủ bốn kiểu phân bậc gặp trong thực tế:
  1. Heading 1/2/3 bằng w:pStyle (cách người soạn đúng chuẩn).
  2. Danh sách nhiều cấp bằng w:numPr/w:ilvl.
  3. "Giả heading": KHÔNG dùng Style, chỉ phóng to + in đậm (rất phổ biến).
  4. Đoạn thân bài bình thường.
"""
import os
import zipfile

W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'


def para(text, style=None, numid=None, ilvl=None, sz=None, bold=False):
    """Một <w:p>. sz tính theo half-point (sz=40 ⇒ 20pt)."""
    props = ''
    if style:
        props += '<w:pStyle w:val="%s"/>' % style
    if numid is not None:
        props += ('<w:numPr><w:ilvl w:val="%d"/>'
                  '<w:numId w:val="%d"/></w:numPr>' % (ilvl, numid))
    rpr = ''
    if sz or bold:
        rpr = ('<w:rPr>' + ('<w:b/>' if bold else '')
               + ('<w:sz w:val="%s"/>' % sz if sz else '') + '</w:rPr>')
    ppr = '<w:pPr>%s%s</w:pPr>' % (props, rpr)
    return ('<w:p>%s<w:r>%s<w:t xml:space="preserve">%s</w:t></w:r></w:p>'
            % (ppr, rpr, text))


BODY_PARTS = [
    para('Chuong 1: Nen mong', style='Heading1'),
    para('Doan mo dau cua chuong, dai vua phai de lam than bai.'),
    para('1.1 Khai niem co ban', style='Heading2'),
    para('Noi dung cua muc nho thu nhat.'),
    para('Diem thu nhat', numid=1, ilvl=0),
    para('Diem con cua diem thu nhat', numid=1, ilvl=1),
    para('1.2 Vi du ap dung', style='Heading2'),
    para('Phan vi du minh hoa.'),
    para('Chi tiet ky thuat', style='Heading3'),
    para('Mo ta chi tiet.'),
    para('PHU LUC A', sz='40', bold=True),   # giả heading: chỉ to + đậm
    para('Noi dung phu luc.'),
]

DOCUMENT_XML = (
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<w:document xmlns:w="%s"><w:body>%s</w:body></w:document>'
    % (W, ''.join(BODY_PARTS))
)

CONTENT_TYPES = (
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/word/document.xml" ContentType="application/vnd.'
    'openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
    '</Types>'
)

RELS = (
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
    'relationships"><Relationship Id="rId1" Type="http://schemas.'
    'openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
    'Target="word/document.xml"/></Relationships>'
)


def main():
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mau.docx')
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml', CONTENT_TYPES)
        z.writestr('_rels/.rels', RELS)
        z.writestr('word/document.xml', DOCUMENT_XML)
    print('tao %s (%d bytes, %d doan)' % (out, os.path.getsize(out),
                                          len(BODY_PARTS)))


if __name__ == '__main__':
    main()
