import 'dart:async';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:provider/provider.dart';

import '../models/vocabulary_type.dart';
import '../features/grammar/models/phrase_info.dart';
import '../models/word_entry.dart';
import '../providers/vocabulary_provider.dart';
import 'ipa_source_chip.dart';
import 'local_expression_suggestions.dart';
import '../services/vocabulary/local_expression_lexicon.dart';

/// ═══════════════════════════════════════════════════════════════
/// VOCAB ENTRY META — hiện + sửa thông tin từ đã lưu
/// (READ-630-02)
///
/// Dùng chung cho tap sheet của PDF + Web reader:
///  * `VocabEntryMetaInfo` — hiện IPA, nghĩa, ví dụ, loại, chủ đề và ngôn ngữ.
///  * `VocabEntryEditSheet` — sửa nghĩa/IPA/ví dụ/loại và thêm-bớt
///    chủ đề/ngôn ngữ NGAY TẠI ĐÓ.
///
/// BẢO ĐẢM KHÔNG MẤT DỮ LIỆU: chỉ sửa metadata; word, context, SM-2 và
/// ghi chú KHÔNG thay đổi.
/// Xóa 1 chủ đề/ngôn ngữ chỉ gỡ tag ("mất đi 1 tab mà thôi").
/// ═══════════════════════════════════════════════════════════════

/// Ngôn ngữ nền luôn gợi ý (beyond những ngôn ngữ đã có trong list).
const List<String> kBaseLanguages = ['en', 'vi', 'pali', 'my'];

/// WLIST-LANG-001: Validate mã ngôn ngữ tùy chỉnh (2-4 ký tự Latin a-z).
/// Trả về chuỗi thông báo lỗi hiển thị được cho người dùng, hoặc null nếu hợp lệ.
String? validateCustomLanguageCode(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) {
    return 'Mã ngôn ngữ không được để trống';
  }
  final normalized = trimmed.toLowerCase();
  if (!RegExp(r'^[a-z]+$').hasMatch(normalized)) {
    return 'Mã ngôn ngữ chỉ được chứa chữ cái Latin (a-z)';
  }
  if (normalized.length < 2 || normalized.length > 4) {
    return 'Mã ngôn ngữ phải từ 2 đến 4 ký tự (vd: pi, lo, my)';
  }
  return null;
}

/// WLIST-LANG-001: Chuẩn hóa mã ngôn ngữ tùy chỉnh sang lowercase trimmed,
/// hoặc null nếu không hợp lệ.
String? normalizeCustomLanguageCode(String? raw) {
  if (validateCustomLanguageCode(raw) != null) return null;
  return raw!.trim().toLowerCase();
}

String labelForLanguage(String code) {
  switch (code) {
    case 'en':
      return 'Tiếng Anh';
    case 'vi':
      return 'Tiếng Việt';
    case 'pali':
      return 'Pali';
    case 'my':
      return 'Burmese';
    default:
      return code;
  }
}

/// Hàng thông tin đầy đủ cho entry đã lưu (hiện trong tap sheet).
class VocabEntryMetaInfo extends StatelessWidget {
  final WordEntry entry;
  final String? sourceWord;
  final VoidCallback? onEdit;

  const VocabEntryMetaInfo({super.key, required this.entry, this.sourceWord, this.onEdit});

