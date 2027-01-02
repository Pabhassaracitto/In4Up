// lib/features/docx_reader/docx_reader_screen.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Màn đọc tệp Word (.docx).
//
// Hai chế độ, chuyển đổi rõ ràng (đúng yêu cầu thư):
//   * **Gần nguyên bản** — khối Word dựng bằng widget (đoạn/bảng/ảnh/header/
//     footer, định dạng inline trong phạm vi đã kiểm).
//   * **Văn bản thuần** — đúng pipeline hiện hữu (`TextSourceLoader`), dùng
//     được cho tra từ/đọc to/selection; KHÔNG thay thế nội dung gốc.
// Vị trí đọc nhớ theo dấu vân tay nội dung (md5) — đổi tên tệp vẫn về đúng
// chỗ. Không gửi mạng, không ghi đè nguồn.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'docx_document_view.dart';
import 'docx_models.dart';
import 'docx_open_messages.dart';
import 'docx_rich_parser.dart';

enum DocxViewMode { layout, text }

class DocxReaderScreen extends material.StatefulWidget {
  const DocxReaderScreen({super.key, required this.filePath});

  final String filePath;

  static material.Route<void> route(String filePath) =>
      material.MaterialPageRoute<void>(
        builder: (_) => DocxReaderScreen(filePath: filePath),
      );

  @override
  material.State<DocxReaderScreen> createState() =>
      _DocxReaderScreenState();
}

