import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart' hide Text;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/dict_entry.dart';
import '../models/dict_info.dart';
import '../services/dict_audio_policy.dart';
import '../services/dict_css_policy.dart';
import '../services/dict_image_policy.dart';
import '../services/dict_mdd_worker.dart';
import '../services/dict_media_issue.dart';
import '../services/dict_original_html.dart';
import '../services/dictionary_service.dart';
import 'dict_breadcrumb.dart';
import 'dict_entry_palette.dart';
import 'dict_media_issue_text.dart';

/// The sandboxed "original" reader is Android/iOS only for now. It deliberately
/// has no JavaScript, navigation, file access or network access.
class DictSourceOriginal {
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}

/// Opens one source entry in a full-screen, offline WebView so the dictionary's
/// own CSS can be applied. Images and audio remain opt-in and come only from
/// this dictionary's registered MDD parts; audio uses native WebView controls
/// (no autoplay, no JavaScript).
class DictSourceOriginalPage extends StatefulWidget {
  final DictEntry entry;
  final String dictionaryName;

  const DictSourceOriginalPage({
    super.key,
    required this.entry,
    required this.dictionaryName,
  });

  @override
  State<DictSourceOriginalPage> createState() => _DictSourceOriginalPageState();
}

class _DictSourceOriginalPageState extends State<DictSourceOriginalPage> {
  WebViewController? _controller;
  final List<MddReadTask> _tasks = <MddReadTask>[];
  DictMediaIssue? _issue;
  String? _issueCode;
  bool _loading = true;
  bool _failed = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    if (!DictSourceOriginal.supported) {
      _loading = false;
      _failed = true;
      return;
    }
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..setBackgroundColor(AppColors.surfaceModal)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          // Only the initial about:blank document is allowed. Dictionary links
          // never navigate; their text stays selectable.
          final url = request.url;
          return url == 'about:blank' || url.startsWith('data:text/html')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ));
    _controller = controller;
    unawaited(_prepare(controller));
  }

  DictInfo? _findInfo() {
    for (final info in DictionaryService.instance.dictionaries) {
      if (info.id == widget.entry.dictId) return info;
    }
    return null;
  }

  Future<void> _prepare(WebViewController controller) async {
    final info = _findInfo();
    var css = '';
    String? notice;
    if (info != null) {
      try {
        css = await DictCssPolicy.loadText(info);
      } catch (_) {
        if (!mounted) return;
        notice = context.uiText('Không đọc được CSS của bộ từ điển; đang hiển thị kiểu mặc định.');
      }
    }
    final definition = widget.entry.definition.length <=
            DictOriginalHtml.maxDefinitionCharacters
        ? widget.entry.definition
        : widget.entry.definition.substring(
            0,
            DictOriginalHtml.maxDefinitionCharacters,
          );
    final images = <String, Uint8List>{};
    final audio = <String, Uint8List>{};
    DictMediaIssue? issue;
    String? issueCode;
    final imageKeys = DictImagePolicy.extract(definition);
    final audioKeys = DictAudioPolicy.extract(
      definition,
      audioPath: widget.entry.audioPath,
    );

    // `startBatch` chỉ nhận tối đa 4 khoá và 8 MiB mỗi lần. Ảnh và âm thanh
    // chạy hai batch tuần tự để không vượt giới hạn đó (mỗi policy đã tự giới
    // hạn 4 khoá).
    Future<void> loadImages() async {
      if (imageKeys.isEmpty || info == null) return;
      try {
        final task = await DictionaryService.instance.startMddResourceBatch(
          widget.entry.dictId,
          imageKeys,
          maxItemBytes: DictImagePolicy.maxBytes,
          maxTotalBytes: 8 * 1024 * 1024,
        );
        _tasks.add(task);
        if (!mounted) {
          unawaited(task.cancel());
          return;
        }
        final results = await task.results;
        if (!mounted) return;
        for (var i = 0; i < results.length && i < imageKeys.length; i++) {
          final bytes = results[i];
          if (bytes == null) {
            issue ??= DictMediaIssue.missing;
          } else if (DictImagePolicy.inspect(bytes) == null) {
            issue ??= DictMediaIssue.invalidMedia;
          } else {
            images[imageKeys[i]] = bytes;
          }
        }
      } catch (error) {
        issue = dictionaryMediaIssue(error);
        issueCode = dictionaryMediaCode(error);
      }
    }

    Future<void> loadAudio() async {
      if (audioKeys.isEmpty || info == null) return;
      try {
        final task = await DictionaryService.instance.startMddResourceBatch(
          widget.entry.dictId,
          audioKeys,
          maxItemBytes: DictAudioPolicy.maxBytes,
          maxTotalBytes: 8 * 1024 * 1024,
        );
        _tasks.add(task);
        if (!mounted) {
          unawaited(task.cancel());
          return;
        }
        final results = await task.results;
        if (!mounted) return;
        for (var i = 0; i < results.length && i < audioKeys.length; i++) {
          final key = audioKeys[i];
          final bytes = results[i];
          if (bytes == null) {
            issue ??= DictMediaIssue.missing;
          } else if (!DictAudioPolicy.validBytes(key, bytes)) {
            issue ??= DictMediaIssue.invalidMedia;
          } else {
            audio[key] = bytes;
          }
        }
      } catch (error) {
        issue = dictionaryMediaIssue(error);
        issueCode = dictionaryMediaCode(error);
      }
    }

    await loadImages();
    if (!mounted) return;
    await loadAudio();
    if (!mounted) return;
    final html = DictOriginalHtml.build(
      definition: definition,
      stylesheet: css,
      images: images,
      audio: audio,
      darkSurface: Theme.of(context).brightness == Brightness.dark,
    );
    try {
      await controller.loadHtmlString(html);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _issue = issue;
      _issueCode = issueCode;
      _notice = notice;
    });
  }

  @override
  void dispose() {
    final tasks = List<MddReadTask>.of(_tasks);
    _tasks.clear();
    for (final task in tasks) {
      unawaited(task.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      appBar: AppBar(
        backgroundColor: AppSurfaceTone.elevated,
        foregroundColor: AppColors.textPrimary,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.uiText('Bản gốc từ điển'),
                style: const TextStyle(fontSize: 16)),
            Text(widget.dictionaryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: DictEntryPalette.dark.metaText,
                  fontSize: 11,
                )),
          ],
        ),
        // DICT-002-EUDIC-PARITY — breadcrumb `📖 » bộ » H » happy` dưới
        // AppBar, đúng thứ tự khối của ảnh Eudic thứ hai.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(26),
          child: DictBreadcrumb(
            dictionaryName: widget.dictionaryName,
            headword: widget.entry.headword,
            palette: DictEntryPalette.dark,
          ),
        ),
      ),
      body: !DictSourceOriginal.supported
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(context.uiText('Thiết bị này chưa hỗ trợ chế độ bản gốc.'),
                    textAlign: TextAlign.center),
              ),
            )
          : Stack(
              children: [
                if (controller != null)
                  WebViewWidget(controller: controller),
                if (_loading)
                  const Center(child: CircularProgressIndicator()),
                if (_failed)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        context.uiText('Không dựng được bản gốc từ điển.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                if (!_loading && !_failed && (_notice != null || _issue != null))
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Material(
                      color: AppColors.surfaceModal.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        child: Text(
                          _notice ??
                              '${dictMediaIssueText(context, _issue!)}'
                                  '${_issueCode == null ? '' : ' [$_issueCode]'}',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
