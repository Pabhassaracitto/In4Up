// lib/features/ocr/ocr_service.dart
//
// ML Kit Text Recognition v2 (OCR) — ảnh → văn bản, on-device, offline.
// ADR-0009 · KANBAN OCR-001 · PLAN-033.
//
// Luật phiên (bắt buộc — cùng bộ quy tắc với mlkit_engine.dart):
// - KHÔNG tải model lúc bootstrap / main() / ensureModel. OCR model ship kèm
//   bundled SDKs (Android/iOS) nên KHÔNG có bước "Tải về"
//   nào để gọi — khác Translation (phải download model theo cặp ngôn ngữ).
// - Desktop (Windows/Linux) + web: isAvailable() == false → UI ẨN nút OCR.
//   Import file này không crash: plugin chỉ là MethodChannel wrapper.
// - Document Scanner: CHỈ Android (Google Beta, phát qua Play services).
//   Không cần quyền camera — scanner dùng camera của Play services.
//   iOS: chọn ảnh có sẵn qua file_picker, KHÔNG có scanner.
// - OCR là best-effort: kết quả LUÔN đi qua màn preview + ô sửa được
//   (ocr_screen.dart) trước khi nạp vào TextProvider — không nạp thô.
//
// Scripts: Latin mặc định; Chinese/Devanagari chọn theo request (ADR-0075). Tiếng Việt có dấu và
// Pāḷi Roman đều thuộc Latin script → nhận dạng được. ML Kit KHÔNG coi
// Pāḷi là một ngôn ngữ, và các script chinese/devanagiri/japanese/korean
// Chinese/Devanagari models are bundled explicitly; see ADR-0075.
//
// API package `google_mlkit_text_recognition` (0.16.x — pin vì 0.17.x đòi
// Dart SDK ^3.12, CI là Flutter 3.44.1 / Dart 3.11.5; API 0.16 == 0.17,
// đã đối chiếu source flutter-ml/google_ml_kit_flutter):
//   TextRecognizer(script: TextRecognitionScript.latin).processImage(image)
//     → RecognizedText { text, blocks }
//   InputImage.fromFilePath(path)   (re-export từ google_mlkit_commons)
// `google_mlkit_document_scanner` (0.5.x — 0.6.x đòi Dart ^3.12):
//   DocumentScanner(options: DocumentScannerOptions(...)).scanDocument()
//     → DocumentScanningResult { images: List<String>, pdf }

import 'dart:io' show File, Platform;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/foundation.dart'
    show debugPrint, kIsWeb, visibleForTesting;
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ocr_script.dart';
import 'ocr_block.dart';
import 'ocr_cancel_token.dart';
import 'ocr_image_picker.dart';
import 'ocr_native_bridge.dart';
import 'ocr_precheck.dart';
import 'ocr_scan_guard.dart';
import 'ocr_scan_session.dart';

export 'ocr_block.dart' show OcrBlock, OcrBlockRect;

/// Kết quả một lần nhận dạng chữ từ ảnh.
///
/// [text] là văn bản ĐÃ dọn nhẹ (xuống dòng chuẩn hoá, dòng thừa gộp lại)
/// nhưng VẪN phải cho user xem/sửa trước khi nạp — OCR không đảm bảo đúng
/// chính tả với phông lạ, ảnh mờ, trang nghiêng.
class OcrResult {
  /// Văn bản nhận dạng được (rỗng nếu ảnh không có chữ).
  final String text;

  /// Đường dẫn ảnh NGUỒN đã quét — dùng làm evidence (`localPath`) để giữ
  /// khả năng "mở lại đúng nguồn" (rule vàng #3, AGENTS.md).
  final String? sourceImagePath;

  /// Thời gian nhận dạng (đo để log / hiển thị khi cần chẩn đoán).
  final Duration elapsed;

  /// Thông báo lỗi (tiếng Việt = chuỗi nguồn, UI dịch qua shim/ARB).
  /// null nghĩa là thành công.
  final String? error;

  /// Vì sao thất bại — UI cần phân biệt để nói đúng chuyện
  /// (I4U18-PDF-OCR-TTS-001 F2: "OCR có timeout/cancel token/error state rõ").
  final OcrFailureKind failureKind;

  final List<OcrResult> pages;
  final int plannedPages;
  bool get hasPartialText =>
      pages.any((page) => page.isSuccess && page.text.trim().isNotEmpty);

