// lib/features/slides/services/slides_adapter.dart
//
// PLAN-065 Phase 2 lát S3 — adapter `.pptx` cho Document Engine: mở bản
// trình chiếu bằng engine đã cài (qua cổng Tier 2), render từng slide ra
// RGBA, trích chữ từng slide và dựng cue đọc-aloud bằng bộ tách câu sẵn
// có của PDF reader (`PdfTextExtractor.buildSentencesFromText` — dùng lại
// nguyên văn, không sửa đường pdfrx).
//
// Kỷ luật của lát (khối chung INV):
//  * Mọi path xuống engine phải TUYỆT ĐỐI — engine từ chối path tương
//    đối (đo ở §10.2); adapter chặn ngay ở cổng vào thay vì để engine báo.
//  * Engine vắng mặt (chưa cài pack / nền tảng không hỗ trợ / lệch API)
//    → [SlidesAdapter.open] trả null trong im lặng, đúng kỷ luật §13.
//  * Chỉ đường ĐỌC: không gọi execute/executeWrite nào — slide mở để xem
//    và nghe đọc, không có đường ghi nào ở lát này.
//  * Slide = "trang" của engine (`DocKind.slides`, mỗi slide một trang
//    điểm, rotation 0) nên render/text đi qua đúng đường shim sẵn có.

import 'package:flutter/foundation.dart';
import 'package:in4up_docs/in4up_docs.dart';
import 'package:path/path.dart' as p;

import '../../../knowledge/models/evidence.dart';
import '../../great_library/services/document_engine_gate.dart';
import '../../great_library/services/engine_pack_wiring.dart';
import '../../pdf_reader/models/pdf_sentence_cue.dart';
import '../../pdf_reader/services/pdf_text_extractor.dart';

/// Mặt tối thiểu của một phiên engine cho đường slide — tách interface để
/// test giả lập được mà không cần thư viện native (cùng khuôn
/// `DocToolSession`/`DocWriteSession` của Phase 1).
abstract interface class SlidesSession {
  /// Mở [path] tuyệt đối; trả thông tin tài liệu (`kind` phải là slides
  /// ở tầng gọi đúng — adapter kiểm lại trước khi trao handle).
  DocInfo open(String path, {String? password});

  /// Dựng slide [slide] (0-based) ở [scale] pixel/point thành RGBA thô.
  RenderedDocPage renderSlide(int doc, int slide, double scale);

  /// Toàn bộ chữ thuần của slide [slide] (0-based).
  String slideText(int doc, int slide);

  void close(int doc);

  void dispose();
}

class _LiveSlidesSession implements SlidesSession {
  _LiveSlidesSession(this._session);

  final DocumentSession _session;

  @override
  DocInfo open(String path, {String? password}) =>
      _session.open(path, password: password);

  @override
  RenderedDocPage renderSlide(int doc, int slide, double scale) =>
      _session.renderPage(doc, slide, scale: scale);

  @override
  String slideText(int doc, int slide) =>
      _session.pagePlainText(doc, slide);

  @override
  void close(int doc) => _session.close(doc);

  @override
  void dispose() => _session.dispose();
}

/// Nhà cung cấp phiên: null = engine vắng mặt (chưa cài/không hỗ trợ API).
typedef SlidesSessionOpener = Future<SlidesSession?> Function();

/// Locator của một slide: `kind=slides`, `page` = số slide 1-based — đúng
/// trục kind của EvidenceLocator để mở lại đúng vị trí nguồn sau này.
EvidenceLocator slidesLocatorFor(int slideIndex) => EvidenceLocator(
      kind: 'slides',
      page: slideIndex + 1,
    );

/// Tay cầm một bản trình chiếu đang mở: vòng đời phiên gói trong một chỗ,
/// đóng hai lần là no-op, gọi sau khi đóng ném [StateError].
class SlidesHandle {
  SlidesHandle._(this._session, this.info);

  final SlidesSession _session;

  /// Thông tin tài liệu engine trả lúc mở (kind=slides, pages = slides).
  final DocInfo info;

  bool _closed = false;
  bool get isClosed => _closed;

  int get _docId => info.id;

  /// Số slide của bản trình chiếu.
  int get slideCount => info.pages.length;

  void _requireOpen() {
    if (_closed) {
      throw StateError('SlidesHandle đã đóng — không dùng tiếp được.');
    }
  }

  /// Dựng slide [slideIndex] (0-based) thành RGBA ở [scale] pixel/point.
  RenderedDocPage renderSlide(int slideIndex, {double scale = 1}) {
    _requireOpen();
    return _session.renderSlide(_docId, slideIndex, scale);
  }