  @override
  Widget build(BuildContext context) {
    final phonetic = (entry.phonetic ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sourceWord != null && sourceWord!.trim().toLowerCase() != entry.word.trim().toLowerCase()) ...[
          Text('${context.uiText('Đánh giá dùng chung với mục từ')}: ${entry.word}'),
          const SizedBox(height: 8),
        ],
        if ((entry.partOfSpeech ?? '').isNotEmpty)
          Text('${context.uiText('Từ loại')}: ${entry.partOfSpeech}'),
        if ((entry.senseLabel ?? '').isNotEmpty)
          Text('${context.uiText('Nhãn nghĩa')}: ${entry.senseLabel}'),
        if (LocalExpressionLexicon.byId(entry.expressionId) case final reading?)
          Text('${reading.form} · ${reading.gloss} · ${reading.provenance}'),
        if (entry.phraseKind != null)
          Text(context.uiText(PhraseKind.values
              .where((kind) => kind.wireName == entry.phraseKind)
              .firstOrNull?.labelKey ?? 'Cụm từ')),
        if (entry.surfaceForms.isNotEmpty) ...[
          Text(context.uiText('Biến thể đã xác nhận (bấm × để bỏ liên kết)')),
          Wrap(
            spacing: 8,
            children: entry.surfaceForms.map((form) => InputChip(
              label: Text(form),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              deleteButtonTooltipMessage: context.uiText('Bỏ liên kết biến thể'),
              onDeleted: () => context.read<VocabularyProvider>()
                  .unlinkSurfaceForm(entry.id, form),
            )).toList(),
          ),
        ],
        Row(
          children: [
            const Icon(Icons.info_outline, size: 14, color: Colors.white54),
            const SizedBox(width: 6),
            Text(
              'Thông tin từ đã lưu',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            if (onEdit != null)
              TextButton(
                onPressed: onEdit,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF64B5F6),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_outlined, size: 13),
                    SizedBox(width: 3),
                    Text(
                      'Sửa',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // IPA
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.record_voice_over_outlined, size: 13, color: Colors.white38),
              const SizedBox(width: 6),
              Text(
                'IPA',
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  phonetic.isEmpty ? '—' : phonetic,
                  style: TextStyle(
                    color: phonetic.isEmpty ? Colors.white24 : const Color(0xFF90CAF9),
                    fontSize: 12,
                    fontStyle: phonetic.isEmpty ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
              ),
              // Chip nguồn IPA (READ-IPA-002) — mdx/cmu/g2p/user.
              if (phonetic.isNotEmpty &&
                  (entry.phoneticSource ?? '').isNotEmpty) ...[
                const SizedBox(width: 6),
                IpaSourceChip(source: entry.phoneticSource!),
              ],
            ],
          ),
        ),
        if (entry.displayMeanings.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          _MetaTextRow(
            icon: Icons.menu_book_outlined,
            label: 'Nghĩa',
            value: entry.displayMeanings,
            maxLines: null,
          ),
        ],
        if ((entry.example ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          _MetaTextRow(
            icon: Icons.format_quote_outlined,
            label: 'Ví dụ',
            value: entry.example!.trim(),
          ),
        ],
        const SizedBox(height: 6),
        // Loại từ/cụm/câu
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.category_outlined, size: 13, color: Colors.white38),
              const SizedBox(width: 6),
              Text('Loại', style: TextStyle(color: Colors.white38, fontSize: 11)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: entry.vocabType.bgColor,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  entry.vocabType.label(context),
                  style: TextStyle(
                    color: entry.vocabType.color,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // Chủ đề
        _MetaTagRow(
          icon: Icons.folder_outlined,
          label: 'Chủ đề',
          values: entry.topics,
          color: AppColors.warning,
        ),
        const SizedBox(height: 6),
        // Ngôn ngữ
        _MetaTagRow(
          icon: Icons.language_outlined,
          label: 'Ngôn ngữ',
          values: entry.languages
              .map((l) => labelForLanguage(l))
              .toList(),
          color: const Color(0xFF81C784),
        ),
      ],
    );
  }
}

