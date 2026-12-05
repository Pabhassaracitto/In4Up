// §6 (owner 2026-11-24) — «Thêm từ nhanh» từ Home Screen Widget / chia sẻ.
//
// Vì sao KHÔNG có ô nhập trên widget: `RemoteViews` của Android chỉ dựng được
// bố cục tĩnh — không `EditText`, không `TextField`. Mọi ý định "gõ từ ngay
// trên widget" đều bất khả thi ở tầng hệ điều hành, không phải hạn chế của
// Flutter. Cách duy nhất đúng HIG: widget là *cửa vào* 1 chạm, còn ô nhập
// nằm trong app, bật sẵn bàn phím — đúng như Google Keep/Maps widget.
//
// Luồng:
//   Bấm «+ Từ» trên widget
//     → app mở, sheet này bật lên, con trỏ đã ở ô nhập
//     → gõ từ → Lưu
//     → `VocabularyBridge.addContextual` (một đường lưu dùng chung) rồi
//       `VocabularyProvider` tự gọi `IpaResolver` điền IPA (READ-IPA-002 —
//       waterfall auto/dict/g2p theo `ipa_save_source`).
//
// IPA KHÔNG điền ở widget: widget chạy Kotlin, không có SQLite từ điển lẫn
// G2P của app. Nhưng người dùng không phải làm gì thêm — IPA xuất hiện ngay
// sau khi lưu, trong WordList.

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/services/ipa_resolver.dart';
import 'package:in4up/services/storage_service.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';

class QuickAddWordSheet extends StatefulWidget {
  const QuickAddWordSheet({
    super.key,
    this.initialWord,
    this.autoFocus = true,
  });

  /// Từ điền sẵn — đến từ `in4up://action/add_word?w=…` hoặc từ văn bản được
  /// chia sẻ tới In4Up. `null` = ô trống, chờ người dùng gõ.
  final String? initialWord;

  /// Bật bàn phím ngay (mặc định). Tắt khi mở để xem lại một từ đã lưu.
  final bool autoFocus;

  /// Mở dưới dạng sheet trượt lên, trên mọi màn hình.
  static Future<void> show(
    BuildContext context, {
    String? initialWord,
    bool autoFocus = true,
  }) {
    return showAppGlassModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: QuickAddWordSheet(
          initialWord: initialWord,
          autoFocus: autoFocus,
        ),
      ),
    );
  }

  @override
  State<QuickAddWordSheet> createState() => _QuickAddWordSheetState();
}

class _QuickAddWordSheetState extends State<QuickAddWordSheet> {
  static const Color _accent = Color(0xFF53D6BD);

  late final TextEditingController _wordController =
      TextEditingController(text: widget.initialWord ?? '');
  late final TextEditingController _meaningController = TextEditingController();
  final FocusNode _wordFocus = FocusNode();

  bool _saving = false;

  /// IPA tra được sau khi lưu — hiện ngay tại chỗ để người dùng thấy việc
  /// "tự điền" đã xảy ra, không phải đoán.
  String? _resolvedIpa;

  @override
  void initState() {
    super.initState();
    if (widget.autoFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _wordFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _wordController.dispose();
    _meaningController.dispose();
    _wordFocus.dispose();
    super.dispose();
  }

  String get _word => _wordController.text.trim();

  bool get _canSave => _word.length >= 2 && !_saving;

  Future<void> _save() async {
    if (!_canSave) return;
    final word = _word;
    final meaning = _meaningController.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);

    // Dùng `VocabularyBridge` (cầu tĩnh) thay vì `context.read`: đây là
    // đường vào TỪ NGOÀI APP (widget/chia sẻ), có thể chạy trước khi
    // `VocabularyProvider` được gắn. Bridge trả `false` an toàn thay vì ném.
    final existedBefore = VocabularyBridge.hasWord(word);

    // Ngôn ngữ của TỪ (không phải của UI): lấy theo ngôn ngữ giao diện như
    // `QuickCaptureSaver` — máy học từ vựng tiếng Anh nhưng người dùng đọc
    // tiếng Việt thì từ vẫn là tiếng Anh; người Nhật học tiếng Nhật cũng vậy.
    final language = Localizations.localeOf(context).languageCode;

    final entry = VocabularyBridge.addContextual(
      text: word,
      meaning: meaning,
      example: word,
      language: language,
    );

    if (entry == null) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(context.uiText('Chưa lưu được từ này')),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // IPA: `addWord` đã lên lịch resolve nền; tra thêm một lần có chờ để
    // hiện kết quả ngay trong sheet (thấy kết quả > tin vào lời hứa).
    final ipa = await _resolveIpaPreview(entry, word);
    if (!mounted) return;

    setState(() {
      _saving = false;
      _resolvedIpa = ipa;
    });

    final label = existedBefore
        ? context.uiText('Từ đã có — đã bổ sung ngữ cảnh')
        : context.uiText('Đã thêm vào WordList');
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ipa == null || ipa.trim().isEmpty ? '$label · $word' : '$label · $word  /$ipa/',
        ),
        backgroundColor: const Color(0xFF1E5F3A),
        behavior: SnackBarBehavior.floating,
      ),
    );
    _meaningController.clear();
  }

  /// Tra IPA để hiện ngay. Không ghi đè: nếu provider đã điền thì lấy giá trị
  /// đó; nếu người dùng tắt `ipa_save_source` (`off`) thì trả `null` — tôn
  /// trọng lựa chọn đã lưu, không lách qua đường khác.
  Future<String?> _resolveIpaPreview(
    WordEntry entry,
    String word,
  ) async {
    final existing = entry.phonetic?.trim() ?? '';
    if (existing.isNotEmpty) return existing;
    final mode = IpaSaveMode.fromName(_ipaSaveSourceName());
    if (mode == IpaSaveMode.off) return null;
    try {
      final res = await IpaResolver.resolve(word, mode: mode);
      return res?.ipa;
    } catch (_) {
      // Tra IPA là phần thưởng, không phải điều kiện lưu — im lặng bỏ qua.
      return null;
    }
  }

  String _ipaSaveSourceName() => StorageService().getIpaSaveSource();

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.playlist_add_rounded, color: _accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.uiText('Thêm từ'),
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.uiText('Đóng'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close_rounded,
                      color: Colors.white54, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              context.uiText(
                'Gõ từ hoặc cụm từ. Nghĩa và phiên âm IPA sẽ được bổ sung tự động.',
              ),
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('quick_add_word_field'),
              controller: _wordController,
              focusNode: _wordFocus,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.none,
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _save(),
              style: const TextStyle(color: AppColors.ivory, fontSize: 16),
              decoration: InputDecoration(
                hintText: context.uiText('Từ hoặc cụm từ…'),
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _accent, width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('quick_add_meaning_field'),
              controller: _meaningController,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: const TextStyle(color: AppColors.ivory, fontSize: 15),
              decoration: InputDecoration(
                hintText: context.uiText('Nghĩa (tùy chọn)'),
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _accent, width: 1.4),
                ),
              ),
            ),
            if (_resolvedIpa != null && _resolvedIpa!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.record_voice_over_outlined,
                      size: 15, color: _accent),
                  const SizedBox(width: 6),
                  Text(
                    '/${_resolvedIpa!.trim()}/',
                    style: const TextStyle(
                      color: _accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _canSave ? _save : null,
                style: FilledButton.styleFrom(
                  backgroundColor: _accent.withValues(alpha: 0.16),
                  foregroundColor: _accent,
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.04),
                  disabledForegroundColor: Colors.white24,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: _accent.withValues(alpha: 0.3)),
                  ),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  context.uiText('Lưu vào WordList'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
