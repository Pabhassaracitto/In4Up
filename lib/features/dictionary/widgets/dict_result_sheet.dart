import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';

import '../../tts/tts_service.dart';

import '../models/dict_entry.dart';
import '../models/dict_info.dart';
import '../services/dict_text_cleaner.dart';
import '../services/dictionary_service.dart';
import 'dict_definition_view.dart';
import 'dict_entry_palette.dart';
import 'dict_headword.dart';
import 'dict_lookup_notice.dart';
import 'dict_source_entries.dart';
import 'dictionary_screen.dart';
import '../../../core/theme/tab_palette.dart';
/// Bottom sheet hiển thị kết quả tra từ điển — "trang từ điển" đầy đủ.
///
/// DICT-CLEAN-001: trước đây mỗi entry MDX được in thành một khối
/// `plainDefinition` (dài, lặp giữa các bộ từ điển, không IPA/loại từ). Nay:
/// - nội dung được [DictTextCleaner] làm sạch + cấu trúc;
/// - nhiều bộ từ điển cho cùng một từ được GỘP và KHỬ nghĩa trùng;
/// - trình bày như từ điển thật: headword, IPA, nhóm loại từ, nghĩa đánh số,
///   ví dụ, nhãn nguồn.
class DictResultSheet extends StatelessWidget {
  final String word;
  final List<DictEntry> entries;
  final DictLookupReport? report;

  const DictResultSheet({
    super.key,
    required this.word,
    required this.entries,
    this.report,
  });