  const OcrResult({
    required this.text,
    this.sourceImagePath,
    this.elapsed = Duration.zero,
    this.error,
    this.failureKind = OcrFailureKind.none,
    this.pages = const [],
    this.plannedPages = 1,
  });

  bool get isSuccess => error == null;

  /// True khi chạy xong nhưng ảnh không có chữ nào.
  bool get isEmpty => isSuccess && text.trim().isEmpty;

  /// Người dùng bấm hủy — KHÔNG phải lỗi, UI không được báo đỏ.
  bool get isCancelled => failureKind == OcrFailureKind.cancelled;

  /// Hết giờ chờ native — UI gợi ý ảnh nhỏ/rõ hơn thay vì đổ lỗi chung chung.
  bool get isTimeout => failureKind == OcrFailureKind.timeout;

  factory OcrResult.failure({
    String? sourceImagePath,
    required String error,
    OcrFailureKind kind = OcrFailureKind.error,
  }) {
    return OcrResult(
      text: '',
      sourceImagePath: sourceImagePath,
      error: error,
      failureKind: kind,
    );
  }

  factory OcrResult.cancelled({String? sourceImagePath}) => OcrResult.failure(
    sourceImagePath: sourceImagePath,
    error: 'OCR cancelled by user',
    kind: OcrFailureKind.cancelled,
  );

  factory OcrResult.timedOut({String? sourceImagePath}) => OcrResult.failure(
    sourceImagePath: sourceImagePath,
    error: 'OCR timed out',
    kind: OcrFailureKind.timeout,
  );
}

/// Phân loại thất bại của một lần OCR.
enum OcrFailureKind {
  /// Thành công (không có lỗi).
  none,

  /// Lỗi thật: file hỏng, native ném exception, nền tảng không hỗ trợ…
  error,

  /// Người dùng bấm hủy giữa chừng.
  cancelled,

  /// Hết hạn chờ (xem [kOcrDefaultTimeout]).
  timeout,
}

/// Kết quả OCR CÓ KHUNG BAO — dùng cho lane dịch màn hình (XLAT-SCR-002).
///
/// Tách khỏi [OcrResult] (chỉ có chuỗi phẳng) để KHÔNG đổi hợp đồng cũ mà
/// PDF Reader đang phụ thuộc.
class OcrBlocksResult {
  /// Các khối chữ đã sắp theo thứ tự đọc (rỗng khi lỗi hoặc ảnh không chữ).
  final List<OcrBlock> blocks;

  /// Thời gian nhận dạng.
  final Duration elapsed;

  /// Thông báo lỗi (null = thành công).
  final String? error;

  /// Vì sao thất bại — cùng bộ phân loại với [OcrResult].
  final OcrFailureKind failureKind;

  const OcrBlocksResult({
    this.blocks = const <OcrBlock>[],
    this.elapsed = Duration.zero,
    this.error,
    this.failureKind = OcrFailureKind.none,
  });

  bool get isSuccess => error == null;
  bool get isEmpty => isSuccess && blocks.isEmpty;
  bool get isCancelled => failureKind == OcrFailureKind.cancelled;
  bool get isTimeout => failureKind == OcrFailureKind.timeout;

  factory OcrBlocksResult.failure({
    required String error,
    OcrFailureKind kind = OcrFailureKind.error,
  }) {
    return OcrBlocksResult(error: error, failureKind: kind);
  }

  factory OcrBlocksResult.cancelled() => OcrBlocksResult.failure(
    error: 'OCR cancelled by user',
    kind: OcrFailureKind.cancelled,
  );

  factory OcrBlocksResult.timedOut() => OcrBlocksResult.failure(
    error: 'OCR timed out',
    kind: OcrFailureKind.timeout,
  );
}

/// Nguồn ảnh mà user chọn để OCR.
enum OcrImageSource {
  /// Document Scanner (CHỈ Android): camera + tự dò mép + crop + lọc ảnh.
  documentScanner,

  /// Chọn ảnh đã có trong máy / thư viện ảnh (mọi nền tảng được hỗ trợ).
  gallery,
}

/// Kết cục của một phiên máy quét tài liệu (OCR-SCAN-CRASH-001).
///
/// Trước đây hàm trả `List<String>?` (null = huỷ) rồi để mọi lỗi khác rơi vào
/// snackbar "Lỗi: …" — không phân biệt được "người dùng bấm Back" với "Play
/// services không mở nổi máy quét" và "phiên bị hệ thống cắt ngang". Ba chuyện
/// đó cần ba câu khác nhau, nên kết cục được mô hình hoá rõ.
enum OcrScanStatus {
  /// Quét xong, có ảnh trang.
  completed,

