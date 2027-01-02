// lib/features/pdf_reader/widgets/doc_tools_sheet.dart
//
// PLAN-065 Phase 1 (lát cắt 2) — sheet "Công cụ tài liệu" trong PDF
// reader, chạy Document Engine trên file (chỉ-đọc): thông tin tài liệu
// (doc_info) và trích văn bản từng trang/toàn bộ (text_extract) qua
// DocEngineToolsService ở tầng great_library.
//
// Kỷ luật vắng mặt: engine chưa cài ⇒ sheet giải thích và dẫn tới màn
// quản lý gói (EnginePackScreen) thay vì lỗi khó hiểu. File mã hoá ⇒
// sheet xin mật khẩu và thử lại bằng mật khẩu đó cho cả trích văn bản.
//
// Ghi (PLAN-065 Phase 1 từ lát 3): xoay/xoá/chèn/di chuyển trang hiện
// tại qua phiên ghi stateful dùng chung ngăn xếp undo của engine —
// xoá có hộp xác nhận, mọi thay đổi chỉ ghi xuống file khi bấm "Lưu
// thay đổi". Lát 5 thêm gộp/tách file; lát 6 đặt mật khẩu mở file
// (áp dụng khi Lưu); lát 7 thêm watermark; lát 8 xuất ảnh trang hiện
// tại bằng đường render trực tiếp của shim (PNG cùng thư mục, gồm cả
// thay đổi chưa lưu). Lát 9 thêm đốt ghi chú vào trang (doc_flatten,
// có xác nhận, hoàn tác được tới khi lưu). Lát 10 thêm tạo bản nén
// (doc_reduce: ghi bản nhỏ hơn ra file cạnh gốc, tài liệu đang mở
// không đổi). Lát 11 thêm bỏ mật khẩu (doc_unprotect, đối xứng với
// đặt mật khẩu ở lát 6). Lát 12 thêm ghi chú hai chiều tối thiểu:
// xem ghi chú trong file (comment_list), thêm ghi chú dính vào trang
// hiện tại và trả lời ghi chú (comment_add/reply) qua phiên ghi.
// Vị trí icon ghi chú mới mặc định góc trên-trái trang — chọn điểm
// chạm trên viewer là lát sau. Phase 1 theo plan tới đây đủ mục.
// Phase 3 S3 thêm che vùng nhạy cảm (redact_mark/redact_apply):
// nhập trang + rect hiển thị bằng số (chọn vùng bằng chạm trên
// viewer là lát sau), qua hộp xác nhận cảnh báo tin cậy với nút đỏ.

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:in4up_docs/in4up_docs.dart';
import 'package:path/path.dart' as p;

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/glass_modal.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../screens/settings/engine_pack_screen.dart';
import '../../great_library/services/doc_engine_check_service.dart';
import '../../great_library/services/doc_engine_info_service.dart';
import '../../great_library/services/doc_engine_tool_runner.dart';
import '../../great_library/services/doc_engine_write_service.dart';

/// Chọn đường dẫn TUYỆT ĐỐI của file gốc để so sánh (mặc định qua picker;
/// tiêm được trong widget test để giả lập việc chọn file).
typedef DocToolsCompareFilePicker = Future<String?> Function(
  BuildContext context,
);

Future<String?> _defaultCompareFilePicker(BuildContext context) async {
  final result = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
    allowMultiple: false,
    dialogTitle: context.uiText('Chọn file PDF gốc để so sánh'),
  );
  final picked = result != null && result.files.isNotEmpty
      ? result.files.first.path
      : null;
  if (picked == null || picked.isEmpty) return null;
  return p.absolute(picked);
}

/// Hộp thoại nhập một dòng văn bản cho ghi chú/trả lời ghi chú
/// (lát 12) — dùng chung cho cả hai luồng bằng khoá i18n truyền vào.
/// Controller thuộc vòng đời dialog như các hộp thoại khác ở file này.
class _CommentTextDialog extends StatefulWidget {
  const _CommentTextDialog({
    required this.titleKey,
    required this.labelKey,
    required this.confirmKey,
  });

  final String titleKey;
  final String labelKey;
  final String confirmKey;

  @override
  State<_CommentTextDialog> createState() => _CommentTextDialogState();
}

class _CommentTextDialogState extends State<_CommentTextDialog> {
  final _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText(widget.titleKey)),
      content: TextField(
        controller: _textController,
        decoration: InputDecoration(
          labelText: context.uiText(widget.labelKey),
        ),
        onSubmitted: (_) => Navigator.of(context).pop(_textController.text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_textController.text),
          child: Text(context.uiText(widget.confirmKey)),
        ),
      ],
    );
  }
}

/// Hộp thoại nhập nội dung watermark. Controller thuộc vòng đời
/// dialog như [_ProtectDialog]. Trả nội dung qua pop; chuỗi rỗng
/// nghĩa là xác nhận mà chưa nhập gì (tầng gọi báo lỗi).
class _WatermarkDialog extends StatefulWidget {
  const _WatermarkDialog();

  @override
  State<_WatermarkDialog> createState() => _WatermarkDialogState();
}

class _WatermarkDialogState extends State<_WatermarkDialog> {
  final _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Thêm watermark')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText(
              'Watermark chéo lên mọi trang, áp dụng khi bấm Lưu.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _textController,
            decoration: InputDecoration(
              labelText: context.uiText('Nội dung watermark'),
            ),
            onSubmitted: (_) =>
                Navigator.of(context).pop(_textController.text),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_textController.text),
          child: Text(context.uiText('Thêm watermark')),
        ),
      ],
    );
  }
}

/// Hộp thoại nhập vùng che nhạy cảm bằng số (PLAN-065 Phase 3 S3):
/// trang + rect hiển thị x/y/rộng/cao (pt, gốc trên-trái). Chọn vùng
/// bằng chạm trên viewer là lát sau — ở lát này người dùng nhập số.
/// Trả vùng đã kiểm tra qua pop; nhập sai giữ dialog và báo lỗi tại
/// chỗ (không đóng về sheet). Dấu `,` thập phân được chấp nhận như
/// dấu `.` vì bàn phím số theo locale có thể trả dấu phẩy.
class _RedactDialog extends StatefulWidget {
  const _RedactDialog({required this.initialPage});

  /// Trang gợi ý điền sẵn (trang đang xem) — vẫn sửa được.
  final int initialPage;

  @override
  State<_RedactDialog> createState() => _RedactDialogState();
}

class _RedactDialogState extends State<_RedactDialog> {
  late final TextEditingController _pageController;
  final _xController = TextEditingController();
  final _yController = TextEditingController();
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    _pageController = TextEditingController(text: '${widget.initialPage}');
  }

  @override
  void dispose() {
    _pageController.dispose();
    _xController.dispose();
    _yController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  double? _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  void _confirm() {
    final page = int.tryParse(_pageController.text.trim());
    final x = _number(_xController);
    final y = _number(_yController);
    final width = _number(_widthController);
    final height = _number(_heightController);
    if (page == null ||
        page < 1 ||
        x == null ||
        y == null ||
        width == null ||
        height == null ||
        x < 0 ||
        y < 0 ||
        width <= 0 ||
        height <= 0) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(
      (page: page, x: x, y: y, width: width, height: height),
    );
  }

  Widget _field(
    TextEditingController controller,
    String labelKey, {
    bool integer = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: integer
          ? TextInputType.number
          : const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          integer ? RegExp(r'[0-9]') : RegExp(r'[0-9.,]'),
        ),
      ],
      decoration: InputDecoration(labelText: context.uiText(labelKey)),
      onSubmitted: (_) => _confirm(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Che vùng nhạy cảm')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText(
                'Nhập vùng cần che theo toạ độ hiển thị của trang (điểm pt, gốc trên-trái). Chọn vùng bằng chạm trên viewer sẽ có sau.',
              ),
            ),
            const SizedBox(height: 12),
            _field(_pageController, 'Trang', integer: true),
            const SizedBox(height: 8),
            _field(_xController, 'X (pt)'),
            const SizedBox(height: 8),
            _field(_yController, 'Y (pt)'),
            const SizedBox(height: 8),
            _field(_widthController, 'Rộng (pt)'),
            const SizedBox(height: 8),
            _field(_heightController, 'Cao (pt)'),
            if (_invalid) ...[
              const SizedBox(height: 12),
              Text(
                context.uiText('Nhập số hợp lệ cho trang và vùng che.'),
                style: const TextStyle(color: AppColors.danger, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: _confirm,
          child: Text(context.uiText('Tiếp tục')),
        ),
      ],
    );
  }
}

/// Hộp thoại nhập mật khẩu mở file mới. Controller thuộc vòng đời
/// dialog như [_SplitOptionsDialog]. Trả mật khẩu qua pop; chuỗi rỗng
/// nghĩa là người dùng xác nhận mà chưa nhập gì (tầng gọi báo lỗi).
class _ProtectDialog extends StatefulWidget {
  const _ProtectDialog();

