/// Bốn mục của tab Hiểu: **Câu · Ngữ cảnh · Chứng cứ · Kết tinh**.
///
/// Đo trên cây `251e` (trước khi thêm tệp này):
/// * «Câu» — có (inspector hiển thị câu + token).
/// * «Ngữ cảnh» — có *dữ liệu* (`UnderstandInspectedSentence.sourceTitle/
///   sourceRef/sourceLineIndex`) nhưng **không có mục nào hiển thị**.
/// * «Chứng cứ» — **không tồn tại**: `grep -r "Chứng cứ" lib` = 0 tệp.
/// * «Kết tinh» — **không tồn tại**: `grep -r "Kết tinh" lib` = 0 tệp.
///
/// Nguyên tắc của tệp này: **mỗi khẳng định phải có nguồn**. Một dòng chứng cứ
/// chỉ `verified` khi có thứ kiểm được ngay (văn bản, bản dịch, bộ phân tích
/// luật, âm thanh, từ đã tra). Lời AI nói mà repo không có máy đo kiểm lại thì
/// ghi `assumed` — không được trộn lẫn với `verified`.
library;

import '../../../features/grammar/services/sentence_structure_service.dart';

/// Trạng thái một chứng cứ.
enum EvidenceState {
  /// Kiểm được ngay trong dữ liệu/phiên này.
  verified,

  /// Chưa có dữ liệu (không phải sai) — có thể bổ sung.
  missing,

  /// Có lời khai (AI/nhãn) nhưng **không có máy đo** kiểm lại.
  assumed,
}

/// Một dòng chứng cứ dưới một khẳng định.
class UnderstandEvidenceRow {
  const UnderstandEvidenceRow({
    required this.id,
    required this.label,
    required this.source,
    required this.state,
    this.detail,
  });

  final String id;

  /// Khẳng định đang được chống lưng («Câu gốc», «Bản dịch»…).
  final String label;

  /// Nguồn kiểm — chuỗi hiển thị được, không để rỗng.
  final String source;

  final EvidenceState state;

  /// Giá trị cụ thể nếu có (đoạn văn bản ngắn, đường dẫn, số dòng).
  final String? detail;
}

/// Nguồn — hằng số để test khoá lại, tránh mỗi nơi ghi một kiểu.
class UnderstandEvidenceSource {
  static const String sentence = 'câu gốc trong bài';
  static const String translation = 'bản dịch của bài';
  static const String grammar = 'SentenceStructureService (luật, tại chỗ)';
  static const String audio = 'âm thanh của bài (audioPath)';
  static const String word = 'từ đã tra trong phiên này';
  static const String provenance = 'nguồn câu (sourceTitle/sourceRef)';
}

/// Dựng danh sách chứng cứ từ những gì **thật sự có**.
///
/// Hàm thuần: không Flutter, không mạng, không plugin ⇒ test được không cần
/// dựng widget.
List<UnderstandEvidenceRow> buildUnderstandEvidence({
  required String sentenceText,
  String? translation,
  String? grammarExplanation,
  String? audioPath,
  bool wordLookedUp = false,
  String? sourceTitle,
  String? sourceRef,
  int? sourceLineIndex,
}) {
  final text = sentenceText.trim();
  final translationText = translation?.trim() ?? '';
  final grammarText = grammarExplanation?.trim() ?? '';
  final provenance = <String>[
    if ((sourceTitle ?? '').trim().isNotEmpty) sourceTitle!.trim(),
    if ((sourceRef ?? '').trim().isNotEmpty) sourceRef!.trim(),
    if (sourceLineIndex != null) 'dòng ${sourceLineIndex + 1}',
  ];

  return <UnderstandEvidenceRow>[
    UnderstandEvidenceRow(
      id: 'sentence',
      label: 'Câu gốc',
      source: UnderstandEvidenceSource.sentence,
      state: text.isEmpty ? EvidenceState.missing : EvidenceState.verified,
      detail: text.isEmpty ? null : _clip(text),
    ),
    UnderstandEvidenceRow(
      id: 'translation',
      label: 'Bản dịch',
      source: UnderstandEvidenceSource.translation,
      state:
          translationText.isEmpty ? EvidenceState.missing : EvidenceState.verified,
      detail: translationText.isEmpty ? null : _clip(translationText),
    ),
    UnderstandEvidenceRow(
      id: 'grammar',
      label: 'Cấu trúc câu',
      source: UnderstandEvidenceSource.grammar,
      state: grammarText.isEmpty ? EvidenceState.missing : EvidenceState.verified,
      detail: grammarText.isEmpty ? null : _clip(grammarText),
    ),
    UnderstandEvidenceRow(
      id: 'audio',
      label: 'Nghe lại được',
      source: UnderstandEvidenceSource.audio,
      state: (audioPath ?? '').trim().isEmpty
          ? EvidenceState.missing
          : EvidenceState.verified,
      detail: (audioPath ?? '').trim().isEmpty ? null : audioPath,
    ),
    UnderstandEvidenceRow(
      id: 'word',
      label: 'Từ đã tra',
      source: UnderstandEvidenceSource.word,
      state: wordLookedUp ? EvidenceState.verified : EvidenceState.missing,
    ),
    UnderstandEvidenceRow(
      id: 'provenance',
      label: 'Ngữ cảnh / nguồn',
      source: UnderstandEvidenceSource.provenance,
      state: provenance.isEmpty ? EvidenceState.missing : EvidenceState.verified,
      detail: provenance.isEmpty ? null : provenance.join(' · '),
    ),
  ];
}

