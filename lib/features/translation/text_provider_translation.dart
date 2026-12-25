// ignore_for_file: unintended_html_in_doc_comment
import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../core/language/app_language.dart';
import '../../models/text_item.dart';
import '../../services/storage_service.dart';
import 'engines/translation_engine.dart';
import 'line_role_swap.dart';
import 'mixed_language_segmenter.dart';
import 'translation_display_mode.dart';
import 'translation_service.dart';
import 'translation_source_choice.dart';

/// Một dòng chờ dịch, kèm đúng nội dung lúc bắt đầu lượt. Kết quả chỉ được
/// ghi khi dòng đó VẪN là câu này (XLAT-CACHE-AUDIT-001).
typedef _PendingLine = ({int index, String content, AppLanguage? source});

/// Nhịp vẽ khi tô hàng loạt từ bản đệm: nhóm đầu hiện ngay, sau đó không vẽ
/// lại dày hơn ~8 lần/giây, và cứ vài chục dòng lại nhường UI một nhịp.
class _CachePaintPacer {
  _CachePaintPacer(this._paint);

  static const int _yieldEvery = 20;
  static const Duration _minGap = Duration(milliseconds: 120);

  final void Function() _paint;
  final Stopwatch _sincePaint = Stopwatch();
  int _checked = 0;
  bool _dirty = false;

  /// Báo đã tra xong một dòng. Có thể nhường event loop, nên người gọi phải
  /// kiểm lại lượt của mình sau khi chờ.
  Future<void> checked({required bool painted}) async {
    _dirty = _dirty || painted;
    if (++_checked % _yieldEvery != 0) return;
    if (!_sincePaint.isRunning || _sincePaint.elapsed >= _minGap) flush();
    await Future<void>.delayed(Duration.zero);
  }

  void flush() {
    if (!_dirty) return;
    _dirty = false;
    _sincePaint
      ..reset()
      ..start();
    _paint();
  }
}

enum TranslationRunStatus {
  idle,
  translating,
  succeeded,
  partial,
  failed,
  cancelled
}