  @override
  State<_ProtectDialog> createState() => _ProtectDialogState();
}

class _ProtectDialogState extends State<_ProtectDialog> {
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Đặt mật khẩu')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText(
              'File sẽ được mã hoá khi bấm Lưu. Mở file sau đó sẽ cần mật khẩu này.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordController,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: context.uiText('Mật khẩu mở file'),
            ),
            onSubmitted: (_) =>
                Navigator.of(context).pop(_passwordController.text),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(_passwordController.text),
          child: Text(context.uiText('Đặt mật khẩu')),
        ),
      ],
    );
  }
}

/// Dialog mật khẩu chứng chỉ S4a. Controller chỉ sống trong dialog; password
/// được trả qua pop rồi dùng cho một lần đọc/sign, không lưu vào sheet state.
class _DigitalIdPasswordDialog extends StatefulWidget {
  const _DigitalIdPasswordDialog();

  @override
  State<_DigitalIdPasswordDialog> createState() =>
      _DigitalIdPasswordDialogState();
}

class _DigitalIdPasswordDialogState
    extends State<_DigitalIdPasswordDialog> {
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Mật khẩu chứng chỉ')),
      content: TextField(
        controller: _passwordController,
        obscureText: true,
        enableSuggestions: false,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: context.uiText('Mật khẩu'),
        ),
        onSubmitted: (_) =>
            Navigator.of(context).pop(_passwordController.text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(_passwordController.text),
          child: Text(context.uiText('Xác nhận')),
        ),
      ],
    );
  }
}

/// Hộp thoại chọn số trang trong mỗi file khi tách tài liệu. Controller
/// thuộc vòng đời của dialog (dispose trong State.dispose) — không huỷ
/// controller ngay sau khi showDialog trả về vì TextField còn sống
/// trong cây suốt exit animation.
class _SplitOptionsDialog extends StatefulWidget {
  const _SplitOptionsDialog();

  @override
  State<_SplitOptionsDialog> createState() => _SplitOptionsDialogState();
}

class _SplitOptionsDialogState extends State<_SplitOptionsDialog> {
  final _pagesController = TextEditingController(text: '1');

  @override
  void dispose() {
    _pagesController.dispose();
    super.dispose();
  }

  void _confirm() {
    final every = int.tryParse(_pagesController.text.trim());
    Navigator.of(context).pop(every ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Tách tài liệu')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText('Mỗi trang một file, đặt cùng thư mục với file gốc.'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pagesController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: context.uiText('Số trang trong mỗi file'),
            ),
            onSubmitted: (_) => _confirm(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: _confirm,
          child: Text(context.uiText('Tách')),
        ),
      ],
    );
  }
}

/// Giá trị người dùng nhập trong [_FormFillDialog]: đúng kiểu engine nhận
/// ở `form_fill.values` — chuỗi (text/radio/combo), bool (ô kiểm), hoặc
/// mảng chuỗi (list nhiều lựa chọn).
class _FormValueEdit {
  const _FormValueEdit(this.value);

  final Object? value;
}

/// Hộp thoại điền MỘT field biểu mẫu (PLAN-065 Phase 3 S2): hiện tên
/// field + giá trị hiện tại, nhập giá trị mới theo loại field. Trả
/// [_FormValueEdit] qua pop; huỷ trả null (không đổi gì).
class _FormFillDialog extends StatefulWidget {
  const _FormFillDialog({required this.field});

  final DocEngineFormField field;

  @override
  State<_FormFillDialog> createState() => _FormFillDialogState();
}

class _FormFillDialogState extends State<_FormFillDialog> {
  TextEditingController? _textController;

  /// Ô kiểm: giá trị bool đang chọn (mặc định theo giá trị hiện tại).
  late bool _checked;

  /// List nhiều lựa chọn: các export value đã chọn.
  late Set<String> _picked;

  /// Radio / combo / list một lựa chọn: export value đang chọn.
  String? _choice;

  @override
  void initState() {
    super.initState();
    final field = widget.field;
    _checked = field.value == true;
    _picked = <String>{
      if (field.value is List)
        for (final v in field.value as List) '$v',
      if (field.value is String && (field.value as String).isNotEmpty)
        field.value as String,
    };
    _choice = field.value is String && (field.value as String).isNotEmpty
        ? field.value as String
        : null;
    if (_needsTextController) {
      _textController = TextEditingController(text: field.displayValue);
    }
  }

  @override
  void dispose() {
    _textController?.dispose();
    super.dispose();
  }

  bool get _isCheckBox => widget.field.type == 'checkbox';
  bool get _isChoice => const ['radio', 'combo', 'list'].contains(widget.field.type);
  bool get _isMultiList => widget.field.type == 'list' && widget.field.multiSelect;

  /// Cần ô gõ chữ: trường văn bản, hoặc combo cho gõ chữ (editable) không
  /// có danh sách lựa chọn cố định.
  bool get _needsTextController =>
      !_isCheckBox && (!_isChoice || widget.field.options.isEmpty);

  void _confirm() {
    if (_isCheckBox) {
      Navigator.of(context).pop(_FormValueEdit(_checked));
      return;
    }
    if (_isChoice && widget.field.options.isNotEmpty) {
      if (_isMultiList) {
        Navigator.of(context).pop(_FormValueEdit(_picked.toList()..sort()));
      } else if (widget.field.type == 'radio') {
        // Nhóm radio: null = bỏ chọn (engine nhận `null` cho radio; chuỗi
        // rỗng sẽ bị từ chối "has no option").
        Navigator.of(context).pop(_FormValueEdit(_choice));
      } else {
        // Combo/list một lựa chọn: chuỗi rỗng = xoá lựa chọn.
        Navigator.of(context).pop(_FormValueEdit(_choice ?? ''));
      }
      return;
    }
    Navigator.of(context).pop(_FormValueEdit(_textController?.text ?? ''));
  }

  /// Ô nhập giá trị theo loại field: ô kiểm → hộp kiểm; radio/combo/list
  /// có options → danh sách chọn (nhiều hay một); còn lại → ô gõ chữ.
  Widget _valueEditor(BuildContext context) {
    final field = widget.field;
    if (_isCheckBox) {
      return CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _checked,
        onChanged: (v) => setState(() => _checked = v ?? false),
        title: Text(context.uiText('Đã chọn')),
      );
    }
    if (_isChoice && field.options.isNotEmpty) {
      if (_isMultiList) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in field.options)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _picked.contains(option),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _picked.add(option);
                  } else {
                    _picked.remove(option);
                  }
                }),
                title: Text(option),
              ),
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in field.options)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(option),
              trailing: _choice == option
                  ? const Icon(Icons.check, size: 18)
                  : null,
              onTap: () => setState(() => _choice = option),
            ),
        ],
      );
    }
    // Trường văn bản, hoặc combo cho gõ chữ ngoài danh sách (khi engine
    // báo options rỗng): một ô nhập là đủ.
    return TextField(
      controller: _textController,
      decoration: InputDecoration(
        labelText: context.uiText('Giá trị mới'),
      ),
      onSubmitted: (_) => _confirm(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final current = field.displayValue.isEmpty
        ? context.uiText('Chưa điền')
        : field.displayValue;
    return AlertDialog(
      title: Text(context.uiText('Điền biểu mẫu')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            field.name,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            '${context.uiText('Giá trị hiện tại')}: $current',
            style: const TextStyle(fontSize: 12, color: Colors.white54),
          ),
          const SizedBox(height: 12),
          // Danh sách lựa chọn của combo/list có thể dài: chặn chiều cao và
          // cho cuộn để hộp thoại không tràn trên màn thấp. Chặn bằng
          // ConstrainedBox (không dùng Flexible) để không phụ thuộc chiều
          // cao ràng buộc từ AlertDialog.
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: SingleChildScrollView(child: _valueEditor(context)),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: _confirm,
          child: Text(context.uiText('Áp dụng')),
        ),
      ],
    );
  }
}

/// Mở sheet công cụ tài liệu cho [filePath] (đường dẫn từ reader; sẽ
/// được tuyệt đối hoá vì engine đòi path tuyệt đối). [currentPage] là
/// số trang 1-based đang xem — dùng cho nút "trang hiện tại".
Future<void> showDocToolsSheet(
  BuildContext context, {
  required String filePath,
  int? currentPage,
  DocEngineToolRunner? runner,
  DocEngineWriteService? writeService,
  DocEngineCheckService? checkService,
  DocToolsCompareFilePicker? compareFilePicker,
  Future<String?> Function()? pickDigitalIdFile,
}) {
  final engineRunner = runner ?? DocEngineToolRunner();
  final service = DocEngineToolsService(engineRunner);
  return showAppGlassModalSheet<void>(
    context: context,
    backgroundColor: AppSurfaceTone.modal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DocToolsSheet(
      service: service,
      writeService: writeService ?? DocEngineWriteService(),
      checkService: checkService ?? DocEngineCheckService(engineRunner),
      compareFilePicker: compareFilePicker,
      absolutePath: p.absolute(filePath),
      currentPage: currentPage,
      pickDigitalIdFile: pickDigitalIdFile,
    ),
  );
}