  /// Người dùng bấm huỷ / Back trong máy quét — KHÔNG phải lỗi.
  cancelled,

  /// Activity bị hệ thống huỷ giữa lúc máy quét mở (giả thuyết 2).
  interrupted,

  /// Bắt được vết crash native ở lane quét (giả thuyết 1/3) — app vẫn sống.
  nativeCrash,

  /// Lỗi khác (plugin chết, Play services thiếu, cấu hình sai…).
  failed,
}

/// Kết cục phiên quét + câu giải thích (chuỗi NGUỒN tiếng Việt đã đăng ký
/// catalog; UI dịch qua `uiText`/ARB).
class OcrScanOutcome {
  final OcrScanStatus status;

  /// Ảnh các trang đã quét (rỗng khi không `completed`).
  final List<String> pages;

  /// Câu giải thích cho người dùng (rỗng khi `completed`/`cancelled`).
  final String message;

  /// Có nên mời người dùng mở Google Play services (hành động sửa được).
  final bool suggestPlayServices;

  /// Vết crash native (chỉ có khi `nativeCrash`) — để ghi chẩn đoán.
  final String? crashTrace;

  const OcrScanOutcome._(
    this.status,
    this.pages,
    this.message, {
    this.suggestPlayServices = false,
    this.crashTrace,
  });

  const OcrScanOutcome.completed(List<String> pages)
    : this._(OcrScanStatus.completed, pages, '');

  const OcrScanOutcome.cancelled()
    : this._(OcrScanStatus.cancelled, const <String>[], '');

  const OcrScanOutcome.interrupted()
    : this._(
        OcrScanStatus.interrupted,
        const <String>[],
        'Phiên quét bị hệ thống cắt ngang (máy thiếu bộ nhớ?) — hãy thử lại hoặc chọn ảnh có sẵn.',
      );

  const OcrScanOutcome.nativeCrash({String? trace})
    : this._(
        OcrScanStatus.nativeCrash,
        const <String>[],
        'Máy quét tài liệu bị dừng đột ngột — app đã giữ an toàn và ghi lại vết lỗi để chẩn đoán. Hãy thử lại hoặc chọn ảnh có sẵn.',
        crashTrace: trace,
      );

  const OcrScanOutcome.failed({
    required String message,
    bool suggestPlayServices = false,
  }) : this._(
         OcrScanStatus.failed,
         const <String>[],
         message,
         suggestPlayServices: suggestPlayServices,
       );

  bool get isSuccess => status == OcrScanStatus.completed;

  @override
  String toString() => 'OcrScanOutcome($status, pages: ${pages.length})';
}

/// OCR on-device bằng ML Kit Text Recognition v2 (script Latin).
///
/// Singleton không trạng thái: mỗi lần gọi tạo `TextRecognizer` riêng rồi
/// `close()` ngay trong `finally` — không giữ instance native sống lâu
/// (tránh rò rỉ tài nguyên ML Kit, cùng bài học với STT native).
class OcrService {
  OcrService._() : _supportedOverride = null;

  @visibleForTesting
  OcrService.forTest({bool supported = true}) : _supportedOverride = supported;
  final bool? _supportedOverride;

  static final OcrService instance = OcrService._();

  /// ML Kit chỉ tồn tại trên Android/iOS. Web + Windows/Linux/macOS → false.
  static bool get platformSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Document Scanner là tính năng Beta CHỈ có trên Android.
  static bool get documentScannerSupported => !kIsWeb && Platform.isAndroid;

  /// UI dùng để quyết định có hiện nút OCR hay không.
  ///
  /// Đồng bộ (không async) để build widget không phải chờ — platform check
  /// là hằng số theo nền tảng.
  bool get isAvailable => _supportedOverride ?? platformSupported;

  /// Nguồn ảnh khả dụng trên nền tảng hiện tại (để dựng sheet chọn nguồn).
  List<OcrImageSource> get availableSources => <OcrImageSource>[
    if (documentScannerSupported) OcrImageSource.documentScanner,
    OcrImageSource.gallery,
  ];