mixin TranslationMixin on ChangeNotifier {
  TranslationDisplayMode _translationDisplayMode =
      TranslationDisplayMode.hidden;
  int _translationDocumentRevision = 0;
  int get translationDocumentRevision => _translationDocumentRevision;
  bool _blurTranslations = false;
  bool get blurTranslations => _blurTranslations;

  /// I4U-20-80 — chiều của chế độ Trộn 80/20.
  /// false: nền = văn bản gốc, chèn từ bản dịch («nền 80 Việt, chính 20 Anh»).
  /// true: nền = bản dịch, chèn từ văn bản gốc («nền 80 Anh, chính 20 Việt»).
  bool _mixed8020Inverse = false;
  bool get mixed8020Inverse => _mixed8020Inverse;

  void setMixed8020Inverse(bool value) {
    if (_mixed8020Inverse == value) return;
    _mixed8020Inverse = value;
    final storage = StorageService();
    if (storage.isInitialized) {
      unawaited(storage.saveSetting('read_mixed_8020_inverse', value));
    }
    notifyListeners();
  }

  void restoreMixed8020Inverse() {
    final storage = StorageService();
    if (storage.isInitialized) {
      _mixed8020Inverse = storage.getSetting<bool>(
              'read_mixed_8020_inverse',
              defaultValue: false) ??
          false;
    }
  }

  /// I4U-20-80 — chế độ trộn: chèn (false) hay thay thế (true).
  /// false: từ mới được chèn vào cạnh từ nền (nền giữ nguyên).
  /// true: từ mới ghi đè lên từ nền tại vị trí tương ứng (mỗi vị trí chỉ
  /// còn một từ — không còn cụm lặp nghĩa song song).
  bool _mixed8020Replace = false;
  bool get mixed8020Replace => _mixed8020Replace;

  void setMixed8020Replace(bool value) {
    if (_mixed8020Replace == value) return;
    _mixed8020Replace = value;
    final storage = StorageService();
    if (storage.isInitialized) {
      unawaited(storage.saveSetting('read_mixed_8020_replace', value));
    }
    notifyListeners();
  }

  void restoreMixed8020Replace() {
    final storage = StorageService();
    if (storage.isInitialized) {
      _mixed8020Replace = storage.getSetting<bool>(
              'read_mixed_8020_replace',
              defaultValue: false) ??
          false;
    }
  }

  void setBlurTranslations(bool value) {
    if (_blurTranslations == value) return;
    _blurTranslations = value;
    final storage = StorageService();
    if (storage.isInitialized) {
      unawaited(storage.saveSetting('read_blur_translations', value));
    }
    notifyListeners();
  }

  void restoreBlurTranslations() {
    final storage = StorageService();
    if (storage.isInitialized) {
      _blurTranslations = storage.getSetting<bool>('read_blur_translations',
              defaultValue: false) ??
          false;
    }
  }

  TranslationRunStatus _translationStatus = TranslationRunStatus.idle;
  TranslationRunStatus get translationStatus => _isTranslating
      ? TranslationRunStatus.translating
      : _translationError != null
          ? (_successfulTranslations > 0
              ? TranslationRunStatus.partial
              : TranslationRunStatus.failed)
          : _translationStatus;
  int _successfulTranslations = 0;
  int _failedTranslations = 0;
  int get successfulTranslations => _successfulTranslations;
  int get failedTranslations => _failedTranslations;
  TranslationResult? _lastTranslationResult;
  TranslationResult? get lastTranslationResult => _lastTranslationResult;

  /// All engine selectors/settings observe the same service, including tests.
  TranslationService get translationService => _translationService;

  void _revealTranslationResult() {
    if (_translationDisplayMode == TranslationDisplayMode.hidden) {
      _translationDisplayMode = TranslationDisplayMode.stackedBelow;
    }
  }

  void _startTranslation() {
    _isTranslating = true;
    _translationStatus = TranslationRunStatus.translating;
    _successfulTranslations = 0;
    _failedTranslations = 0;
    _lastTranslationResult = null;
    _currentEngine = '';
    _translationProgress = 0;
    _translationError = null;
    // Reveal before awaiting the first result, including single-line actions.
    // Explicit side-by-side / blur choices are preserved; IPA is independent.
    _revealTranslationResult();
    notifyListeners();
  }

  void _resetTranslationOutcome() {
    _translationStatus = TranslationRunStatus.idle;
    _successfulTranslations = 0;
    _failedTranslations = 0;
    _lastTranslationResult = null;
  }

  bool _isTranslating = false;
  int? _preparingSourceRun;
  double _translationProgress = 0.0;
  String? _translationError;
  String _currentEngine = '';
  int _translationRunId = 0;
  String? _appliedPipelineTag;

  /// Lượt gần nhất có phải do người dùng bấm «Dịch lại tất cả» không — để
  /// «Thử lại» sau lỗi lặp lại đúng ý định đó.
  bool _lastRunSkippedCache = false;

  /// Nguồn dịch EXPLICIT user đã gắn (translation code, vd 'EN');
  /// null = chế độ AUTO (nhận diện tự động).
  ///
  /// XLAT-MLKIT-001: khi đã gắn nguồn, mọi dòng dùng đúng nguồn đó — không
  /// re-detect từng dòng (câu ngắn dễ bị detector nhầm, vd EN → 'DE', rồi
  /// báo "Chưa tải gói dịch german" dù user chọn EN→VI). Chỉ AUTO mới
  /// re-detect từng dòng cho tài liệu hỗn hợp ngôn ngữ.
  String? _pinnedTranslationSourceCode;

  /// PSRC-238: chuỗi lỗi «nguồn trùng đích» gần nhất. So `identical` với
  /// [_translationError] ⇒ mọi chỗ xoá / ghi đè lỗi tự động tắt gợi ý, không
  /// phải nhớ hạ thêm một cờ riêng.
  String? _samePairErrorText;

  /// Seam test: nơi lưu ngôn ngữ nguồn đã chọn theo tài liệu. Production để
  /// null (dùng Hive qua `StorageService`).
  @visibleForTesting
  RoleSwapMarkerStore? translationSourceStoreForTest;

  RoleSwapMarkerStore get _translationSources =>
      translationSourceStoreForTest ?? const _HiveTranslationSourceStore();

  /// Seam test cho lane translation: thay singleton bằng instance
  /// `TranslationService.forTest` có engine giả. Production để null.
  @visibleForTesting
  TranslationService? translationServiceForTest;

  TranslationService get _translationService =>
      translationServiceForTest ?? TranslationService();

  List<TextItem> get lines;

  // ==================== PSRC-237 / ADR-0031 — ĐỔI VAI ====================
  //
  // IPA, tô màu loại từ, CEFR, chạm tra từ chỉ chạy trên `content`. Văn bản
  // bản xứ đã dịch sang tiếng Anh thì tiếng Anh nằm ở `translation` ⇒ không
  // công cụ nào với tới. «Đổi vai» hoán đổi hai trường đó cho từng dòng đã
  // dịch; văn bản GỐC được giữ ở dòng dịch và đổi lại được nguyên vẹn.

  /// Thông báo khi một thao tác bị chặn để BẢO VỆ văn bản gốc (đang nằm ở
  /// dòng dịch): đổi ngôn ngữ / dịch lại sẽ ghi đè lên nó.
  static const String roleSwapGuardMessage =
      'Đang đổi vai — hãy đổi lại trước khi đổi ngôn ngữ hoặc dịch lại.';

  LineRoleSwapState? _roleSwap;

  /// Seam test: nơi lưu dấu đổi vai theo tài liệu. Production để null
  /// (dùng Hive qua `StorageService`).
  @visibleForTesting
  RoleSwapMarkerStore? roleSwapMarkerStoreForTest;

  RoleSwapMarkerStore get _roleSwapMarkers =>
      roleSwapMarkerStoreForTest ?? const _HiveRoleSwapMarkerStore();

  /// True khi `content` đang là BẢN DỊCH (máy) và văn bản gốc nằm ở dòng dịch.
  bool get rolesSwapped => _roleSwap != null;

  LineRoleSwapState? get roleSwapState => _roleSwap;

  /// Ngôn ngữ của bản dịch đang được dùng làm văn bản chính (null khi
  /// không đổi vai).
  AppLanguage? get roleSwapPromotedLanguage {
    final swap = _roleSwap;
    return swap == null ? null : AppLanguageCatalog.fromCode(swap.promotedCode);
  }

  /// Khoá tài liệu để lưu dấu đổi vai. `null` = không lưu (văn bản dán tay
  /// không có danh tính bền). `TextProvider` override.
  @protected
  String? get roleSwapDocumentKey => null;

  /// Hook: `content` của nhiều dòng vừa bị thay ⇒ lớp chủ phân tích lại từ
  /// loại, dựng lại toàn văn… Gọi TRƯỚC `notifyListeners`.
  @protected
  void onLineRolesSwapped() {}

  /// Số dòng đổi vai được ngay lúc này.
  int get roleSwappableLineCount => countSwappableLines(
        lines,
        _roleSwap?.originalCode ?? translationTargetLanguage.translationCode,
      );

  /// Có thể bấm «Đổi vai» / «Đổi lại» hay không.
  bool get canSwapRoles {
    if (_isTranslating || lines.isEmpty) return false;
    // Đếm dòng trước (rẻ); chỉ chạy bộ nhận diện ngôn ngữ khi thật sự có
    // bản dịch để đổi.
    if (roleSwappableLineCount == 0) return false;
    return _roleSwap != null || !translationPairUsesSameLanguage;
  }

  /// Đổi vai văn bản ⇄ bản dịch; gọi lần nữa để đổi lại.
  ///
  /// Trả `null` khi không làm gì (đang dịch, chưa có bản dịch, cặp trùng).
  ///
  /// Đi kèm với việc hoán đổi dòng:
  ///   * đích dịch của service đổi theo (chỉ trong bộ nhớ — KHÔNG ghi cài
  ///     đặt chung của app; mở tài liệu khác thì trả lại đích cũ);
  ///   * nguồn dịch được GẮN vào ngôn ngữ vừa đưa lên, để cặp ngôn ngữ
  ///     không phụ thuộc bộ nhận diện trên văn bản dịch máy;
  ///   * dấu đổi vai được lưu theo tài liệu (xem [restoreSavedRoleSwap]).
  LineRoleSwapResult? swapTextAndTranslationRoles() {
    if (_isTranslating || lines.isEmpty) return null;
    final current = _roleSwap;
    final String fromCode;
    final String toCode;
    if (current == null) {
      // Tính nguồn TRƯỚC khi thay dòng: nó được nhận diện từ nội dung.
      fromCode = translationTargetLanguage.translationCode;
      toCode = translationSourceLanguage.translationCode;
    } else {
      fromCode = current.originalCode;
      toCode = current.promotedCode;
    }
    if (fromCode == toCode) return null;

    final result = swapLineRoles(lines, fromCode: fromCode, toCode: toCode);
    if (result.swapped == 0) {
      if (current != null) {
        // Văn bản gốc không còn trong bộ nhớ (vd đã tách dòng lại) ⇒ thôi
        // coi là đang đổi vai, không để nút «Đổi lại» treo vô dụng.
        clearRoleSwapState();
        notifyListeners();
        return result;
      }
      return null;
    }

    // Vô hiệu mọi lượt dịch đơn dòng còn đang bay.
    _translationRunId++;
    for (var index = 0; index < lines.length; index++) {
      lines[index] = result.lines[index];
    }
    _translationService.configure(targetLang: toCode);
    if (current == null) {
      _roleSwap = LineRoleSwapState(
        promotedCode: fromCode,
        originalCode: toCode,
        swappedLines: result.swapped,
        previousPinnedSourceCode: _pinnedTranslationSourceCode,
      );
      _pinnedTranslationSourceCode = fromCode;
      final key = roleSwapDocumentKey;
      if (key != null) _roleSwapMarkers.write(key, _roleSwap!.encode());
    } else {
      _roleSwap = null;
      _pinnedTranslationSourceCode = current.previousPinnedSourceCode;
      final key = roleSwapDocumentKey;
      if (key != null) _roleSwapMarkers.remove(key);
    }
    _translationError = null;
    // Widget dòng dịch khoá theo revision ⇒ dựng lại sạch với nội dung mới.
    _translationDocumentRevision++;
    onLineRolesSwapped();
    notifyListeners();
    return result;
  }

  /// Bỏ trạng thái đổi vai mà KHÔNG hoán đổi dòng (dùng khi nội dung đã bị
  /// thay bằng cách khác, vd «Tách dòng tự động»). Trả đích dịch về như cũ.
  /// Không tự `notifyListeners`.
  @protected
  void clearRoleSwapState() {
    final current = _roleSwap;
    if (current == null) return;
    final key = roleSwapDocumentKey;
    if (key != null) _roleSwapMarkers.remove(key);
    dropRoleSwapState();
    // PSRC-238: vẫn là tài liệu đó ⇒ trả lại nguồn người dùng đã chọn trước
    // khi đổi vai (đổi vai chỉ MƯỢN chỗ gắn nguồn).
    _pinnedTranslationSourceCode = current.previousPinnedSourceCode;
  }

  /// Rời tài liệu đang đổi vai: bỏ trạng thái trong bộ nhớ, trả đích dịch
  /// về như người dùng đã chọn, nhưng GIỮ dấu đã lưu để lần mở lại tài liệu
  /// đó còn tự đổi vai. Không tự `notifyListeners`.
  @protected
  void dropRoleSwapState() {
    final current = _roleSwap;
    if (current == null) return;
    _roleSwap = null;
    _pinnedTranslationSourceCode = null;
    _translationService.configure(targetLang: current.promotedCode);
  }

  /// Mở lại tài liệu từng đổi vai ⇒ tự đổi vai lại. CHỈ làm khi bản dịch ở
  /// ngôn ngữ đã đưa lên có ĐỦ như lúc lưu (không dựng ra tài liệu nửa nọ
  /// nửa kia) và đích dịch hiện tại vẫn là ngôn ngữ đó.
  bool restoreSavedRoleSwap() {
    if (_roleSwap != null || _isTranslating || lines.isEmpty) return false;
    final key = roleSwapDocumentKey;
    if (key == null) return false;
    final saved = LineRoleSwapState.decode(_roleSwapMarkers.read(key));
    if (saved == null) return false;
    if (translationTargetLanguage.translationCode != saved.promotedCode) {
      return false;
    }
    if (countSwappableLines(lines, saved.promotedCode) < saved.swappedLines) {
      return false;
    }
    return swapTextAndTranslationRoles() != null;
  }

  /// Chặn thao tác sẽ ghi đè văn bản gốc khi đang đổi vai. Trả true nếu đã
  /// chặn (và đã báo lý do qua [translationError]).
  bool _blockedByRoleSwap() {
    if (_roleSwap == null) return false;
    _translationError = roleSwapGuardMessage;
    notifyListeners();
    return true;
  }

  TranslationDisplayMode get translationDisplayMode => _translationDisplayMode;
  bool get isTranslating =>
      _isTranslating || _preparingSourceRun == _translationRunId;
  double get translationProgress => _translationProgress;
  String? get translationError => _translationError;
  String get currentEngine => _currentEngine;

  /// Engine đang chạy (qua TranslationService) — UI hiện đúng nhãn
  /// "Đang dịch bằng Hy-MT offline, có thể chậm" khi Hy-MT đang xử lý
  /// (HYMT-002). `null` = không có engine chạy.
  ValueNotifier<String?> get translationEngineNotifier =>
      _translationService.activeEngineNotifier;

  bool get translationPipelineStale {
    final current = _translationService.pipelineTag;
    return _appliedPipelineTag != null && _appliedPipelineTag != current;
  }

  /// Rebuild toolbar after engine/offline-only settings change.
  void refreshTranslationChrome() => notifyListeners();

  AppLanguage get translationTargetLanguage =>
      _translationService.targetLanguage;

  String get _languageSample => lines
      .where((line) => line.content.trim().isNotEmpty)
      .take(24)
      .map((line) => line.content)
      .join(' ');

  AppLanguage get detectedSourceLanguage =>
      _translationService.detectSourceLanguage(_languageSample);

  /// Warm only AUTO, never from a build/getter. A document/source/target edit
  /// or cancellation during the native wait invalidates this preparation.
  Future<bool> _prepareAutoLanguageIdentification(String? lineContent) async {
    if (translationSourceIsPinned) return true;
    final run = _translationRunId;
    final sample = _languageSample;
    final service = _translationService;
    _preparingSourceRun = run;
    notifyListeners();
    try {
      final documentSource = await service.identifySourceLanguage(sample);
      if (run != _translationRunId || sample != _languageSample) return false;
      if (lineContent != null) {
        await service.identifySourceLanguage(lineContent, fallback: documentSource);
      }
      return run == _translationRunId && sample == _languageSample;
    } finally {
      // A new run/disposal may already own the provider. Never notify or clear
      // its busy state on behalf of this older native request.
      if (run == _translationRunId && _preparingSourceRun == run) {
        _preparingSourceRun = null;
        notifyListeners();
      }
    }
  }

  /// Nguồn dịch hiệu dụng của tài liệu: nguồn user GẮN (explicit) nếu có,
  /// ngược lại kết quả nhận diện tự động theo mẫu nội dung.
  AppLanguage get translationSourceLanguage =>
      _pinnedTranslationSourceCode == null
          ? detectedSourceLanguage
          : AppLanguageCatalog.fromCode(_pinnedTranslationSourceCode);

  /// True khi user đã gắn nguồn explicit (≠ AUTO).
  bool get translationSourceIsPinned => _pinnedTranslationSourceCode != null;

  /// Gắn nguồn dịch explicit cho tài liệu hiện tại.
  ///
  /// - 'AUTO' (hoặc rỗng) → bỏ gắn, quay lại nhận diện tự động.
  /// - Code hợp lệ trong catalog → gắn nguồn cho TẤT CẢ dòng (không
  ///   re-detect từng dòng, không retry bằng ngôn ngữ khác).
  /// - Code không có trong catalog → return false, không đổi gì.
  ///
  /// Đổi nguồn sẽ xoá bản dịch cũ và dịch lại như [setTranslationTargetLanguage].
  ///
  /// PSRC-238: lựa chọn được LƯU theo tài liệu (file / cloud) và tự gắn lại
  /// khi mở lại tài liệu đó — xem [restoreSavedTranslationSource]. Văn bản
  /// dán tay không có danh tính bền ⇒ chỉ sống trong phiên.
  Future<bool> setTranslationSourceLanguage(
    String code, {
    bool retranslateExisting = true,
  }) async {
    // PSRC-237: đang đổi vai ⇒ đổi nguồn sẽ xoá dòng dịch = xoá văn bản GỐC.
    if (_blockedByRoleSwap()) return false;
    final normalized = code.trim().replaceAll('_', '-').toUpperCase();
    final isAuto = normalized.isEmpty || normalized == 'AUTO';
    final language =
        isAuto ? null : AppLanguageCatalog.maybeFromCode(normalized);
    if (!isAuto && language == null) return false;
    final newCode = language?.translationCode;
    if (newCode == _pinnedTranslationSourceCode) return false;

    final hadTranslations = lines.any(
      (line) => line.translation != null && line.translation!.trim().isNotEmpty,
    );

    _translationRunId++;
    _isTranslating = false;
    _translationProgress = 0;
    _translationError = null;
    _resetTranslationOutcome();
    _pinnedTranslationSourceCode = newCode;
    final key = roleSwapDocumentKey;
    if (key != null) {
      if (newCode == null) {
        _translationSources.remove(key);
      } else {
        _translationSources.write(key, newCode);
      }
    }
    for (var index = 0; index < lines.length; index++) {
      lines[index] = lines[index].copyWith(clearTranslation: true);
    }
    notifyListeners();

    if (retranslateExisting &&
        hadTranslations &&
        !translationPairUsesSameLanguage) {
      // Dòng đã được xoá bản dịch ở trên nên lượt này tự chọn lại hết; KHÔNG
      // ép dịch lại để cặp ngôn ngữ từng dịch được lấy từ bản đệm.
      unawaited(translateAll());
    }
    return true;
  }

  bool get translationPairUsesSameLanguage =>
      translationSourceLanguage.translationCode ==
      translationTargetLanguage.translationCode;

  // ============ PSRC-238 / ADR-0031 (3b) — CHỌN NGUỒN, TRÁNH CẶP TRÙNG ============

  /// Vừa nạp một tài liệu ⇒ dùng ngôn ngữ nguồn người dùng đã chọn CHO NÓ:
  /// mở lại tài liệu cũ thì gắn lại lựa chọn đã lưu; tài liệu chưa từng chọn
  /// (hoặc văn bản dán tay, không có khoá lưu) thì về «Tự nhận diện» — nguồn
  /// của tài liệu trước không được kéo sang.
  ///
  /// KHÔNG xoá bản dịch và KHÔNG dịch lại (bản dịch đã lưu vốn được tạo với
  /// chính nguồn này). Phải gọi SAU khi lớp chủ biết danh tính tài liệu và
  /// TRƯỚC khi tô lại bản dịch từ cache / khôi phục «Đổi vai» — cả hai đều
  /// đọc nguồn hiệu dụng. Không tự `notifyListeners`; trả true nếu có đổi.
  bool restoreSavedTranslationSource() {
    // Đang đổi vai ⇒ chỗ gắn nguồn đang được mượn; không đụng vào.
    if (_roleSwap != null) return false;
    final key = roleSwapDocumentKey;
    final saved = key == null
        ? null
        : decodeSavedTranslationSource(_translationSources.read(key));
    if (saved == _pinnedTranslationSourceCode) return false;
    _pinnedTranslationSourceCode = saved;
    return true;
  }

  /// Dựng lại các dòng của CÙNG một tài liệu (sửa nội dung, bật / tắt tách
  /// dòng) mà không làm rơi nguồn đã chọn. Cần cho văn bản dán tay: nó không
  /// có khoá lưu nên không khôi phục được bằng [restoreSavedTranslationSource].
  @protected
  void reparseKeepingTranslationSource(void Function() reparse) {
    final swap = _roleSwap;
    final kept = swap == null
        ? _pinnedTranslationSourceCode
        : swap.previousPinnedSourceCode;
    reparse();
    _pinnedTranslationSourceCode = kept;
  }

  /// True khi lượt bấm «Dịch» gần nhất dừng lại vì nguồn trùng đích và cặp
  /// vẫn đang trùng. Giao diện dùng nó để ĐỀ NGHỊ một đích khác thay cho
  /// dòng lỗi đỏ.
  bool get translationBlockedBySamePair {
    final error = _translationError;
    return error != null &&
        identical(error, _samePairErrorText) &&
        translationPairUsesSameLanguage;
  }

  /// Ngôn ngữ đích nên đề nghị khi nguồn trùng đích (không bao giờ trùng
  /// nguồn hiệu dụng). [uiLanguageCode] = ngôn ngữ giao diện của app.
  AppLanguage suggestedTranslationTarget({String? uiLanguageCode}) =>
      suggestTargetAvoidingSource(
        source: translationSourceLanguage,
        uiLanguageCode: uiLanguageCode,
      );

  /// Áp MỘT lần cả nguồn lẫn đích (bảng chọn ngôn ngữ trả về cả hai khi
  /// người dùng vừa đổi nguồn vừa nhận đích được đề nghị).
  ///
  /// [sourceCode] / [targetCode] null = giữ nguyên. Bản dịch cũ bị xoá khi có
  /// thay đổi và chỉ được dịch lại MỘT lượt, sau khi cả hai đã vào chỗ —
  /// không dịch dở với cặp trung gian. Trả true nếu có ít nhất một thay đổi.
  Future<bool> setTranslationLanguagePair({
    String? sourceCode,
    String? targetCode,
    bool retranslateExisting = true,
  }) async {
    // Đang đổi vai ⇒ đổi cặp sẽ xoá dòng dịch = xoá văn bản GỐC.
    if (_blockedByRoleSwap()) return false;
    final hadTranslations = lines.any(
      (line) => line.translation != null && line.translation!.trim().isNotEmpty,
    );
    var changed = false;
    if (sourceCode != null) {
      changed = await setTranslationSourceLanguage(
            sourceCode,
            retranslateExisting: false,
          ) ||
          changed;
    }
    if (targetCode != null) {
      changed = await setTranslationTargetLanguage(
            targetCode,
            retranslateExisting: false,
          ) ||
          changed;
    }
    if (changed &&
        retranslateExisting &&
        hadTranslations &&
        !translationPairUsesSameLanguage) {
      // Dòng đã được xoá bản dịch ở trên nên lượt này tự chọn lại hết; KHÔNG
      // ép dịch lại để cặp ngôn ngữ từng dịch được lấy từ bản đệm.
      unawaited(translateAll());
    }
    return changed;
  }

  int get translatedLineCount {
    final target = translationTargetLanguage.translationCode;
    return lines.where((line) {
      if (line.translation == null || line.translation!.trim().isEmpty) {
        return false;
      }
      // Legacy imported bilingual lines had no metadata and were VI.
      final lineTarget = line.translationLanguageCode ?? 'VI';
      return AppLanguageCatalog.normalizeTranslationCode(lineTarget) == target;
    }).length;
  }

  void restoreTranslationTargetLanguage(String code) {
    _translationService.configure(targetLang: code);
  }

  Future<bool> setTranslationTargetLanguage(
    String code, {
    bool retranslateExisting = true,
  }) async {
    // PSRC-237: đang đổi vai ⇒ đổi đích sẽ xoá dòng dịch = xoá văn bản GỐC.
    if (_blockedByRoleSwap()) return false;
    final language = AppLanguageCatalog.maybeFromCode(code);
    if (language == null) return false;

    final service = _translationService;
    if (service.targetLang == language.translationCode) return false;

    final hadTranslations = lines.any(
      (line) => line.translation != null && line.translation!.trim().isNotEmpty,
    );

    _translationRunId++;
    _isTranslating = false;
    _translationProgress = 0;
    _translationError = null;
    _resetTranslationOutcome();
    service.configure(targetLang: language.translationCode);
    final storage = StorageService();
    if (storage.isInitialized) {
      await storage.saveTranslationTargetLanguage(language.translationCode);
    }

    for (var index = 0; index < lines.length; index++) {
      lines[index] = lines[index].copyWith(clearTranslation: true);
    }
    notifyListeners();

    if (retranslateExisting &&
        hadTranslations &&
        !translationPairUsesSameLanguage) {
      // Dòng đã được xoá bản dịch ở trên nên lượt này tự chọn lại hết; KHÔNG
      // ép dịch lại để cặp ngôn ngữ từng dịch được lấy từ bản đệm.
      unawaited(translateAll());
    }
    return true;
  }

  void cycleTranslationMode() {
    switch (_translationDisplayMode) {
      case TranslationDisplayMode.hidden:
        _translationDisplayMode = TranslationDisplayMode.stackedBelow;
        break;
      case TranslationDisplayMode.stackedBelow:
        _translationDisplayMode = TranslationDisplayMode.sideBySide;
        break;
      case TranslationDisplayMode.sideBySide:
        _translationDisplayMode = TranslationDisplayMode.mixed8020;
        break;
      case TranslationDisplayMode.mixed8020:
        _translationDisplayMode = TranslationDisplayMode.hidden;
        break;
    }
    notifyListeners();
  }

  void setTranslationDisplayMode(TranslationDisplayMode mode) {
    if (_translationDisplayMode == mode) return;
    _translationDisplayMode = mode;
    notifyListeners();
  }

  /// Nguồn của MỘT dòng. Chế độ AUTO (không gắn nguồn) re-detect từng dòng
  /// với fallback = nguồn tài liệu (hỗ trợ tài liệu hỗn hợp ngôn ngữ).
  /// Nguồn explicit dùng đúng nguồn đã gắn cho mọi dòng — KHÔNG re-detect
  /// (XLAT-MLKIT-001: không để câu ngắn đổi tài liệu EN thành DE).
  AppLanguage _lineSourceFor(String content, AppLanguage documentSource) {
    if (translationSourceIsPinned) return documentSource;
    return _translationService.detectSourceLanguage(
      content, fallback: documentSource,
    );
  }

  /// XLAT-MIX-001 (audit 1.h) — dòng này có mẩu nào KHÁC ngôn ngữ đích
  /// không? Dùng để không chặn oan tài liệu lẫn lộn Việt–Anh khi ngôn ngữ
  /// nguồn của cả tài liệu bị nhận diện trùng ngôn ngữ đích.
  bool _lineNeedsTranslation(
    String content, {
    required AppLanguage lineSource,
    required AppLanguage target,
    required AppLanguage documentSource,
  }) {
    if (lineSource.translationCode != target.translationCode) return true;
    return containsForeignSegment(
      content,
      target: target,
      fallback: documentSource,
    );
  }

  /// Tài liệu còn ít nhất một dòng đáng dịch sang [target] hay không.
  bool _documentNeedsTranslation(AppLanguage source, AppLanguage target) {
    for (final line in lines) {
      final content = line.content;
      if (content.trim().isEmpty) continue;
      if (_lineNeedsTranslation(
        content,
        lineSource: _lineSourceFor(content, source),
        target: target,
        documentSource: source,
      )) {
        return true;
      }
    }
    return false;
  }

  /// Dịch 1 dòng qua service. Chế độ AUTO: nếu dòng bị nhận diện nhầm sang
  /// ngôn ngữ khác nguồn tài liệu và model của ngôn ngữ vừa nhận diện chưa
  /// tải (missingModelCodes) → retry ĐÚNG 1 LẦN với nguồn tài liệu trước khi
  /// chấp nhận lỗi. Nguồn explicit KHÔNG BAO GIỜ retry bằng ngôn ngữ khác.
  Future<(TranslationResult, AppLanguage)> _translateLineContent(
    TranslationService service, {
    required String content,
    required AppLanguage documentSource,
    required AppLanguage lineSource,
    required String targetCode,
    required bool skipCache,
    AppLanguage? identifiedSource,
  }) async {
    final run = _translationRunId;
    var appliedSource = identifiedSource ??
        (translationSourceIsPinned
            ? documentSource
            : await service.identifySourceLanguage(
                content, fallback: lineSource));
    if (run != _translationRunId) {
      return (TranslationResult.failure(
        original: content,
        error: 'Translation cancelled',
        engine: 'cancelled',
        errorCode: 'cancelled',
      ), appliedSource);
    }
    var result = await service.translateText(
      content,
      sourceLang: appliedSource.translationCode,
      targetLang: targetCode,
      skipCache: skipCache,
    );
    if (!result.isSuccess &&
        !translationSourceIsPinned &&
        run == _translationRunId &&
        appliedSource.translationCode != documentSource.translationCode &&
        (result.missingModelCodes ?? const <String>[])
            .contains(appliedSource.translationCode)) {
      final retry = await service.translateText(
        content,
        sourceLang: documentSource.translationCode,
        targetLang: targetCode,
        skipCache: skipCache,
      );
      if (retry.isSuccess && retry.translatedText.trim().isNotEmpty) {
        result = retry;
        appliedSource = documentSource;
      }
    }
    return (result, appliedSource);
  }

  /// Ghi bản dịch lên dòng [index] nếu dòng đó vẫn là câu đã đem đi dịch.
  ///
  /// XLAT-CACHE-AUDIT-001: đọc lại dòng HIỆN TẠI sau khi chờ, không ghi đè
  /// bằng bản chụp cũ — bản chụp có thể thuộc tài liệu vừa đóng.
  bool _applyTranslation(
    int index,
    String content,
    TranslationResult result, {
    required AppLanguage source,
    required String targetCode,
  }) {
    if (index >= lines.length || lines[index].content != content) return false;
    lines[index] = lines[index].copyWith(
      translation: result.translatedText,
      sourceLanguageCode: result.detectedLang ?? source.translationCode,
      translationLanguageCode: targetCode,
    );
    return true;
  }

  /// Lỗi dịch có cấu trúc: khi model của NGUỒN thiếu, phân biệt "nguồn tự
  /// nhận diện" (chế độ AUTO — user nên kiểm tra lại ngôn ngữ nguồn) với
  /// "cặp nguồn đã chọn" (explicit — không đổi ngôn ngữ âm thầm).
  String _translationErrorFor(
    TranslationResult result, {
    required AppLanguage lineSource,
  }) {
    final base = '${result.engineName}: ${result.error}';
    final missing = result.missingModelCodes;
    if (missing == null ||
        missing.isEmpty ||
        !missing.contains(lineSource.translationCode)) {
      return base;
    }
    return translationSourceIsPinned
        ? '$base (cặp nguồn đã chọn)'
        : '$base (nguồn tự nhận diện — kiểm tra lại ngôn ngữ nguồn)';
  }

  Future<void> translateLine(int index) async {
    if (isTranslating) return;
    if (index < 0 || index >= lines.length) return;
    final line = lines[index];
    if (line.content.trim().isEmpty) return;
    // PSRC-237: dịch lại một dòng khi đang đổi vai sẽ ghi đè văn bản gốc.
    if (_blockedByRoleSwap()) return;

    if (!translationSourceIsPinned &&
        !await _prepareAutoLanguageIdentification(line.content)) return;
    if (index >= lines.length || lines[index].content != line.content) return;
    final service = _translationService;
    final source = translationSourceLanguage;
    final target = translationTargetLanguage;
    final lineSource = _lineSourceFor(line.content, source);
    // XLAT-MIX-001: xét NGÔN NGỮ CỦA DÒNG (và các mẩu trong dòng), không
    // xét ngôn ngữ gộp của cả tài liệu — dòng tiếng Anh nằm trong tài liệu
    // tiếng Việt vẫn phải dịch được.
    if (!_lineNeedsTranslation(
      line.content,
      lineSource: lineSource,
      target: target,
      documentSource: source,
    )) {
      _translationError = _samePairErrorText =
          'Ngôn ngữ nguồn và ngôn ngữ đích đang giống nhau.';
      notifyListeners();
      return;
    }
    final runId = ++_translationRunId;
    _lastRunSkippedCache = false;
    _startTranslation();
    try {
      await service.settingsReady;
      await service.refreshRoutingPolicy();
      if (runId != _translationRunId) return;
      final pipelineTag = service.pipelineTag;
      final (result, appliedSource) = await _translateLineContent(
        service,
        content: line.content,
        documentSource: source,
        lineSource: lineSource,
        targetCode: target.translationCode,
        skipCache: true,
      );
      if (runId != _translationRunId || index >= lines.length) return;
      if (service.targetLang != target.translationCode) {
        _translationStatus = TranslationRunStatus.cancelled;
        return;
      }

      if (lines[index].content != line.content) {
        _translationStatus = TranslationRunStatus.cancelled;
        return;
      }

      _lastTranslationResult = result;
      if (result.isSuccess && result.translatedText.trim().isNotEmpty) {
        _applyTranslation(
          index,
          line.content,
          result,
          source: appliedSource,
          targetCode: target.translationCode,
        );
        _currentEngine = result.engineName;
        _appliedPipelineTag = pipelineTag;
        _successfulTranslations = 1;
        _translationStatus = TranslationRunStatus.succeeded;
      } else {
        _failedTranslations = 1;
        _translationError =
            _translationErrorFor(result, lineSource: lineSource);
        _translationStatus = TranslationRunStatus.failed;
      }
      _translationProgress = 1;
    } catch (error) {
      if (runId == _translationRunId) {
        _failedTranslations = 1;
        _translationError = error.toString();
        _translationStatus = TranslationRunStatus.failed;
      }
    } finally {
      if (runId == _translationRunId) {
        _isTranslating = false;
        notifyListeners();
      }
    }
  }

  /// «Thử lại» sau một lượt lỗi: chỉ gọi engine cho dòng còn thiếu, trừ khi
  /// lượt vừa hỏng là «Dịch lại tất cả».
  Future<void> retryTranslation() =>
      translateAll(forceRetranslate: _lastRunSkippedCache);

  /// Dịch cả tài liệu.
  ///
  /// XLAT-CACHE-AUDIT-001 — thứ tự làm việc:
  ///   1. Tra bản đệm cho mọi dòng cần dịch và tô ngay dòng nào đã có.
  ///   2. Chỉ dòng còn thiếu mới xếp hàng gọi engine, lần lượt, cách nhau
  ///      200 ms để giữ quota.
  ///
  /// Chỉ [forceRetranslate] («Dịch lại tất cả») mới bỏ qua bản đệm. Đổi engine
  /// hay ngôn ngữ chỉ khiến dòng được CHỌN LẠI: khoá bản đệm đã gồm nguồn,
  /// đích và pipeline nên không thể lấy nhầm bản dịch cũ.
  Future<void> translateAll({bool forceRetranslate = false}) async {
    if (isTranslating) return;
    // PSRC-237: đang đổi vai ⇒ dòng dịch là văn bản GỐC, không dịch đè lên.
    // «Dịch lại tất cả» (ý định rõ ràng) được báo lý do; lượt dịch nền tự
    // động (phát song ngữ…) thì im lặng bỏ qua.
    if (_roleSwap != null) {
      if (forceRetranslate) _blockedByRoleSwap();
      return;
    }

    if (!translationSourceIsPinned &&
        !await _prepareAutoLanguageIdentification(null)) return;
    final service = _translationService;
    final source = translationSourceLanguage;
    final target = translationTargetLanguage;
    final sameAsTarget = source.translationCode == target.translationCode;
    // XLAT-MIX-001 (audit 1.h): chỉ từ chối khi THẬT SỰ không còn gì để
    // dịch. Tài liệu lẫn lộn Việt–Anh bị gộp mẫu thành "VI" vẫn phải dịch
    // được các dòng/mẩu tiếng Anh sang tiếng Việt.
    if (sameAsTarget && !_documentNeedsTranslation(source, target)) {
      // PSRC-238: vẫn ghi chuỗi lỗi (màn hình khác còn đọc nó), nhưng đánh
      // dấu để thanh dịch đề nghị một đích khác thay vì dừng ở dòng đỏ.
      _translationError = _samePairErrorText =
          '${source.flag} ${source.nativeName} đã là ngôn ngữ đích. '
              'Hãy chọn một ngôn ngữ khác.';
      notifyListeners();
      return;
    }

    final previousResult = _lastTranslationResult;
    final previousEngine = _currentEngine;
    final runId = ++_translationRunId;
    _startTranslation();
    await service.settingsReady;
    await service.refreshRoutingPolicy();
    if (runId != _translationRunId) return;
    final targetCode = target.translationCode;
    final pipelineTag = service.pipelineTag;
    final pipelineChanged =
        _appliedPipelineTag != null && _appliedPipelineTag != pipelineTag;
    final reselect = forceRetranslate || pipelineChanged;
    _lastRunSkippedCache = forceRetranslate;
    final toTranslate = <_PendingLine>[];
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      if (line.content.trim().isEmpty) continue;
      final existingTarget = line.translationLanguageCode == null
          ? 'VI'
          : AppLanguageCatalog.normalizeTranslationCode(
              line.translationLanguageCode,
            );
      final hasCurrentTranslation = line.translation != null &&
          line.translation!.trim().isNotEmpty &&
          existingTarget == targetCode;
      if (!reselect && hasCurrentTranslation) continue;
      if (sameAsTarget &&
          !_lineNeedsTranslation(
            line.content,
            lineSource: _lineSourceFor(line.content, source),
            target: target,
            documentSource: source,
          )) {
        // Dòng đã ở ngôn ngữ đích và không lẫn ngoại ngữ — bỏ qua thay vì
        // ghi bản dịch trùng nguyên văn.
        continue;
      }
      toTranslate.add((index: index, content: line.content, source: null));
    }

    if (toTranslate.isEmpty) {
      _appliedPipelineTag = pipelineTag;
      _isTranslating = false;
      _translationStatus = translatedLineCount > 0
          ? TranslationRunStatus.succeeded
          : TranslationRunStatus.idle;
      _translationProgress = 1;
      _successfulTranslations = translatedLineCount;
      if (previousResult?.isSuccess == true) {
        _lastTranslationResult = previousResult;
        _currentEngine = previousEngine;
      }
      notifyListeners();
      return;
    }

    final total = toTranslate.length;
    final misses = Queue<_PendingLine>();
    var scanned = 0;
    var consecutiveErrors = 0;
    var doneCount = 0;
    var targetChanged = false;
    if (forceRetranslate) {
      misses.addAll(toTranslate);
      scanned = total;
    }

    // Kiểm sau MỌI lần chờ: hủy, tài liệu mới, hay màn hình khác đổi đích.
    bool stopped() {
      if (!_isTranslating || runId != _translationRunId) return true;
      targetChanged = service.targetLang != targetCode;
      return targetChanged;
    }

    void markDone() {
      doneCount++;
      _translationProgress = doneCount / total;
    }

    // Tra tiếp bản đệm trong [budget] rồi dừng: nhận diện ngôn ngữ từng dòng
    // (chế độ AUTO) có thể tốn vài ms/dòng, tài liệu dài không được bắt câu
    // chưa có bản dịch chờ tra xong cả nghìn dòng.
    Future<void> paintCached(Duration budget) async {
      final clock = Stopwatch()..start();
      final pacer = _CachePaintPacer(notifyListeners);
      while (scanned < total && clock.elapsed < budget) {
        final item = toTranslate[scanned];
        final lineSource = translationSourceIsPinned
            ? source
            : await service.identifySourceLanguage(
                item.content,
                fallback: _lineSourceFor(item.content, source),
              );
        if (stopped()) return;
        final cached = await service.lookupCachedTranslation(
          item.content,
          sourceLang: lineSource.translationCode,
          targetLang: targetCode,
        );
        if (stopped()) return;
        scanned++;
        var painted = false;
        if (cached == null) {
          misses.add((
            index: item.index,
            content: item.content,
            source: lineSource,
          ));
        } else {
          painted = _applyTranslation(
            item.index,
            item.content,
            cached,
            source: lineSource,
            targetCode: targetCode,
          );
          if (painted) {
            _lastTranslationResult = cached;
            _currentEngine = cached.engineName;
            _successfulTranslations++;
          }
          markDone();
        }
        await pacer.checked(painted: painted);
        if (stopped()) return;
      }
      pacer.flush();
    }

    try {
      final clock = Stopwatch()..start();
      await paintCached(const Duration(seconds: 1));
      if (!stopped()) {
        // Số đo cho QA máy thật — chỉ đếm dòng, không in nội dung.
        debugPrint('[Translation] cache: $doneCount/$total lines after '
            '${clock.elapsedMilliseconds} ms, ${misses.length} need an engine');
      }

      var engineJustUsed = false;
      while (scanned < total || misses.isNotEmpty) {
        if (stopped()) break;
        if (scanned < total) {
          await paintCached(const Duration(milliseconds: 250));
          if (stopped()) break;
          if (misses.isEmpty) continue;
        }

        final item = misses.first;
        if (item.index >= lines.length ||
            lines[item.index].content != item.content) {
          misses.removeFirst();
          markDone();
          continue;
        }
        if (engineJustUsed) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          engineJustUsed = false;
          continue; // kiểm lại lượt và dòng sau khi chờ
        }
        misses.removeFirst();
        final lineSource =
            item.source ?? _lineSourceFor(item.content, source);
        final (result, appliedSource) = await _translateLineContent(
          service,
          content: item.content,
          documentSource: source,
          lineSource: lineSource,
          targetCode: targetCode,
          skipCache: forceRetranslate,
          identifiedSource: item.source,
        );
        if (stopped()) break;
        engineJustUsed = result.usedEngine;

        _lastTranslationResult = result;
        if (result.isSuccess && result.translatedText.trim().isNotEmpty) {
          consecutiveErrors = 0;
          if (_applyTranslation(
            item.index,
            item.content,
            result,
            source: appliedSource,
            targetCode: targetCode,
          )) {
            _currentEngine = result.engineName;
            _successfulTranslations++;
          }
        } else {
          _translationError = _translationErrorFor(
            result,
            lineSource: lineSource,
          );
          consecutiveErrors++;
          _failedTranslations++;
        }
        markDone();
        // Mỗi câu engine trả về được hiện ngay: engine chậm (offline) mà gom
        // 5 câu mới vẽ thì người đọc chờ cả phút trước một nhóm chữ.
        notifyListeners();
        // Keep the actual model/engine error, not an invented network
        // diagnosis. The failed attempt is already counted above.
        if (consecutiveErrors >= 5) break;
      }

      if (runId != _translationRunId) return;

      // Issue2: tự động lưu translations vào cache/cloud sau khi dịch xong
      try {
        // Gọi qua dynamic để tránh import cycle với TextProvider
        final self = this as dynamic;
        if (self.saveCurrentTranslationsToCloud != null) {
          await self.saveCurrentTranslationsToCloud();
        }
      } catch (e) {
        debugPrint('⚠️ auto-save translations error: $e');
      }
    } catch (error) {
      if (runId == _translationRunId) {
        _translationError = error.toString();
        _failedTranslations++;
      }
    } finally {
      if (runId == _translationRunId) {
        _isTranslating = false;
        if (targetChanged ||
            (_successfulTranslations == 0 && _failedTranslations == 0)) {
          // Đích đổi giữa chừng, hoặc mọi dòng đã bị thay ⇒ không có kết quả
          // nào của lượt này để báo «xong».
          _translationError = null;
          _translationStatus = TranslationRunStatus.cancelled;
        } else {
          _translationStatus = _failedTranslations == 0
              ? TranslationRunStatus.succeeded
              : _successfulTranslations > 0
                  ? TranslationRunStatus.partial
                  : TranslationRunStatus.failed;
        }
        _translationProgress = doneCount / total;
        _appliedPipelineTag = pipelineTag;
        notifyListeners();
      }
    }
  }

  void cancelTranslation() {
    _translationRunId++;
    _isTranslating = false;
    _translationStatus = TranslationRunStatus.cancelled;
    _translationError = null;
    notifyListeners();
  }

  void clearAllTranslations() {
    // PSRC-237: đang đổi vai ⇒ «bản dịch» cần xoá là bản dịch MÁY đang ở
    // `content`. Đổi lại trước, rồi mới xoá — văn bản gốc không bao giờ mất.
    if (_roleSwap != null) {
      _isTranslating = false;
      swapTextAndTranslationRoles();
    }
    _translationRunId++;
    _isTranslating = false;
    for (var index = 0; index < lines.length; index++) {
      lines[index] = lines[index].copyWith(clearTranslation: true);
    }
    _translationDisplayMode = TranslationDisplayMode.hidden;
    _translationProgress = 0;
    _translationError = null;
    _currentEngine = '';
    _resetTranslationOutcome();
    _appliedPipelineTag = null;
    notifyListeners();
  }

  /// Các dòng sắp bị thay mà KHÔNG qua [resetTranslationForNewDocument]
  /// (.lrc, .srt, kết quả STT, tách lại dòng, xoá văn bản): lượt dịch và lượt
  /// tô bản đệm đang chạy phải thôi, không để kết quả muộn ghi vào dòng mới.
  @protected
  void abandonTranslationRun() {
    _translationDocumentRevision++;
    _translationRunId++;
    _isTranslating = false;
    _translationProgress = 0;
    _translationError = null;
    _currentEngine = '';
    _resetTranslationOutcome();
    _appliedPipelineTag = null;
  }

  /// Handover fix cho issue 1 & 2: khi load tài liệu mới (AI -> Cloud) phải reset
  /// translation state để tránh black screen do runId cũ còn chạy, và để chuẩn bị
  /// lưu translations mới.
  void resetTranslationForNewDocument() {
    _translationDocumentRevision++;
    _translationRunId++;
    _isTranslating = false;
    _translationProgress = 0;
    _translationError = null;
    _currentEngine = '';
    _resetTranslationOutcome();
    _appliedPipelineTag = null;
    _translationDisplayMode = TranslationDisplayMode.hidden;
    // Nguồn explicit gắn cho tài liệu CŨ không kéo sang tài liệu mới.
    _pinnedTranslationSourceCode = null;
    // PSRC-237: đổi vai chỉ MƯỢN đích dịch cho một tài liệu ⇒ rời tài liệu
    // thì trả đích về như người dùng đã chọn. Dấu đã lưu được giữ nguyên để
    // lần mở lại tài liệu đó còn tự đổi vai.
    dropRoleSwapState();
    // Không notify ở đây — caller sẽ notify sau khi parse lines
  }

  /// Lưu translations hiện tại vào cache để issue 2 không phải dịch lại
  /// Trả về Map<lineIndex, translation>
  Map<int, String> exportCurrentTranslations() {
    final map = <int, String>{};
    for (var i = 0; i < lines.length; i++) {
      final t = lines[i].translation;
      if (t != null && t.trim().isNotEmpty) {
        map[i] = t;
      }
    }
    return map;
  }

  /// After reopen: paint saved translations onto lines (no network).
  ///
  /// Không gọi bộ nhận diện native ở đây (ADR-0074: chỉ khi người dùng bấm
  /// Dịch). Dòng nào được nhận diện khác lúc đó sẽ được tô khi bấm Dịch.
  Future<int> rehydrateTranslationsFromCache() async {
    if (lines.isEmpty) return 0;
    // PSRC-237: đang đổi vai ⇒ dòng thiếu «bản dịch» là dòng chưa từng dịch;
    // không tô gì lên đó.
    if (_roleSwap != null) return 0;
    final revision = _translationDocumentRevision;
    final runId = _translationRunId;
    final service = _translationService;
    final target = translationTargetLanguage.translationCode;
    final contents = [for (final line in lines) line.content];

    // Khoá bản đệm gồm engine/pipeline đã lưu. Tra trước khi nạp xong cấu
    // hình là tra bằng khoá mặc định ⇒ trượt hết ngay sau khi mở app.
    await service.settingsReady;
    await service.refreshRoutingPolicy();
    bool superseded() =>
        revision != _translationDocumentRevision ||
        runId != _translationRunId ||
        _roleSwap != null ||
        service.targetLang != target;
    if (superseded()) return 0;

    var hits = 0;
    final documentSource = translationSourceLanguage;
    final pacer = _CachePaintPacer(notifyListeners);
    for (var i = 0; i < contents.length && i < lines.length; i++) {
      final content = contents[i];
      final line = lines[i];
      if (content.trim().isEmpty || line.content != content) continue;
      if (line.translation != null && line.translation!.trim().isNotEmpty) {
        continue;
      }
      final source = _lineSourceFor(content, documentSource);
      final cached = await service.lookupCachedTranslation(
        content,
        sourceLang: source.translationCode,
        targetLang: target,
        recordActivity: false,
      );
      if (superseded()) return hits;
      final painted = cached != null &&
          _applyTranslation(
            i,
            content,
            cached,
            source: source,
            targetCode: target,
          );
      if (painted) {
        if (hits == 0) {
          _appliedPipelineTag = service.pipelineTag;
          _revealTranslationResult();
        }
        hits++;
      }
      await pacer.checked(painted: painted);
      if (superseded()) return hits;
    }
    pacer.flush();
    debugPrint(
        '[Translation] rehydrated $hits/${lines.length} lines from cache');
    // PSRC-237: tài liệu này lần trước đọc ở dạng đổi vai ⇒ đổi vai lại
    // (chỉ khi vẫn là tài liệu đó và bản dịch đã về đủ).
    if (hits > 0) restoreSavedRoleSwap();
    return hits;
  }

  @override
  void dispose() {
    // Pending engine work may outlive a Read provider. Invalidate its results
    // without clearing another screen's service-wide active-engine status.
    _translationRunId++;
    _isTranslating = false;
    super.dispose();
  }
}