class DocToolsSheet extends StatefulWidget {
  const DocToolsSheet({
    super.key,
    required this.service,
    required this.writeService,
    required this.checkService,
    required this.absolutePath,
    this.currentPage,
    this.compareFilePicker,
    this.pickDigitalIdFile,
  });

  final DocEngineToolsService service;

  /// Đường ghi cho các thao tác trang (mở phiên lười ở lần đầu dùng).
  final DocEngineWriteService writeService;

  /// Đường chỉ-đọc cho kiểm tra/PDF-A/so sánh (Phase 3 S5).
  final DocEngineCheckService checkService;

  /// Đường dẫn TUYỆT ĐỐI tới file (engine từ chối đường tương đối).
  final String absolutePath;

  /// Trang đang xem (1-based) hoặc null khi không rõ.
  final int? currentPage;

  /// Bộ chọn file gốc để so sánh; mặc định [_defaultCompareFilePicker].
  final DocToolsCompareFilePicker? compareFilePicker;
  /// Seam picker cho widget test; production dùng FilePicker `.p12/.pfx`.
  final Future<String?> Function()? pickDigitalIdFile;

  @override
  State<DocToolsSheet> createState() => _DocToolsSheetState();
}

enum _DocToolsStage { loading, absent, needsPassword, error, ready }

class _DocToolsSheetState extends State<DocToolsSheet> {
  _DocToolsStage _stage = _DocToolsStage.loading;
  DocEngineInfo? _info;
  String? _password;
  bool _extracting = false;

  /// Danh sách ghi chú trong file (comment_list, lát 12) — null =
  /// chưa nạp (ẩn mục); nạp xong cả khi rỗng để hiện nút thêm.
  List<DocComment>? _comments;

  /// Field biểu mẫu trong file (form_fields, Phase 3 S2) — null = chưa
  /// nạp (ẩn mục); nạp xong cả khi rỗng để hiện lời giải thích.
  List<DocEngineFormField>? _formFields;
  final TextEditingController _passwordController = TextEditingController();

  // ——— Phase 1 lát 3: phiên ghi + trang hiện tại (đổi khi xoá trang
  // làm trang hiện tại vượt tổng số trang mới). Handle đóng trong
  // dispose() (đóng đồng bộ theo thiết kế của handle).
  DocEngineWriteHandle? _writeHandle;
  bool _writeBusy = false;
  int? _currentPage;

