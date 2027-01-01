// lib/features/sheets/sheets_grid_screen.dart
//
// PLAN-065 Phase 2 lát S4 — màn lưới `.xlsx` CHỈ-ĐỌC.
//
// Vì sao màn này không cần Document Engine: số đo spike ở
// `docs/plans/PLAN-065-S4-spike-xlsx.md` — shim không lộ API lưới nên Dart
// không đọc được ô qua engine. Lưới đọc bằng `XlsxDocument` (thuần Dart), nhờ
// đó lát không đụng Rust, không nới cổng tool, không đụng `pdf_geometry`.
//
// Phạm vi lát, tuyên bố bằng code:
//  * CHỈ-ĐỌC: trường nhập duy nhất là ô tìm kiếm; không menu ghi, không API
//    nào của reader sửa dữ liệu. Bảng HIỆN công thức chứ không nhập lại.
//  * Cuộn dọc + cuộn ngang, tìm trong lưới và nhảy tới ô khớp; địa chỉ ô
//    (kiểu A1, kèm tên sheet) hiện ở dòng vị trí.
//  * "Trích bảng thành văn bản" xuất đúng khuôn cố định (mỗi hàng một dòng,
//    ô nối TAB) vào đường chép sẵn có (clipboard) + callback cho tầng trên
//    nối vào đường học.
//  * Locator `kind=sheets` + địa chỉ ô: CHƯA ghi xuống Evidence ở lát này —
//    schema locator chưa có khóa địa chỉ ô (ghi nợ trong báo cáo lát). Màn
//    chỉ bắn vị trí qua [SheetsGridScreen.onCellSelected].
//
// Điểm mở file Office (sheet "cần engine pack", router nhập file) là việc của
// lát S5; màn này nhận đường dẫn tuyệt đối đã có.

import 'dart:async';

import 'package:flutter/material.dart' as material;
import 'package:flutter/services.dart';

import '../../core/language/localized_material.dart';
import '../../core/theme/app_colors.dart';
import 'services/xlsx_document.dart';
import 'services/xlsx_grid_opener.dart';

/// Kích thước ô lưới cố định: nhờ đó phép nhảy tới ô theo hàng/cột chính xác
/// mà không phải đo lại, và test không cần drag theo pixel (INV-5).
const double kSheetGridRowExtent = 34;
const double kSheetGridColumnExtent = 132;
const double kSheetGridHeaderExtent = 64;

/// Màn lưới chỉ-đọc của một workbook `.xlsx`.
///
/// [xlsxPath] phải là đường dẫn TUYỆT ĐỐI (điểm mở file của app chép file vào
/// thư mục bền vững trước khi tới đây); [opener] cho test thay bằng nguồn giả.
class SheetsGridScreen extends StatefulWidget {
  const SheetsGridScreen({
    super.key,
    required this.xlsxPath,
    this.opener,
    this.onExtractTable,
    this.onCellSelected,
  });

  final String xlsxPath;

  /// Cổng đọc workbook; null ⇒ đọc từ đĩa qua [openXlsxGridDocument].
  final SheetsGridOpener? opener;

  /// Nhận toàn bộ văn bản trích bảng (mỗi hàng một dòng, ô nối TAB) để tầng
  /// trên đưa vào đường học. Clipboard luôn được chép — đó là "đường chép
  /// sẵn có" mà lát này nối vào.
  final ValueChanged<String>? onExtractTable;

  /// Bắn mỗi lần chọn ô: (tên sheet, địa chỉ A1). Tầng trên dùng để neo vị trí
  /// nguồn khi schema locator có khóa địa chỉ ô.
  final void Function(String sheetName, String address)? onCellSelected;

  @override
  State<SheetsGridScreen> createState() => _SheetsGridScreenState();
}

class _SheetsGridScreenState extends State<SheetsGridScreen> {
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();
  final TextEditingController _search = TextEditingController();

  XlsxDocument? _doc;
  bool _loading = true;
  bool _unreadable = false;
  int _sheetIndex = 0;
  XlsxCell? _selected;
  List<XlsxCell> _hits = const <XlsxCell>[];
  Set<String> _hitKeys = const <String>{};
  int _hitIndex = -1;

