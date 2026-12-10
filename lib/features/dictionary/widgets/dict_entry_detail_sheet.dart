import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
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
/// "Trang từ điển" đầy đủ (DICT-CLEAN-001).
///
/// Khác với bản cô đọng nhúng trong sheet PDF/Read: ở đây hiển thị ĐẦY ĐỦ —
/// headword lớn, IPA + nguồn, nhóm loại từ, nghĩa đánh số, ví dụ, nhãn bộ từ
/// điển. Nội dung đã qua [DictTextCleaner] nên không còn CSS/script/entity
/// và nghĩa trùng giữa nhiều bộ từ điển.
class DictEntryDetailSheet extends StatelessWidget {
  final String word;
  final List<DictEntry> entries;
  final DictLookupReport? lookupReport;

  /// IPA dự phòng khi nguồn MDX không có (ví dụ lấy từ mạng).
  final String? fallbackIpa;

  /// Nghĩa dự phòng khi không có entry MDX nào.
  final String? fallbackMeaning;

  final String? partOfSpeech;

  /// Nhãn nguồn đã tra ("Mạng" / "Từ điển" / "Ngoại tuyến") — đã dịch ở caller.
  final String? originLabel;

  final VoidCallback? onSpeak;

  const DictEntryDetailSheet({
    super.key,
    required this.word,
    this.entries = const <DictEntry>[],
    this.lookupReport,
    this.fallbackIpa,
    this.fallbackMeaning,
    this.partOfSpeech,
    this.originLabel,
    this.onSpeak,
  });

  static void show(
    BuildContext context, {
    required String word,
    List<DictEntry> entries = const <DictEntry>[],
    DictLookupReport? lookupReport,
    String? ipa,
    String? meaning,
    String? partOfSpeech,
    String? originLabel,
    VoidCallback? onSpeak,
  }) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.92,
          child: DictEntryDetailSheet(
            word: word,
            entries: entries,
            lookupReport: lookupReport,
            fallbackIpa: ipa,
            fallbackMeaning: meaning,
            partOfSpeech: partOfSpeech,
            originLabel: originLabel,
            onSpeak: onSpeak,
          ),
        ),
      ),
    );
  }

  /// Đọc một câu ví dụ bằng TTS (DICT-002-EUDIC-PARITY: icon loa trước câu).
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

  /// Bộ đang để `original` hiện phần nguồn trước phần nghĩa sạch.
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

  DictMergedEntry get _merged {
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
    final merged = _merged;
    final sourceFirst = _sourceFirst();
    final ipa = merged.ipa ?? fallbackIpa;
    final meaning = (fallbackMeaning ?? '').trim();
    final sources = merged.sourceLabel;

    return Column(
      children: <Widget>[
        const SizedBox(height: 10),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // DICT-002-EUDIC-PARITY: từ khoá hổ phách + phiên âm
                    // trong hộp xám, đúng thứ tự khối của ảnh Eudic.
                    DictHeadword(
                      headword: word,
                      phonetic: ipa,
                      palette: DictEntryPalette.dark,
                    ),
                    if ((partOfSpeech ?? '').trim().isNotEmpty ||
                        (originLabel ?? '').trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if ((partOfSpeech ?? '').trim().isNotEmpty)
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
                                    DictTextCleaner.posDisplaySource(
                                          partOfSpeech,
                                        ) ??
                                        partOfSpeech!.trim(),
                                  ),
                                  style: TextStyle(
                                    color: DictEntryPalette.dark.posText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            if ((originLabel ?? '').trim().isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.success
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  originLabel!.trim(),
                                  style: const TextStyle(
                                    color: AppColors.success,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (onSpeak != null)
                IconButton(
                  onPressed: onSpeak,
                  tooltip: context.uiText('Phát âm'),
                  icon: Icon(Icons.volume_up_rounded,
                      color: TabPalette.read.color),
                ),
              IconButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: word));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      content: Text(context.uiText('Đã sao chép')),
                    ),
                  );
                },
                tooltip: context.uiText('Sao chép'),
                icon: const Icon(Icons.copy, color: Colors.white54, size: 20),
              ),
            ],
          ),
        ),
        Divider(color: DictEntryPalette.dark.divider, height: 16),
        if (lookupReport != null) DictLookupNotice(
          report: lookupReport!,
          onOpenDictionary: () => DictionaryScreen.open(context, query: word, source: 'dictionary_detail'),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: <Widget>[
              if (merged.isEmpty && meaning.isEmpty && entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      context.uiText('Chưa có nội dung cho từ này'),
                      style: TextStyle(
                        color: DictEntryPalette.dark.metaText,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              if (sourceFirst)
                DictSourceEntries(
                  entries: entries,
                  initiallyExpanded: true,
                  onLookupWord: (word, dictId) => DictionaryScreen.open(
                    context, query: word, source: 'dictionary_entry', dictId: dictId),
                ),
              if (!merged.isEmpty)
                DictDefinitionView(
                  groups: merged.groups,
                  compact: false,
                  palette: DictEntryPalette.dark,
                  onSpeakExample: (sentence) =>
                      _speakExample(context, sentence),
                ),
              if (merged.isEmpty && meaning.isNotEmpty)
                Text(
                  meaning,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.55,
                  ),
                ),
              if (!sourceFirst)
                DictSourceEntries(
                  entries: entries,
                  initiallyExpanded: merged.isEmpty,
                  onLookupWord: (word, dictId) => DictionaryScreen.open(
                    context, query: word, source: 'dictionary_entry', dictId: dictId),
                ),
              if (sources.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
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
