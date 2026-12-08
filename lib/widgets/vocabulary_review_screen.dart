import 'package:in4up/core/language/localized_material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_spacing.dart';
import '../providers/vocabulary_provider.dart';
import '../services/vocabulary/vocabulary_reconciliation.dart';
import 'vocab_entry_meta.dart';

/// Inventory-wide, opt-in alias review. No select-all and no destructive merge.
class VocabularyReviewScreen extends StatefulWidget {
  const VocabularyReviewScreen({super.key});

  @override
  State<VocabularyReviewScreen> createState() => _VocabularyReviewScreenState();
}

class _VocabularyReviewScreenState extends State<VocabularyReviewScreen> {
  List<FormLinkProposal> _plan = [];
  final _selected = <String>{};
  FormLinkReceipt? _receipt;
  String _query = '';
  bool _busy = false;
  int? _confirmed;
  int? _skipped;
  bool _failed = false;
  late VocabularyProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = context.read<VocabularyProvider>();
    _provider.addListener(_handleProviderChanged);
    _refresh();
  }

  @override
  void dispose() {
    _provider.removeListener(_handleProviderChanged);
    super.dispose();
  }

  void _handleProviderChanged() {
    if (!mounted || _busy) return;
    setState(() => _receipt = _provider.latestUndoableFormLinkReceipt);
  }

  void _refresh() {
    final provider = _provider;
    _plan = VocabularyReconciliation.preview(provider.allWords);
    _receipt = provider.latestUndoableFormLinkReceipt;
    _selected.clear();
  }

  Future<void> _apply({bool undo = false, FormLinkReceipt? receipt}) async {
    final provider = context.read<VocabularyProvider>();
    setState(() { _busy = true; _failed = false; });
    try {
      if (undo) {
        final undoReceipt = receipt ?? _receipt;
        if (undoReceipt == null) return;
        final undone = await provider.undoFormLinks(undoReceipt);
        _skipped = undoReceipt.count - undone;
        _confirmed = undone;
        _receipt = null;
      } else {
        final selected = _plan.where((p) => _selected.contains(p.key)).toList();
        final receipt = await provider.confirmFormLinks(selected);
        _confirmed = receipt.count;
        _skipped = selected.length - receipt.count;
        if (receipt.count > 0) _receipt = receipt;
      }
      if (!mounted) return;
      setState(_refresh);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final receipt = _receipt ?? _provider.latestUndoableFormLinkReceipt;
    final visible = _plan.where((p) =>
        '${p.surface} ${p.lemma} ${p.sourceMeaning} ${p.targetMeaning}'
            .toLowerCase().contains(_query.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Rà soát từ vựng cục bộ', maxLines: 1, overflow: TextOverflow.ellipsis), actions: [
        IconButton(
          tooltip: context.uiText('Làm mới'),
          onPressed: _busy ? null : () => setState(_refresh),
          icon: const Icon(Icons.refresh),
        ),
      ]),
      body: SafeArea(child: ListView(children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Chỉ xác nhận khi cùng nghĩa. Mục riêng vẫn ưu tiên; không gộp nguồn hoặc lịch sử ôn.'),
            const SizedBox(height: AppSpacing.sm),
            const Text('Chỉ tiếng Anh. Tối đa 200 gợi ý mỗi lượt. Có thể hoàn tác đợt cuối tại đây.'),
            TextField(
              decoration: InputDecoration(labelText: context.uiText('Lọc gợi ý')),
              onChanged: (value) => setState(() => _query = value),
            ),
            if (_confirmed != null)
              Text('${context.uiText('Liên kết đã đổi')}: $_confirmed · '
                  '${context.uiText('Bỏ qua liên kết đã đổi hoặc xung đột')}: $_skipped'),
            if (_failed) const Text('Không lưu được. Vui lòng thử lại.'),
          ]),
        ),
        if (visible.isEmpty)
          const Center(child: Text('Không có gợi ý. Chưa thay đổi dữ liệu.')),
        for (final proposal in visible)
                Column(children: [
                  CheckboxListTile(
                    key: ValueKey(proposal.key),
                    title: Text('${proposal.surface} → ${proposal.lemma}'),
                    subtitle: Text('${proposal.sourceMeaning}\n${proposal.targetMeaning}'),
                    isThreeLine: true,
                    value: _selected.contains(proposal.key),
                    onChanged: _busy ? null : (value) => setState(() {
                      if (value == true) { _selected.add(proposal.key); }
                      else { _selected.remove(proposal.key); }
                    }),
                  ),
                  Wrap(children: [
                    for (final item in {proposal.sourceId: proposal.surface,
                        proposal.targetId: proposal.lemma}.entries)
                      Tooltip(message: context.uiText('Kiểm tra nghĩa và từ loại'),
                        child: TextButton.icon(
                          icon: const Icon(Icons.manage_search),
                          label: Text(item.value),
                          onPressed: _busy ? null : () async {
                            final entry = context.read<VocabularyProvider>().allWords
                                .where((word) => word.id == item.key).firstOrNull;
                            if (entry == null) return;
                            await VocabEntryEditSheet.show(context, entry);
                            if (mounted) setState(_refresh);
                          },
                        ),
                      ),
                  ]),
                ]),
      ])),
      bottomNavigationBar: SafeArea(top: false, child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (receipt != null)
              TextButton(
                  onPressed: _busy ? null : () => _apply(undo: true, receipt: receipt),
                  child: const Text('Hoàn tác đợt cuối')),
            FilledButton(
              onPressed: _busy || _selected.isEmpty ? null : _apply,
              child: Text('${context.uiText('Xác nhận liên kết đã chọn')} (${_selected.length})'),
            ),
          ]),
        )),
    );
  }
}
