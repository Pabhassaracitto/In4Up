import 'dart:async';

import 'package:flutter/foundation.dart'
    show kIsWeb, Listenable, setEquals, visibleForTesting;
import 'package:in4up/core/language/localized_material.dart';

import '../services/dict_audio_playback.dart';
import '../services/dict_audio_policy.dart';
import '../services/dict_media_issue.dart';
import 'dict_media_issue_text.dart';
import '../services/dictionary_service.dart';

/// No read or playback until a user explicitly taps one of the audio buttons.
class DictSourceAudio extends StatefulWidget {
  final String dictId;
  final String definition;
  final String? audioPath;

  /// Khoá đã được chèn đúng vị trí trong câu; không lặp lại ở đáy.
  final Set<String> excludeKeys;
  @visibleForTesting
  final DictAudioPlayback Function(String, String)? start;
  @visibleForTesting
  final Listenable? sourceChanges;

  const DictSourceAudio({
    super.key,
    required this.dictId,
    required this.definition,
    this.audioPath,
    this.excludeKeys = const <String>{},
    this.start,
    this.sourceChanges,
  });

  @override
  State<DictSourceAudio> createState() => _DictSourceAudioState();
}

class _DictSourceAudioState extends State<DictSourceAudio> with WidgetsBindingObserver {
  late List<String> _keys;
  late Listenable _changes;
  DictAudioPlayback? _task;
  int _generation = 0;
  bool _busy = false;
  DictMediaIssue? _issue;
  String? _issueCode;
  Future<void> _cleanup = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _keys = _computeKeys();
    _changes = widget.sourceChanges ?? DictionaryService.instance.resourceRevision;
    _changes.addListener(_sourceChanged);
  }

  void _clear() {
    _generation++;
    final task = _task;
    _task = null;
    if (task != null) _cleanup = task.cancel();
    _busy = false;
    _issue = null;
    _issueCode = null;
  }

  List<String> _computeKeys() => DictAudioPolicy.extract(
        widget.definition,
        audioPath: widget.audioPath,
      ).where((key) => !widget.excludeKeys.contains(key)).toList(growable: false);

  void _sourceChanged() { if (mounted) setState(_clear); }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      if (mounted) setState(_clear);
    }
  }

  @override
  void didUpdateWidget(covariant DictSourceAudio oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceChanges != widget.sourceChanges) {
      _changes.removeListener(_sourceChanged);
      _changes = widget.sourceChanges ?? DictionaryService.instance.resourceRevision;
      _changes.addListener(_sourceChanged);
    }
    if (oldWidget.dictId != widget.dictId || oldWidget.definition != widget.definition ||
        oldWidget.audioPath != widget.audioPath || oldWidget.sourceChanges != widget.sourceChanges || oldWidget.start != widget.start) {
      _clear();
      _keys = _computeKeys();
    }
  }

  Future<void> _play(String key) async {
    if (_busy) return;
    final generation = ++_generation;
    setState(() { _busy = true; _issue = null; _issueCode = null; });
    try {
      await _cleanup;
      if (!mounted || generation != _generation) return;
      final start = widget.start ?? ((String id, String key) => DictAudioPlayback(id, key));
      final task = start(widget.dictId, key);
      _task = task;
      await task.done;
      if (!mounted || generation != _generation) return;
      setState(() { _busy = false; _task = null; });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() { _busy = false; _issue = dictionaryMediaIssue(error);
      _issueCode = dictionaryMediaCode(error); _task = null; });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _changes.removeListener(_sourceChanged);
    _clear();
    unawaited(_cleanup);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if ((kIsWeb && widget.start == null) || _keys.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 4, children: [
        for (var i = 0; i < _keys.length; i++)
          TextButton.icon(
            onPressed: _busy ? null : () => _play(_keys[i]),
            icon: const Icon(Icons.volume_up_outlined, size: 18),
            label: Text('${context.uiText('Phát âm MDD')} ${i + 1}'),
          ),
        if (_busy) TextButton.icon(
          onPressed: () => setState(_clear),
          icon: const Icon(Icons.stop, size: 18),
          label: Text(context.uiText('Dừng âm thanh')),
        ),
      ]),
      if (_issue != null) Text('${dictMediaIssueText(context, _issue!)}${_issueCode == null ? '' : ' [$_issueCode]'}',
        style: TextStyle(color: Colors.grey[400], fontSize: 12)),
    ]);
  }
}