  /// Nhận dạng chữ từ một file ảnh đã có trên máy.
  ///
  /// Trả về [OcrResult] — KHÔNG throw: mọi lỗi (file không tồn tại, native
  /// fail, platform không hỗ trợ) đều thành `OcrResult.failure` có thông báo
  /// rõ ràng để UI hiện cho user, không im lặng và không crash.
  Future<OcrResult> recognizeFile(
    String imagePath, {
    Duration timeout = kOcrDefaultTimeout,
    OcrCancelToken? cancelToken,
    OcrScript script = OcrScript.latin,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      return OcrResult.cancelled(sourceImagePath: imagePath);
    }
    if (!isAvailable) {
      return OcrResult.failure(
        sourceImagePath: imagePath,
        error: 'OCR chỉ chạy trên Android/iOS',
      );
    }
    if (imagePath.trim().isEmpty) {
      return OcrResult.failure(error: 'Không có ảnh để nhận dạng');
    }

    final file = File(imagePath);
    if (!file.existsSync()) {
      return OcrResult.failure(
        sourceImagePath: imagePath,
        error: 'Không tìm thấy ảnh: $imagePath',
      );
    }

    final stopwatch = Stopwatch()..start();
    try {
      final input = InputImage.fromFilePath(imagePath);
      // Chạy đua với timeout + cancel: native không có đường hủy, nhưng ta
      // ngừng CHỜ nó (F2 — không để spinner quay vô hạn).
      final run = await recognizeInput(
        input,
        script: script,
        timeout: timeout,
        cancelToken: cancelToken,
      );
      stopwatch.stop();
      if (run.isCancelled)
        return OcrResult.cancelled(sourceImagePath: imagePath);
      if (run.isTimedOut) {
        debugPrint(
          '⌛ OCR recognizeFile quá hạn ${timeout.inSeconds}s: $imagePath',
        );
        return OcrResult.timedOut(sourceImagePath: imagePath);
      }
      final recognized = run.value!;
      final cleaned = _extractCleanTextFromRecognized(recognized);
      debugPrint(
        '✅ OCR: ${cleaned.length} ký tự / '
        '${recognized.blocks.length} block trong ${stopwatch.elapsedMilliseconds}ms',
      );
      return OcrResult(
        text: cleaned,
        sourceImagePath: imagePath,
        elapsed: stopwatch.elapsed,
      );
    } catch (e) {
      stopwatch.stop();
      debugPrint('❌ OCR recognizeFile: $e');
      return OcrResult.failure(
        sourceImagePath: imagePath,
        error: 'Lỗi nhận dạng chữ: $e',
      );
    }
  }

  /// Nhận dạng chữ từ nhiều ảnh (Document Scanner trả về nhiều trang).
  ///
  /// Các trang ghép bằng một dòng trống — giữ cấu trúc trang để pipeline
  /// ngắt dòng của TextProvider xử lý tự nhiên. Camera có thể tiếp tục sau lỗi
  /// từng trang; hủy/timeout vẫn dừng để không giữ native inference chạy hàng
  /// loạt. Các trang chưa xử lý được đánh dấu ở tầng camera, không bị bỏ thầm.
  Future<OcrResult> recognizeFiles(
    List<String> imagePaths, {
    Duration timeout = kOcrDefaultTimeout,
    OcrCancelToken? cancelToken,
    OcrScript script = OcrScript.latin,
    void Function(int done, int total)? onProgress,
    bool continueOnPageError = false,
  }) async {
    if (imagePaths.isEmpty) {
      return OcrResult.failure(error: 'Không có ảnh để nhận dạng');
    }
    final stopwatch = Stopwatch()..start();
    final results = <OcrResult>[];
    for (final path in imagePaths) {
      final result = await recognizeFile(
        path,
        timeout: timeout,
        cancelToken: cancelToken,
        script: script,
      );
      results.add(result);
      onProgress?.call(results.length, imagePaths.length);
      if (result.isCancelled || result.isTimeout) break;
      if (!result.isSuccess && !continueOnPageError) break;
    }
    OcrResult? failure;
    for (final result in results) {
      if (!result.isSuccess) {
        failure ??= result;
        // Cancellation/timeout is the reason processing stopped, even if an
        // earlier page failed independently. Keep all prior page results.
        if (result.isCancelled || result.isTimeout) {
          failure = result;
          break;
        }
      }
    }
    return OcrResult(
      text: normalizeOcrText(
        results
            .where((page) => page.isSuccess)
            .map((page) => page.text)
            .join('\n\n'),
      ),
      sourceImagePath: imagePaths.first,
      elapsed: stopwatch.elapsed,
      pages: List.unmodifiable(results),
      plannedPages: imagePaths.length,
      error: failure?.error,
      failureKind: failure?.failureKind ?? OcrFailureKind.none,
    );
  }