/// Năm cổng để coi là «hiểu» — và cổng nào **thật sự có máy đo**.
enum UnderstandGate { recognise, grammar, paraphrase, retranslate, remember }

/// Một cổng kèm nguồn máy đo (null = chưa có máy đo trong repo).
class UnderstandGateInfo {
  const UnderstandGateInfo({
    required this.gate,
    required this.label,
    required this.meter,
    this.unmeteredReason,
  });

  final UnderstandGate gate;
  final String label;

  /// `file:dòng` của máy đo, hoặc null nếu chỉ là lời khai.
  final String? meter;

  /// Vì sao chưa đo được tự động (bắt buộc khi `meter == null`).
  final String? unmeteredReason;

  bool get hasMeter => meter != null;
}

const List<UnderstandGateInfo> kUnderstandGates = <UnderstandGateInfo>[
  UnderstandGateInfo(
    gate: UnderstandGate.recognise,
    label: 'Nhận diện',
    // Đo bằng đề khoét từ: chọn đúng ⇒ 1.0, sai ⇒ 0.0, chưa chọn ⇒ null.
    // Không có đường tự chấm ⇒ là MÁY ĐO, không phải lời khai.
    meter: 'scoreRecognition (đề khoét từ trong câu) — '
        'lib/screens/understand_mode/models/understand_recognition_probe.dart:54',
  ),
  UnderstandGateInfo(
    gate: UnderstandGate.grammar,
    label: 'Ngữ pháp',
    meter: 'SentenceStructureService.analyzeLine (luật, tại chỗ)',
  ),
  UnderstandGateInfo(
    gate: UnderstandGate.paraphrase,
    label: 'Nói lại',
    meter: 'ShadowingResult.overallScore (từ PhonemeScore) — '
        'lib/features/shadowing/models/shadowing_result.dart:47',
  ),
  UnderstandGateInfo(
    gate: UnderstandGate.retranslate,
    label: 'Dịch lại',
    // ĐÍNH CHÍNH: `WriteScoreResult` chấm **một từ** (`six_skill_output_practice_sheet.dart:261`),
    // không chấm câu dịch. Máy đo đúng của cổng này là `TranslationExerciseResult.overlap`
    // — tỉ lệ từ của bản máy có trong bài dịch của người học.
    meter: 'TranslationExerciseResult.overlap (Viết › Luyện dịch) — '
        'lib/screens/read_mode/write_studio_widgets.dart:1218',
  ),
  UnderstandGateInfo(
    gate: UnderstandGate.remember,
    label: 'Nhớ',
    // Gợi nhớ TỰ DO: gõ lại từ bị khoét, không có phương án ⇒ không đoán được.
    // Phạm vi: nhớ tức thời trong phiên. Giữ được bao lâu vẫn là việc của SM-2
    // (`sm2_algorithm.dart`) — `quality` ở đó do người học tự cho nên là lịch ôn,
    // KHÔNG phải máy đo. Hai thứ khác nhau.
    meter: 'scoreRecall (gõ lại từ, không phương án) — '
        'lib/screens/understand_mode/models/understand_recognition_probe.dart:156'
        ' — đo nhớ TỨC THỜI trong phiên; lịch ôn dài hạn vẫn là SM-2',
  ),
];

/// Số cổng có máy đo — trên cây này là **5/5**; «Nhớ» đo bằng gợi nhớ tự do
/// (nhớ tức thời trong phiên — xem ghi chú ở cổng đó).
int get measuredGateCount =>
    kUnderstandGates.where((gate) => gate.hasMeter).length;

/// **Số đo của phiên này** cho một cổng — khác `UnderstandGateInfo.meter`.
///
/// `meter` là *tên máy đo* (có sẵn trong repo hay không). `UnderstandGateReading`
/// là *con số thật của câu đang mổ xẻ*. Hai thứ này trước đây bị lẫn: cổng hiện
/// tên máy đo nên đọc như "đã đo", dù chưa có số nào.
class UnderstandGateReading {
  const UnderstandGateReading({
    required this.gate,
    required this.value,
    required this.note,
  });

  final UnderstandGate gate;

