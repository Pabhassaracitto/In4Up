import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
// lib/features/ocr/ocr_flow.dart
//
// Điều phối toàn bộ luồng OCR (ADR-0009 · KANBAN OCR-001 · PLAN-033):
//
//   chọn nguồn → lấy ảnh → ML Kit Text Recognition → preview/SỬA → nạp
//   vào TextProvider (TextSourceType.ocr, localPath = ẢNH GỐC)
//
// Nạp qua `TextProvider.loadFromString` để KẾ THỪA nguyên vẹn pipeline phân
// tích sẵn có (ngắt dòng, CEFR, SyntaxHighlighter, TextDocument) — không xây
// pipeline song song.
//
// ADR-0075: immutable study manifest preserves edited text and per-page sources.
// Legacy ocrImage refs remain readable; new refs use ocrDocument.
//
// Desktop/web: `OcrService.isAvailable == false` → [start] trả về false ngay;
// UI cũng ẩn nút nên bình thường không tới được đây.

import 'dart:typed_data' show Uint8List;

import 'package:flutter/foundation.dart' show debugPrint, ValueListenable;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/text_provider.dart';
import 'ocr_cancel_token.dart';
import 'ocr_native_bridge.dart';
import 'ocr_precheck.dart';
import 'ocr_result_dialog.dart';
import 'ocr_service.dart';
import 'ocr_source_sheet.dart';
import 'ocr_source_viewer.dart';
import 'ocr_scan_session.dart';
import 'ocr_script.dart';
import 'ocr_script_picker.dart';
import 'ocr_study_document.dart';
import 'ocr_study_store.dart';
import '../../screens/read_mode/models/recent_file.dart';
import '../../screens/read_mode/services/recent_files_service.dart';
import '../../core/theme/tab_palette.dart';

/// Seams for exercising the production camera flow without Android/Play services.
class OcrScanRuntime {
  OcrScanRuntime({
    required this.probe,
    required this.scan,
    required this.recognize,
  });

  final Future<OcrDeviceCapabilities> Function() probe;
  final Future<OcrScanOutcome> Function(int pageLimit) scan;
  final Future<OcrResult> Function(
    List<String> paths, {
    required OcrScript script,
    OcrCancelToken? cancelToken,
    void Function(int done, int total)? onProgress,
  })
  recognize;

  factory OcrScanRuntime.live() => OcrScanRuntime(
    probe: OcrService.instance.probeCapabilities,
    scan: (limit) => OcrService.instance.scanDocumentPages(pageLimit: limit),
    recognize: (paths, {required script, cancelToken, onProgress}) =>
        OcrService.instance.recognizeFiles(
          paths,
          script: script,
          cancelToken: cancelToken,
          onProgress: onProgress,
          continueOnPageError: true,
        ),
  );
}

class OcrFlow {
  OcrFlow._();

  static final _jobs = Expando<Object>('ocr-jobs');
  static bool _starting = false;

  /// A newer job invalidates older work even before either changes the reader.
  static bool Function() beginJob(TextProvider provider) {
    final identity = Object();
    final revision = provider.translationDocumentRevision;
    _jobs[provider] = identity;
    return () =>
        identical(_jobs[provider], identity) &&
        provider.translationDocumentRevision == revision;
  }

  /// Luồng đầy đủ từ đầu: hỏi nguồn → lấy ảnh → OCR → preview → nạp.
  ///
  /// Trả về true khi văn bản đã được nạp vào TextProvider.
  static Future<bool> start(BuildContext context) async {
    if (_starting || _scannerBusy) return false;
    _starting = true;
    try {
      final service = OcrService.instance;
      if (!service.isAvailable) {
        _snack(context, 'OCR chỉ chạy trên Android/iOS');
        return false;
      }

      final provider = context.read<TextProvider>();
      final current = beginJob(provider);
      final script = await OcrScriptPicker.show(context);
      if (script == null || !context.mounted || !current()) return false;
      final source = await OcrSourceSheet.show(context);
      if (source == null || !context.mounted || !current()) return false;
      if (source == OcrImageSource.documentScanner) {
        return startScanner(context, script: script, isCurrent: current);
      }

      final paths = await _acquireImages(context, source);
      if (paths.isEmpty || !context.mounted || !current()) return false;
      return runOnImages(context, paths, script: script);
    } finally {
      _starting = false;
    }
  }

