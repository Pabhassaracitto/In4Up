import 'package:flutter/foundation.dart' show kIsWeb, Listenable, visibleForTesting;
import 'package:in4up/core/language/localized_material.dart';

import '../models/dict_info.dart';
import '../services/dict_css_policy.dart';
import '../services/dictionary_service.dart';

/// Loads only this dictionary's registered stylesheets after an explicit tap.
class DictSourceStyles extends StatefulWidget {
  final String dictId;
  final Widget Function(BuildContext, DictCssPolicy) contentBuilder;
  @visibleForTesting
  final Future<DictCssPolicy> Function(DictInfo)? load;
  @visibleForTesting
  final Listenable? sourceChanges;
  @visibleForTesting
  final DictInfo? info;

  const DictSourceStyles({super.key, required this.dictId, required this.contentBuilder,
    this.load, this.sourceChanges, this.info});

  @override
  State<DictSourceStyles> createState() => _DictSourceStylesState();
}

class _DictSourceStylesState extends State<DictSourceStyles> {
  late Listenable _changes;
  DictCssPolicy _css = DictCssPolicy.empty;
  bool _loading = false;
  bool _failed = false;
  bool _noSupportedRules = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _changes = widget.sourceChanges ?? DictionaryService.instance.resourceRevision;
    _changes.addListener(_onSourceChanged);
  }

  void _clear() {
    _generation++;
    _css = DictCssPolicy.empty;
    _loading = false;
    _failed = false;
    _noSupportedRules = false;
  }

  void _onSourceChanged() {
    if (mounted) setState(_clear);
  }

  @override
  void didUpdateWidget(covariant DictSourceStyles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceChanges != widget.sourceChanges) {
      _changes.removeListener(_onSourceChanged);
      _changes = widget.sourceChanges ?? DictionaryService.instance.resourceRevision;
      _changes.addListener(_onSourceChanged);
    }
    if (oldWidget.dictId != widget.dictId || oldWidget.info != widget.info ||
        oldWidget.load != widget.load || oldWidget.sourceChanges != widget.sourceChanges) {
      _clear();
    }
  }

  Future<void> _load(DictInfo info) async {
    if (_loading) return;
    final generation = ++_generation;
    setState(() { _loading = true; _failed = false; _noSupportedRules = false; });
    try {
      final css = await (widget.load ?? DictCssPolicy.load)(info);
      if (!mounted || generation != _generation) return;
      setState(() { _css = css; _loading = false; _noSupportedRules = !css.hasRules; });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() { _css = DictCssPolicy.empty; _loading = false; _failed = true; });
    }
  }

  @override
  void dispose() {
    _generation++;
    _changes.removeListener(_onSourceChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final candidates = DictionaryService.instance.dictionaries.where((d) => d.id == widget.dictId);
    final info = widget.info ?? (candidates.isEmpty ? null : candidates.first);
    final enabled = !(kIsWeb && widget.load == null) && info != null && info.cssPaths.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      widget.contentBuilder(context, _css),
      if (enabled) TextButton.icon(
        onPressed: _loading ? null : () => _load(info!),
        icon: const Icon(Icons.format_paint_outlined, size: 18),
        label: Text(context.uiText(_loading ? 'Đang đọc kiểu chữ CSS…' : 'Áp dụng kiểu chữ CSS')),
      ),
      if (_noSupportedRules) Text(context.uiText('CSS không có kiểu chữ được hỗ trợ; bố cục gốc có thể khác.'),
        style: TextStyle(color: Colors.grey[400], fontSize: 12)),
      if (_failed) Text(context.uiText('Không thể đọc kiểu chữ CSS của từ điển.'),
        style: TextStyle(color: Colors.grey[400], fontSize: 12)),
    ]);
  }
}
