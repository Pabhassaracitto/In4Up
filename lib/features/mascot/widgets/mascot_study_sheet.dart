import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../mascot_live_document.dart';
import '../mascot_intent_registry.dart';
import '../mascot_source_study.dart';
import '../shell_action_hub.dart';

Future<void> showMascotStudySheet(
  BuildContext context, {
  required String title,
  required MascotDocumentSelection selection,
  required Future<MascotActionStatus> Function(
    String word,
    bool Function() current,
  )
  onSave,
}) => showAppGlassModalSheet<void>(
  context: context,
  backgroundColor: AppColors.surfaceModal,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (_) => SafeArea(
    top: false,
    child: MascotStudySheet(title: title, selection: selection, onSave: onSave),
  ),
);

/// Review local drafts, attempt recall, reveal, optionally open the existing
/// vocabulary editor. No grading API or SRS mutation is available here.
class MascotStudySheet extends StatefulWidget {
  const MascotStudySheet({
    super.key,
    required this.title,
    required this.selection,
    required this.onSave,
  });
  final String title;
  final MascotDocumentSelection selection;
  final Future<MascotActionStatus> Function(
    String word,
    bool Function() current,
  )
  onSave;
  @override
  State<MascotStudySheet> createState() => _MascotStudySheetState();
}

class _MascotStudySheetState extends State<MascotStudySheet> {
  late final List<MascotStudyDraft> _drafts = buildMascotStudyDrafts(
    widget.selection,
  );
  final Set<int> _selected = {};
  List<int>? _practice;
  int _index = 0;
  bool _revealed = false, _saving = false;
  final Set<int> _saved = {};
  MascotActionStatus? _receipt;
  final _answer = TextEditingController();
  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final practice = _practice;
    final finished = practice != null && _index >= practice.length;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ListView(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.uiText('Học đoạn này'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: context.uiText('Đóng'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            RichText(
              text: TextSpan(
                text:
                    '${widget.title} · ${widget.selection.context.pageIndexHint! + 1}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            Text(
              context.uiText(
                'Bản nháp từ đoạn chọn. Tự đối chiếu; không chấm điểm SRS.',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (practice == null) ...[
              SelectableText(widget.selection.text),
              if (_drafts.isEmpty)
                Text(context.uiText('Chưa tạo được bản nháp từ đoạn này.')),
              for (var i = 0; i < _drafts.length; i++)
                CheckboxListTile(
                  key: ValueKey('study-review-$i'),
                  value: _selected.contains(i),
                  title: RichText(
                    text: TextSpan(
                      text: _drafts[i].answer,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                  subtitle: RichText(
                    text: TextSpan(
                      text: _drafts[i].question,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  onChanged: (value) => setState(() {
                    if (value == true) {
                      _selected.add(i);
                    } else {
                      _selected.remove(i);
                    }
                  }),
                ),
              FilledButton(
                onPressed: _selected.isEmpty
                    ? null
                    : () => setState(() {
                        _practice = _selected.toList()..sort();
                      }),
                child: Text(context.uiText('Kiểm tra tôi')),
              ),
            ] else if (finished) ...[
              Text(context.uiText('Hoàn thành quiz')),
              TextButton(
                onPressed: () => setState(() {
                  _practice = null;
                  _index = 0;
                  _revealed = false;
                  _answer.clear();
                  _receipt = null;
                }),
                child: Text(context.uiText('Quay lại')),
              ),
            ] else ...[
              Text('${_index + 1} / ${practice.length}'),
              SelectableText(
                _drafts[practice[_index]].question,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              TextField(
                controller: _answer,
                readOnly: _revealed,
                decoration: InputDecoration(
                  labelText: context.uiText('Đáp án'),
                ),
              ),
              if (!_revealed)
                FilledButton(
                  onPressed: () => setState(() => _revealed = true),
                  child: Text(context.uiText('Hiện đáp án')),
                )
              else ...[
                SelectableText(_drafts[practice[_index]].answer),
                if (_receipt != null)
                  Text(
                    context.uiText(
                      MascotActionExecution.outcome(
                        // Only reuse receipt chrome; no hub execution or grading.
                        MascotIntentRegistry.byId('pdf_reader')!,
                        _receipt!,
                      ).feedbackSource,
                    ),
                  ),
                TextButton.icon(
                  key: const ValueKey('study-save-reviewed'),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(
                    context.uiText(
                      _saved.contains(practice[_index]) ? 'Đã lưu' : 'Lưu từ',
                    ),
                  ),
                  onPressed: _saving || _saved.contains(practice[_index])
                      ? null
                      : () async {
                          final draftIndex = practice[_index];
                          setState(() {
                            _saving = true;
                            _receipt = null;
                          });
                          MascotActionStatus result;
                          try {
                            result = await widget.onSave(
                              _drafts[draftIndex].answer,
                              () =>
                                  mounted &&
                                  _saving &&
                                  _index < practice.length &&
                                  practice[_index] == draftIndex,
                            );
                          } catch (_) {
                            result = MascotActionStatus.failed;
                          }
                          if (!mounted) return;
                          setState(() {
                            _saving = false;
                            _receipt = result;
                            if (result == MascotActionStatus.completed)
                              _saved.add(draftIndex);
                          });
                        },
                ),
                FilledButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _index++;
                          _revealed = false;
                          _answer.clear();
                          _receipt = null;
                        }),
                  child: Text(context.uiText('Từ tiếp')),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