  /// 0..1 nếu đo được ngay trong phiên; `null` = **chưa có số**.
  ///
  /// Không bao giờ dùng `0.0` để nói "chưa đo": 0.0 nghĩa là **đã đo và trượt**.
  final double? value;

  /// Luôn có chữ: nguồn của con số, hoặc vì sao chưa có.
  final String note;

  bool get hasValue => value != null;
}

/// Đọc số đo 5 cổng từ những gì **có ngay trong phiên Hiểu** — không gọi mạng.
///
/// * «Ngữ pháp»: luật chạy tại chỗ ⇒ **có số thật ngay** (độ tin của cấu trúc
///   quanh từ dài nhất trong câu). Ngôn ngữ chưa được luật hỗ trợ thì nói thẳng.
/// * «Nhận diện» / «Nhớ»: số hiện ngay trong hai thẻ đo bên dưới.
/// * «Nói lại» / «Dịch lại»: máy đo nằm ở màn khác ⇒ ở đây **chưa có số**, ghi rõ
///   đo ở đâu. Không bịa số.
List<UnderstandGateReading> buildGateReadings({
  required String sentenceText,
  double? paraphraseScore,
  double? retranslateScore,
}) {
  final text = sentenceText.trim();

  double? grammarValue;
  String grammarNote;
  if (text.isEmpty) {
    grammarNote = 'câu rỗng — chưa có gì để phân tích';
  } else {
    // Mỏ neo = từ dài nhất: luật phân tích quanh một từ, giống cách màn Hiểu mổ
    // xẻ từng từ. Không có từ nào dài ≥2 thì mỏ neo là cả câu.
    var anchor = text;
    var anchorStart = 0;
    var anchorEnd = text.length;
    String? longest;
    for (final match in RegExp(r'[\p{L}\p{N}]+', unicode: true).allMatches(text)) {
      final word = match.group(0) ?? '';
      if (word.length < 2) continue;
      if (longest == null || word.length > longest.length) {
        longest = word;
        anchor = word;
        anchorStart = match.start;
        anchorEnd = match.end;
      }
    }

    final analysis = SentenceStructureService.instance.analyzeLine(
      text,
      anchorStart: anchorStart,
      anchorEnd: anchorEnd,
    );
    if (analysis.supported) {
      final value = analysis.confidence.clamp(0.0, 1.0).toDouble();
      grammarValue = value;
      grammarNote = 'độ tin cấu trúc quanh «$anchor» = '
          '${value.toStringAsFixed(2)} (luật, tại chỗ)';
    } else {
      grammarNote = 'luật chưa nhận ra cấu trúc câu này '
          '(precision-first: ngôn ngữ/kiểu câu chưa hỗ trợ)';
    }
  }

  return <UnderstandGateReading>[
    const UnderstandGateReading(
      gate: UnderstandGate.recognise,
      value: null,
      note: 'số hiện ngay trong thẻ «Cổng nhận diện» bên dưới',
    ),
    UnderstandGateReading(
      gate: UnderstandGate.grammar,
      value: grammarValue,
      note: grammarNote,
    ),
    UnderstandGateReading(
      gate: UnderstandGate.paraphrase,
      value: paraphraseScore,
      note: paraphraseScore == null
          ? 'chưa có số — đo ở màn Nói lại (shadowing câu này)'
          : 'khớp âm vị cả câu = ${paraphraseScore.toStringAsFixed(2)} '
              '(Shadowing › Nói lại)',
    ),
    UnderstandGateReading(
      gate: UnderstandGate.retranslate,
      value: retranslateScore,
      note: retranslateScore == null
          ? 'chưa có số — đo ở Viết › Luyện dịch câu này'
          : 'khớp bản máy = ${retranslateScore.toStringAsFixed(2)} '
              '(Viết › Luyện dịch)',
    ),
    const UnderstandGateReading(
      gate: UnderstandGate.remember,
      value: null,
      note: 'số hiện ngay trong thẻ «Cổng nhớ» bên dưới (gõ lại)',
    ),
  ];
}

/// Câu kết tinh: nói thẳng còn bao nhiêu chứng cứ đã kiểm được.
String understandReadinessLine(List<UnderstandEvidenceRow> rows) {
  final verified = rows.where((row) => row.state == EvidenceState.verified).length;
  final missing = rows.where((row) => row.state == EvidenceState.missing).length;
  final assumed = rows.where((row) => row.state == EvidenceState.assumed).length;
  final parts = <String>[
    '$verified/${rows.length} chứng cứ đã kiểm được',
    if (missing > 0) '$missing chưa có',
    if (assumed > 0) '$assumed chưa có máy đo',
    '${measuredGateCount}/${kUnderstandGates.length} cổng có máy đo',
  ];
  return parts.join(' · ');
}

String _clip(String value, {int max = 120}) {
  final flat = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.length <= max) return flat;
  return '${flat.substring(0, max - 1)}…';
}
