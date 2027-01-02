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
    meter: 'PhonemeScore.score 0..1 — '
        'lib/features/shadowing/models/phoneme_models.dart:101',
  ),
  UnderstandGateInfo(
    gate: UnderstandGate.retranslate,
    label: 'Dịch lại',
    meter: 'WriteScoreResult.isCorrect = score >= 0.8 — '
        'lib/knowledge/engine/adapters/write_scorer.dart:27',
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