  /// OCR một ảnh ĐÃ BIẾT đường dẫn — bỏ qua bước hỏi nguồn.
  ///
  /// PDF Reader dùng đường này khi trang không có text layer
  /// (`PdfReaderController.pageHasNoTextLayer`): render trang ra ảnh rồi đưa
  /// thẳng vào đây.
  static Future<bool> startWithImage(
    BuildContext context,
    String imagePath,
  ) async {
    if (!OcrService.instance.isAvailable) {
      _snack(context, 'OCR chỉ chạy trên Android/iOS');
      return false;
    }
    if (imagePath.trim().isEmpty) return false;

    final provider = context.read<TextProvider>();
    final current = beginJob(provider);
    final script = await OcrScriptPicker.show(context);
    if (script == null || !context.mounted || !current()) return false;
    return runOnImages(context, <String>[imagePath], script: script);
  }

  /// Phần dùng chung: OCR danh sách ảnh → preview/sửa → nạp.
  static Future<bool> runOnImages(
    BuildContext context,
    List<String> paths, {
    OcrScript script = OcrScript.latin,
  }) async {
    if (paths.isEmpty || !OcrService.instance.isAvailable) return false;
    if (paths.length > OcrStudyDocument.maxPages) {
      _snack(
        context,
        'Mỗi lượt chỉ lưu tối đa 1000 trang. Hãy chọn ít trang hơn.',
      );
      return false;
    }
    final tp = context.read<TextProvider>();
    final current = beginJob(tp);
    final messenger = ScaffoldMessenger.of(context);
    final token = OcrCancelToken();
    final counter = ValueNotifier<String>('0/${paths.length}');
    final progress = _OcrProgressHandle.show(context, token, counter: counter);
    late final OcrResult result;
    try {
      result = await OcrService.instance.recognizeFiles(
        paths,
        script: script,
        cancelToken: token,
        onProgress: (done, total) {
          if (context.mounted && current()) {
            counter.value = '$done/$total';
          } else {
            token.cancel();
          }
        },
      );
    } finally {
      progress.close();
      counter.dispose();
    }
    if (!context.mounted || !current()) return false;
    if (!result.hasPartialText &&
        _reportInterrupted(context, messenger, result))
      return false;
    final completed = result.pages.where((page) => page.isSuccess).toList();
    if (completed.isEmpty)
      return presentResult(
        context,
        result,
        suggestedTitle: suggestTitleFor(paths.first),
      );
    final document = OcrStudyDocument(
      title: suggestTitleFor(paths.first),
      pages: [
        for (final page in completed)
          OcrStudyPage(text: page.text, imagePath: page.sourceImagePath),
      ],
      script: script,
      partial: !result.isSuccess || completed.length < paths.length,
      plannedPages: paths.length,
    );
    // Partial output is explicitly labelled in preview; closing discards it.
    return presentResult(
      context,
      OcrResult(text: document.content),
      suggestedTitle: document.title,
      document: document,
      isCurrent: current,
    );
  }

  /// OCR từ pixels thô (BGRA8888) — PDF Reader dùng đường này khi trang không
  /// có text layer: `PdfPage.render()` của pdfrx trả về đúng BGRA8888 thô nên
  /// đưa thẳng vào `InputImage.fromBitmap` được, KHÔNG cần ghi file ảnh tạm
  /// (tránh phải encode PNG trong tiến trình Dart).
  ///
  /// [suggestedTitle] bắt buộc vì không có tên file để suy ra.
  static Future<bool> runOnBitmap(
    BuildContext context, {
    required Uint8List pixels,
    required int width,
    required int height,
    required String suggestedTitle,
    OcrScript script = OcrScript.latin,
  }) async {
    final provider = context.read<TextProvider>();
    final current = beginJob(provider);
    final messenger = ScaffoldMessenger.of(context);
    final token = OcrCancelToken();
    final progress = _OcrProgressHandle.show(context, token);

    final result = await OcrService.instance.recognizeBitmap(
      pixels: pixels,
      width: width,
      height: height,
      cancelToken: token,
      script: script,
    );
    progress.close();

    if (!context.mounted) return false;
    if (_reportInterrupted(context, messenger, result)) return false;
    if (!current() || !result.isSuccess || result.isEmpty) return false;
    Directory? staging;
    try {
      staging = await (await getTemporaryDirectory()).createTemp('ocr-bitmap-');
      final source = File('${staging.path}/page.png');
      final image = img.Image.fromBytes(
        width: width,
        height: height,
        bytes: pixels.buffer,
        bytesOffset: pixels.offsetInBytes,
        order: img.ChannelOrder.bgra,
        numChannels: 4,
      );
      await source.writeAsBytes(img.encodePng(image), flush: true);
      if (!context.mounted || !current()) return false;
      return await presentResult(
        context,
        OcrResult(text: result.text, sourceImagePath: source.path),
        suggestedTitle: suggestedTitle,
        document: OcrStudyDocument(
          title: suggestedTitle,
          pages: [OcrStudyPage(text: result.text, imagePath: source.path)],
          script: script,
        ),
        isCurrent: current,
      );
    } catch (_) {
      if (context.mounted)
        _snack(
          context,
          'Không lưu được bản quét. Kiểm tra dung lượng rồi thử lại.',
        );
      return false;
    } finally {
      if (staging != null && await staging.exists())
        await staging.delete(recursive: true);
    }
  }