  // ——— Phase 3 S5: tiện ích kiểm tra chỉ-đọc (không bẩn phiên ghi,
  // không dính nút Lưu). Chia busy riêng [_checking] theo khuôn [_extracting].
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.currentPage;
    _load();
  }

  @override
  void dispose() {
    // Đóng sheet = bỏ thay đổi chưa lưu (handle.close huỷ phiên ở
    // finally kể cả khi engine còn báo lỗi — dispose không được ném).
    try {
      _writeHandle?.close(discardUnsavedChanges: true);
    } on Object {
      // Phiên đã được handle tự huỷ trong finally; bỏ qua lỗi đóng.
    }
    _passwordController.dispose();
    super.dispose();
  }

  Future<DocEngineWriteHandle?> _ensureWriteHandle() async {
    final existing = _writeHandle;
    if (existing != null && !existing.isClosed) return existing;
    try {
      final handle = await widget.writeService.openHandle(
        widget.absolutePath,
        password: _password,
      );
      if (!mounted) {
        handle?.close();
        return null;
      }
      if (handle == null) {
        setState(() => _stage = _DocToolsStage.absent);
        return null;
      }
      _writeHandle = handle;
      return handle;
    } catch (e) {
      if (!mounted) return null;
      _handleOpError(e);
      return null;
    }
  }

  void _handleOpError(Object error) {
    if (error is DocEngineException &&
        error.kind == DocEngineErrorKind.needsPassword) {
      setState(() => _stage = _DocToolsStage.needsPassword);
    } else {
      _showWriteError();
    }
  }

  void _showWriteError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Không thực hiện được thay đổi.')),
      ),
    );
  }

  void _refreshFromHandle(DocEngineWriteHandle handle) {
    final info = handle.refreshInfo();
    // Mục biểu mẫu đã nạp ⇒ đọc lại giá trị trên phiên ghi (gồm cả giá
    // trị vừa điền/hoàn tác chưa lưu). Chưa nạp thì thôi, khỏi gọi thừa.
    List<DocEngineFormField>? formFields;
    if (_formFields != null) {
      try {
        formFields = handle.refreshFormFields();
      } on Object {
        formFields = null;
      }
    }
    setState(() {
      _info = info;
      if (formFields != null) _formFields = formFields;
      final current = _currentPage;
      if (current != null &&
          info.pageCount >= 1 &&
          current > info.pageCount) {
        _currentPage = info.pageCount;
      }
    });
  }

  Future<void> _runWriteOp(
    Object? Function(DocEngineWriteHandle handle) op, {
    required String doneMessageKey,
    VoidCallback? afterRefresh,
  }) async {
    if (_writeBusy) return;
    final handle = await _ensureWriteHandle();
    if (handle == null || !mounted) return;
    setState(() => _writeBusy = true);
    try {
      op(handle);
      _refreshFromHandle(handle);
      // Ví dụ: sau khi chuyển trang, "trang hiện tại" đi theo trang đã
      // chuyển để người dùng tiếp tục thao tác trên cùng một trang.
      if (afterRefresh != null && mounted) setState(afterRefresh);
    } catch (e) {
      if (!mounted) return;
      _handleOpError(e);
      return;
    } finally {
      if (mounted) setState(() => _writeBusy = false);
    }
    if (!mounted) return;
    // Không gắn action Hoàn tác lên SnackBar: từ bề mặt sheet, SnackBar
    // hiện trên Scaffold bên dưới route modal (bị sheet che, không bấm
    // được). Hoàn tác/làm lại nằm ở banner "Thay đổi chưa lưu" luôn
    // hiện khi tài liệu bẩn — một bề mặt duy nhất, không mơ hồ.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText(doneMessageKey))),
    );
  }

  Future<void> _undoRedo({required bool redo}) async {
    if (_writeBusy) return;
    final handle = _writeHandle;
    if (handle == null || handle.isClosed) return;
    setState(() => _writeBusy = true);
    try {
      if (redo) {
        handle.redo();
      } else {
        handle.undo();
      }
      _refreshFromHandle(handle);
    } catch (e) {
      if (!mounted) return;
      _handleOpError(e);
    } finally {
      if (mounted) setState(() => _writeBusy = false);
    }
  }

  Future<void> _confirmDeleteCurrentPage() async {
    final page = _currentPage;
    if (page == null || _writeBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Xoá trang')),
        content: Text(
          dialogContext.uiText(
            'Xoá trang hiện tại? Có thể hoàn tác trước khi lưu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Xoá')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runWriteOp(
      (handle) => handle.deletePages([page]),
      doneMessageKey: 'Đã xoá trang',
    );
  }

  /// Chèn/di chuyển trang là thao tác không phá huỷ (undo được) nên
  /// không cần hộp xác nhận — chỉ xoá trang và lưu mới cần (lát 3).
  /// Sau khi chuyển, highlight đi theo trang đã chuyển.
  Future<void> _moveCurrentPage(int delta) async {
    final page = _currentPage;
    if (page == null || _writeBusy) return;
    await _runWriteOp(
      (handle) => handle.movePages([page], page + delta),
      doneMessageKey: 'Đã chuyển trang',
      afterRefresh: () => _currentPage = page + delta,
    );
  }

  Future<void> _insertBlankAfterCurrent() async {
    final page = _currentPage;
    if (page == null || _writeBusy) return;
    await _runWriteOp(
      (handle) => handle.insertBlankPage(page + 1),
      doneMessageKey: 'Đã chèn trang trống',
    );
  }

  Future<void> _insertFromFileAfterCurrent() async {
    final page = _currentPage;
    if (page == null || _writeBusy) return;
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      allowMultiple: false,
      dialogTitle: context.uiText('Chọn file PDF để chèn trang'),
    );
    final picked = result != null && result.files.isNotEmpty
        ? result.files.first.path
        : null;
    if (picked == null || picked.isEmpty || !mounted) return;
    await _runWriteOp(
      (handle) =>
          handle.insertPagesFromFile(p.absolute(picked), at: page + 1),
      doneMessageKey: 'Đã chèn trang từ file',
    );
  }

  /// Gộp file hiện tại với các PDF khác (chọn qua picker, nhiều file)
  /// thành file mới cùng thư mục. Gộp không đụng tài liệu đang mở nên
  /// không qua handle/undo — chạy doc_combine ở tầng service.
  Future<void> _confirmCombine() async {
    if (_writeBusy) return;
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      allowMultiple: true,
      dialogTitle: context.uiText('Chọn các file PDF để gộp'),
    );
    final files = result?.files ?? const <PlatformFile>[];
    final picked = [
      for (final f in files)
        if (f.path != null && f.path!.isNotEmpty) p.absolute(f.path!),
    ];
    if (picked.isEmpty || !mounted) return;
    final current = widget.absolutePath;
    final paths = <String>[
      current,
      for (final path in picked)
        if (path != current) path,
    ];
    final dir = p.dirname(current);
    final base = p.basenameWithoutExtension(current);
    var out = p.join(dir, '$base-gop.pdf');
    var suffix = 2;
    while (paths.contains(out)) {
      out = p.join(dir, '$base-gop-$suffix.pdf');
      suffix++;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Gộp với file PDF khác…')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dialogContext.uiText(
                'Các file được gộp theo thứ tự: file hiện tại trước, rồi các file đã chọn.',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              p.basename(out),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Gộp')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _writeBusy = true);
    try {
      await widget.writeService.combine(paths, outPath: out);
    } catch (e) {
      if (!mounted) return;
      _handleOpError(e);
      return;
    } finally {
      if (mounted) setState(() => _writeBusy = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText('Đã gộp các file'))),
    );
  }

  /// Tách tài liệu hiện tại thành nhiều file cùng thư mục, mỗi file
  /// gồm số trang do người dùng chọn ở hộp thoại. Tách không sửa tài
  /// liệu đang mở nên dùng _runWriteOp như thao tác ghi thông thường
  /// (mở phiên/mật khẩu/lỗi đi chung đường cũ).
  Future<void> _confirmSplit() async {
    if (_writeBusy) return;
    final every = await showDialog<int>(
      context: context,
      builder: (_) => const _SplitOptionsDialog(),
    );
    if (!mounted) return;
    if (every == null) return;
    if (every < 1) {
      _showWriteError();
      return;
    }
    await _runWriteOp(
      (handle) => handle.split(
        outDir: p.dirname(widget.absolutePath),
        every: every,
      ),
      doneMessageKey: 'Đã tách tài liệu',
    );
  }

  /// Đặt mật khẩu mở file: chỉ ghi trạng thái vào phiên ghi (dirty),
  /// mã hoá thật sự xảy ra ở lần Lưu kế tiếp — cùng luồng
  /// xác nhận/hoàn tác với mọi thay đổi trang.
  Future<void> _confirmProtect() async {
    if (_writeBusy) return;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _ProtectDialog(),
    );
    if (!mounted) return;
    if (password == null) return;
    if (password.isEmpty) {
      _showWriteError();
      return;
    }
    await _runWriteOp(
      (handle) => handle.protect(openPassword: password),
      doneMessageKey: 'Đã đặt mật khẩu (áp dụng khi lưu)',
    );
  }

  /// Thêm watermark chữ lên mọi trang: là edit thường của phiên ghi
  /// (dirty, hoàn tác được, xuống file khi Lưu) như xoay/xoá trang.
  Future<void> _confirmWatermark() async {
    if (_writeBusy) return;
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _WatermarkDialog(),
    );
    if (!mounted) return;
    if (text == null) return;
    if (text.trim().isEmpty) {
      _showWriteError();
      return;
    }
    await _runWriteOp(
      (handle) => handle.addWatermark(text: text.trim()),
      doneMessageKey: 'Đã thêm watermark',
    );
  }

  /// Xuất ảnh trang hiện tại thành PNG cùng thư mục với file gốc.
  /// Chỉ đọc (render qua phiên ghi đang mở nên gồm cả thay đổi chưa
  /// lưu) — không đụng trạng thái dirty/undo của tài liệu.
  Future<void> _exportCurrentPage() async {
    final page = _currentPage;
    if (page == null || _writeBusy) return;
    final handle = await _ensureWriteHandle();
    if (handle == null || !mounted) return;
    setState(() => _writeBusy = true);
    final Uint8List png;
    try {
      png = handle.renderPagePng(page);
    } catch (e) {
      if (!mounted) return;
      _handleOpError(e);
      return;
    } finally {
      if (mounted) setState(() => _writeBusy = false);
    }
    final out = p.join(
      p.dirname(widget.absolutePath),
      '${p.basenameWithoutExtension(widget.absolutePath)}-trang$page.png',
    );
    // Ghi đồng bộ như toàn bộ đường ghi của sheet (FFI đồng bộ):
    // PNG một trang nhỏ, và tránh khoảng trống async giữa render
    // và báo kết quả.
    try {
      File(out).writeAsBytesSync(png);
    } on Object {
      if (!mounted) return;
      _showWriteError();
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText('Đã xuất ảnh trang hiện tại'))),
    );
  }

  /// Đốt ghi chú vào trang: phá huỷ về bản chất (hết sửa được) một
  /// khi đã lưu nên qua hộp xác nhận như xoá trang; trong phiên vẫn
  /// hoàn tác được tới khi Lưu.
  Future<void> _confirmFlatten() async {
    if (_writeBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Đốt ghi chú')),
        content: Text(
          dialogContext.uiText(
            'Ghi chú sẽ bị đốt cứng vào nội dung trang và không sửa được nữa. Có thể hoàn tác trước khi lưu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Đốt ghi chú')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runWriteOp(
      (handle) => handle.flatten(),
      doneMessageKey: 'Đã đốt ghi chú (áp dụng khi lưu)',
    );
  }

  /// Tạo bản nén của tài liệu hiện tại bằng doc_reduce: ghi file
  /// `<tên>-nen.pdf` cùng thư mục khi nhỏ hơn được, tài liệu đang mở
  /// không đổi (không dirty/undo) nên không qua _runWriteOp — tự
  /// quản busy và đọc cờ `written` trong kết quả để báo đúng việc.
  Future<void> _createReducedCopy() async {
    if (_writeBusy) return;
    final current = widget.absolutePath;
    final out = p.join(
      p.dirname(current),
      '${p.basenameWithoutExtension(current)}-nen.pdf',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Tạo bản nén')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dialogContext.uiText(
                'Bản nén được tạo cùng thư mục với file gốc. Tài liệu đang mở không thay đổi.',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              p.basename(out),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Tạo bản nén')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final handle = await _ensureWriteHandle();
    if (handle == null || !mounted) return;
    setState(() => _writeBusy = true);
    Object? result;
    try {
      result = handle.reduceTo(out);
    } catch (e) {
      if (!mounted) return;
      _handleOpError(e);
      return;
    } finally {
      if (mounted) setState(() => _writeBusy = false);
    }
    if (!mounted) return;
    final written = result is Map && result['written'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.uiText(
            written
                ? 'Đã tạo bản nén'
                : 'Bản gốc đã tối ưu, không tạo được bản nhỏ hơn',
          ),
        ),
      ),
    );
  }

  /// Gỡ bảo vệ mật khẩu: đối xứng với đặt mật khẩu — ghi trạng thái
  /// vào phiên (dirty), gỡ thật ở lần Lưu kế tiếp; qua hộp xác nhận
  /// vì sau khi lưu file mở không cần mật khẩu nữa.
  Future<void> _confirmUnprotect() async {
    if (_writeBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Bỏ mật khẩu')),
        content: Text(
          dialogContext.uiText(
            'Mật khẩu bảo vệ sẽ được gỡ khi bấm Lưu. File lưu sau đó mở không cần mật khẩu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Bỏ mật khẩu')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runWriteOp(
      (handle) => handle.unprotect(),
      doneMessageKey: 'Đã gỡ mật khẩu (áp dụng khi lưu)',
    );
  }

  /// Nạp danh sách field biểu mẫu trong file (form_fields, chỉ-đọc —
  /// Phase 3 S2). Lỗi nạp chỉ ẨN mục biểu mẫu (giữ null), không phá luồng
  /// chính và không dám nói "tệp không có biểu mẫu" khi đọc hỏng.
  Future<void> _loadFormFields() async {
    try {
      final fields = await widget.service.fetchFormFields(
        widget.absolutePath,
        password: _password,
      );
      if (!mounted) return;
      setState(() => _formFields = fields);
    } on Object {
      // Engine vắng/hỏng: không hiện mục Biểu mẫu.
    }
  }

  /// Che vùng nhạy cảm (PLAN-065 Phase 3 S3): nhập vùng bằng số ở hộp
  /// thoại đầu, rồi hộp xác nhận riêng với cảnh báo tin cậy và nút
  /// đỏ (khuôn unprotect/flatten — T1). Huỷ ở bất kỳ hộp nào thì
  /// handle không bị gọi lần nào. Sau xác nhận mới là edit của phiên
  /// ghi (đánh dấu + áp dụng), hoàn tác được tới khi Lưu (T2); args
  /// gửi engine chỉ mang trang + toạ độ, không có nội dung gốc (T3).
  Future<void> _confirmRedact() async {
    if (_writeBusy) return;
    final region = await showDialog<
      ({int page, double x, double y, double width, double height})
    >(
      context: context,
      builder: (_) => _RedactDialog(initialPage: _currentPage ?? 1),
    );
    if (!mounted) return;
    if (region == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Che vùng nhạy cảm')),
        content: Text(
          dialogContext.uiText(
            'Redact xoá hẳn nội dung vùng này khỏi file khi Lưu. Thao tác không hoàn tác được sau khi lưu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Che vùng nhạy cảm')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runWriteOp(
      (handle) => handle.redactRegion(
        page: region.page,
        x: region.x,
        y: region.y,
        width: region.width,
        height: region.height,
      ),
      doneMessageKey: 'Đã che vùng nhạy cảm (áp dụng khi lưu)',
    );
  }

  String _formatDigitalIdDate(int seconds) {
    final value = DateTime.fromMillisecondsSinceEpoch(
      seconds * 1000,
      isUtc: true,
    ).toLocal();
    return '${value.day.toString().padLeft(2, '0')}/'
        '${value.month.toString().padLeft(2, '0')}/${value.year}';
  }

  Future<String?> _pickDigitalIdFile() async {
    final customPicker = widget.pickDigitalIdFile;
    final picked = customPicker != null
        ? await customPicker()
        : await () async {
            final result = await FilePicker.pickFiles(
              type: FileType.custom,
              allowedExtensions: const ['p12', 'pfx'],
              allowMultiple: false,
              dialogTitle: context.uiText('Chọn chứng chỉ .p12 hoặc .pfx'),
            );
            return result?.files.isEmpty == false
                ? result!.files.first.path
                : null;
          }();
    if (picked == null || picked.isEmpty) return null;
    return p.absolute(picked);
  }

  void _showSignatureMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Luồng S4a: picker → password tạm → certificate → trust warning →
  /// overwrite confirmation (nếu cần) → ký bản sao. Không dùng handle ghi
  /// của tài liệu đang mở và không giữ password sau lần gọi engine.
  Future<void> _confirmDigitalSignature() async {
    if (_writeBusy) return;
    setState(() => _writeBusy = true);
    var readingCertificate = false;
    String? signedName;
    try {
      final digitalIdPath = await _pickDigitalIdFile();
      if (digitalIdPath == null || !mounted) return;
      final password = await showDialog<String>(
        context: context,
        builder: (_) => const _DigitalIdPasswordDialog(),
      );
      if (password == null || !mounted) return;

      readingCertificate = true;
      final info = await widget.writeService.readDigitalId(
        digitalIdPath,
        password,
      );
      readingCertificate = false;
      if (!mounted) return;
      if (info == null) {
        _showSignatureMessage(
          context.uiText('Document Engine chưa được cài trên máy này.'),
        );
        return;
      }
      final certificate = info;
      final out = defaultDigitalSignaturePath(widget.absolutePath);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.uiText('Thông tin chứng chỉ')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${dialogContext.uiText('Người ký')}: ${certificate.name}'),
                const SizedBox(height: 8),
                Text(
                  '${dialogContext.uiText('Người cấp')}: ${certificate.issuer}',
                ),
                const SizedBox(height: 8),
                Text(
                  '${dialogContext.uiText('Hiệu lực')}: '
                  '${_formatDigitalIdDate(certificate.validFrom)} – '
                  '${_formatDigitalIdDate(certificate.validTo)}',
                ),
                if (certificate.problem != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    dialogContext.uiText(
                      'Chứng chỉ không đủ quyền để ký tài liệu.',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  p.basename(out),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.uiText('Huỷ')),
            ),
            FilledButton(
              onPressed: certificate.problem == null
                  ? () => Navigator.of(dialogContext).pop(true)
                  : null,
              child: Text(dialogContext.uiText('Ký bản sao…')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      final trustConfirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.uiText('Cảnh báo chữ ký số')),
          content: Text(
            dialogContext.uiText(
              'Chữ ký gắn với danh tính chứng chỉ. File đã ký không nên sửa tiếp; mọi sửa đổi về sau có thể làm mất hiệu lực chữ ký.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.uiText('Huỷ')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.uiText('Tiếp tục')),
            ),
          ],
        ),
      );
      if (trustConfirmed != true || !mounted) return;

      if (File(out).existsSync()) {
        final overwriteConfirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(dialogContext.uiText('Ghi đè')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dialogContext.uiText(
                    'File đích đã tồn tại. Ghi đè bản sao này?',
                  ),
                ),
                const SizedBox(height: 8),
                Text(p.basename(out)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(dialogContext.uiText('Huỷ')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(dialogContext.uiText('Ghi đè')),
              ),
            ],
          ),
        );
        if (overwriteConfirmed != true || !mounted) return;
      }

      final result = await widget.writeService.signDocumentCopy(
        sourcePath: widget.absolutePath,
        digitalIdPath: digitalIdPath,
        outPath: out,
        password: password,
        sourcePassword: _password,
      );
      if (!mounted) return;
      if (result == null) {
        _showSignatureMessage(
          context.uiText('Document Engine chưa được cài trên máy này.'),
        );
        return;
      }
      signedName = p.basename(out);
    } on DocEngineException catch (error) {
      if (!mounted) return;
      final message = readingCertificate
          ? error.kind == DocEngineErrorKind.wrongPassword
              ? context.uiText(error.messageKey)
              : context.uiText('Không đọc được chứng chỉ.')
          : error.kind == DocEngineErrorKind.wrongPassword ||
                    error.kind == DocEngineErrorKind.needsPassword
              ? context.uiText(error.messageKey)
              : context.uiText('Không ký được bản sao.');
      _showSignatureMessage(message);
    } on Object {
      if (!mounted) return;
      _showSignatureMessage(
        context.uiText(
          readingCertificate
              ? 'Không đọc được chứng chỉ.'
              : 'Không ký được bản sao.',
        ),
      );
    } finally {
      if (mounted) setState(() => _writeBusy = false);
    }
    final name = signedName;
    if (name != null && mounted) {
      _showSignatureMessage(
        context
            .uiText('Đã ký bản sao: {value0}')
            .replaceAll('{value0}', name),
      );
    }
  }

  /// Nạp danh sách ghi chú trong file sau khi sheet sẵn sàng (và
  /// sau mỗi thao tác thêm/trả lời). Lỗi nạp chỉ ẩn mục ghi chú —
  /// không phá luồng chính của sheet.
  Future<void> _loadComments() async {
    try {
      final comments = await widget.service.fetchComments(
        widget.absolutePath,
        password: _password,
      );
      if (!mounted) return;
      setState(() => _comments = comments);
    } on Object {
      if (!mounted) return;
      setState(() => _comments = const <DocComment>[]);
    }
  }

  /// Thêm ghi chú dính vào trang hiện tại qua hộp thoại nhập nội
  /// dung (icon mặc định góc trên-trái trang hiển thị).
  Future<void> _addNoteToCurrentPage() async {
    final page = _currentPage;
    if (page == null || _writeBusy) return;
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _CommentTextDialog(
        titleKey: 'Thêm ghi chú',
        labelKey: 'Nội dung ghi chú',
        confirmKey: 'Thêm ghi chú',
      ),
    );
    if (!mounted) return;
    if (text == null) return;
    if (text.trim().isEmpty) {
      _showWriteError();
      return;
    }
    await _runWriteOp(
      (handle) => handle.addNote(page: page, contents: text.trim()),
      doneMessageKey: 'Đã thêm ghi chú',
    );
    // Nạp lại danh sách ghi chú SAU khi _runWriteOp xong (hàm async
    // không đi qua afterRefresh đồng bộ của nó).
    _loadComments();
  }

  /// Sửa chữ một đoạn trên trang hiện tại qua hộp thoại nhập + xác nhận
  /// phá huỷ (PLAN-065 Phase 3 S1, `text_edit`).
  Future<void> _editTextOnCurrentPage() async {
    final page = _currentPage;
    if (page == null || _writeBusy) return;
    String suggestedOldText = '';
    int paragraphNumber = 1;
    final handle = _writeHandle;
    if (handle != null) {
      try {
        final paragraphs = handle.listTextParagraphs(page);
        if (paragraphs.isNotEmpty) {
          final first = paragraphs.first;
          final rawText = first['text'];
          if (rawText is String) suggestedOldText = rawText;
          final rawNum = first['number'] ?? first['paragraph'];
          if (rawNum is int && rawNum >= 1) paragraphNumber = rawNum;
        }
      } catch (_) {
        // Bỏ qua nếu engine chưa mở hoặc trang không có đoạn văn gợi ý.
      }
    }
    final newText = await showDialog<String>(
      context: context,
      builder: (_) => _EditTextDialog(initialOldText: suggestedOldText),
    );
    if (!mounted || newText == null) return;
    if (newText.trim().isEmpty) {
      _showWriteError();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Xác nhận sửa chữ')),
        content: Text(
          dialogContext.uiText(
            'Thay nội dung đoạn văn trên trang hiện tại? Bạn có thể hoàn tác trước khi lưu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Xác nhận')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runWriteOp(
      (h) => h.editText(
        page: page,
        paragraph: paragraphNumber,
        text: newText.trim(),
      ),
      doneMessageKey: 'Đã sửa chữ',
    );
  }

  /// Trả lời một ghi chú qua hộp thoại nhập nội dung.
  Future<void> _replyToComment(DocComment comment) async {
    if (_writeBusy) return;
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _CommentTextDialog(
        titleKey: 'Trả lời ghi chú',
        labelKey: 'Nội dung trả lời',
        confirmKey: 'Trả lời',
      ),
    );
    if (!mounted) return;
    if (text == null) return;
    if (text.trim().isEmpty) {
      _showWriteError();
      return;
    }
    await _runWriteOp(
      (handle) => handle.replyToComment(
        page: comment.page,
        index: comment.index,
        text: text.trim(),
      ),
      doneMessageKey: 'Đã gửi trả lời',
    );
    _loadComments();
  }

  /// Hàng một ghi chú trong mục "Ghi chú trong file": trang + tác giả
  /// làm tiêu đề, nội dung bên dưới, trả lời thụt vào, nút trả lời
  /// ở cuối hàng.
  Widget _commentTile(BuildContext context, DocComment comment) {
    final author = comment.author;
    final title = author == null || author.isEmpty
        ? '${context.uiText('Trang')} ${comment.page}'
        : '${context.uiText('Trang')} ${comment.page} · $author';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
                if (comment.contents.isNotEmpty)
                  Text(
                    comment.contents,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                for (final reply in comment.replies)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 2),
                    child: Text(
                      reply.author == null || reply.author!.isEmpty
                          ? reply.contents
                          : '${reply.author}: ${reply.contents}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white54,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.reply_outlined, size: 18),
            tooltip: context.uiText('Trả lời ghi chú'),
            onPressed: _writeBusy ? null : () => _replyToComment(comment),
          ),
        ],
      ),
    );
  }

  /// Mở hộp thoại điền một field biểu mẫu: hiện tên + giá trị hiện tại,
  /// nhập giá trị mới theo kiểu field (chữ / có-không cho ô kiểm / chọn
  /// một hoặc nhiều lựa chọn). Áp dụng là edit của phiên ghi — `undo()`
  /// gỡ được tới khi Lưu (T2).
  Future<void> _fillFormField(DocEngineFormField field) async {
    if (_writeBusy || field.readOnly) return;
    if (field.type == 'button' || field.type == 'signature') return;
    final edited = await showDialog<_FormValueEdit>(
      context: context,
      builder: (_) => _FormFillDialog(field: field),
    );
    if (!mounted || edited == null) return;
    await _runWriteOp(
      (handle) => handle.fillFormFields({field.name: edited.value}),
      doneMessageKey: 'Đã điền giá trị vào biểu mẫu',
    );
  }

  /// Đốt biểu mẫu vào trang (doc_flatten fields=true, comments=false):
  /// phá huỷ về bản chất — hết điền được — nên qua hộp xác nhận như
  /// khuôn đốt ghi chú; trong phiên vẫn hoàn tác được tới khi Lưu.
  Future<void> _confirmFlattenFields() async {
    if (_writeBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Đốt biểu mẫu vào trang')),
        content: Text(
          dialogContext.uiText(
            'Giá trị và ô của biểu mẫu sẽ bị đốt cứng vào nội dung trang và không điền được nữa. Có thể hoàn tác trước khi lưu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Đốt biểu mẫu')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runWriteOp(
      (handle) => handle.flatten(comments: false, fields: true),
      doneMessageKey: 'Đã đốt biểu mẫu (áp dụng khi lưu)',
    );
  }

  /// Nhãn loại field theo `form_fields.type` của engine (chuỗi cố định đã
  /// đăng ký i18n; loại lạ hiện nguyên tên engine).
  String _formFieldTypeLabel(BuildContext context, String type) {
    return switch (type) {
      'text' => context.uiText('Văn bản'),
      'checkbox' => context.uiText('Ô kiểm'),
      'radio' => context.uiText('Nút chọn'),
      'combo' => context.uiText('Hộp chọn'),
      'list' => context.uiText('Danh sách chọn'),
      'button' => context.uiText('Nút bấm'),
      'signature' => context.uiText('Chữ ký'),
      _ => type,
    };
  }

  /// Hàng một field biểu mẫu: tên + loại (và trang nếu có) làm tiêu đề,
  /// giá trị hiện tại bên dưới, nút điền ở cuối (vô hiệu khi field chỉ-đọc
  /// hoặc là nút bấm/chữ ký — engine từ chối đặt giá trị).
  Widget _formFieldTile(BuildContext context, DocEngineFormField field) {
    final editable = !field.readOnly &&
        field.type != 'button' &&
        field.type != 'signature';
    final typeLabel = _formFieldTypeLabel(context, field.type);
    final pageLabel = field.page == null
        ? ''
        : ' · ${context.uiText('Trang')} ${field.page}';
    final requiredLabel =
        field.required ? ' · ${context.uiText('Bắt buộc')}' : '';
    final current = field.displayValue.isEmpty
        ? context.uiText('Chưa điền')
        : field.displayValue;
    return Padding(
      // Khoá ổn định cho test (ListView dựng lười — không đánh số thứ tự
      // theo tooltip được) và cho việc bám một field khi danh sách đổi.
      key: ValueKey<String>('doc-form-field-${field.name}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  field.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                Text(
                  '$typeLabel$pageLabel$requiredLabel'
                  '${field.readOnly ? ' · ${context.uiText('Chỉ đọc')}' : ''}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white54,
                  ),
                ),
                Text(
                  '${context.uiText('Giá trị hiện tại')}: $current',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            tooltip: context.uiText('Điền trường'),
            onPressed: _writeBusy || !editable
                ? null
                : () => _fillFormField(field),
          ),
        ],
      ),
    );
  }

  Future<void> _saveChanges() async {
    if (_writeBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Lưu thay đổi')),
        content: Text(
          dialogContext.uiText('Lưu thay đổi vào file gốc?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Lưu thay đổi')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final handle = await _ensureWriteHandle();
    if (handle == null || !mounted) return;
    setState(() => _writeBusy = true);
    try {
      handle.save();
      _refreshFromHandle(handle);
    } catch (e) {
      if (!mounted) return;
      _handleOpError(e);
      return;
    } finally {
      if (mounted) setState(() => _writeBusy = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText('Đã lưu thay đổi'))),
    );
  }

  Future<void> _load({String? password}) async {
    setState(() => _stage = _DocToolsStage.loading);
    try {
      final info = await widget.service.fetchInfo(
        widget.absolutePath,
        password: password,
      );
      if (!mounted) return;
      setState(() {
        if (info == null) {
          _stage = _DocToolsStage.absent;
        } else {
          _info = info;
          _password = password;
          _stage = _DocToolsStage.ready;
        }
      });
      if (info != null) {
        _loadComments();
        _loadFormFields();
      }
    } on DocEngineException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = e.kind == DocEngineErrorKind.needsPassword
            ? _DocToolsStage.needsPassword
            : _DocToolsStage.error;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _stage = _DocToolsStage.error);
    }
  }

  Future<void> _extract({List<int>? pages}) async {
    if (_extracting) return;
    setState(() => _extracting = true);
    try {
      final extracted = await widget.service.extractText(
        widget.absolutePath,
        password: _password,
        pages: pages,
      );
      if (!mounted) return;
      setState(() => _extracting = false);
      if (extracted == null) {
        setState(() => _stage = _DocToolsStage.absent);
        return;
      }
      await _showExtractedDialog(
        DocEngineToolsService.joinExtractedText(extracted),
      );
    } on DocEngineException catch (e) {
      if (!mounted) return;
      setState(() {
        _extracting = false;
        if (e.kind == DocEngineErrorKind.needsPassword) {
          _stage = _DocToolsStage.needsPassword;
        }
      });
    } on Object {
      if (!mounted) return;
      setState(() => _extracting = false);
    }
  }

  Future<void> _showExtractedDialog(String text) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          dialogContext.uiText('Văn bản trích từ Document Engine'),
          style: const TextStyle(fontSize: 15),
        ),
        content: SizedBox(
          width: 560,
          height: 340,
          child: SingleChildScrollView(
            child: SelectableText(
              text.isEmpty ? '—' : text,
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (!dialogContext.mounted) return;
              ScaffoldMessenger.of(dialogContext).showSnackBar(
                SnackBar(
                  content: Text(dialogContext.uiText('Đã sao chép văn bản')),
                ),
              );
            },
            child: Text(dialogContext.uiText('Sao chép')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.uiText('Đóng')),
          ),
        ],
      ),
    );
  }

  void _showCheckError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Không thực hiện được kiểm tra.')),
      ),
    );
  }

  /// Phase 3 S5 (chỉ-đọc): chạy `accessibility_check` + `pdfa_verify` trên
  /// bản đã lưu qua DocEngineCheckService, hiện báo cáo dạng danh sách.
  /// Không mở phiên ghi, không bẩn phiên, không liên quan nút Lưu.
  Future<void> _runCheck() async {
    if (_checking || _writeBusy) return;
    setState(() => _checking = true);
    try {
      final report = await widget.checkService.check(
        widget.absolutePath,
        password: _password,
      );
      if (!mounted) return;
      setState(() => _checking = false);
      if (report == null) {
        setState(() => _stage = _DocToolsStage.absent);
        return;
      }
      await _showCheckReportDialog(report);
    } on DocEngineException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        if (e.kind == DocEngineErrorKind.needsPassword) {
          _stage = _DocToolsStage.needsPassword;
        }
      });
      if (e.kind != DocEngineErrorKind.needsPassword) _showCheckError();
    } on Object {
      if (!mounted) return;
      setState(() => _checking = false);
      _showCheckError();
    }
  }

  Future<void> _showCheckReportDialog(DocEngineCheckReport report) {
    final a11y = report.accessibility;
    final pdfa = report.pdfa;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          dialogContext.uiText('Báo cáo kiểm tra'),
          style: const TextStyle(fontSize: 15),
        ),
        content: SizedBox(
          width: 560,
          height: 420,
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  dialogContext.uiText('Kiểm tra trên bản đã lưu bằng Document Engine.'),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
              Wrap(
                spacing: 12,
                children: [
                  Text(
                    '${dialogContext.uiText('Đạt')}: ${a11y.passed}',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  Text(
                    '${dialogContext.uiText('Lỗi')}: ${a11y.failed}',
                    style: const TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                  Text(
                    '${dialogContext.uiText('Cần rà soát')}: ${a11y.manual}',
                    style: const TextStyle(color: AppColors.warning, fontSize: 13),
                  ),
                  Text(
                    '${dialogContext.uiText('Bỏ qua')}: ${a11y.skipped}',
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                dialogContext.uiText('Kiểm tra PDF/A'),
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${pdfa.level}: '
                '${dialogContext.uiText(pdfa.compliant ? 'Đạt chuẩn PDF/A' : 'Không đạt chuẩn PDF/A')}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final issue in pdfa.issues)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    [
                      '${dialogContext.uiText('Điều khoản')} ${issue.clause}',
                      if (issue.page != null)
                        '${dialogContext.uiText('Trang')} ${issue.page}',
                      if (issue.fixable)
                        dialogContext.uiText('Có thể tự sửa'),
                      issue.message,
                    ].join(' · '),
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (pdfa.issues.isEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  dialogContext.uiText('Không có mục không đạt PDF/A'),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
              const Divider(height: 20),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  dialogContext.uiText('Mục kiểm tra truy cập'),
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final item in a11y.items)
                _checkItemTile(dialogContext, item),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.uiText('Đóng')),
          ),
        ],
      ),
    );
  }

  Widget _checkItemTile(
    BuildContext context,
    DocEngineAccessibilityItem item,
  ) {
    final statusKey =
        kDocEngineAccessibilityStatusLabels[item.status] ?? item.status;
    final hintKey = kDocEngineAccessibilityRuleHints[item.rule] ??
        item.name ??
        item.rule;
    final categoryKey =
        kDocEngineAccessibilityCategoryLabels[item.category] ?? item.category;
    return ListTile(
      dense: true,
      leading: Icon(
        switch (item.status) {
          'passed' => Icons.check_circle_outline,
          'failed' => Icons.error_outline,
          'manual' => Icons.visibility_outlined,
          _ => Icons.remove_circle_outline,
        },
        color: switch (item.status) {
          'passed' => AppColors.success,
          'failed' => AppColors.danger,
          'manual' => AppColors.warning,
          _ => Colors.white38,
        },
        size: 18,
      ),
      title: Text(
        '${context.uiText(statusKey)} · ${context.uiText(hintKey)}',
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
      subtitle: Text(
        [
          context.uiText(categoryKey),
          if (item.pages.isNotEmpty)
            '${context.uiText('Trang')}: ${item.pages.join(', ')}',
          if (item.messages.isNotEmpty) item.messages.first,
        ].join(' · '),
        style: const TextStyle(color: Colors.white54, fontSize: 11),
      ),
    );
  }

  /// Phase 3 S5 (chỉ-đọc): chọn file gốc (đường dẫn TUYỆT ĐỐI) rồi chạy
  /// `doc_compare` giữa bản đã lưu và file đó. Chỉ hiện số đếm + trang
  /// khác biệt do engine đo, không dựng diff engine riêng.
  Future<void> _compareWithOriginal() async {
    if (_checking || _writeBusy) return;
    final picker = widget.compareFilePicker ?? _defaultCompareFilePicker;
    final picked = await picker(context);
    if (picked == null || picked.isEmpty || !mounted) return;
    final otherPath = p.absolute(picked);
    setState(() => _checking = true);
    try {
      final report = await widget.checkService.compare(
        path: widget.absolutePath,
        password: _password,
        otherPath: otherPath,
        currentPageCount: _info?.pageCount ?? 0,
      );
      if (!mounted) return;
      setState(() => _checking = false);
      if (report == null) {
        setState(() => _stage = _DocToolsStage.absent);
        return;
      }
      await _showCompareReportDialog(report);
    } on DocEngineException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        if (e.kind == DocEngineErrorKind.needsPassword) {
          _stage = _DocToolsStage.needsPassword;
        }
      });
      if (e.kind != DocEngineErrorKind.needsPassword) _showCheckError();
    } on Object {
      if (!mounted) return;
      setState(() => _checking = false);
      _showCheckError();
    }
  }

  Future<void> _showCompareReportDialog(DocEngineCompareReport report) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          dialogContext.uiText('Báo cáo so sánh'),
          style: const TextStyle(fontSize: 15),
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dialogContext.uiText(
                    'So sánh bản đã lưu với file gốc bằng Document Engine.',
                  ),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const SizedBox(height: 12),
                if (report.identical) ...[
                  Text(
                    dialogContext.uiText('Không có khác biệt'),
                    style: const TextStyle(
                      color: AppColors.success,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ] else ...[
                  Text(
                    dialogContext.uiText('Khác biệt văn bản'),
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${dialogContext.uiText('Thay thế')}: ${report.replaced} · '
                    '${dialogContext.uiText('Thêm')}: ${report.inserted} · '
                    '${dialogContext.uiText('Xoá')}: ${report.deleted}',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${dialogContext.uiText('Từ cũ')}: ${report.oldWords} · '
                    '${dialogContext.uiText('Từ mới')}: ${report.newWords}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  if (report.pagesDiffer) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${dialogContext.uiText('Số trang')}: '
                      '${report.otherPageCount} → ${report.currentPageCount}',
                      style: const TextStyle(
                        color: AppColors.warning,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (report.changedPages.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${dialogContext.uiText('Trang khác biệt')}: '
                      '${report.changedPages.join(', ')}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 10),
                Text(
                  dialogContext.uiText(
                    'Chỉ báo số lượng và trang khác biệt do Document Engine đo được.',
                  ),
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.uiText('Đóng')),
          ),
        ],
      ),
    );
  }

  String _fmtPt(double value) => value == value.roundToDouble()
      ? '${value.toInt()}'
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
            child: Row(
              children: [
                Icon(
                  Icons.handyman_outlined,
                  color: TabPalette.read.color,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.uiText('Công cụ tài liệu'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.uiText('Đóng'),
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white70,
                    size: 20,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(context)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return switch (_stage) {
      _DocToolsStage.loading => _messageBody(
          context,
          child: const CircularProgressIndicator(),
          text: context.uiText('Đang đọc tài liệu…'),
        ),
      _DocToolsStage.absent => _messageBody(
          context,
          icon: Icons.handyman_outlined,
          text: context.uiText('Document Engine chưa được cài trên máy này.'),
          action: FilledButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const EnginePackScreen(),
                ),
              );
            },
            child: Text(context.uiText('Mở quản lý gói engine')),
          ),
        ),
      _DocToolsStage.needsPassword => _passwordBody(context),
      _DocToolsStage.error => _messageBody(
          context,
          icon: Icons.error_outline,
          text: context.uiText(
            'Không đọc được tài liệu bằng Document Engine.',
          ),
          action: OutlinedButton(
            onPressed: () => _load(password: _password),
            child: Text(context.uiText('Thử lại')),
          ),
        ),
      _DocToolsStage.ready => _readyBody(context),
    };
  }

  Widget _messageBody(
    BuildContext context, {
    IconData? icon,
    Widget? child,
    required String text,
    Widget? action,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      children: [
        if (icon != null) ...[
          Icon(icon, color: Colors.white54, size: 44),
          const SizedBox(height: 16),
        ],
        if (child != null) Center(child: child),
        const SizedBox(height: 16),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        if (action != null) ...[
          const SizedBox(height: 20),
          Center(child: action),
        ],
      ],
    );
  }

  Widget _passwordBody(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        const Icon(Icons.lock_outline, color: Colors.white54, size: 44),
        const SizedBox(height: 16),
        Text(
          context.uiText('Tài liệu có mật khẩu'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.uiText('Nhập mật khẩu để Document Engine đọc tài liệu.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _passwordController,
          obscureText: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            labelText: context.uiText('Mật khẩu'),
          ),
          onSubmitted: (value) => _load(password: value),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => _load(password: _passwordController.text),
          child: Text(context.uiText('Đọc tài liệu')),
        ),
      ],
    );
  }

  Widget _readyBody(BuildContext context) {
    final info = _info!;
    final title = info.title ?? info.name;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        if (info.dirty) _dirtyBanner(context),
        _infoRow(context, 'Tiêu đề', title ?? '—'),
        if (info.author != null) _infoRow(context, 'Tác giả', info.author!),
        _infoRow(context, 'Số trang', '${info.pageCount}'),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            context.uiText('Trang'),
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        for (final page in info.pages)
          ListTile(
            dense: true,
            leading: Text(
              '#${page.page}',
              style: TextStyle(
                color: page.page == _currentPage
                    ? TabPalette.read.color
                    : Colors.white54,
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
            title: Text(
              page.label,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
            subtitle: Text(
              '${_fmtPt(page.width)} × ${_fmtPt(page.height)} pt'
              '${page.rotation == 0 ? '' : ' · ${page.rotation}°'}',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
        const SizedBox(height: 16),
        if (_extracting || _checking) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _extracting || _currentPage == null
                    ? null
                    : () => _extract(pages: [_currentPage!]),
                child: Text(context.uiText('Xem văn bản trang hiện tại')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: _extracting ? null : () => _extract(),
                child: Text(context.uiText('Xem toàn bộ văn bản')),
              ),
            ),
          ],
        ),
        if (_comments != null) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.uiText('Ghi chú trong file'),
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final comment in _comments!) _commentTile(context, comment),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            icon: const Icon(Icons.note_add_outlined, size: 18),
            label: Text(context.uiText('Thêm ghi chú…')),
            onPressed: _writeBusy || _currentPage == null
                ? null
                : _addNoteToCurrentPage,
          ),
        ],
        if (_formFields != null) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.uiText('Biểu mẫu'),
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_formFields!.isEmpty)
            Text(
              context.uiText('Tệp này không có biểu mẫu điền được.'),
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            )
          else
            for (final field in _formFields!) _formFieldTile(context, field),
          if (_formFields!.isNotEmpty) ...[
            const SizedBox(height: 4),
            OutlinedButton.icon(
              icon: const Icon(
                Icons.local_fire_department_outlined,
                size: 18,
              ),
              label: Text(context.uiText('Đốt biểu mẫu vào trang…')),
              onPressed: _writeBusy ? null : _confirmFlattenFields,
            ),
          ],
        ],
        if (_currentPage != null) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.uiText('Chỉnh sửa trang hiện tại'),
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          OutlinedButton.icon(
            key: const ValueKey('doc_tools_edit_text_btn'),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(context.uiText('Sửa chữ…')),
            onPressed: _writeBusy ? null : _editTextOnCurrentPage,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.rotate_right, size: 18),
                  label: Text(context.uiText('Xoay 90°')),
                  onPressed: _writeBusy
                      ? null
                      : () => _runWriteOp(
                          (handle) =>
                              handle.rotatePages([_currentPage!], 90),
                          doneMessageKey: 'Đã xoay trang',
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(context.uiText('Xoá trang')),
                  onPressed:
                      _writeBusy || info.pageCount <= 1
                      ? null
                      : _confirmDeleteCurrentPage,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.add_box_outlined, size: 18),
            label: Text(context.uiText('Chèn trang trống sau trang này')),
            onPressed: _writeBusy ? null : _insertBlankAfterCurrent,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_open_outlined, size: 18),
            label: Text(context.uiText('Chèn trang từ file…')),
            onPressed: _writeBusy ? null : _insertFromFileAfterCurrent,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  label: Text(context.uiText('Chuyển lên')),
                  onPressed: _writeBusy || _currentPage! <= 1
                      ? null
                      : () => _moveCurrentPage(-1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.arrow_downward, size: 18),
                  label: Text(context.uiText('Chuyển xuống')),
                  onPressed: _writeBusy || _currentPage! >= info.pageCount
                      ? null
                      : () => _moveCurrentPage(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.text_fields_outlined, size: 18),
            label: Text(context.uiText('Thêm watermark…')),
            onPressed: _writeBusy ? null : _confirmWatermark,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.image_outlined, size: 18),
            label: Text(context.uiText('Xuất ảnh trang này')),
            onPressed: _writeBusy ? null : _exportCurrentPage,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.local_fire_department_outlined, size: 18),
            label: Text(context.uiText('Đốt ghi chú vào PDF…')),
            onPressed: _writeBusy ? null : _confirmFlatten,
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText('Mọi thay đổi chỉ áp dụng sau khi bấm Lưu.'),
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            context.uiText('Gộp & tách'),
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.merge_outlined, size: 18),
          label: Text(context.uiText('Gộp với file PDF khác…')),
          onPressed: _writeBusy ? null : _confirmCombine,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.call_split_outlined, size: 18),
          label: Text(context.uiText('Tách tài liệu…')),
          onPressed: _writeBusy ? null : _confirmSplit,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.archive_outlined, size: 18),
          label: Text(context.uiText('Tạo bản nén…')),
          onPressed: _writeBusy ? null : _createReducedCopy,
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            context.uiText('Chữ ký số'),
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          context.uiText('File gốc được giữ nguyên; bản ký được tạo riêng.'),
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.approval_outlined, size: 18),
          label: Text(context.uiText('Ký bản sao…')),
          onPressed: _writeBusy ? null : _confirmDigitalSignature,
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            context.uiText('Bảo mật'),
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.lock_outline, size: 18),
          label: Text(context.uiText('Đặt mật khẩu mở file…')),
          onPressed: _writeBusy ? null : _confirmProtect,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.lock_open_outlined, size: 18),
          label: Text(context.uiText('Bỏ mật khẩu…')),
          onPressed: _writeBusy ? null : _confirmUnprotect,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.visibility_off_outlined, size: 18),
          label: Text(context.uiText('Che vùng nhạy cảm…')),
          onPressed: _writeBusy ? null : _confirmRedact,
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            context.uiText('Kiểm tra & so sánh'),
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          context.uiText(
            'Kiểm tra chạy trên bản đã lưu; thay đổi chưa lưu chưa được kiểm tra.',
          ),
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: Text(context.uiText('Kiểm tra')),
                onPressed: _checking || _writeBusy ? null : _runCheck,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.compare_arrows, size: 18),
                label: Text(context.uiText('So sánh với file gốc…')),
                onPressed: _checking || _writeBusy ? null : _compareWithOriginal,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Hàng trạng thái thay đổi chưa lưu: hoàn tác/làm lại theo ngăn xếp
  /// của engine và lưu xuống file gốc (có xác nhận ở [_saveChanges]).
  Widget _dirtyBanner(BuildContext context) {
    final info = _info!;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.edit_outlined,
            color: AppColors.warning,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.uiText('Thay đổi chưa lưu'),
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: _writeBusy || !info.canUndo
                ? null
                : () => _undoRedo(redo: false),
            child: Text(context.uiText('Hoàn tác')),
          ),
          TextButton(
            onPressed: _writeBusy || !info.canRedo
                ? null
                : () => _undoRedo(redo: true),
            child: Text(context.uiText('Làm lại')),
          ),
          FilledButton(
            onPressed: _writeBusy ? null : _saveChanges,
            child: Text(context.uiText('Lưu thay đổi')),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(BuildContext context, String labelKey, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              context.uiText(labelKey),
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditTextDialog extends StatefulWidget {
  const _EditTextDialog({required this.initialOldText});

  final String initialOldText;

  @override
  State<_EditTextDialog> createState() => _EditTextDialogState();
}

class _EditTextDialogState extends State<_EditTextDialog> {
  late final TextEditingController _oldController = TextEditingController(
    text: widget.initialOldText,
  );
  final TextEditingController _newController = TextEditingController();

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Sửa chữ')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('doc_tools_edit_text_old_field'),
            controller: _oldController,
            decoration: InputDecoration(
              labelText: context.uiText('Chữ gốc (gợi ý)'),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('doc_tools_edit_text_new_field'),
            controller: _newController,
            decoration: InputDecoration(
              labelText: context.uiText('Chữ mới'),
            ),
            maxLines: 2,
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_newController.text),
          child: Text(context.uiText('Tiếp tục')),
        ),
      ],
    );
  }
}