  /// Nhận dạng chữ từ pixels thô BGRA8888 — không cần file ảnh.
  ///
  /// PDF Reader dùng đường này: `PdfPage.render()` của pdfrx trả về
  /// `PdfImage.pixels` = BGRA8888 thô (xem ghi chú đầu
  /// `services/pdf_snapshot_burn.dart`), và `InputImage.fromBitmap` khai đúng
  /// `InputImageFormat.bgra8888` → khớp nhau, không phải encode PNG.
  ///
  /// Native cả Android lẫn iOS đều xử lý type `bitmap` (đã đối chiếu
  /// `MLKVisionImage+FlutterPlugin.m` phía iOS). iOS đọc pixels theo RGBA nên
  /// kênh đỏ/lam bị hoán vị — VÔ HẠI cho OCR vì chữ là đen-trên-trắng.
  ///
  /// `sourceImagePath` = null: không có file ảnh nào tồn tại, nên không có
  /// evidence để reopen (caller phải nói rõ điều này cho user).
  Future<OcrResult> recognizeBitmap({
    required Uint8List pixels,
    required int width,
    required int height,
    Duration timeout = kOcrDefaultTimeout,
    OcrCancelToken? cancelToken,
    OcrScript script = OcrScript.latin,
  }) async {
    if (cancelToken?.isCancelled ?? false) return OcrResult.cancelled();
    if (!isAvailable) {
      return OcrResult.failure(error: 'OCR chỉ chạy trên Android/iOS');
    }
    if (width <= 0 || height <= 0) {
      return OcrResult.failure(error: 'Kích thước ảnh không hợp lệ');
    }
    if (pixels.length != width * height * 4) {
      // Sai độ dài = caller đưa nhầm stride/format. Báo rõ thay vì để native
      // đọc tràn bộ nhớ.
      return OcrResult.failure(
        error:
            'Dữ liệu ảnh ${pixels.length} byte không khớp ${width}x$height BGRA',
      );
    }
    if (isVisuallyBlankBgraBitmap(
      pixels: pixels,
      width: width,
      height: height,
    )) {
      return const OcrResult(text: '', elapsed: Duration.zero);
    }

    final stopwatch = Stopwatch()..start();
    try {
      final input = InputImage.fromBitmap(
        bitmap: pixels,
        width: width,
        height: height,
      );
      final run = await recognizeInput(
        input,
        script: script,
        timeout: timeout,
        cancelToken: cancelToken,
      );
      stopwatch.stop();
      if (run.isCancelled) return OcrResult.cancelled();
      if (run.isTimedOut) {
        debugPrint('⌛ OCR recognizeBitmap quá hạn ${timeout.inSeconds}s');
        return OcrResult.timedOut();
      }
      final recognized = run.value!;
      final cleaned = _extractCleanTextFromRecognized(
        recognized,
        bgraPixels: pixels,
        imageWidth: width,
        imageHeight: height,
      );
      debugPrint(
        '✅ OCR bitmap ${width}x$height: ${cleaned.length} ký tự trong '
        '${stopwatch.elapsedMilliseconds}ms',
      );
      return OcrResult(text: cleaned, elapsed: stopwatch.elapsed);
    } catch (e) {
      stopwatch.stop();
      debugPrint('❌ OCR recognizeBitmap: $e');
      return OcrResult.failure(error: 'Lỗi nhận dạng chữ: $e');
    }
  }

