// lib/features/word_reader/services/word_adapter.dart
//
// PLAN-065 Phase 2 S2 — cầu chỉ-đọc giữa `.docx` và Document Engine.
//
// Adapter mở Word bằng engine đã cài qua cổng Tier 2, đọc `reading_blocks` và
// `page_plain_text` theo trang, đồng thời giữ đường render RGBA cho burn-in.
// Nó không chứa bước học: TextProvider đưa văn bản thu được vào parser/Text
// Studio sẵn có. PDF vẫn hoàn toàn trên pdfrx.
//
// Invariants của lát:
//  * mọi path xuống engine phải tuyệt đối (INV 2);
//  * engine vắng mặt trả null, không mở một phiên rỗng;
//  * chỉ dùng API đọc/render, không gọi execute/executeWrite;
//  * locator dùng đúng wire kind do S1 chốt: `word`.

import 'package:flutter/foundation.dart';
import 'package:in4up_docs/in4up_docs.dart';
import 'package:path/path.dart' as p;

import '../../../knowledge/models/evidence.dart';
import '../../great_library/services/document_engine_gate.dart';
import '../../great_library/services/engine_pack_wiring.dart';

/// Mặt tối thiểu của phiên engine mà đường Word cần. Interface riêng để test
/// fake không phải nạp thư viện native.
abstract interface class WordSession {
  DocInfo open(String path, {String? password});

  String pagePlainText(int doc, int page);

  List<DocReadingBlock> readingBlocks(int doc, int page);

  RenderedDocPage renderPage(int doc, int page, double scale);

  void close(int doc);

  void dispose();
}

class _LiveWordSession implements WordSession {
  _LiveWordSession(this._session);

  final DocumentSession _session;

  @override
  DocInfo open(String path, {String? password}) =>
      _session.open(path, password: password);

  @override
  String pagePlainText(int doc, int page) =>
      _session.pagePlainText(doc, page);

  @override
  List<DocReadingBlock> readingBlocks(int doc, int page) =>
      _session.readingBlocks(doc, page);

  @override
  RenderedDocPage renderPage(int doc, int page, double scale) =>
      _session.renderPage(doc, page, scale: scale);

  @override
  void close(int doc) => _session.close(doc);

  @override
  void dispose() => _session.dispose();
}

/// Nhà cung cấp phiên: null = engine chưa cài/không hỗ trợ/lệch API.
typedef WordSessionOpener = Future<WordSession?> Function();

/// Locator của một trang Word. Trang là 1-based trong Evidence, giống quy ước
/// sẵn có của PDF/slides; engine vẫn nhận index 0-based ở API bên trong.
EvidenceLocator wordLocatorFor(int pageIndex) => EvidenceLocator(
      kind: 'word',
      page: pageIndex + 1,
    );

/// Một trang Word sau khi đọc qua engine. `text` ưu tiên reading_blocks để
/// giữ ranh giới paragraph/hàng bảng; page_plain_text chỉ là fallback khi
/// engine không trả block.
class WordPageText {
  const WordPageText({
    required this.plainText,
    required this.readingBlocks,
  });

  final String plainText;
  final List<DocReadingBlock> readingBlocks;

  String get text {
    final blocks = readingBlocks
        .where((block) => block.text.trim().isNotEmpty)
        .toList(growable: false);
    if (blocks.isEmpty) return plainText;
    return blocks.map((block) => block.text.trim()).join('\n\n');
  }
}

/// Snapshot văn bản của toàn bộ tài liệu, đã đóng phiên engine. TextProvider
/// chỉ cần snapshot này; không có đường học riêng hay ownership engine rò rỉ.
class WordDocumentText {
  const WordDocumentText({required this.pages});

  final List<WordPageText> pages;

  String get text => pages
      .map((page) => page.text)
      .where((text) => text.trim().isNotEmpty)
      .join('\n\n');
}