  XlsxSheet? get _sheet {
    final sheets = _doc?.sheets;
    if (sheets == null || sheets.isEmpty) return null;
    return sheets[_sheetIndex.clamp(0, sheets.length - 1)];
  }

  bool get _hasQuery => _search.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void dispose() {
    _search.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final opener = widget.opener ?? openXlsxGridDocument;
    XlsxDocument? doc;
    try {
      doc = await opener(widget.xlsxPath);
    } on ArgumentError {
      // Path tương đối ⇒ coi như không mở được, nhất quán với engine.
      doc = null;
    }
    if (!mounted) return;
    setState(() {
      _doc = doc;
      _loading = false;
      _unreadable = doc == null || doc.sheets.isEmpty;
      _sheetIndex = 0;
      _selected = null;
      _hits = const <XlsxCell>[];
      _hitKeys = const <String>{};
      _hitIndex = -1;
    });
  }

  void _selectSheet(int index) {
    if (index == _sheetIndex) return;
    setState(() {
      _sheetIndex = index;
      _selected = null;
      _hits = const <XlsxCell>[];
      _hitKeys = const <String>{};
      _hitIndex = -1;
    });
    _search.clear();
    _jumpTo(0, 0);
  }

  /// Tìm trong lưới: kết quả theo thứ tự đọc, ô đầu được chọn và lưới nhảy tới.
  void _onQueryChanged(String query) {
    final sheet = _sheet;
    final hits = (sheet == null || query.trim().isEmpty)
        ? const <XlsxCell>[]
        : sheet.find(query);
    setState(() {
      _hits = hits;
      _hitKeys = {for (final cell in hits) '${cell.row}:${cell.col}'};
      _hitIndex = hits.isEmpty ? -1 : 0;
      _selected = hits.isEmpty ? _selected : hits.first;
    });
    if (hits.isNotEmpty) {
      _announceCell(sheet!.name, hits.first);
      _jumpTo(hits.first.row, hits.first.col);
    }
  }

  void _stepHit(int delta) {
    final hits = _hits;
    if (hits.isEmpty || _hitIndex < 0) return;
    final next = (_hitIndex + delta) % hits.length;
    final index = next < 0 ? next + hits.length : next;
    final cell = hits[index];
    setState(() {
      _hitIndex = index;
      _selected = cell;
    });
    _jumpTo(cell.row, cell.col);
    _announceCell(_sheet?.name ?? '', cell);
  }

  /// Nhảy lưới tới ô [row],[col] (0-based) bằng controller với offset tính từ
  /// kích thước ô đã ghim — không có thao tác drag pixel cố định nào.
  void _jumpTo(int row, int col) {
    if (!_vertical.hasClients || !_horizontal.hasClients) return;
    final y = kSheetGridRowExtent + row * kSheetGridRowExtent;
    final x = kSheetGridHeaderExtent + col * kSheetGridColumnExtent;
    _vertical.jumpTo(y - kSheetGridRowExtent / 2);
    _horizontal.jumpTo(x - kSheetGridColumnExtent / 2);
  }

  void _selectCell(int row, int col) {
    final sheet = _sheet;
    if (sheet == null) return;
    final cell = sheet.cellAt(row, col) ??
        XlsxCell(row: row, col: col, text: sheet.textAt(row, col));
    setState(() => _selected = cell);
    _announceCell(sheet.name, cell);
  }

  void _announceCell(String sheetName, XlsxCell cell) {
    widget.onCellSelected?.call(
      sheetName,
      _sheet?.qualifiedAddress(cell.row, cell.col) ?? cell.address,
    );
  }