  /// Như [recognizeBitmap] nhưng trả thêm KHUNG BAO từng khối chữ.
  ///
  /// XLAT-SCR-002: lane "dịch màn hình toàn hệ thống" cần bbox để vẽ bản dịch
  /// đè đúng vị trí. KHÔNG đổi [recognizeBitmap] (PDF Reader đang dùng, chỉ
  /// cần chuỗi phẳng) — thêm hàm mới bên cạnh, cùng guard/timeout/cancel.
  ///
  /// Toạ độ trả về là PIXEL của ảnh đưa vào (y-down). Việc quy đổi sang dp
  /// của overlay là của `screen_translate_geometry.dart`, không phải ở đây.
  Future<OcrBlocksResult> recognizeBitmapBlocks({
    required Uint8List pixels,
    required int width,
    required int height,
    Duration timeout = kOcrDefaultTimeout,
    OcrCancelToken? cancelToken,
    OcrScript script = OcrScript.latin,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      return OcrBlocksResult.cancelled();
    }
    if (!isAvailable) {
      return OcrBlocksResult.failure(error: 'OCR chỉ chạy trên Android/iOS');
    }
    if (width <= 0 || height <= 0) {
      return OcrBlocksResult.failure(error: 'Kích thước ảnh không hợp lệ');
    }
    if (pixels.length != width * height * 4) {
      return OcrBlocksResult.failure(
        error:
            'Dữ liệu ảnh ${pixels.length} byte không khớp ${width}x$height BGRA',
      );
    }
    if (isVisuallyBlankBgraBitmap(
      pixels: pixels,
      width: width,
      height: height,
    )) {
      return const OcrBlocksResult(
        blocks: <OcrBlock>[],
        elapsed: Duration.zero,
      );
    }

    final stopwatch = Stopwatch()..start();
    try {
      final input = InputImage.fromBitmap(
        bitmap: pixels,
        width: width,
        height: height,
      );
      final run = await recognizeInput(
        input,
        script: script,
        timeout: timeout,
        cancelToken: cancelToken,
      );
      stopwatch.stop();
      if (run.isCancelled) return OcrBlocksResult.cancelled();
      if (run.isTimedOut) {
        debugPrint('⌛ OCR recognizeBitmapBlocks quá hạn ${timeout.inSeconds}s');
        return OcrBlocksResult.timedOut();
      }
      final recognized = run.value!;
      final blocks = <OcrBlock>[];
      for (final block in recognized.blocks) {
        final box = block.boundingBox;
        final made = makeOcrBlock(
          text: block.text,
          left: box.left.round(),
          top: box.top.round(),
          right: box.right.round(),
          bottom: box.bottom.round(),
          imageWidth: width,
          imageHeight: height,
          bgraPixels: pixels,
        );
        if (made != null) blocks.add(made);
      }
      debugPrint(
        '✅ OCR blocks ${width}x$height: ${blocks.length} khối trong '
        '${stopwatch.elapsedMilliseconds}ms',
      );
      return OcrBlocksResult(
        blocks: sortOcrBlocksForReading(blocks),
        elapsed: stopwatch.elapsed,
      );
    } catch (e) {
      stopwatch.stop();
      debugPrint('❌ OCR recognizeBitmapBlocks: $e');
      return OcrBlocksResult.failure(error: 'Lỗi nhận dạng chữ: $e');
    }
  }

  String _extractCleanTextFromRecognized(
    RecognizedText recognized, {
    Uint8List? bgraPixels,
    int? imageWidth,
    int? imageHeight,
  }) {
    if (recognized.blocks.isEmpty) {
      return normalizeOcrText(cleanOcrBlockLines(recognized.text));
    }

    final validBlocks = <OcrBlock>[];
    for (final block in recognized.blocks) {
      final box = block.boundingBox;
      if (imageWidth != null && imageHeight != null) {
        final made = makeOcrBlock(
          text: block.text,
          left: box.left.round(),
          top: box.top.round(),
          right: box.right.round(),
          bottom: box.bottom.round(),
          imageWidth: imageWidth,
          imageHeight: imageHeight,
          bgraPixels: bgraPixels,
        );
        if (made != null) validBlocks.add(made);
      } else {
        final cleaned = cleanOcrBlockLines(block.text);
        if (cleaned.isEmpty) continue;
        final l = box.left.round();
        final r = box.right.round();
        final t = box.top.round();
        final b = box.bottom.round();
        final rect = OcrBlockRect(
          left: l < r ? l : r,
          top: t < b ? t : b,
          right: l < r ? r : l,
          bottom: t < b ? b : t,
        );
        if (!isPlausibleOcrTextRect(rect: rect, cleanedText: cleaned)) continue;
        validBlocks.add(OcrBlock(text: cleaned, rect: rect));
      }
    }

    if (validBlocks.isEmpty) return '';
    final sorted = sortOcrBlocksForReading(validBlocks);
    return normalizeOcrText(sorted.map((b) => b.text).join('\n\n'));
  }