  static void show(BuildContext context, String word, List<DictEntry> entries, {DictLookupReport? report}) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.86,
          child: DictResultSheet(word: word, entries: entries, report: report),
        ),
      ),
    );
  }

  Map<String, String> _dictionaryNames() {
    try {
      final names = <String, String>{};
      for (final info in DictionaryService.instance.dictionaries) {
        names[info.id] = info.name;
      }
      return names;
    } catch (_) {
      return const <String, String>{};
    }
  }

  /// Bộ đang để `original` phải hiện phần nguồn TRƯỚC phần nghĩa sạch; nếu
  /// không, CSS/ảnh/âm thanh vẫn nằm tận đáy sheet và người dùng phải cuộn.
  bool _sourceFirst() {
    try {
      final modes = <String, DictViewMode>{
        for (final info in DictionaryService.instance.dictionaries)
          info.id: info.viewMode,
      };
      return entries.any((entry) => modes[entry.dictId] == DictViewMode.original);
    } catch (_) {
      return false;
    }
  }

  /// Đọc một câu ví dụ bằng TTS (DICT-002-EUDIC-PARITY: icon loa trước câu).
  ///
  /// Lỗi TTS không được làm sập trang từ điển — chỉ báo một dòng.
  Future<void> _speakExample(BuildContext context, String sentence) async {
    try {
      await TtsService().speak(sentence);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(context.uiText('Không phát âm được câu này.')),
        ),
      );
    }
  }

  DictMergedEntry _merged() {
    final names = _dictionaryNames();
    return DictTextCleaner.merge(<DictSourceText>[
      for (final entry in entries)
        DictSourceText(
          headword: entry.headword,
          definition: entry.definition,
          phonetic: entry.phonetic,
          sourceLabel: names[entry.dictId] ?? entry.dictId,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final merged = _merged();
    final sourceFirst = _sourceFirst();
    final headword = merged.headword.trim().isEmpty ? word : merged.headword;
    final sources = merged.sourceLabel;
    // Loại từ có thể nằm ở cột riêng của entry (không nằm trong HTML) — vẫn
    // hiển thị để trang từ điển đủ thông tin như từ điển thật.
    //
    // DICT-VIEW-002: KHÔNG lặp nhãn đã có trong nội dung — bản cũ vừa hiện
    // chip loại từ ở đầu trang, vừa hiện nhãn nhóm loại từ trong phần nghĩa
    // ⇒ đúng kiểu "nhiều phần dư" owner phàn nàn.
    final groupPoses = <String>{
      for (final group in merged.groups)
        if ((group.pos ?? '').trim().isNotEmpty) group.pos!.trim(),
    };
    final entryPoses = <String>{
      for (final entry in entries)
        if ((entry.partOfSpeech ?? '').trim().isNotEmpty)
          entry.partOfSpeech!.trim(),
    }.where((pos) => !groupPoses.contains(pos)).toList();

    return Column(
      children: <Widget>[
        // Handle
        Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.menu_book,
                  color: TabPalette.read.color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.uiText('Từ điển: $word'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.uiText('${entries.length} kết quả'),
                      style: TextStyle(
                        color: DictEntryPalette.dark.metaText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              // DICT-VIEW-003: trang từ điển phải ĐỌC ĐƯỢC từ. Trước đây
              // sheet này chỉ hiện IPA mà không có nút phát âm, dù app đã có
              // sẵn TtsService cho PDF/Read.
              IconButton(
                tooltip: context.uiText('Phát âm'),
                icon: Icon(Icons.volume_up_rounded,
                    color: TabPalette.read.color, size: 20),
                onPressed: () async {
                  try {
                    await TtsService().speak(headword);
                  } catch (_) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text(
                          context.uiText('Không phát âm được từ này.'),
                        ),
                      ),
                    );
                  }
                },
              ),
              IconButton(
                tooltip: context.uiText('Sao chép'),
                icon: const Icon(Icons.copy, color: Colors.white54, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: headword));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      content: Text(context.uiText('Đã sao chép')),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        Divider(color: DictEntryPalette.dark.divider, height: 1),
        if (report != null) DictLookupNotice(report: report!,
          onOpenDictionary: () => DictionaryScreen.open(context, query: word, source: 'dictionary_detail')),
        Expanded(
          child: entries.isEmpty && (report?.failedSources.isNotEmpty ?? false)
              ? const SizedBox.shrink()
              : entries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      context.uiText('Không tìm thấy "$word"'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: DictEntryPalette.dark.metaText,
                        fontSize: 14,
                      ),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                  children: <Widget>[
                    // DICT-002-EUDIC-PARITY: từ khoá hổ phách + phiên âm
                    // trong hộp xám (ảnh Eudic 1 & 2). Màu đọc từ bảng vai.
                    DictHeadword(
                      headword: headword,
                      phonetic: merged.ipa,
                      palette: DictEntryPalette.dark,
                    ),
                    if (entryPoses.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            for (final pos in entryPoses)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: DictEntryPalette.dark.posSurface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: DictEntryPalette.dark.posBorder,
                                  ),
                                ),
                                child: Text(
                                  context.uiText(
                                    DictTextCleaner.posDisplaySource(pos) ??
                                        pos,
                                  ),
                                  style: TextStyle(
                                    color: DictEntryPalette.dark.posText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                    if (sourceFirst)
                      DictSourceEntries(
                        entries: entries,
                        initiallyExpanded: true,
                        onLookupWord: (word, dictId) => DictionaryScreen.open(
                          context, query: word, source: 'dictionary_entry', dictId: dictId),
                      ),
                    DictDefinitionView(
                      groups: merged.groups,
                      compact: false,
                      palette: DictEntryPalette.dark,
                      onSpeakExample: (sentence) =>
                          _speakExample(context, sentence),
                    ),
                    if (!sourceFirst)
                      DictSourceEntries(
                        entries: entries,
                        initiallyExpanded: merged.isEmpty,
                        onLookupWord: (word, dictId) => DictionaryScreen.open(
                          context, query: word, source: 'dictionary_entry', dictId: dictId),
                      ),
                    if (merged.isEmpty && entries.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          context.uiText('Chưa có nội dung cho từ này'),
                          style: TextStyle(
                            color: DictEntryPalette.dark.metaText,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    if (sources.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: Text(
                          context.uiText('Nguồn: $sources'),
                          style: TextStyle(
                            color: DictEntryPalette.dark.metaText,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