  /// Trích bảng: khuôn cố định hàng-một-dòng, ô nối TAB → clipboard (đường
  /// chép sẵn có) + callback cho đường học. Không sửa gì ở nguồn.
  void _extractTable() {
    final sheet = _sheet;
    if (sheet == null) return;
    final text = sheet.tableText();
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // Nhãn tĩnh (i18n) + phần đo bằng số/ký hiệu trung lập — không nhét
          // số vào chuỗi dịch để tránh bị template chung của catalog nuốt.
          content: Row(
            children: [
              Expanded(child: Text(context.uiText('Đã chép bảng tính vào clipboard.'))),
              material.Text('${sheet.rows} × ${sheet.cols}'),
            ],
          ),
        ),
      );
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    widget.onExtractTable?.call(text);
  }

  void _copySelectedCell() {
    final cell = _selected;
    if (cell == null) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(context.uiText('Đã chép nội dung ô.'))),
      );
    unawaited(Clipboard.setData(ClipboardData(text: cell.text)));
  }

  @override
  Widget build(BuildContext context) {
    final sheet = _sheet;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: material.Text(
                _doc?.name ?? widget.xlsxPath,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            _readOnlyBadge(),
          ],
        ),
        actions: [
          if (sheet != null && (_doc?.sheets.length ?? 0) > 1) _sheetChooser(),
          IconButton(
            tooltip: context.uiText('Trích bảng thành văn bản'),
            icon: const Icon(Icons.article_outlined),
            onPressed: sheet == null ? null : _extractTable,
          ),
          IconButton(
            tooltip: context.uiText('Chép ô đang chọn'),
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: _selected == null ? null : _copySelectedCell,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _unreadable
              ? _stateMessage('Không đọc được file bảng tính này.', closable: true)
              : sheet == null || sheet.isEmpty
                  ? _stateMessage('Bảng tính trống.')
                  : Column(
                      children: [
                        _searchBar(),
                        if (sheet.truncated) _truncatedBanner(),
                        Expanded(child: _grid(sheet)),
                        _statusBar(sheet),
                      ],
                    ),
    );
  }

  Widget _readOnlyBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        context.uiText('Chỉ đọc'),
        style: const TextStyle(fontSize: 12),
      ),
    );
  }

  Widget _sheetChooser() {
    return PopupMenuButton<int>(
      tooltip: context.uiText('Chọn bảng tính'),
      initialValue: _sheetIndex,
      onSelected: _selectSheet,
      itemBuilder: (context) => [
        for (var i = 0; i < (_doc?.sheets.length ?? 0); i++)
          PopupMenuItem<int>(
            value: i,
            child: material.Text(
              _doc!.sheets[i].name.isEmpty
                  ? context.uiText('Bảng ${i + 1}')
                  : _doc!.sheets[i].name,
            ),
          ),
      ],
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('xlsx-search-field'),
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: context.uiText('Tìm trong lưới'),
                prefixIcon: const Icon(Icons.search, size: 20),
                border: const OutlineInputBorder(),
              ),
              onChanged: _onQueryChanged,
              onSubmitted: (_) => _stepHit(1),
            ),
          ),
          IconButton(
            tooltip: context.uiText('Kết quả trước'),
            icon: const Icon(Icons.expand_less),
            onPressed: _hits.isEmpty ? null : () => _stepHit(-1),
          ),
          IconButton(
            tooltip: context.uiText('Kết quả tiếp theo'),
            icon: const Icon(Icons.expand_more),
            onPressed: _hits.isEmpty ? null : () => _stepHit(1),
          ),
          SizedBox(width: 112, child: Text(_hitsLabel())),
        ],
      ),
    );
  }

  String _hitsLabel() {
    if (!_hasQuery) return '';
    if (_hits.isEmpty) return context.uiText('Không có kết quả');
    return context.uiText('Kết quả ${_hitIndex + 1} / ${_hits.length}');
  }

  Widget _truncatedBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Text(
        context.uiText(
          'Lưới chỉ hiển thị tối đa $kXlsxMaxRows hàng × $kXlsxMaxCols cột',
        ),
        style: const TextStyle(fontSize: 12),
      ),
    );
  }

  Widget _grid(XlsxSheet sheet) {
    final width =
        kSheetGridHeaderExtent + sheet.cols * kSheetGridColumnExtent;
    return SingleChildScrollView(
      key: const ValueKey('xlsx-grid-horizontal'),
      controller: _horizontal,
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: width,
        child: ListView.builder(
          key: const ValueKey('xlsx-grid-vertical'),
          controller: _vertical,
          itemExtent: kSheetGridRowExtent,
          itemCount: sheet.rows + 1,
          itemBuilder: (context, index) =>
              index == 0 ? _headerRow(sheet) : _dataRow(sheet, index - 1),
        ),
      ),
    );
  }

  Widget _headerRow(XlsxSheet sheet) {
    return SizedBox(
      height: kSheetGridRowExtent,
      child: Row(
        children: [
          SizedBox(
            width: kSheetGridHeaderExtent,
            child: _cellBox(
              text: _sheet?.name ?? '',
              emphasised: true,
              alignedRight: false,
              selected: false,
              matched: false,
              onTap: null,
            ),
          ),
          for (var col = 0; col < sheet.cols; col++)
            SizedBox(
              width: kSheetGridColumnExtent,
              child: _cellBox(
                text: xlsxColumnLabel(col),
                emphasised: true,
                alignedRight: false,
                selected: false,
                matched: false,
                onTap: null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _dataRow(XlsxSheet sheet, int row) {
    return SizedBox(
      height: kSheetGridRowExtent,
      child: Row(
        children: [
          SizedBox(
            width: kSheetGridHeaderExtent,
            child: _cellBox(
              text: '${row + 1}',
              emphasised: true,
              alignedRight: false,
              selected: false,
              matched: false,
              onTap: null,
            ),
          ),
          for (var col = 0; col < sheet.cols; col++)
            SizedBox(
              width: kSheetGridColumnExtent,
              child: _cellBox(
                text: sheet.textAt(row, col),
                emphasised: false,
                alignedRight: _looksNumeric(sheet.textAt(row, col)),
                selected: _selected?.row == row && _selected?.col == col,
                matched: _hitKeys.contains('$row:$col'),
                onTap: () => _selectCell(row, col),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cellBox({
    required String text,
    required bool emphasised,
    required bool alignedRight,
    required bool selected,
    required bool matched,
    required VoidCallback? onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    // Không dùng Color vật liệu trần: design_lint giữ ratchet màu, và lưới phải
    // đọc được trên nền tối của app ⇒ tô theo ColorScheme + token AppColors.
    final background = selected
        ? scheme.primary.withValues(alpha: 0.16)
        : matched
            ? AppColors.gold.withValues(alpha: 0.22)
            : emphasised
                ? scheme.surfaceContainerHighest
                : null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: kSheetGridRowExtent,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: background,
          border: Border(
            right: BorderSide(color: scheme.outlineVariant),
            bottom: BorderSide(color: scheme.outlineVariant),
          ),
        ),
        alignment:
            alignedRight ? Alignment.centerRight : Alignment.centerLeft,
        // Nội dung bảng là dữ liệu người dùng: vật liệu thô, không qua catalog
        // dịch (một ô trùng nhãn UI không được bị dịch thành nhãn khác).
        child: material.Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: alignedRight ? TextAlign.right : TextAlign.left,
          style: TextStyle(
            fontSize: 13,
            fontWeight: emphasised ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _statusBar(XlsxSheet? sheet) {
    final cell = _selected;
    return Container(
      key: const ValueKey('xlsx-status-bar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                cell == null
                    ? context.uiText('Chưa chọn ô nào')
                    : context.uiText('Ô đang chọn'),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(width: 8),
              if (cell != null && sheet != null)
                material.Text(
                  sheet.qualifiedAddress(cell.row, cell.col),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const Spacer(),
              if (cell != null)
                Flexible(child: material.Text(cell.text)),
            ],
          ),
          if (cell != null && cell.hasFormula)
            Row(
              children: [
                Text(
                  context.uiText('Công thức'),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(width: 8),
                Expanded(child: material.Text(cell.formulaDisplay)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _stateMessage(String message, {bool closable = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.uiText(message)),
            if (closable) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: Text(context.uiText('Đóng')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

bool _looksNumeric(String text) =>
    text.isNotEmpty && double.tryParse(text.replaceAll(',', '')) != null;