  /// Close only AFTER native inference, even when the caller timed out or
  /// cancelled. Closing under an in-flight ML Kit task can crash native code.
  @visibleForTesting
  Future<OcrRun<RecognizedText>> recognizeInput(
    InputImage input, {
    OcrScript script = OcrScript.latin,
    Duration timeout = kOcrDefaultTimeout,
    OcrCancelToken? cancelToken,
  }) => runOcrGuarded(
    () async {
      final recognizer = TextRecognizer(
        script: switch (script) {
          OcrScript.latin => TextRecognitionScript.latin,
          OcrScript.chinese => TextRecognitionScript.chinese,
          OcrScript.devanagari => TextRecognitionScript.devanagiri,
        },
      );
      try {
        return await recognizer.processImage(input);
      } finally {
        await recognizer.close().catchError((_) {});
      }
    },
    timeout: timeout,
    cancelToken: cancelToken,
  );

  /// Mở Document Scanner (CHỈ Android) → trả về kết cục phiên quét.
  ///
  /// Scanner tự lo camera + dò mép + crop + lọc bóng, và cho phép user nhập
  /// từ thư viện ảnh ngay trong flow của nó (`isGalleryImport: true`).
  /// KHÔNG cần quyền camera từ app (dùng camera của Play services).
  ///
  /// OCR-SCAN-CRASH-001: KHÔNG BAO GIỜ để phiên quét treo im lặng.
  /// - Đánh dấu phiên với native (`beginScanSession`) để activity bị huỷ giữa
  ///   chừng còn biết mà báo lại (giả thuyết 2).
  /// - Chạy đua với `watchOcrScan` (ocr_scan_guard.dart): native cắt ngang hoặc
  ///   bắt được crash → trả kết cục có câu giải thích thay vì chờ vô hạn.
  /// - Lỗi thô của plugin được diễn giải (`classifyOcrScannerError`), không
  ///   còn đổ hết vào một snackbar "Lỗi: …".
  ///
  /// Ném [UnsupportedError] nếu gọi trên nền tảng không có scanner — UI phải
  /// check [documentScannerSupported] trước.
  Future<OcrScanOutcome> scanDocumentPages({
    int pageLimit = OcrScanLimits.standardRoundPages,
    Duration pollInterval = kOcrScanPollInterval,
    Duration timeout = kOcrScanTimeout,
  }) async {
    if (pageLimit < 1 || pageLimit > OcrScanLimits.maxDocumentPages) {
      throw ArgumentError.value(
        pageLimit,
        'pageLimit',
        'Invalid OCR scan limit',
      );
    }
    if (timeout <= Duration.zero) {
      throw ArgumentError.value(timeout, 'timeout', 'Invalid OCR scan timeout');
    }
    if (!documentScannerSupported) {
      throw UnsupportedError(
        'Document Scanner chỉ khả dụng trên Android (Google Beta)',
      );
    }

    // `documentFormats` là SET (số nhiều) ở bản 0.5.x đang pin — bản 0.6.x đổi
    // thành `documentFormat` (số ít) nhưng đòi Dart ^3.12 nên không dùng được.
    // Đối chiếu source tại đúng tag release 0.5.0 (commit f29f844e8), KHÔNG đối
    // chiếu master: master là API 0.6.x, sai khác cả tên tham số lẫn nullability.
    final options = DocumentScannerOptions(
      documentFormats: const {DocumentFormat.jpeg},
      mode: ScannerMode.full,
      pageLimit: pageLimit,
      isGalleryImport: true,
    );
    final scanner = DocumentScanner(options: options);
    OcrNativeBridge.instance.attachCrashListener();
    await OcrNativeBridge.instance.beginScanSession();
    try {
      final watch = await watchOcrScan<DocumentScanningResult>(
        scan: () => scanner.scanDocument(),
        poll: () => OcrNativeBridge.instance.pollScanSignal(),
        interval: pollInterval,
        timeout: timeout,
      );

      if (watch.isInterrupted) {
        debugPrint('⚠️ OCR scanDocumentPages: phiên quét bị cắt ngang');
        return const OcrScanOutcome.interrupted();
      }
      if (watch.isNativeCrash) {
        debugPrint('💥 OCR scanDocumentPages: bắt được crash native lane quét');
        return OcrScanOutcome.nativeCrash(trace: watch.crashTrace);
      }
      if (watch.isTimedOut) {
        return const OcrScanOutcome.failed(
          message: 'Máy quét không phản hồi. Hãy thử lại hoặc chọn ảnh có sẵn.',
        );
      }

      // The plugin returns an empty list for RESULT_OK with no JPEG; explicit
      // Back is a PlatformException, so an empty successful result is a fault.
      final images = watch.value?.images;
      if (images == null || images.isEmpty) {
        return const OcrScanOutcome.failed(
          message: 'Máy quét không trả ảnh. Hãy thử lại hoặc chọn ảnh có sẵn.',
        );
      }
      return OcrScanOutcome.completed(images);
    } catch (e) {
      final info = classifyOcrScannerError(e);
      if (info.isCancellation) return const OcrScanOutcome.cancelled();
      debugPrint('❌ OCR scanDocumentPages: $e');
      return OcrScanOutcome.failed(
        message: info.message,
        suggestPlayServices: info.suggestPlayServices,
      );
    } finally {
      await OcrNativeBridge.instance.endScanSession();
      await scanner.close().catchError((_) {});
    }
  }

