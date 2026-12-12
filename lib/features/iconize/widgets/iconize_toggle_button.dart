// lib/features/iconize/widgets/iconize_toggle_button.dart
//
// ICONIZE-001d — nút "Icon hóa" cho header các panel dịch Tab Đọc.
//
//  - Tap / Space / Enter (khi focus): bật/tắt toggle (persist qua
//    IconizeSettings). Lần bật đầu sẽ nạp engine lười + làm mới map ảnh
//    user từ VocabularyProvider.
//  - Nhấn giữ / Shift+Enter / phím menu ngữ cảnh / custom semantics
//    action (TalkBack): mở sheet mật độ + cài đặt (blueprint Khối B;
//    nghiệm thu HUB #355 vòng 2 mục 2 — phải có đường bàn phím/AT,
//    không chỉ long-press).
//  - Đang BẬT mà user đổi/xóa ảnh từ vựng → listener VocabularyProvider
//    gọi refreshVocabIcons (gộp microtask), câu đang hiển thị tính lại
//    qua sourcesRevision (vòng 2 mục 1 — trước đây chỉ refresh lúc bật).
//  - Asset hỏng (status=disabled): nút chuyển badge lỗi — tooltip giải
//    thích, không crash, không retry (blueprint 3.8).

import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../providers/vocabulary_provider.dart';
import '../iconize_service.dart';
import '../iconize_settings.dart';
import 'iconize_density_sheet.dart';

/// Intent riêng cho "mở cài đặt mật độ" qua bàn phím — tách khỏi
/// ActivateIntent (Space/Enter) vốn dành cho bật/tắt.
class OpenIconizeDensityIntent extends Intent {
  const OpenIconizeDensityIntent();
}

class IconizeToggleButton extends StatefulWidget {
  const IconizeToggleButton({super.key});

  @override
  State<IconizeToggleButton> createState() => _IconizeToggleButtonState();
}

class _IconizeToggleButtonState extends State<IconizeToggleButton> {
  final IconizeSettings _settings = IconizeSettings();
  final IconizeService _service = IconizeService();

  VocabularyProvider? _vocab;
  bool _vocabRefreshQueued = false;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onChanged);
    _service.addListener(_onChanged);
    _settings.init().then((_) {
      // Toggle đã bật từ session trước → nạp lại engine sớm. Dời ra sau
      // frame đầu: ensureLoaded notify ĐỒNG BỘ — không được chạm vào
      // listeners khác giữa build phase.
      if (mounted && _settings.enabled) _activate();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Nghe VocabularyProvider NGOÀI build (không rebuild theo nó): đổi/xóa
    // ảnh khi Iconize đang bật phải tự làm mới map icon — notify đến từ
    // provider, không phải mỗi build, nên không có chuyện nạp lặp theo frame.
    final vocab = Provider.of<VocabularyProvider>(context, listen: false);
    if (!identical(vocab, _vocab)) {
      _vocab?.removeListener(_onVocabChanged);
      _vocab = vocab..addListener(_onVocabChanged);
    }
  }

  @override
  void dispose() {
    _settings.removeListener(_onChanged);
    _service.removeListener(_onChanged);
    _vocab?.removeListener(_onVocabChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onVocabChanged() {
    // Tắt thì khỏi refresh — _activate() lúc bật lại luôn làm mới từ đầu.
    if (!_settings.enabled || _service.isDisabled) return;
    if (_vocabRefreshQueued) return;
    _vocabRefreshQueued = true;
    // Gộp microtask: import/sửa hàng loạt notify dồn dập → 1 lần refresh.
    Future.microtask(() {
      _vocabRefreshQueued = false;
      if (!mounted || !_settings.enabled) return;
      final vocab = _vocab;
      if (vocab != null) _service.refreshVocabIcons(vocab.allWords);
    });
  }

  void _activate() {
    // Hai việc chạy song song CHỦ ĐÍCH — thứ tự về đích không cần đoán:
    // mỗi bên tự bump IconizeService.sourcesRevision khi xong, nên dù ảnh
    // nạp xong TRƯỚC hay SAU engine ready, IconizeSentenceText đều thấy
    // khóa cache lệch và tính lại (nghiệm thu HUB #355 mục 2).
    _service.ensureLoaded();
    _service.refreshVocabIcons(
      Provider.of<VocabularyProvider>(context, listen: false).allWords,
    );
  }

  void _onTap() {
    HapticFeedback.selectionClick();
    if (_service.isDisabled) return; // badge lỗi — không bật được
    final next = !_settings.enabled;
    _settings.setEnabled(next);
    if (next) _activate();
  }

  void _openDensitySheet() {
    if (_service.isDisabled) return;
    IconizeDensitySheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = _service.isDisabled;
    final active = _settings.enabled && !disabled;
    final tooltip = disabled
        ? context.uiText('Icon hóa tạm tắt do lỗi dữ liệu')
        : context.uiText('Icon hóa — nhấn giữ để chỉnh mật độ');
    final sheetActionLabel = context.uiText('Mở cài đặt mật độ icon hóa');
    return Semantics(
      // container: node riêng — cấu hình button/toggled/custom action gộp
      // chắc chắn với tap/focus của InkWell thành MỘT nút đọc được.
      container: true,
      button: true,
      enabled: !disabled,
      toggled: active,
      customSemanticsActions: disabled
          ? const {}
          : {
              CustomSemanticsAction(label: sheetActionLabel):
                  _openDensitySheet,
            },
      child: Tooltip(
        message: tooltip,
        child: Shortcuts(
          shortcuts: const {
            // Space/Enter đã là ActivateIntent mặc định (bật/tắt qua onTap
            // của InkWell). Hai phím dưới mở CÀI ĐẶT — đường bàn phím thay
            // cho nhấn giữ.
            SingleActivator(LogicalKeyboardKey.enter, shift: true):
                OpenIconizeDensityIntent(),
            SingleActivator(LogicalKeyboardKey.contextMenu):
                OpenIconizeDensityIntent(),
          },
          child: Actions(
            actions: {
              OpenIconizeDensityIntent:
                  CallbackAction<OpenIconizeDensityIntent>(
                onInvoke: (_) {
                  HapticFeedback.mediumImpact();
                  _openDensitySheet();
                  return null;
                },
              ),
            },
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                // InkWell cho focus ring + kích hoạt Space/Enter sẵn có —
                // GestureDetector trần không có đường bàn phím nào.
                onTap: _onTap,
                onLongPress: disabled
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        _openDensitySheet();
                      },
                canRequestFocus: !disabled,
                customBorder: const CircleBorder(),
                child: Container(
                  // 40×40: sàn vùng chạm của guard repo (BoxConstraints
                  // ≥40) — icon 17px giữ nguyên thị giác gọn của header;
                  // đồng bộ _HeaderBtn 30×30 là việc design chung, đã nêu
                  // ở PR cho owner quyết.
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  child: Icon(
                    disabled
                        ? Icons.image_not_supported_outlined
                        : Icons.emoji_symbols_rounded,
                    size: 17,
                    color: disabled
                        ? Colors.grey[700]
                        : active
                            ? const Color(0xFF66BB6A)
                            : Colors.white70,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