/// Seam cho junction TextProvider; fake có thể trả snapshot mà không cần FFI.
abstract interface class WordTextReader {
  Future<WordDocumentText?> read(String absolutePath);
}

/// Tay cầm một Word document đang mở. Đóng hai lần là no-op; đọc/render sau
/// khi đóng ném StateError để không dùng session đã huỷ.
class WordHandle {
  WordHandle._(this._session, this.info);

  final WordSession _session;

  final DocInfo info;

  bool _closed = false;
  bool get isClosed => _closed;

  int get pageCount => info.pageCount;

  void _requireOpen() {
    if (_closed) {
      throw StateError('WordHandle đã đóng — không dùng tiếp được.');
    }
  }

  WordPageText readPage(int pageIndex) {
    _requireOpen();
    return WordPageText(
      plainText: _session.pagePlainText(info.id, pageIndex),
      readingBlocks: List.unmodifiable(
        _session.readingBlocks(info.id, pageIndex),
      ),
    );
  }

  RenderedDocPage renderPage(int pageIndex, {double scale = 1}) {
    _requireOpen();
    return _session.renderPage(info.id, pageIndex, scale);
  }

  EvidenceLocator locatorFor(int pageIndex) => wordLocatorFor(pageIndex);

  void close() {
    if (_closed) return;
    _closed = true;
    try {
      _session.close(info.id);
    } on Object {
      // Không để lỗi đóng chặn huỷ phiên.
    } finally {
      _session.dispose();
    }
  }
}

/// Cổng đọc `.docx` của Document Engine. Production đi qua Tier 2; test tiêm
/// opener để kiểm tra absolute path, kind, lifecycle và reading blocks.
class WordAdapter implements WordTextReader {
  WordAdapter({WordSessionOpener? opener}) : _opener = opener ?? _gateOpener;

  final WordSessionOpener _opener;

  static Future<WordSession?> _gateOpener() async {
    final installer = await createEnginePackInstaller();
    final gate = DocumentEngineGate(
      installer: installer,
      operatingSystem: _operatingSystemName(),
    );
    final engine = await gate.tryLoad();
    if (engine == null) return null;
    return _LiveWordSession(engine.createSession());
  }

  static String _operatingSystemName() => switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.iOS => 'ios',
        TargetPlatform.linux => 'linux',
        TargetPlatform.windows => 'windows',
        TargetPlatform.macOS => 'macos',
        _ => 'unknown',
      };

  /// Mở một Word document để đọc/render trực tiếp (burn-in và các caller cần
  /// trang thật). Caller phải gọi [WordHandle.close].
  Future<WordHandle?> open(String absolutePath, {String? password}) async {
    if (!p.isAbsolute(absolutePath)) {
      throw ArgumentError.value(
        absolutePath,
        'absolutePath',
        'Path xuống Document Engine phải tuyệt đối.',
      );
    }
    final session = await _opener();
    if (session == null) return null;
    try {
      final info = session.open(absolutePath, password: password);
      if (info.kind != DocKind.word) {
        try {
          session.close(info.id);
        } on Object {
          // Vẫn huỷ phiên ở catch bên dưới.
        }
        throw ArgumentError.value(
          absolutePath,
          'absolutePath',
          'Tài liệu không phải Word (kind=${info.kind.name}).',
        );
      }
      return WordHandle._(session, info);
    } on Object {
      session.dispose();
      rethrow;
    }
  }

  /// Đọc toàn bộ trang rồi đóng phiên trước khi trả snapshot cho TextProvider.
  @override
  Future<WordDocumentText?> read(String absolutePath) async {
    final handle = await open(absolutePath);
    if (handle == null) return null;
    try {
      final pages = <WordPageText>[
        for (var page = 0; page < handle.pageCount; page++)
          handle.readPage(page),
      ];
      return WordDocumentText(pages: List.unmodifiable(pages));
    } finally {
      handle.close();
    }
  }
}