  /// Khả năng thiết bị cho `OcrPrecheck.decide` — hỏi native, KHÔNG bao giờ ném.
  ///
  /// Kênh hỏng / bản cài chưa có kênh → trả bộ khả năng "coi như có Play
  /// services": cố ý KHÔNG chặn oan người dùng vì một lỗi chẩn đoán. Lỗi thật
  /// khi mở máy quét sẽ đi qua `classifyOcrScannerError` và hiện thông báo có
  /// hành động.
  Future<OcrDeviceCapabilities> probeCapabilities() async {
    final platform = platformSupported;
    final scanner = documentScannerSupported;
    if (!platform || !scanner) {
      return OcrDeviceCapabilities(
        platformSupported: platform,
        documentScannerSupported: scanner,
      );
    }

    try {
      final raw = await OcrNativeBridge.instance.probeCapabilities();
      if (raw == null) {
        return OcrDeviceCapabilities(
          platformSupported: platform,
          documentScannerSupported: scanner,
          playServicesInstalled: true,
          playServicesEnabled: true,
        );
      }
      return OcrDeviceCapabilities.fromNativeMap(
        raw,
        platformSupported: platform,
        documentScannerSupported: scanner,
      );
    } catch (e) {
      debugPrint('⚠️ OCR probeCapabilities: $e');
      return OcrDeviceCapabilities(
        platformSupported: platform,
        documentScannerSupported: scanner,
        playServicesInstalled: true,
        playServicesEnabled: true,
      );
    }
  }

  /// Chọn ảnh có sẵn trong máy (mọi nền tảng OCR hỗ trợ).
  ///
  /// Tách ra hàm riêng để UI không phải biết file_picker; trả về null khi
  /// user hủy. Dùng `file_picker` ĐÃ CÓ sẵn trong pubspec (cùng cách
  /// `vocab_image_service.dart` đang chọn ảnh) → không thêm dependency.
  Future<String?> pickImageFromDevice() async {
    return pickImagesFromDevice(
      allowMultiple: false,
    ).then((paths) => paths.isEmpty ? null : paths.first);
  }

  /// Như [pickImageFromDevice] nhưng cho phép chọn nhiều ảnh.
  Future<List<String>> pickImagesFromDevice({bool allowMultiple = true}) async {
    try {
      final result = await OcrImagePicker.pickImages(
        allowMultiple: allowMultiple,
      );
      return result;
    } catch (e) {
      debugPrint('❌ OCR pickImagesFromDevice: $e');
      return const <String>[];
    }
  }

  /// Dọn nhẹ văn bản OCR — THUẦN TUÝ, test được không cần native.
  ///
  /// Chỉ làm những việc KHÔNG thể sai:
  /// - chuẩn hoá xuống dòng (`\r\n`, `\r` → `\n`);
  /// - cắt khoảng trắng thừa cuối mỗi dòng (OCR hay đệm space);
  /// - gộp 3+ dòng trống liên tiếp thành đúng 1 dòng trống (giữ ngắt đoạn);
  /// - trim hai đầu.
  ///
  /// Cố ý KHÔNG nối dòng / KHÔNG đoán đoạn: sách Pāḷi & Pháp thoại có ngắt
  /// dòng có nghĩa (kệ, câu), gộp sai sẽ phá pipeline ngắt câu của TextProvider.
  static String normalizeOcrText(String raw) {
    if (raw.isEmpty) return '';
    final lines = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        // NBSP (U+00A0) hay lẫn trong OCR — đổi hết về space thường, nếu
        // không pipeline ngắt từ của TextProvider sẽ coi nó là một phần của từ.
        .map((line) => line.replaceAll('\u00a0', ' ').trimRight());
    final joined = lines.join('\n');
    // 3+ newline liên tiếp → 2 (tức đúng một dòng trống ngăn đoạn).
    final collapsed = joined.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return collapsed.trim();
  }
}
