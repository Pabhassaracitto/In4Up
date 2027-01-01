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
// Các thao tác GHI (gộp/tách/trang/mật khẩu/watermark/đốt ghi chú)
// chưa nằm ở sheet này — mỗi thao tác sẽ có đường riêng có xác nhận
// và undo ở các lát cắt sau, không đi qua sheet chỉ-đọc này.

import 'package:flutter/services.dart';
import 'package:in4up_docs/in4up_docs.dart';
import 'package:path/path.dart' as p;

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/glass_modal.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../screens/settings/engine_pack_screen.dart';
import '../../great_library/services/doc_engine_info_service.dart';
import '../../great_library/services/doc_engine_tool_runner.dart';

/// Mở sheet công cụ tài liệu cho [filePath] (đường dẫn từ reader; sẽ
/// được tuyệt đối hoá vì engine đòi path tuyệt đối). [currentPage] là
/// số trang 1-based đang xem — dùng cho nút "trang hiện tại".
Future<void> showDocToolsSheet(
  BuildContext context, {
  required String filePath,
  int? currentPage,
  DocEngineToolRunner? runner,
}) {
  final service = DocEngineToolsService(runner ?? DocEngineToolRunner());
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
      absolutePath: p.absolute(filePath),
      currentPage: currentPage,
    ),
  );
}

class DocToolsSheet extends StatefulWidget {
  const DocToolsSheet({
    super.key,
    required this.service,
    required this.absolutePath,
    this.currentPage,
  });

  final DocEngineToolsService service;

  /// Đường dẫn TUYỆT ĐỐI tới file (engine từ chối đường tương đối).
  final String absolutePath;

  /// Trang đang xem (1-based) hoặc null khi không rõ.
  final int? currentPage;

  @override
  State<DocToolsSheet> createState() => _DocToolsSheetState();
}

enum _DocToolsStage { loading, absent, needsPassword, error, ready }

class _DocToolsSheetState extends State<DocToolsSheet> {
  _DocToolsStage _stage = _DocToolsStage.loading;
  DocEngineInfo? _info;
  String? _password;
  bool _extracting = false;
  final TextEditingController _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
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
              style: const TextStyle(
                color: Colors.white54,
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
        if (_extracting) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _extracting || widget.currentPage == null
                    ? null
                    : () => _extract(pages: [widget.currentPage!]),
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
      ],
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