class _MetaTextRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final int? maxLines;

  const _MetaTextRow({
    required this.icon,
    required this.label,
    required this.value,
    this.maxLines = 3,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 13, color: Colors.white38),
          const SizedBox(width: 6),
          SizedBox(
            width: 42,
            child: Text(
              context.uiText(label),
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaTagRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final List<String> values;
  final Color color;

  const _MetaTagRow({
    required this.icon,
    required this.label,
    required this.values,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 13, color: Colors.white38),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(width: 8),
          Expanded(
            child: values.isEmpty
                ? const Text(
                    '—',
                    style: TextStyle(color: Colors.white24, fontSize: 11),
                  )
                : Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: values
                        .map((v) => _MetaTag(label: v, color: color))
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  final String label;
  final Color color;

  const _MetaTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Sheet sửa thông tin entry đã lưu — IPA, loại, chủ đề, ngôn ngữ.
/// Chỉ sửa meta + tag; word/context/SM-2/ghi chú giữ nguyên.
class VocabEntryEditSheet {
  static Future<void> show(BuildContext context, WordEntry entry) {
    return showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: _VocabEntryEditSheet(entry: entry),
      ),
    );
  }
}

class _VocabEntryEditSheet extends StatefulWidget {
  final WordEntry entry;

  const _VocabEntryEditSheet({required this.entry});

  @override
  State<_VocabEntryEditSheet> createState() => _VocabEntryEditSheetState();
}

class _VocabEntryEditSheetState extends State<_VocabEntryEditSheet> {
  late final TextEditingController _meaningCtrl;
  late final TextEditingController _posCtrl;
  late final TextEditingController _senseCtrl;
  String? _expressionId;
  bool _creatingSense = false;
  bool _senseError = false;
  late final TextEditingController _ipaCtrl;
  late final TextEditingController _exampleCtrl;
  late VocabularyType _selectedType;
  late Set<String> _topics;
  late Set<String> _languages;
  final TextEditingController _newTopicCtrl = TextEditingController();
  final TextEditingController _newLangCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _meaningCtrl = TextEditingController(text: widget.entry.meaning);
    _posCtrl = TextEditingController(text: widget.entry.partOfSpeech ?? '');
    _senseCtrl = TextEditingController(text: widget.entry.senseLabel ?? '');
    _expressionId = widget.entry.expressionId;
    _ipaCtrl = TextEditingController(text: widget.entry.phonetic ?? '');
    _exampleCtrl = TextEditingController(text: widget.entry.example ?? '');
    _selectedType = widget.entry.vocabType;
    _topics = widget.entry.topics.toSet();
    _languages = widget.entry.languages.toSet();
  }

  @override
  void dispose() {
    _meaningCtrl.dispose();
    _posCtrl.dispose();
    _senseCtrl.dispose();
    _ipaCtrl.dispose();
    _exampleCtrl.dispose();
    _newTopicCtrl.dispose();
    _newLangCtrl.dispose();
    super.dispose();
  }

  List<String> get _suggestedTopics {
    final provider = context.read<VocabularyProvider>();
    return provider.allTopics.where((t) => !_topics.contains(t)).toList()
      ..sort();
  }

  List<String> get _suggestedLanguages {
    final provider = context.read<VocabularyProvider>();
    final set = <String>{...provider.allLanguages, ...kBaseLanguages}
      ..removeAll(_languages);
    return set.toList()..sort();
  }

  void _save() {
    final provider = context.read<VocabularyProvider>();
    provider.updateWord(
      widget.entry.id,
      meaning: _meaningCtrl.text.trim(),
      partOfSpeech: _posCtrl.text.trim().toLowerCase(),
      senseLabel: _senseCtrl.text.trim(),
      expressionId: _expressionId ?? '',
      phonetic: _ipaCtrl.text.trim(),
      example: _exampleCtrl.text.trim(),
      vocabType: _selectedType,
      topics: _topics.toList(),
      languages: _languages.toList(),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _createSense() async {
    setState(() { _creatingSense = true; _senseError = false; });
    try {
      await context.read<VocabularyProvider>().createSeparateSense(widget.entry.id,
        senseLabel: _senseCtrl.text, meaning: _meaningCtrl.text,
        partOfSpeech: _posCtrl.text);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => _senseError = true);
    } finally {
      if (mounted) setState(() => _creatingSense = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.entry.word,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Icon(Icons.lock_outline, size: 14, color: Colors.white24),
                const SizedBox(width: 4),
                Text(
                  context.uiText('từ + ngữ cảnh giữ nguyên'),
                  style: TextStyle(color: Colors.white24, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _posCtrl,
              decoration: _fieldDecoration('Từ loại'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _senseCtrl,
              decoration: _fieldDecoration('Nhãn nghĩa'),
            ),
            const SizedBox(height: 16),
            if (_expressionId != null) InputChip(
              label: Text(LocalExpressionLexicon.byId(_expressionId)?.form ?? _expressionId!),
              deleteButtonTooltipMessage: context.uiText('Bỏ nghĩa cụm đã chọn'),
              onDeleted: () => setState(() => _expressionId = null),
            ),
            LocalExpressionSuggestions(
              text: widget.entry.word,
              language: _languages.length == 1 ? _languages.single : '',
              onSelected: (reading) => setState(() => _expressionId = reading.id),
            ),
            // ── Meaning ────────────────────────────────────
            TextField(
              controller: _meaningCtrl,
              maxLines: 2,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: _fieldDecoration(
                'Nghĩa / định nghĩa',
                hint: 'Giải thích ngắn cho từ hoặc cụm',
              ),
            ),
            const SizedBox(height: 14),

            // ── IPA ────────────────────────────────────────
            TextField(
              controller: _ipaCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: _fieldDecoration('Phiên âm / IPA', hint: '/.../'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _exampleCtrl,
              maxLines: 4,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: _fieldDecoration(
                'Câu ví dụ / ngữ cảnh',
                hint: 'Một câu tự nhiên có chứa từ hoặc cụm này',
              ),
            ),
            const SizedBox(height: 14),

            // ── Loại từ/cụm/câu ─────────────────────────────
            _sectionLabel('Loại (từ / cụm / câu / đoạn)'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: VocabularyType.values.map((type) {
                final selected = _selectedType == type;
                return ChoiceChip(
                  label: Text(
                    type.label(context),
                    style: TextStyle(
                      color: selected ? Colors.white : Colors.grey,
                      fontSize: 11.5,
                    ),
                  ),
                  selected: selected,
                  selectedColor: type.color,
                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                  side: BorderSide.none,
                  onSelected: (value) {
                    if (value) setState(() => _selectedType = type);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // ── Chủ đề ──────────────────────────────────────
            _sectionLabel('Chủ đề (thêm / bớt — không mất từ)'),
            const SizedBox(height: 6),
            ..._buildTagEditor(
              selected: _topics,
              suggestions: _suggestedTopics,
              labelFor: (v) => v,
              color: AppColors.warning,
              inputCtrl: _newTopicCtrl,
              newHint: 'Tạo chủ đề mới…',
              onToggle: (value, add) {
                setState(() {
                  if (add) {
                    _topics.add(value);
                  } else {
                    _topics.remove(value);
                  }
                });
              },
            ),
            const SizedBox(height: 14),

            // ── Ngôn ngữ ────────────────────────────────────
            _sectionLabel('Ngôn ngữ (thêm / bớt — không mất từ)'),
            const SizedBox(height: 6),
            ..._buildTagEditor(
              selected: _languages,
              suggestions: _suggestedLanguages,
              labelFor: labelForLanguage,
              color: const Color(0xFF81C784),
              inputCtrl: _newLangCtrl,
              newHint: 'Ngôn ngữ mới…',
              onToggle: (value, add) {
                if (add) {
                  final err = validateCustomLanguageCode(value);
                  if (err != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.uiText(err)),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                    return;
                  }
                  final normalized = normalizeCustomLanguageCode(value)!;
                  final provider = context.read<VocabularyProvider>();
                  unawaited(provider.addCustomLanguage(normalized, select: false));
                  setState(() => _languages.add(normalized));
                } else {
                  setState(() => _languages.remove(value));
                }
              },
            ),
            const SizedBox(height: 18),

            const Text('Nghĩa riêng bắt đầu với lịch ôn mới và không sao chép nguồn. Mục gốc giữ nguyên.'),
            TextButton(
              onPressed: _creatingSense ? null : _createSense,
              child: const Text('Tạo mục nghĩa riêng'),
            ),
            if (_senseError) const Text('Nhập nhãn nghĩa mới và định nghĩa rồi thử lại.'),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _creatingSense ? null : _save,
                icon: const Icon(Icons.check, size: 18),
                label: const Text(
                  'Lưu thông tin',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.jade,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildTagEditor({
    required Set<String> selected,
    required List<String> suggestions,
    required String Function(String) labelFor,
    required Color color,
    required TextEditingController inputCtrl,
    required String newHint,
    required void Function(String value, bool add) onToggle,
  }) {
    return [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          // Đã chọn — có nút × để gỡ tag
          for (final value in selected)
            ActionChip(
              avatar: Icon(Icons.close, size: 12, color: color),
              label: Text(
                labelFor(value),
                style: TextStyle(color: color, fontSize: 11.5),
              ),
              backgroundColor: color.withValues(alpha: 0.14),
              side: BorderSide(color: color.withValues(alpha: 0.35)),
              onPressed: () => onToggle(value, false),
            ),
          // Gợi ý có sẵn trong WordList — tap để thêm
          for (final value in suggestions)
            ChoiceChip(
              label: Text(
                context.uiText('+ ${labelFor(value)}'),
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
              selected: false,
              backgroundColor: Colors.white.withValues(alpha: 0.04),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              onSelected: (_) => onToggle(value, true),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: inputCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: _fieldDecoration('', hint: newHint),
              onSubmitted: (value) {
                final v = value.trim();
                if (v.isEmpty) return;
                onToggle(v, true);
                inputCtrl.clear();
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            onPressed: () {
              final v = inputCtrl.text.trim();
              if (v.isEmpty) return;
              onToggle(v, true);
              inputCtrl.clear();
            },
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    ];
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(color: Colors.white54, fontSize: 11.5,
          fontWeight: FontWeight.w600),
    );
  }

  InputDecoration _fieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label.isEmpty ? null : context.uiText(label),
      hintText: hint == null ? null : context.uiText(hint),
      labelStyle: const TextStyle(color: Colors.white54),
      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.jade),
      ),
    );
  }
}
