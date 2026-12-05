// lib/features/learn_by_heart/screens/item_editor_dialog.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:uuid/uuid.dart';
import '../models/chunk.dart';
import '../models/fsrs_models.dart';
import '../models/learn_by_heart_item.dart';
import '../models/line_timestamp.dart';
import '../models/recitation_category.dart';
import '../models/recitation_language.dart';
import '../models/review_state.dart';
import '../services/anki_cloze_parser.dart';
import '../services/cloze_generator.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../core/theme/app_colors.dart';
class ItemEditorDialog extends StatefulWidget {
  final LearnByHeartItem? initialItem;

  const ItemEditorDialog({super.key, this.initialItem});

  @override
  State<ItemEditorDialog> createState() => _ItemEditorDialogState();
}

class _ItemEditorDialogState extends State<ItemEditorDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleCtrl;
  late TextEditingController _subtitleCtrl;
  late TextEditingController _paliCtrl;
  late TextEditingController _viCtrl;
  late TextEditingController _shortMeaningCtrl;
  late TextEditingController _keywordsCtrl;
  late TextEditingController _lifeConnectionCtrl;

  RecitationCategory _category = RecitationCategory.dhammapada;
  String _sourceLang = 'pi';
  String _targetLang = 'vi';
  MemorizeSide _memorizeSide = MemorizeSide.target;

  @override
  void initState() {
    super.initState();
    final item = widget.initialItem;
    _titleCtrl = TextEditingController(text: item?.title ?? '');
    _subtitleCtrl = TextEditingController(text: item?.subtitle ?? '');
    _paliCtrl = TextEditingController(text: item?.paliText ?? '');
    _viCtrl = TextEditingController(text: item?.vietnameseText ?? '');
    _shortMeaningCtrl = TextEditingController(text: item?.shortMeaning ?? '');
    _keywordsCtrl = TextEditingController(text: item?.keywords.join(', ') ?? '');
    _lifeConnectionCtrl = TextEditingController(text: item?.lifeConnection ?? '');
    _paliCtrl.addListener(() => setState(() {}));
    _viCtrl.addListener(() => setState(() {}));
    if (item != null) {
      _category = item.category;
      _sourceLang = item.sourceLang;
      _targetLang = item.targetLang;
      _memorizeSide = item.memorizeSide;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _paliCtrl.dispose();
    _viCtrl.dispose();
    _shortMeaningCtrl.dispose();
    _keywordsCtrl.dispose();
    _lifeConnectionCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    var viText = _viCtrl.text.trim();
    var paliText = _paliCtrl.text.trim();

    final extractedKeywords = <String>[];

    String stripCloze(String raw) {
      if (!AnkiClozeParser.hasAnkiCloze(raw)) return raw;
      for (final t in AnkiClozeParser.parseToTokens(raw)) {
        if (t.isKeyword && t.cleanWord.isNotEmpty) {
          extractedKeywords.add(t.text);
        }
      }
      return AnkiClozeParser.stripAnkiSyntax(raw);
    }

    paliText = stripCloze(paliText);
    viText = stripCloze(viText);

    final viLines = viText.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    final paliLines = paliText.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

    final lineCount = viLines.length > paliLines.length ? viLines.length : paliLines.length;

    // Tự sinh timestamps nếu chưa có
    final lineTimestamps = <LineTimestamp>[];
    double currentSec = 0.0;
    for (int i = 1; i <= lineCount; i++) {
      final vi = i - 1 < viLines.length ? viLines[i - 1] : '';
      final pi = i - 1 < paliLines.length ? paliLines[i - 1] : '';
      final dur = 3.0 + (vi.length + pi.length) * 0.05;
      lineTimestamps.add(LineTimestamp(
        line: i,
        start: currentSec,
        end: currentSec + dur,
        text: vi,
        paliText: pi,
      ));
      currentSec += dur;
    }

    // Tự sinh chunks (2 dòng mỗi chunk)
    final chunks = <Chunk>[];
    int chunkIdx = 1;
    for (int i = 1; i <= lineCount; i += 2) {
      final lines = <int>[i];
      if (i + 1 <= lineCount) lines.add(i + 1);
      chunks.add(Chunk(
        index: chunkIdx,
        label: 'Đoạn $chunkIdx',
        lineRange: lines,
        clue: 'Đọc theo nhịp 2 dòng',
      ));
      chunkIdx++;
    }

    final manualKeywords = _keywordsCtrl.text
        .split(',')
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toList();

    final allKeywords = {...manualKeywords, ...extractedKeywords}.toList();

    final item = LearnByHeartItem(
      id: widget.initialItem?.id ?? const Uuid().v4(),
      title: _titleCtrl.text.trim(),
      subtitle: _subtitleCtrl.text.trim(),
      category: _category,
      cabinSource: widget.initialItem?.cabinSource,
      paliText: paliText,
      vietnameseText: viText,
      sourceLang: _sourceLang,
      targetLang: _targetLang,
      memorizeSide: _memorizeSide,
      ttsLanguage: _memorizeSide == MemorizeSide.source ? _sourceLang : _targetLang,
      shortMeaning: _shortMeaningCtrl.text.trim(),
      keywords: allKeywords,
      lifeConnection: _lifeConnectionCtrl.text.trim(),
      lineTimestamps: lineTimestamps,
      chunkList: chunks,
      createdAt: widget.initialItem?.createdAt ?? DateTime.now(),
      reviewState: widget.initialItem?.reviewState ?? ReviewState.newItem,
      fsrsParams: widget.initialItem?.fsrsParams ?? const FSRSParams(),
      consecutiveSuccesses: widget.initialItem?.consecutiveSuccesses ?? 0,
      totalReviews: widget.initialItem?.totalReviews ?? 0,
      totalAssessments: widget.initialItem?.totalAssessments ?? 0,
      lapseCount: widget.initialItem?.lapseCount ?? 0,
      nextReviewDate: widget.initialItem?.nextReviewDate,
      lastReviewedAt: widget.initialItem?.lastReviewedAt,
      isFavorite: widget.initialItem?.isFavorite ?? false,
      reviewHistory: widget.initialItem?.reviewHistory ?? const [],
    );

    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialItem != null;

    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 550, maxHeight: 680),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Row(
                children: [
                  Icon(
                    isEditing ? Icons.edit_note_rounded : Icons.add_circle_outline_rounded,
                    color: TabPalette.remember.color,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isEditing ? 'Chỉnh sửa bài học thuộc' : 'Thêm bài học thuộc lòng mới',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white60),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 20),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category Picker
                      const Text(
                        'Thể loại',
                        style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: RecitationCategory.values.map((cat) {
                          final isSelected = _category == cat;
                          return ChoiceChip(
                            label: Text(cat.displayName),
                            selected: isSelected,
                            selectedColor: cat.color.withValues(alpha: 0.3),
                            backgroundColor: Colors.white.withValues(alpha: 0.05),
                            labelStyle: TextStyle(
                              color: isSelected ? cat.color : Colors.white70,
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                            onSelected: (_) => setState(() => _category = cat),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // Title
                      _buildTextField(
                        controller: _titleCtrl,
                        label: 'Tiêu đề bài kinh / kệ ngôn',
                        hint: 'Ví dụ: Kệ Pháp Cú 01, Từ Bi Kinh...',
                        required: true,
                      ),
                      const SizedBox(height: 12),

                      // Subtitle
                      _buildTextField(
                        controller: _subtitleCtrl,
                        label: 'Phụ đề / Chủ đề ngắn',
                        hint: 'Ví dụ: Tâm dẫn đầu các pháp...',
                      ),
                      const SizedBox(height: 12),

                      _buildLanguagePicker(
                        label: 'Ngôn ngữ nguyên văn',
                        selected: _sourceLang,
                        onSelected: (code) => setState(() => _sourceLang = code),
                      ),
                      const SizedBox(height: 10),
                      _buildTextField(
                        controller: _paliCtrl,
                        label:
                            'Nguyên văn (${RecitationLanguage.fromCode(_sourceLang).displayName('vi')}) — mỗi dòng một câu',
                        hint: 'Manopubbaṅgamā dhammā,\nmanoseṭṭhā manomayā...',
                        maxLines: 4,
                        required: _memorizeSide == MemorizeSide.source,
                      ),
                      const SizedBox(height: 12),
                      _buildLanguagePicker(
                        label: 'Ngôn ngữ bản dịch / nghĩa',
                        selected: _targetLang,
                        onSelected: (code) => setState(() => _targetLang = code),
                      ),
                      const SizedBox(height: 10),
                      _buildTextField(
                        controller: _viCtrl,
                        label:
                            'Bản dịch (${RecitationLanguage.fromCode(_targetLang).displayName('vi')}) — mỗi dòng một câu',
                        hint: 'Ý dẫn đầu các pháp,\nÝ làm chủ, ý tạo...',
                        maxLines: 4,
                        required: _memorizeSide == MemorizeSide.target,
                      ),
                      const SizedBox(height: 10),
                      _buildKeywordTapBoard(),
                      const SizedBox(height: 12),
                      const Text(
                        'Học thuộc mặt nào?',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: Text(
                              context.uiText('Nguyên văn (${RecitationLanguage.fromCode(_sourceLang).displayName('vi')})'),
                            ),
                            selected: _memorizeSide == MemorizeSide.source,
                            selectedColor:
                                AppColors.warning.withValues(alpha: 0.3),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.05),
                            labelStyle: TextStyle(
                              color: _memorizeSide == MemorizeSide.source
                                  ? AppColors.warning
                                  : Colors.white70,
                              fontSize: 11,
                              fontWeight: _memorizeSide == MemorizeSide.source
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                            onSelected: (_) => setState(
                                () => _memorizeSide = MemorizeSide.source),
                          ),
                          ChoiceChip(
                            label: Text(
                              context.uiText('Bản dịch (${RecitationLanguage.fromCode(_targetLang).displayName('vi')})'),
                            ),
                            selected: _memorizeSide == MemorizeSide.target,
                            selectedColor:
                                const Color(0xFF81C784).withValues(alpha: 0.3),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.05),
                            labelStyle: TextStyle(
                              color: _memorizeSide == MemorizeSide.target
                                  ? const Color(0xFF81C784)
                                  : Colors.white70,
                              fontSize: 11,
                              fontWeight: _memorizeSide == MemorizeSide.target
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                            onSelected: (_) => setState(
                                () => _memorizeSide = MemorizeSide.target),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Short Meaning
                      _buildTextField(
                        controller: _shortMeaningCtrl,
                        label: 'Ý nghĩa cốt lõi (≤ 15 từ)',
                        hint: 'Hành động từ tâm ô nhiễm đem lại khổ đau.',
                      ),
                      const SizedBox(height: 12),

                      // Keywords
                      _buildTextField(
                        controller: _keywordsCtrl,
                        label: 'Từ khóa ghi nhớ (phân cách bằng dấu phẩy)',
                        hint: 'Ý dẫn đầu, Ý ô nhiễm, Khổ não',
                      ),
                      const SizedBox(height: 12),

                      // Life Connection
                      _buildTextField(
                        controller: _lifeConnectionCtrl,
                        label: 'Liên hệ thực tế đời sống (1 câu)',
                        hint: 'Cẩn trọng trong từng suy nghĩ và lời nói hàng ngày.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Hủy', style: TextStyle(color: Colors.white60)),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(isEditing ? 'Cập nhật' : 'Lưu bài'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TabPalette.remember.color,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Set<String> get _selectedKeywords {
    return _keywordsCtrl.text
        .split(',')
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toSet();
  }

  String get _clozeSourceText {
    final memorize = _memorizeSide == MemorizeSide.source
        ? _paliCtrl.text
        : _viCtrl.text;
    if (memorize.trim().isNotEmpty) return memorize;
    return '${_viCtrl.text}\n${_paliCtrl.text}';
  }

  bool _isSelectedKeyword(String word) {
    final key = word.trim().toLowerCase();
    return _selectedKeywords.any((k) => k.toLowerCase() == key);
  }

  void _addKeyword(String word) {
    final clean = word.trim();
    if (clean.isEmpty || _isSelectedKeyword(clean)) return;
    _keywordsCtrl.text = {..._selectedKeywords, clean}.join(', ');
    setState(() {});
  }

  void _removeKeyword(String word) {
    final key = word.trim().toLowerCase();
    _keywordsCtrl.text = _selectedKeywords
        .where((k) => k.toLowerCase() != key)
        .join(', ');
    setState(() {});
  }

  void _toggleKeyword(String word) {
    if (_isSelectedKeyword(word)) {
      _removeKeyword(word);
    } else {
      _addKeyword(word);
    }
  }

  void _markSelectionAsKeyword() {
    final ctrl =
        _memorizeSide == MemorizeSide.source ? _paliCtrl : _viCtrl;
    final sel = ctrl.selection;
    if (!sel.isValid || sel.isCollapsed) return;
    final start = sel.start < sel.end ? sel.start : sel.end;
    final end = sel.start < sel.end ? sel.end : sel.start;
    if (start < 0 || end > ctrl.text.length) return;
    _addKeyword(ctrl.text.substring(start, end));
  }

  void _autoSuggestKeywords() {
    for (final word in ClozeGenerator.suggestKeywords(_clozeSourceText)) {
      _addKeyword(word);
    }
  }

  Widget _buildKeywordTapBoard() {
    final words = ClozeGenerator.wordsIn(_clozeSourceText);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Chỗ trống: chạm từ để ẩn khi ôn — không cần gõ {{c1::từ}}',
          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ActionChip(
              avatar: Icon(Icons.auto_awesome, size: 14, color: AppColors.warning),
              label: const Text('Tự chọn từ khóa', style: TextStyle(fontSize: 11)),
              backgroundColor: const Color(0xFF1E293B),
              labelStyle: const TextStyle(color: Colors.white70),
              onPressed: _autoSuggestKeywords,
            ),
            ActionChip(
              avatar: const Icon(Icons.highlight_alt, size: 14, color: Color(0xFF81C784)),
              label: const Text('Đánh dấu đoạn đang chọn', style: TextStyle(fontSize: 11)),
              backgroundColor: const Color(0xFF1E293B),
              labelStyle: const TextStyle(color: Colors.white70),
              onPressed: _markSelectionAsKeyword,
            ),
          ],
        ),
        if (words.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final word in words)
                FilterChip(
                  label: Text(word, style: const TextStyle(fontSize: 11)),
                  selected: _isSelectedKeyword(word),
                  selectedColor: TabPalette.remember.color.withValues(alpha: 0.35),
                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(
                    color: _isSelectedKeyword(word) ? Colors.white : Colors.white70,
                    fontWeight: _isSelectedKeyword(word)
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                  onSelected: (_) => _toggleKeyword(word),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildLanguagePicker({
    required String label,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: RecitationLanguage.pickerLanguages.map((lang) {
              final isSelected = selected == lang.code;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(context.uiText('${lang.flag} ${lang.displayName('vi')}')),
                  selected: isSelected,
                  selectedColor: TabPalette.remember.color.withValues(alpha: 0.35),
                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.white70,
                    fontSize: 11,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                  onSelected: (_) => onSelected(lang.code),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    bool required = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.uiText('$label${required ? ' *' : ''}'),
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Không được để trống' : null : null,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey[600], fontSize: 12),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: TabPalette.remember.color),
            ),
          ),
        ),
      ],
    );
  }
}
