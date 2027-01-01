// lib/features/epub_reader/epub_reader_screen.dart
//
// READER-EPUB-001 — Màn đọc EPUB: nội dung, mục lục, chuyển chương, nhớ vị trí,
// chọn chữ. Mở từ cổng nhập, Gần đây và «Mở bằng In4Up».

import 'dart:async';

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../screens/read_mode/models/recent_file.dart';
import '../../screens/read_mode/services/recent_files_service.dart';
import '../../widgets/selection_save_sheet.dart';
import '../dictionary/widgets/dictionary_screen.dart';
import 'epub_models.dart';
import 'services/epub_loader.dart';
import 'services/epub_position_store.dart';
import 'widgets/epub_chapter_view.dart';
import 'widgets/epub_open_messages.dart';
import 'widgets/epub_reader_sheets.dart';

class EpubReaderScreen extends StatefulWidget {
  const EpubReaderScreen({super.key, required this.epubPath});

  final String epubPath;

  static Route<void> route(String epubPath) => MaterialPageRoute<void>(
        builder: (_) => EpubReaderScreen(epubPath: epubPath),
      );

  @override
  State<EpubReaderScreen> createState() => _EpubReaderScreenState();
}

class _EpubReaderScreenState extends State<EpubReaderScreen>
    with WidgetsBindingObserver {
  static const String _textScaleKey = 'epub_reader.text_scale.v1';

  /// Tiến độ ghi vào «Gần đây» theo phần nghìn.
  static const int _progressScale = 1000;

  final EpubLoader _loader = EpubLoader.instance;
  final EpubPositionStore _positions = const EpubPositionStore();

  EpubBook? _book;
  EpubChapterContent? _content;
  EpubIssue? _issue;

  int _chapter = 0;
  int _block = 0;
  double _alignment = 0;
  double _progress = 0;
  double _textScale = 1;

  /// Đổi mỗi lần cần dựng lại vùng đọc tại một vị trí mới.
  int _viewSerial = 0;

  /// Bỏ kết quả tải của chương đã bị thay thế.
  int _loadSerial = 0;

  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_openBook());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveNow();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Hệ điều hành có thể kết thúc app ngay sau khi vào nền.
    if (state != AppLifecycleState.resumed) _saveNow();
  }

  Future<void> _openBook() async {
    final serial = ++_loadSerial;
    setState(() => _issue = null);
    try {
      _textScale = await _loadTextScale();
      final book = await _loader.open(widget.epubPath);
      final saved = await _positions.load(book.fingerprint);
      if (!mounted || serial != _loadSerial) return;
      setState(() => _book = book);

      var chapter = saved?.chapterIndex ?? 0;
      if (saved != null &&
          (chapter >= book.chapters.length ||
              book.chapters[chapter].path != saved.chapterPath)) {
        chapter = book.chapters.indexWhere((c) => c.path == saved.chapterPath);
      }
      final position = chapter < 0 ? null : saved;
      await _goTo(
        position == null ? 0 : chapter,
        block: position?.block ?? 0,
        alignment: position?.alignment ?? 0,
      );
    } on EpubException catch (e) {
      if (mounted && serial == _loadSerial) setState(() => _issue = e.issue);
    }
  }

  Future<void> _goTo(
    int chapter, {
    int block = 0,
    double alignment = 0,
    String? fragment,
  }) async {
    final book = _book;
    if (book == null || chapter < 0 || chapter >= book.chapters.length) return;
    final serial = ++_loadSerial;
    setState(() {
      _chapter = chapter;
      _content = null;
      _issue = null;
    });
    try {
      final content = await _loader.loadChapter(book, chapter);
      if (!mounted || serial != _loadSerial) return;
      final target =
          fragment == null ? block : (content.anchors[fragment] ?? 0);
      final last = content.blocks.isEmpty ? 0 : content.blocks.length - 1;
      setState(() {
        _content = content;
        _block = target > last ? last : target;
        _alignment = target > last ? 0 : alignment;
        _viewSerial++;
      });
    } on EpubException catch (e) {
      // Một chương hỏng không chặn các chương khác.
      if (mounted && serial == _loadSerial) setState(() => _issue = e.issue);
    }
  }

  void _onPosition(int block, double alignment, bool atEnd) {
    final book = _book;
    final content = _content;
    if (book == null || content == null) return;
    _block = block;
    _alignment = alignment;
    final within = atEnd || content.blocks.isEmpty
        ? 1.0
        : block / content.blocks.length;
    final progress = (_chapter + within) / book.chapters.length;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), _saveNow);
    if ((progress * 100).round() != (_progress * 100).round()) {
      // `itemPositions` báo sau khung hình nên gọi setState ở đây an toàn.
      setState(() => _progress = progress);
    } else {
      _progress = progress;
    }
  }

  void _saveNow() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final book = _book;
    if (book == null || _content == null) return;
    unawaited(
      _positions.save(
        book.fingerprint,
        EpubReadingPosition(
          chapterIndex: _chapter,
          chapterPath: book.chapters[_chapter].path,
          block: _block,
          alignment: _alignment,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      ),
    );
    unawaited(
      RecentFilesService().updateProgress(
        RecentFile.fromLocalEpub(widget.epubPath).id,
        currentLine: (_progress * _progressScale).round(),
        totalLines: _progressScale,
      ),
    );
  }

  Future<void> _openToc() async {
    final book = _book;
    if (book == null) return;
    final entry = await showEpubTocSheet(
      context,
      book: book,
      currentChapter: _chapter,
    );
    if (entry == null || !mounted) return;
    await _goTo(entry.chapterIndex, fragment: entry.fragment);
  }

  Future<void> _openTextSize() => showEpubTextSizeSheet(
        context,
        initial: _textScale,
        onChanged: (scale) {
          setState(() {
            _textScale = scale;
            _viewSerial++; // Dựng lại tại đúng khối đang đọc.
          });
          unawaited(_storeTextScale(scale));
        },
      );

  static Future<double> _loadTextScale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getDouble(_textScaleKey) ?? 1)
          .clamp(kEpubMinTextScale, kEpubMaxTextScale)
          .toDouble();
    } catch (_) {
      return 1; // Tuỳ chọn hiển thị không được chặn việc mở sách.
    }
  }

  static Future<void> _storeTextScale(double scale) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_textScaleKey, scale);
    } catch (_) {
      // Không ghi được thì cỡ chữ vẫn áp dụng cho phiên này.
    }
  }

  /// Liên kết trong sách (chú thích, tham chiếu chéo). Luôn cho đường quay lại
  /// vì người đọc đang đọc dở một câu.
  Future<void> _followLink(EpubLinkTarget link) async {
    final book = _book;
    if (book == null) return;
    final chapter = book.chapters.indexWhere((c) => c.path == link.path);
    if (chapter < 0) return;
    final back = (chapter: _chapter, block: _block, alignment: _alignment);
    final messenger = ScaffoldMessenger.of(context);
    final message = context.uiText('Đã chuyển tới liên kết trong sách.');
    final label = context.uiText('Quay lại');
    await _goTo(chapter, fragment: link.fragment);
    if (!mounted) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: material.Text(message),
          action: SnackBarAction(
            label: label,
            onPressed: () {
              if (!mounted) return;
              unawaited(
                _goTo(
                  back.chapter,
                  block: back.block,
                  alignment: back.alignment,
                ),
              );
            },
          ),
        ),
      );
  }

  void _lookup(String text) =>
      unawaited(DictionaryScreen.open(context, query: text, source: 'read'));

  void _saveSelection(String text) {
    unawaited(
      SelectionSaveSheet.show(
        context,
        text: text,
        sourceLabel: 'EPUB',
        sourceDetail: _bookTitle,
      ),
    );
  }

  String get _bookTitle =>
      _book?.title ?? RecentFile.fromLocalEpub(widget.epubPath).title;

  @override
  Widget build(BuildContext context) {
    final book = _book;
    final last = (book?.chapters.length ?? 1) - 1;
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      appBar: AppBar(
        backgroundColor: AppSurfaceTone.elevated,
        foregroundColor: AppColors.ivory,
        title: material.Text(
          _bookTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: context.uiText('Cỡ chữ'),
            onPressed: book == null ? null : _openTextSize,
            icon: const Icon(Icons.format_size_rounded),
          ),
          IconButton(
            tooltip: context.uiText('Mục lục'),
            onPressed: book == null ? null : _openToc,
            icon: const Icon(Icons.toc_rounded),
          ),
        ],
      ),
      body: SafeArea(top: false, bottom: book == null, child: _body(context)),
      bottomNavigationBar:
          book == null ? null : _chapterBar(context, book, last),
    );
  }

  Widget _body(BuildContext context) {
    final issue = _issue;
    if (issue != null) return _problem(context, issue);
    final content = _content;
    if (content == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final book = _book!;
    return EpubChapterView(
      key: ValueKey<int>(_viewSerial),
      content: content,
      initialBlock: _block,
      initialAlignment: _alignment,
      textScale: _textScale,
      loadImage: (path) => _loader.loadImage(book, path),
      onPosition: _onPosition,
      onLink: _followLink,
      onLookup: _lookup,
      onSave: _saveSelection,
      onNextChapter: _chapter < book.chapters.length - 1
          ? () => _goTo(_chapter + 1)
          : null,
    );
  }

  Widget _problem(BuildContext context, EpubIssue issue) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.menu_book_rounded,
              color: AppColors.textMuted,
              size: 40,
            ),
            const SizedBox(height: 14),
            material.Text(
              epubIssueMessage(context, issue),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 15,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: () =>
                  unawaited(_book == null ? _openBook() : _goTo(_chapter)),
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chapterBar(BuildContext context, EpubBook book, int last) {
    return Material(
      color: AppSurfaceTone.elevated,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              IconButton(
                tooltip: context.uiText('Chương trước'),
                constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
                color: AppColors.ivory,
                onPressed: _chapter > 0 ? () => _goTo(_chapter - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: material.Text(
                  _chapterLabel(book),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.uiText('Chương sau'),
                constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
                color: AppColors.ivory,
                onPressed: _chapter < last ? () => _goTo(_chapter + 1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _chapterLabel(EpubBook book) {
    final place = '${_chapter + 1}/${book.chapters.length}';
    final percent = '${(_progress * 100).round()}%';
    final title = book.chapters[_chapter].title;
    return title == null ? '$place · $percent' : '$place · $percent · $title';
  }
}