  /// Hủy / hết giờ KHÔNG phải "lỗi OCR" — nói đúng chuyện rồi dừng, để
  /// `presentResult` chỉ còn lo hai ca thật (có chữ / không có chữ).
  ///
  /// Trả về true nếu đã xử lý xong (caller phải dừng lại).
  static bool _reportInterrupted(
    BuildContext context,
    ScaffoldMessengerState messenger,
    OcrResult result,
  ) {
    if (result.isCancelled) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(_tr(context, 'Đã hủy nhận dạng chữ')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return true;
    }
    if (result.isTimeout) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _tr(
              context,
              'Quá lâu không nhận dạng xong — thử ảnh nhỏ hơn hoặc rõ hơn',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return true;
    }
    return false;
  }

  /// Preview + cho user SỬA + nạp vào TextProvider. Tách riêng để cả đường
  /// ảnh-file và đường pixels-PDF dùng chung một hành vi (cùng một chỗ kiểm
  /// soát "không nạp thô").
  ///
  /// `result.sourceImagePath == null` (đường PDF bitmap) → `localPath` null →
  /// vocab lưu từ văn bản này KHÔNG có nút reopen. Đó là degradation trung
  /// thực: không trỏ ref vào một file không tồn tại để rồi bấm không ăn.
  static Future<bool> presentResult(
    BuildContext context,
    OcrResult result, {
    required String suggestedTitle,
    OcrStudyDocument? document,
    String? existingPath,
    int initialPage = 0,
    bool Function()? isCurrent,
    void Function(OcrStudyDocument)? onAccepted,
    OcrStudyStore? studyStore,
    bool allowEmpty = false,
    bool retryOnSaveFailure = false,
    bool Function()? canAddPages,
    Future<OcrStudyDocument?> Function(OcrStudyDocument)? addPages,
    Future<OcrStudyDocument?> Function(OcrStudyDocument, int)? retryPage,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final tp = context.read<TextProvider>();
    final guard = isCurrent ?? beginJob(tp);
    bool current() => context.mounted && guard();

    if (!result.isSuccess) {
      messenger.showSnackBar(
        SnackBar(
          // 'Lỗi: {value0}' đã có trong overrides → uiText dịch được template.
          content: Text(_tr(context, 'Lỗi: ${result.error}')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    if (result.isEmpty && !allowEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _tr(
              context,
              'Không tìm thấy chữ trong ảnh. Thử ảnh rõ hơn, đủ sáng.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    // Dịch nhãn TRƯỚC khi await: sau await không được đụng context nữa
    // (use_build_context_synchronously). messenger/tp đã capture ở đầu hàm.
    final loadedMessage = _tr(context, 'Đã nạp văn bản từ ảnh');

    // --- Preview + cho user sửa trước khi nạp (bắt buộc) ---
    final draft = await OcrResultDialog.show(
      context,
      text: result.text,
      suggestedTitle: suggestedTitle,
      imagePath: result.sourceImagePath,
      pages: document?.pages,
      initialPage: initialPage,
      partial: document?.isPartial ?? false,
      plannedPages: document?.plannedPages,
      allowEmpty: allowEmpty,
      canAddPages: addPages != null && (canAddPages?.call() ?? true),
      canRetryPage: retryPage != null,
    );
    if (draft == null || !current()) return false;
    final study = OcrStudyDocument(
      title: draft.title,
      pages: draft.pages,
      script: document?.script ?? OcrScript.latin,
      partial:
          document != null &&
          document.partial &&
          (document.plannedPages > draft.pages.length ||
              !document.pages.any((page) => page.recognitionFailed) ||
              draft.pages.any((page) => page.recognitionFailed)),
      plannedPages: document?.plannedPages,
    );
    if (draft.action == OcrDraftAction.addPages && addPages != null) {
      final updated = await addPages(study);
      if (!current() || updated == null) return false;
      return presentResult(
        context,
        OcrResult(text: updated.content),
        suggestedTitle: updated.title,
        document: updated,
        existingPath: existingPath,
        initialPage: updated.pages.length > study.pages.length
            ? study.pages.length
            : draft.pageIndex,
        isCurrent: guard,
        onAccepted: onAccepted,
        studyStore: studyStore,
        allowEmpty: allowEmpty,
        retryOnSaveFailure: retryOnSaveFailure,
        canAddPages: canAddPages,
        addPages: addPages,
        retryPage: retryPage,
      );
    }
    if (draft.action == OcrDraftAction.retryPage && retryPage != null) {
      final updated = await retryPage(study, draft.pageIndex);
      if (!current() || updated == null) return false;
      return presentResult(
        context,
        OcrResult(text: updated.content),
        suggestedTitle: updated.title,
        document: updated,
        existingPath: existingPath,
        initialPage: draft.pageIndex,
        isCurrent: guard,
        onAccepted: onAccepted,
        studyStore: studyStore,
        allowEmpty: allowEmpty,
        retryOnSaveFailure: retryOnSaveFailure,
        canAddPages: canAddPages,
        addPages: addPages,
        retryPage: retryPage,
      );
    }
    String manifest;
    try {
      final unchanged =
          existingPath != null &&
          document != null &&
          study.pages.length == document.pages.length &&
          List.generate(
            study.pages.length,
            (i) =>
                study.pages[i].text == document.pages[i].text &&
                study.pages[i].recognitionFailed ==
                    document.pages[i].recognitionFailed,
          ).every((same) => same);
      manifest = unchanged
          ? existingPath!
          : await (studyStore ?? OcrStudyStore.instance).save(
              study,
              isCurrent: current,
              allowEmpty: allowEmpty,
            );
    } on OcrStudySaveCancelled {
      return false;
    } catch (error) {
      if (!current()) return false;
      final missing =
          error is FileSystemException && error.osError?.errorCode == 2;
      _snack(
        context,
        missing
            ? context.uiText(
                'Ảnh nguồn đã mất. Hãy quét hoặc chọn lại ảnh; tài liệu cũ vẫn được giữ.',
              )
            : 'Không lưu được bản quét. Kiểm tra dung lượng rồi thử lại.',
      );
      if (retryOnSaveFailure) {
        return presentResult(
          context,
          OcrResult(text: study.content),
          suggestedTitle: study.title,
          document: study,
          existingPath: existingPath,
          initialPage: draft.pageIndex,
          isCurrent: guard,
          onAccepted: onAccepted,
          studyStore: studyStore,
          allowEmpty: allowEmpty,
          retryOnSaveFailure: true,
          canAddPages: canAddPages,
          addPages: addPages,
          retryPage: retryPage,
        );
      }
      return false;
    }
    if (!current()) return false;
    // Library entry before replacing the current reader. The immutable source
    // is already durable even if recording recent-file metadata fails.
    try {
      await RecentFilesService().addOrUpdate(
        RecentFile.fromLocalText(manifest).copyWith(title: study.title),
        requirePersistence: true,
      );
    } catch (_) {
      if (current())
        _snack(
          context,
          'Không lưu được bản quét. Kiểm tra dung lượng rồi thử lại.',
        );
      return false;
    }
    if (!current()) return false;
    onAccepted?.call(study);
    if (draft.content.isNotEmpty) {
      tp.loadFromString(
        draft.content,
        title: draft.title,
        sourceType: TextSourceType.ocr,
        // Ảnh gốc = evidence để reopen đúng nguồn (rule vàng #3). Null khi
        // nguồn là pixels PDF (không có file ảnh) — xem doc presentResult.
        localPath: manifest,
        ocrPages: study.pages.map((page) => page.text).toList(),
      );
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          draft.content.isNotEmpty
              ? loadedMessage
              : _tr(
                  context,
                  context.uiText('Đã lưu ảnh; chưa có chữ để nạp vào Đọc.'),
                ),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return true;
  }

  /// Opens the original of the current reader line without replacing its text.
  /// The manifest is local; page indexes remain stable even when OCR is blank.
  static Future<void> openCurrentPageSource(BuildContext context) async {
    final provider = context.read<TextProvider>();
    final path = provider.currentTextPath;
    if (provider.currentContextSourceRefType != 'ocrDocument' || path == null) {
      return;
    }
    final line = provider.currentLineIndex < 0 ? 0 : provider.currentLineIndex;
    final anchor = OcrStudyDocument.parseRef(
      provider.contextSourceRefForLine(line) ?? path,
    );
    try {
      final study = await OcrStudyStore.instance.load(anchor.path);
      if (!context.mounted || provider.currentTextPath != path) return;
      final page = anchor.page ?? 0;
      if (page < 0 || page >= study.pages.length) {
        _snack(context, 'Không tìm thấy bản quét đã lưu.');
        return;
      }
      await openOcrPageSource(context, study.pages[page]);
    } catch (_) {
      if (context.mounted && provider.currentTextPath == path) {
        _snack(context, 'Không tìm thấy bản quét đã lưu.');
      }
    }
  }

  static Future<bool> reopenDocument(BuildContext context, String ref) async {
    final tp = context.read<TextProvider>();
    final current = beginJob(tp);
    try {
      final anchor = OcrStudyDocument.parseRef(ref);
      final document = await OcrStudyStore.instance.load(anchor.path);
      if (!context.mounted || !current()) return false;
      return await presentResult(
        context,
        OcrResult(text: document.content),
        suggestedTitle: document.title,
        document: document,
        existingPath: anchor.path,
        initialPage: anchor.page ?? 0,
        isCurrent: current,
        allowEmpty: document.pages.any((page) => page.recognitionFailed),
      );
    } catch (_) {
      if (context.mounted) _snack(context, 'Không tìm thấy bản quét đã lưu.');
      return false;
    }
  }

  /// Lấy ảnh theo nguồn user chọn. Trả về rỗng nếu user hủy hoặc lỗi.
  static Future<List<String>> _acquireImages(
    BuildContext context,
    OcrImageSource source,
  ) async {
    if (source == OcrImageSource.documentScanner) return const <String>[];

    final messenger = ScaffoldMessenger.of(context);
    try {
      return await OcrService.instance.pickImagesFromDevice();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(_tr(context, 'Lỗi: $e')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return const <String>[];
    }
  }

  static bool _scannerBusy = false;

  /// Camera → owned batches → sequential OCR → editable preview → immutable
  /// study. The native page limit is bounded; continuation never reopens or
  /// replaces a previously saved document.
  static Future<bool> startScanner(
    BuildContext context, {
    required OcrScript script,
    OcrScanRuntime? runtime,
    OcrScanSession? session,
    OcrStudyStore? studyStore,
    bool Function()? isCurrent,
  }) async {
    if (_scannerBusy) return false;
    final capture = session ?? OcrScanSession();
    final driver = runtime ?? OcrScanRuntime.live();
    final provider = context.read<TextProvider>();
    final guard = isCurrent ?? beginJob(provider);
    bool current() => context.mounted && guard();
    _scannerBusy = true;

    try {
      if (!current()) return false;
      final first = await _scanNext(context, capture, driver, current);
      if (!current() || capture.paths.isEmpty) return false;
      if (first.full && capture.remaining > 0) {
        await _continueFullBatches(context, capture, driver, current, first);
      }
      if (!current() || capture.paths.isEmpty) return false;
      final result = await _recognizeCaptured(
        context,
        capture.paths,
        driver,
        script,
        current,
      );
      if (!current() || result == null) return false;
      final document = _cameraDocument(
        title: suggestTitleFor(capture.firstSource ?? capture.paths.first),
        script: script,
        paths: capture.paths,
        result: result,
      );
      return await presentResult(
        context,
        OcrResult(text: document.content),
        suggestedTitle: document.title,
        document: document,
        isCurrent: current,
        studyStore: studyStore,
        allowEmpty: true,
        retryOnSaveFailure: true,
        canAddPages: () => capture.remaining > 0,
        addPages: (study) =>
            _addCameraPages(context, capture, driver, script, current, study),
        retryPage: (study, index) =>
            _retryCameraPage(context, driver, script, current, study, index),
      );
    } finally {
      try {
        await capture.dispose();
      } catch (e) {
        debugPrint('⚠️ OCR scan cleanup: $e');
      } finally {
        _scannerBusy = false;
      }
    }
  }

  static Future<({bool captured, bool full})> _scanNext(
    BuildContext context,
    OcrScanSession session,
    OcrScanRuntime driver,
    bool Function() current,
  ) async {
    const empty = (captured: false, full: false);
    if (!current() || session.remaining <= 0) return empty;
    final messenger = ScaffoldMessenger.of(context);
    OcrNativeBridge.instance.attachCrashListener();
    OcrDeviceCapabilities capabilities;
    try {
      capabilities = await driver.probe();
    } catch (_) {
      if (current()) {
        _showScanProblem(
          context,
          messenger,
          context.uiText(
            'Không mở được máy quét tài liệu — hãy thử lại hoặc chọn ảnh có sẵn.',
          ),
        );
      }
      return empty;
    }
    if (!current()) return empty;
    final decision = OcrPrecheck.decide(capabilities);
    if (!decision.canOpenScanner) {
      debugPrint('🛑 OCR: không mở máy quét — ${decision.status}');
      _showScanProblem(
        context,
        messenger,
        decision.message,
        suggestPlayServices: decision.suggestPlayServices,
      );
      return empty;
    }
    final limit = OcrScanLimits.roundPages(
      capabilities.totalRamBytes,
      session.remaining,
    );
    OcrScanOutcome outcome;
    try {
      outcome = await driver.scan(limit);
    } catch (error) {
      if (!current()) return empty;
      _showScanProblem(
        context,
        messenger,
        context.uiText(
          'Không mở được máy quét tài liệu — hãy thử lại hoặc chọn ảnh có sẵn.',
        ),
      );
      debugPrint('⚠️ OCR scanner: $error');
      return empty;
    }
    if (!current()) return empty;
    if (outcome.status != OcrScanStatus.completed) {
      if (outcome.status != OcrScanStatus.cancelled) {
        final message = switch (outcome.message) {
          'Máy quét không phản hồi. Hãy thử lại hoặc chọn ảnh có sẵn.' =>
            context.uiText(
              'Máy quét không phản hồi. Hãy thử lại hoặc chọn ảnh có sẵn.',
            ),
          'Máy quét không trả ảnh. Hãy thử lại hoặc chọn ảnh có sẵn.' =>
            context.uiText(
              'Máy quét không trả ảnh. Hãy thử lại hoặc chọn ảnh có sẵn.',
            ),
          _ => outcome.message,
        };
        _showScanProblem(
          context,
          messenger,
          message,
          suggestPlayServices: outcome.suggestPlayServices,
        );
      }
      return empty;
    }
    if (outcome.pages.isEmpty) {
      _showScanProblem(
        context,
        messenger,
        context.uiText(
          'Máy quét không trả ảnh. Hãy thử lại hoặc chọn ảnh có sẵn.',
        ),
      );
      return empty;
    }
    try {
      await session.add(outcome.pages);
    } on OcrScanBatchException catch (error) {
      if (current())
        _showScanProblem(context, messenger, _batchMessage(context, error));
      return empty;
    } catch (error) {
      if (current()) {
        _showScanProblem(
          context,
          messenger,
          context.uiText(
            'Không lưu được ảnh quét. Kiểm tra dung lượng và quyền rồi thử lại.',
          ),
        );
      }
      debugPrint('⚠️ OCR scan copy: $error');
      return empty;
    }
    return (captured: true, full: outcome.pages.length >= limit);
  }

  static String _batchMessage(
    BuildContext context,
    OcrScanBatchException error,
  ) => switch (error.kind) {
    OcrScanBatchError.pageLimit => context.uiText(
      'Mỗi tài liệu quét tối đa 50 trang. Các trang đã giữ không bị xóa.',
    ),
    OcrScanBatchError.storageLimit => context.uiText(
      'Ảnh quét vượt giới hạn 256 MiB. Các trang đã giữ không bị xóa.',
    ),
    OcrScanBatchError.missingImage => context.uiText(
      'Ảnh quét tạm đã mất hoặc rỗng. Hãy quét lại lượt này.',
    ),
    OcrScanBatchError.duplicateImage => context.uiText(
      'Máy quét trả lại ảnh trùng. Hãy quét lại lượt này.',
    ),
  };

  static Future<void> _continueFullBatches(
    BuildContext context,
    OcrScanSession session,
    OcrScanRuntime driver,
    bool Function() current,
    ({bool captured, bool full}) last,
  ) async {
    while (current() && session.remaining > 0 && last.full) {
      final again = await _showScanContinuation(context, session.paths.length);
      if (again != true || !current()) return;
      last = await _scanNext(context, session, driver, current);
      if (!last.captured) return;
    }
  }

  static Future<bool?> _showScanContinuation(BuildContext context, int pages) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('ocr-scan-continuation'),
        backgroundColor: AppSurfaceTone.modal,
        title: Text(dialogContext.uiText('Tiếp tục quét tài liệu?')),
        content: Text(
          dialogContext.uiText(
            'Đã giữ $pages trang. Có thể thêm trang hoặc nhận dạng chữ ngay.',
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('ocr-scan-recognize'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Nhận dạng chữ')),
          ),
          FilledButton(
            key: const ValueKey('ocr-scan-continue'),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Tiếp tục quét')),
          ),
        ],
      ),
    );
  }

  static Future<OcrResult?> _recognizeCaptured(
    BuildContext context,
    List<String> paths,
    OcrScanRuntime driver,
    OcrScript script,
    bool Function() current, {
    int offset = 0,
    int overall = 0,
  }) async {
    if (paths.isEmpty || !current()) return null;
    final total = overall == 0 ? paths.length : overall;
    final token = OcrCancelToken();
    final counter = ValueNotifier<String>('$offset/$total');
    final progress = _OcrProgressHandle.show(context, token, counter: counter);
    try {
      final result = await driver.recognize(
        paths,
        script: script,
        cancelToken: token,
        onProgress: (done, _) {
          if (current()) {
            counter.value = '${offset + done}/$total';
          } else {
            token.cancel();
          }
        },
      );
      if (current() && (result.isCancelled || result.isTimeout)) {
        _reportInterrupted(context, ScaffoldMessenger.of(context), result);
      }
      return result;
    } catch (error) {
      debugPrint('⚠️ OCR camera recognition: $error');
      return OcrResult.failure(error: 'Lỗi nhận dạng chữ: $error');
    } finally {
      progress.close();
      counter.dispose();
    }
  }

  static OcrStudyDocument _cameraDocument({
    required String title,
    required OcrScript script,
    required List<String> paths,
    required OcrResult result,
    List<OcrStudyPage> previous = const [],
  }) {
    final pages = <OcrStudyPage>[...previous];
    for (var i = 0; i < paths.length; i++) {
      final page = i < result.pages.length ? result.pages[i] : null;
      final single =
          paths.length == 1 && result.pages.isEmpty && result.isSuccess;
      final text = page?.isSuccess == true
          ? page!.text
          : (single ? result.text : '');
      pages.add(
        OcrStudyPage(
          text: text,
          imagePath: paths[i],
          recognitionFailed: page == null
              ? !single || text.trim().isEmpty
              : !page.isSuccess || text.trim().isEmpty,
        ),
      );
    }
    return OcrStudyDocument(
      title: title,
      pages: pages,
      script: script,
      partial: pages.any((page) => page.recognitionFailed),
      plannedPages: pages.length,
    );
  }

  static Future<OcrStudyDocument?> _addCameraPages(
    BuildContext context,
    OcrScanSession session,
    OcrScanRuntime driver,
    OcrScript script,
    bool Function() current,
    OcrStudyDocument study,
  ) async {
    if (!current() || session.remaining <= 0) return study;
    final oldCount = session.paths.length;
    final next = await _scanNext(context, session, driver, current);
    if (!current()) return null;
    if (!next.captured) return study;
    if (next.full && session.remaining > 0) {
      await _continueFullBatches(context, session, driver, current, next);
    }
    if (!current()) return null;
    final paths = session.paths.skip(oldCount).toList();
    if (paths.isEmpty) return study;
    final result = await _recognizeCaptured(
      context,
      paths,
      driver,
      script,
      current,
      offset: oldCount,
      overall: session.paths.length,
    );
    if (!current() || result == null) return null;
    return _cameraDocument(
      title: study.title,
      script: script,
      paths: paths,
      result: result,
      previous: study.pages,
    );
  }

  static Future<OcrStudyDocument?> _retryCameraPage(
    BuildContext context,
    OcrScanRuntime driver,
    OcrScript script,
    bool Function() current,
    OcrStudyDocument study,
    int index,
  ) async {
    if (!current() || index < 0 || index >= study.pages.length) return study;
    final page = study.pages[index];
    // An explicit edit in the preview is user-confirmed; retry must not
    // silently replace it, even if tapped immediately after editing.
    if (page.imagePath == null ||
        (page.text.trim().isNotEmpty && !page.recognitionFailed))
      return study;
    final result = await _recognizeCaptured(
      context,
      [page.imagePath!],
      driver,
      script,
      current,
      offset: index,
      overall: study.pages.length,
    );
    if (!current() || result == null) return null;
    final single = result.pages.isNotEmpty ? result.pages.first : result;
    if (!single.isSuccess || single.text.trim().isEmpty) return study;
    final pages = List<OcrStudyPage>.of(study.pages);
    pages[index] = OcrStudyPage(
      text: single.text,
      imagePath: page.imagePath,
      pdfPath: page.pdfPath,
      pdfIdentity: page.pdfIdentity,
      pdfPageIndex: page.pdfPageIndex,
    );
    return OcrStudyDocument(
      title: study.title,
      pages: pages,
      script: script,
      partial:
          study.plannedPages > pages.length ||
          pages.any((item) => item.recognitionFailed),
      plannedPages: study.plannedPages,
    );
  }

  /// Thông báo "không quét được" + hành động sửa được nếu có.
  static void _showScanProblem(
    BuildContext context,
    ScaffoldMessengerState messenger,
    String message, {
    bool suggestPlayServices = false,
  }) {
    if (message.isEmpty) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(_tr(context, message)),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 8),
        action: suggestPlayServices
            ? SnackBarAction(
                label: _tr(context, 'Mở Google Play services'),
                onPressed: () => _openPlayServicesPage(),
              )
            : null,
      ),
    );
  }

  /// Mở trang Play Store của Google Play services — đường SỬA ĐƯỢC cho
  /// giả thuyết 1 (máy thiếu/cũ Play services thì Document Scanner không có
  /// model để chạy). Ưu tiên app Play Store, fallback sang web.
  static Future<void> _openPlayServicesPage() async {
    const packageId = 'com.google.android.gms';
    try {
      final opened = await launchUrl(
        Uri.parse('market://details?id=$packageId'),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (e) {
      debugPrint('⚠️ OCR: không mở được Play Store ($e)');
    }
    try {
      await launchUrl(
        Uri.parse('https://play.google.com/store/apps/details?id=$packageId'),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('⚠️ OCR: không mở được link Play Store ($e)');
    }
  }

  /// Tiêu đề đề xuất = tên file ảnh bỏ extension.
  ///
  /// Cố ý KHÔNG dùng chuỗi hard-code ('Ảnh mới'…): tên file là nội dung máy,
  /// không phải chrome UI → không cần dịch, và tránh thêm literal phải phân
  /// loại cho generator rule #5.
  static String suggestTitleFor(String imagePath) {
    final name = imagePath.split('/').last.split('\\').last;
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final trimmed = base.trim();
    if (trimmed.isEmpty) return name;
    return trimmed.length > 48
        ? '${trimmed.substring(0, 48).trim()}...'
        : trimmed;
  }

  static void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_tr(context, message)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Dịch qua shim. Tách ra để dùng lại sau các `await` (context có thể
  /// đã unmount — khi đó trả nguyên chuỗi nguồn, không throw).
  static String _tr(BuildContext context, String source) {
    if (!context.mounted) return source;
    return context.uiText(source);
  }
}

/// Điều khiển dialog tiến trình: MỘT chỗ mở, MỘT chỗ đóng.
///
/// Trước đây flow gọi thẳng `navigator.pop()` sau khi OCR xong. Nếu dialog đã
/// biến mất vì lý do khác (route bị pop, màn hình đóng) thì lệnh pop đó ăn vào
/// MÀN HÌNH PHÍA DƯỚI — người dùng bị đá khỏi PDF Reader. Handle này nhớ route
/// mình đã đẩy và chỉ gỡ đúng route đó, đúng một lần.
class _OcrProgressHandle {
  _OcrProgressHandle._(this._navigator, this._route);

  final NavigatorState _navigator;
  final DialogRoute<void> _route;
  bool _closed = false;

  static _OcrProgressHandle show(
    BuildContext context,
    OcrCancelToken token, {
    ValueListenable<String>? counter,
  }) {
    final navigator = Navigator.of(context, rootNavigator: true);
    // Giữ theme/locale của cây đang mở (showDialog làm đúng việc này bằng
    // InheritedTheme.capture; ta tự đẩy route nên phải tự capture).
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      themes: themes,
      builder: (_) => _OcrProgress(onCancel: token.cancel, counter: counter),
    );
    navigator.push(route).whenComplete(token.cancel);
    return _OcrProgressHandle._(navigator, route);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    if (_route.isActive) {
      _navigator.removeRoute(_route);
    }
  }
}

/// Overlay trạng thái đang nhận dạng — chặn tương tác để user không bấm lần 2,
/// NHƯNG luôn có đường thoát: nút Hủy (F2 — không spinner vô hạn).
class _OcrProgress extends StatefulWidget {
  const _OcrProgress({required this.onCancel, this.counter});

  final ValueListenable<String>? counter;

  final VoidCallback onCancel;

  @override
  State<_OcrProgress> createState() => _OcrProgressState();
}

class _OcrProgressState extends State<_OcrProgress> {
  bool _cancelling = false;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Nút Back của Android không được pop dialog này: chỉ `close()` của
      // handle mới gỡ route, nếu không trạng thái UI và route lệch nhau.
      canPop: false,
      child: Dialog(
        backgroundColor: AppSurfaceTone.modal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    TabPalette.read.color,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _cancelling ? 'Đang hủy...' : 'Đang nhận dạng chữ...',
                style: TextStyle(color: Colors.grey[300], fontSize: 13),
              ),
              if (widget.counter != null)
                ValueListenableBuilder<String>(
                  valueListenable: widget.counter!,
                  builder: (context, value, _) => Text(value),
                ),
              const SizedBox(height: 10),
              TextButton(
                key: const ValueKey('ocr-progress-cancel'),
                onPressed: _cancelling
                    ? null
                    : () {
                        setState(() => _cancelling = true);
                        widget.onCancel();
                      },
                child: Text(
                  'Hủy',
                  style: const TextStyle(
                    color: Color(0xFF90A4AE),
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