  /// Chữ thuần của slide [slideIndex] (0-based).
  String slideText(int slideIndex) {
    _requireOpen();
    return _session.slideText(_docId, slideIndex);
  }

  /// Cue đọc-aloud của slide [slideIndex]: tách câu bằng bộ tách câu sẵn
  /// có của reader trên chữ thuần của slide. Không có charRects cho slide
  /// (engine chỉ trả rect qua find) nên `lineRects` rỗng — cue chỉ mang
  /// `speakText` để đưa vào `TtsService.speakLines`, đúng phần lát này cần.
  List<PdfSentenceCue> cuesForSlide(int slideIndex) {
    final text = slideText(slideIndex);
    if (text.trim().isEmpty) return const [];
    return PdfTextExtractor().buildSentencesFromText(
      text,
      const [],
      slideIndex,
    );
  }

  /// Locator `kind=slides` của slide [slideIndex] (0-based).
  EvidenceLocator locatorFor(int slideIndex) =>
      slidesLocatorFor(slideIndex);

  /// Đóng tài liệu + huỷ phiên. Slide chỉ xem nên không có thay đổi chưa
  /// lưu; lỗi đóng từ engine bị bỏ qua để huỷ phiên luôn xảy ra.
  void close() {
    if (_closed) return;
    _closed = true;
    try {
      _session.close(_docId);
    } on Object {
      // Đóng hụt (engine đã dọn) không được chặn huỷ phiên.
    } finally {
      _session.dispose();
    }
  }
}

/// Cổng mở `.pptx` của Document Engine cho tầng UI. Opener tiêm được để
/// test; mặc định đi qua cổng Tier 2 (`DocumentEngineGate`) như runner.
class SlidesAdapter {
  SlidesAdapter({SlidesSessionOpener? opener}) : _opener = opener ?? _gateOpener;

  final SlidesSessionOpener _opener;

  static Future<SlidesSession?> _gateOpener() async {
    final installer = await createEnginePackInstaller();
    final gate = DocumentEngineGate(
      installer: installer,
      operatingSystem: _operatingSystemName(),
    );
    final engine = await gate.tryLoad();
    if (engine == null) return null;
    return _LiveSlidesSession(engine.createSession());
  }

  /// Tên hệ điều hành suy từ [defaultTargetPlatform] (web-safe; gate luôn
  /// đóng trên web/iOS như ở runner/write service).
  static String _operatingSystemName() => switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.iOS => 'ios',
        TargetPlatform.linux => 'linux',
        TargetPlatform.windows => 'windows',
        TargetPlatform.macOS => 'macos',
        _ => 'unknown',
      };

  /// Mở bản trình chiếu tại [absolutePath].
  ///
  ///  * Path tương đối → [ArgumentError] ngay (INV 2: engine từ chối path
  ///    tương đối; chặn sớm ở cổng typed thay vì ném lỗi engine chung).
  ///  * Engine vắng mặt → null (UI hiện lối "cài Document Engine", lát S5
  ///    sẽ cắm sheet tải tại đúng điểm này).
  ///  * File không phải slides (engine báo kind khác) → đóng phiên và
  ///    ném [ArgumentError]: viewer slide không nhận PDF/Word trá hình.
  ///  * Lỗi engine khác (gồm needsPassword) ném nguyên
  ///    [DocEngineException] sau khi đã huỷ phiên dở.
  Future<SlidesHandle?> open(String absolutePath, {String? password}) async {
    if (!p.isAbsolute(absolutePath)) {
      throw ArgumentError.value(
        absolutePath,
        'absolutePath',
        'Path xuống Document Engine phải tuyệt đối (MobileSession.open '
            'từ chối path tương đối).',
      );
    }
    final session = await _opener();
    if (session == null) return null;
    try {
      final info = session.open(absolutePath, password: password);
      if (info.kind != DocKind.slides) {
        session.close(info.id);
        throw ArgumentError.value(
          absolutePath,
          'absolutePath',
          'Tài liệu không phải bản trình chiếu (kind=${info.kind.name}).',
        );
      }
      return SlidesHandle._(session, info);
    } on Object {
      // Mở dở thất bại (kể cả nhánh kind-lạ ở trên đã đóng doc): huỷ phiên
      // để không rò session phía Rust. dispose hai lần an toàn ở live impl.
      session.dispose();
      rethrow;
    }
  }
}
