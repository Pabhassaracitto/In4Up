import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_spacing.dart';
import '../mascot_source_study.dart';

/// Provenance supplied by the app, never a link/path invented by the model.
class MascotSourceCitationView extends StatefulWidget {
  const MascotSourceCitationView({
    super.key,
    required this.citation,
    this.onReveal,
  });
  final MascotSourceCitation citation;
  final Future<bool> Function()? onReveal;
  @override
  State<MascotSourceCitationView> createState() =>
      _MascotSourceCitationViewState();
}

class _MascotSourceCitationViewState extends State<MascotSourceCitationView> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.uiText(
            'Nguồn đính kèm — không phải xác minh toàn bộ câu trả lời.',
          ),
        ),
        RichText(
          text: TextSpan(
            text:
                '${widget.citation.title} · ${widget.citation.context.pageIndexHint! + 1}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        SelectableText(widget.citation.excerpt),
        TextButton.icon(
          key: const ValueKey('sara-source-reveal'),
          icon: const Icon(Icons.my_location),
          label: Text(context.uiText('Mở đúng đoạn nguồn')),
          onPressed: _busy || widget.onReveal == null
              ? null
              : () async {
                  setState(() => _busy = true);
                  var ok = false;
                  try {
                    ok = await widget.onReveal!();
                  } catch (_) {
                    /* truthful failure */
                  }
                  if (!mounted) return;
                  setState(() => _busy = false);
                  if (!ok)
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          context.uiText(
                            'Thao tác này chưa được hỗ trợ trong ngữ cảnh hiện tại.',
                          ),
                        ),
                      ),
                    );
                },
        ),
      ],
    ),
  );
}