class _DocxReaderScreenState extends material.State<DocxReaderScreen>
    with material.WidgetsBindingObserver {
  static const String _positionsKey = 'docx_reader.positions.v1';
  static const int _maxRemembered = 200;

  final material.ScrollController _controller =
      material.ScrollController();

  DocxDocument? _doc;
  DocxIssue? _issue;
  DocxViewMode _mode = DocxViewMode.layout;
  String _fileName = '';
  String _fingerprint = '';
  int _loadSerial = 0;
  bool _positionRestored = false;

  @override
  void initState() {
    super.initState();
    material.WidgetsBinding.instance.addObserver(this);
    _fileName = widget.filePath.replaceAll(r'\', '/').split('/').last;
    unawaited(_open());
  }

  @override
  void dispose() {
    material.WidgetsBinding.instance.removeObserver(this);
    _savePosition();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(material.AppLifecycleState state) {
    if (state != material.AppLifecycleState.resumed) _savePosition();
  }

  Future<void> _open() async {
    final serial = ++_loadSerial;
    setState(() {
      _doc = null;
      _issue = null;
      _positionRestored = false;
    });
    try {
      final file = File(widget.filePath);
      if (!await file.exists()) {
        if (mounted && serial == _loadSerial) {
          setState(() => _issue = DocxIssue.missing);
        }
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted || serial != _loadSerial) return;
      if (bytes.isEmpty) {
        setState(() => _issue = DocxIssue.empty);
        return;
      }
      _fingerprint = md5.convert(bytes).toString();
      // Chạy đồng bộ như PoC hiện tại; tài liệu lớn có thể chuyển isolate
      // sau (ghi trong báo cáo).
      final doc = DocxRichParser.parse(bytes);
      if (!mounted || serial != _loadSerial) return;
      if (!doc.hasVisibleContent && doc.plainText.trim().isEmpty) {
        setState(() => _issue = DocxIssue.noReadableContent);
        return;
      }
      setState(() => _doc = doc);
      await _restorePosition();
    } on DocxException catch (e) {
      if (mounted && serial == _loadSerial) {
        setState(() => _issue = e.issue);
      }
    } catch (_) {
      if (mounted && serial == _loadSerial) {
        setState(() => _issue = DocxIssue.unreadable);
      }
    }
  }

  // ── Vị trí đọc ──────────────────────────────────────────────

  Future<void> _restorePosition() async {
    if (_fingerprint.isEmpty || _positionRestored) return;
    _positionRestored = true;
    final saved = await _readSavedOffset();
    if (saved == null || saved <= 0 || !mounted) return;
    // Đợi layout có maxScrollExtent thật.
    material.WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final max = _controller.position.maxScrollExtent;
      _controller.jumpTo(saved > max ? max : saved);
    });
  }

  Future<double?> _readSavedOffset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_positionsKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final value = decoded[_fingerprint];
      if (value is num) return value.toDouble();
    } catch (_) {
      // Vị trí là phụ trợ: lỗi thì mở từ đầu, không chặn đọc.
    }
    return null;
  }

  void _savePosition() {
    if (_fingerprint.isEmpty || !_controller.hasClients) return;
    unawaited(_persistOffset(_controller.offset));
  }

  Future<void> _persistOffset(double offset) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_positionsKey);
      final map = <String, Object>{};
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) => map[k.toString()] = v);
        }
      }
      map[_fingerprint] = offset;
      // Cắt bớt bản nhớ cũ.
      if (map.length > _maxRemembered) {
        final keys = map.keys.take(map.length - _maxRemembered).toList();
        for (final k in keys) {
          map.remove(k);
        }
      }
      await prefs.setString(_positionsKey, jsonEncode(map));
    } catch (_) {
      // Không ghi được vị trí → chấp nhận mở từ đầu lần sau.
    }
  }

  // ── UI ──────────────────────────────────────────────────────

  void _toggleMode() {
    // Ghi offset của chế độ sắp rời, rồi dựng lại đúng vị trí đó ở chế độ
    // mới (ScrollPosition mới của ListView khác — tự nhảy về 0 nếu không).
    _savePosition();
    setState(() {
      _mode = _mode == DocxViewMode.layout
          ? DocxViewMode.text
          : DocxViewMode.layout;
      _positionRestored = false;
    });
    unawaited(_restorePosition());
  }

  @override
  material.Widget build(material.BuildContext context) {
    final doc = _doc;
    final issue = _issue;

    return material.Scaffold(
      backgroundColor: AppSurfaceTone.base,
      appBar: material.AppBar(
        backgroundColor: AppSurfaceTone.elevated,
        title: material.Text(
          _fileName,
          style: const material.TextStyle(fontSize: 16),
          overflow: material.TextOverflow.ellipsis,
        ),
        actions: <material.Widget>[
          if (doc != null)
            material.IconButton(
              tooltip: _mode == DocxViewMode.layout
                  ? context.uiText('Xem văn bản thuần')
                  : context.uiText('Xem gần nguyên bản'),
              onPressed: _toggleMode,
              icon: material.Icon(
                _mode == DocxViewMode.layout
                    ? material.Icons.notes
                    : material.Icons.view_quilt_outlined,
                size: 26,
              ),
            ),
          const material.SizedBox(width: 4),
        ],
      ),
      body: material.Builder(
        builder: (context) {
          if (issue != null) {
            return _IssueView(
              issue: issue,
              onRetry: _open,
            );
          }
          if (doc == null) {
            return const material.Center(
              child: material.CircularProgressIndicator(),
            );
          }
          if (_mode == DocxViewMode.layout) {
            final view = DocxDocumentView(
              document: doc,
              controller: _controller,
            );
            if (doc.warnings.isEmpty) return view;
            // HUB rà 27/12: nội dung bị bỏ (ảnh quá nhiều pixel, phần phụ quá
            // lớn) phải BÁO, không im lặng. Chi tiết từng mục chỉ ghi log.
            for (final w in doc.warnings) {
              debugPrint('DocxReaderScreen: $w');
            }
            return material.Column(
              children: <material.Widget>[
                material.Container(
                  width: double.infinity,
                  color: AppSurfaceTone.elevated,
                  padding: const material.EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: material.Row(
                    children: <material.Widget>[
                      const material.Icon(
                        material.Icons.info_outline,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                      const material.SizedBox(width: 8),
                      material.Expanded(
                        child: material.Text(
                          context.uiText(
                            'Một phần nội dung (ảnh hoặc phần phụ) quá lớn nên '
                            'được bỏ qua để mở an toàn.',
                          ),
                          style: const material.TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                material.Expanded(child: view),
              ],
            );
          }
          return _PlainTextView(
            plainText: doc.plainText,
            hasImages: doc.imageCount > 0,
            controller: _controller,
          );
        },
      ),
    );
  }
}

// ── Chế độ văn bản thuần ─────────────────────────────────────

class _PlainTextView extends material.StatelessWidget {
  const _PlainTextView({
    required this.plainText,
    required this.hasImages,
    required this.controller,
  });

  final String plainText;
  final bool hasImages;
  final material.ScrollController controller;

  @override
  material.Widget build(material.BuildContext context) {
    final trimmed = plainText.trim();
    if (trimmed.isEmpty) {
      return material.Center(
        child: material.Padding(
          padding: const material.EdgeInsets.all(32),
          child: material.Text(
            context.uiText(
              hasImages
                  ? 'Tệp này không có chữ để tra — chuyển sang chế độ gần nguyên bản để xem ảnh.'
                  : 'Tệp này không có văn bản để tra trong chế độ văn bản.',
            ),
            textAlign: material.TextAlign.center,
            style: const material.TextStyle(
              fontSize: 15,
              height: 1.6,
              color: AppColors.textMuted,
            ),
          ),
        ),
      );
    }

    final paragraphs = trimmed.split(RegExp(r'\n{2,}'));
    return material.SelectionArea(
      child: material.ListView.builder(
        controller: controller,
        padding: const material.EdgeInsets.fromLTRB(16, 16, 16, 48),
        itemCount: paragraphs.length,
        itemBuilder: (context, index) {
          final text = paragraphs[index].trim();
          if (text.isEmpty) {
            return const material.SizedBox(height: 10);
          }
          return material.Padding(
            padding: const material.EdgeInsets.only(bottom: 10),
            child: material.Text(
              text,
              style: const material.TextStyle(
                fontSize: 17,
                height: 1.6,
                color: AppColors.textPrimary,
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Trạng thái lỗi ────────────────────────────────────────────

class _IssueView extends material.StatelessWidget {
  const _IssueView({required this.issue, required this.onRetry});

  final DocxIssue issue;
  final material.VoidCallback onRetry;

  @override
  material.Widget build(material.BuildContext context) {
    return material.Center(
      child: material.Padding(
        padding: const material.EdgeInsets.all(32),
        child: material.Column(
          mainAxisSize: material.MainAxisSize.min,
          children: <material.Widget>[
            const material.Icon(
              material.Icons.folder_special_outlined,
              size: 44,
              color: AppColors.textMuted,
            ),
            const material.SizedBox(height: 16),
            material.Text(
              docxIssueMessage(context, issue),
              textAlign: material.TextAlign.center,
              style: const material.TextStyle(
                fontSize: 15,
                height: 1.6,
                color: AppColors.textSecondary,
              ),
            ),
            const material.SizedBox(height: 20),
            material.OutlinedButton(
              onPressed: onRetry,
              child: material.Text(context.uiText('Thử lại')),
            ),
          ],
        ),
      ),
    );
  }
}
