// lib/features/iconize/widgets/iconize_sentence_scope.dart
//
// READ-ICONIZE-002 — scope "một câu, có thể icon hóa" dạng builder: tách
// nguyên phần nghe IconizeSettings/IconizeService + gọi engine + cache theo
// khóa (text|lang|density|sourcesRevision) ra khỏi IconizeSentenceText, để
// bề mặt KHÔNG render bằng Text thường (WordTapPlainText của Tab Đọc) cũng
// dùng được đúng một vòng đời: toggle bật + engine sẵn sàng → builder nhận
// IconizeResult; mọi trường hợp khác builder nhận null → render y như cũ.
//
// Hợp đồng cache GIỮ NGUYÊN từ IconizeSentenceText (nghiệm thu HUB #355
// mục 2): khóa gồm sourcesRevision để ảnh user nạp xong/đổi/xóa là tính
// lại, không nuốt notify.

import 'package:flutter/material.dart';

import '../data/iconize_binary.dart';
import '../iconize_service.dart';
import '../iconize_settings.dart';
import '../models/iconize_span.dart';

typedef IconizeSentenceBuilder = Widget Function(
  BuildContext context,
  IconizeResult? result,
  IconsBundle? iconsBundle,
);

class IconizeSentenceScope extends StatefulWidget {
  final String text;

  /// Mã ngôn ngữ user khai báo cho dòng này ('AUTO'/null → service đoán).
  final String? declaredLang;

  /// true = dòng BẢN DỊCH — chỉ icon hóa khi sub-toggle
  /// "Icon hóa cả bản dịch" bật (blueprint Khối B, mặc định tắt).
  final bool isTranslation;

  /// Nhận `result == null` khi toggle tắt / engine chưa sẵn sàng / kết quả
  /// chưa về — builder PHẢI render được bản giữ-chữ trong trường hợp đó.
  final IconizeSentenceBuilder builder;

  const IconizeSentenceScope({
    super.key,
    required this.text,
    required this.builder,
    this.declaredLang,
    this.isTranslation = false,
  });

  @override
  State<IconizeSentenceScope> createState() => _IconizeSentenceScopeState();
}

class _IconizeSentenceScopeState extends State<IconizeSentenceScope> {
  final IconizeSettings _settings = IconizeSettings();
  final IconizeService _service = IconizeService();

  IconizeResult? _result;
  // Khóa của kết quả đang giữ — tránh gọi lại engine mỗi build.
  String? _resultKey;
  int _generation = 0;

  bool get _active =>
      _settings.enabled &&
      _service.isReady &&
      (!widget.isTranslation || _settings.iconizeTranslation);

  // Khóa cache GỒM sourcesRevision: khi service báo nguồn icon đổi (ảnh
  // user nạp xong/đổi sau đó), khóa lệch → tính lại; thiếu nó thì
  // `_resultKey == key` nuốt mất lần notify (nghiệm thu HUB #355 mục 2).
  String get _key =>
      '${widget.text}|${widget.declaredLang}|${_settings.density.name}'
      '|r${_service.sourcesRevision}';

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onDepsChanged);
    _service.addListener(_onDepsChanged);
    _maybeIconize();
  }

  @override
  void didUpdateWidget(IconizeSentenceScope old) {
    super.didUpdateWidget(old);
    _maybeIconize();
  }

  @override
  void dispose() {
    _settings.removeListener(_onDepsChanged);
    _service.removeListener(_onDepsChanged);
    super.dispose();
  }

  void _onDepsChanged() {
    if (!mounted) return;
    setState(_maybeIconize);
  }

  void _maybeIconize() {
    if (!_active) return; // giữ _result cũ — bật lại không tính lại
    final key = _key;
    if (_resultKey == key) return;
    final gen = ++_generation;
    _service
        .iconizeSentence(
      widget.text,
      declaredLang: widget.declaredLang,
      density: _settings.density,
    )
        .then((r) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _result = r;
        _resultKey = key;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final ready = _active && result != null && _resultKey == _key;
    return widget.builder(
      context,
      ready ? result : null,
      ready ? _service.iconsBundle : null,
    );
  }
}