/// Lưu dấu đổi vai vào hộp cài đặt Hive (qua `StorageService`). Chưa khởi
/// tạo storage (test, web sớm) ⇒ im lặng bỏ qua.
class _HiveRoleSwapMarkerStore implements RoleSwapMarkerStore {
  const _HiveRoleSwapMarkerStore();

  @override
  String? read(String documentKey) {
    final storage = StorageService();
    if (!storage.isInitialized) return null;
    final raw = storage.getSetting<dynamic>(roleSwapStorageKey(documentKey));
    return raw is String && raw.isNotEmpty ? raw : null;
  }

  @override
  void write(String documentKey, String value) {
    final storage = StorageService();
    if (!storage.isInitialized) return;
    unawaited(storage.saveSetting(roleSwapStorageKey(documentKey), value));
  }

  @override
  void remove(String documentKey) {
    final storage = StorageService();
    if (!storage.isInitialized) return;
    unawaited(storage.saveSetting(roleSwapStorageKey(documentKey), ''));
  }
}

/// PSRC-238: lưu ngôn ngữ nguồn người dùng đã chọn cho từng tài liệu vào hộp
/// cài đặt Hive. Chưa khởi tạo storage (test, web sớm) ⇒ im lặng bỏ qua.
class _HiveTranslationSourceStore implements RoleSwapMarkerStore {
  const _HiveTranslationSourceStore();

  @override
  String? read(String documentKey) {
    final storage = StorageService();
    if (!storage.isInitialized) return null;
    final raw =
        storage.getSetting<dynamic>(translationSourceStorageKey(documentKey));
    return raw is String && raw.isNotEmpty ? raw : null;
  }

  @override
  void write(String documentKey, String value) {
    final storage = StorageService();
    if (!storage.isInitialized) return;
    unawaited(
      storage.saveSetting(translationSourceStorageKey(documentKey), value),
    );
  }

  @override
  void remove(String documentKey) {
    final storage = StorageService();
    if (!storage.isInitialized) return;
    unawaited(
      storage.saveSetting(translationSourceStorageKey(documentKey), ''),
    );
  }
}
