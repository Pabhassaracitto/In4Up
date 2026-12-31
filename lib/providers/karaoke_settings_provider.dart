// lib/providers/karaoke_settings_provider.dart
//
// Cấu hình hiển thị karaoke: cỡ chữ, màu, căn lề và 2 trục phụ đề
// Gốc × Dịch (Design 3 — kế thừa TranscriptVisibility của tab Viết).
// Lưu qua SharedPreferences để giữ giữa các lần mở app.

import 'package:flutter/material.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/models/subtitle_visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/app_colors.dart';
/// Shared by Listen and Understand; the existing contextual list remains the
/// default for installations without a stored preference.
enum KaraokeDisplayMode { context, currentLineOnly }

class KaraokeStyle {
  final KaraokeDisplayMode displayMode;
  final double fontSize;
  final double inactiveFontSize;
  final Color activeColor;
  final Color inactiveColor;
  final Color highlightBackground;
  final TextAlign textAlign;

  /// THƯ-53 — hiệu ứng lời động cho DÒNG ĐANG PHÁT. Mặc định [plain] (chữ
  /// thường): đây là lựa chọn người dùng bật, không bao giờ tự bật; mọi lỗi
  /// hoặc thiếu điều kiện (giảm chuyển động, thiếu mốc) đều quay về plain.
  final LyricsEffectMode lyricsEffect;

  /// Trục 1 — bản gốc (dòng karaoke): rõ → mờ → ẩn.
  final SubtitleVisibility sourceVisibility;

  /// Trục 2 — bản dịch: rõ → mờ → ẩn. Nguồn sự thật duy nhất; khóa
  /// SharedPreferences cũ `karaoke_show_translation` chỉ còn là phím tương
  /// thích (đọc để migrate, ghi để app cũ không vỡ).
  final SubtitleVisibility translationVisibility;

  const KaraokeStyle({
    this.displayMode = KaraokeDisplayMode.context,
    this.fontSize = 17,
    this.inactiveFontSize = 13.5,
    this.activeColor = Colors.white,
    this.inactiveColor = const Color(0xFF8A8A9E),
    this.highlightBackground = AppColors.jade,
    this.textAlign = TextAlign.center,
    this.lyricsEffect = LyricsEffectMode.plain,
    // Phím tương thích kiểu cũ: `KaraokeStyle(showTranslation: true)` của
    // test/code cũ → translationVisibility = clear, false → hidden.
    bool showTranslation = false,
    this.sourceVisibility = SubtitleVisibility.clear,
    SubtitleVisibility? translationVisibility,
  }) : translationVisibility = translationVisibility ??
            (showTranslation
                ? SubtitleVisibility.clear
                : SubtitleVisibility.hidden);

  /// Tương thích ngược — true khi lớp dịch đang hiển thị (rõ hoặc mờ).
  bool get showTranslation => translationVisibility != SubtitleVisibility.hidden;

  KaraokeStyle copyWith({
    KaraokeDisplayMode? displayMode,
    double? fontSize,
    double? inactiveFontSize,
    Color? activeColor,
    Color? inactiveColor,
    Color? highlightBackground,
    TextAlign? textAlign,
    LyricsEffectMode? lyricsEffect,
    bool? showTranslation,
    SubtitleVisibility? sourceVisibility,
    SubtitleVisibility? translationVisibility,
  }) {
    // Ưu tiên trục mới; bool cũ chỉ dịch khi trục mới không được truyền
    // (copyWith(showTranslation: v) giữ đúng nghĩa lịch sử: bật → rõ,
    // tắt → ẩn).
    final resolvedTranslation = translationVisibility ??
        (showTranslation == null
            ? this.translationVisibility
            : (showTranslation
                ? SubtitleVisibility.clear
                : SubtitleVisibility.hidden));
    return KaraokeStyle(
      displayMode: displayMode ?? this.displayMode,
      fontSize: fontSize ?? this.fontSize,
      inactiveFontSize: inactiveFontSize ?? this.inactiveFontSize,
      activeColor: activeColor ?? this.activeColor,
      inactiveColor: inactiveColor ?? this.inactiveColor,
      highlightBackground: highlightBackground ?? this.highlightBackground,
      textAlign: textAlign ?? this.textAlign,
      lyricsEffect: lyricsEffect ?? this.lyricsEffect,
      sourceVisibility: sourceVisibility ?? this.sourceVisibility,
      translationVisibility: resolvedTranslation,
    );
  }
}

class KaraokeSettingsProvider extends ChangeNotifier {
  static const _kDisplayMode = 'karaoke_display_mode';
  static const _kFontSize = 'karaoke_font_size';
  static const _kInactiveFontSize = 'karaoke_inactive_font_size';
  static const _kActiveColor = 'karaoke_active_color';
  static const _kHighlight = 'karaoke_highlight';
  static const _kAlign = 'karaoke_align';
  static const _kShowTranslation = 'karaoke_show_translation';
  // Design 3 — 2 trục độc lập Gốc × Dịch (ghi name của SubtitleVisibility).
  static const _kSourceVisibility = 'karaoke_source_visibility';
  static const _kTranslationVisibility = 'karaoke_translation_visibility';
  // THƯ-53 — hiệu ứng lời động. Khoá mới, KHÔNG có ⇒ mặc định plain (mọi bản
  // cài cũ giữ nguyên hành vi chữ thường).
  static const _kLyricsEffect = 'karaoke_lyrics_effect';

  KaraokeStyle _style = const KaraokeStyle();
  KaraokeStyle get style => _style;

  bool _loaded = false;
  int _revision = 0;
  Future<void> _saveTail = Future<void>.value();

  Future<void> load() async {
    if (_loaded) return;
    final revision = _revision;
    try {
      final prefs = await SharedPreferences.getInstance();
      // A choice made while preferences were loading must win.
      if (revision != _revision) return;
      // Migrate: bản cài cũ chỉ có bool `karaoke_show_translation` — dịch
      // sang trục Dịch (true → clear, false → hidden); khóa mới (nếu có)
      // thắng bool.
      final legacyShowTranslation =
          prefs.getBool(_kShowTranslation) ?? _style.showTranslation;
      _style = KaraokeStyle(
        displayMode: _displayModeFromString(prefs.getString(_kDisplayMode)) ??
            _style.displayMode,
        fontSize: prefs.getDouble(_kFontSize) ?? _style.fontSize,
        inactiveFontSize:
            prefs.getDouble(_kInactiveFontSize) ?? _style.inactiveFontSize,
        activeColor:
            _colorFromInt(prefs.getInt(_kActiveColor)) ?? _style.activeColor,
        highlightBackground:
            _colorFromInt(prefs.getInt(_kHighlight)) ??
                _style.highlightBackground,
        textAlign: _alignFromString(prefs.getString(_kAlign)) ??
            _style.textAlign,
        lyricsEffect:
            lyricsEffectModeFromId(prefs.getString(_kLyricsEffect)) ??
                _style.lyricsEffect,
        sourceVisibility: _visibilityFromString(
                prefs.getString(_kSourceVisibility)) ??
            _style.sourceVisibility,
        translationVisibility: _visibilityFromString(
                prefs.getString(_kTranslationVisibility)) ??
            (legacyShowTranslation
                ? SubtitleVisibility.clear
                : SubtitleVisibility.hidden),
      );
      _loaded = true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> update(KaraokeStyle style) {
    _revision++;
    _loaded = true;
    _style = style;
    notifyListeners();
    // Preserve the order of quick successive saves across async preference IO.
    final save = _saveTail.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kDisplayMode, style.displayMode.name);
        await prefs.setDouble(_kFontSize, style.fontSize);
        await prefs.setDouble(_kInactiveFontSize, style.inactiveFontSize);
        await prefs.setInt(_kActiveColor, style.activeColor.toARGB32());
        await prefs.setInt(_kHighlight, style.highlightBackground.toARGB32());
        await prefs.setString(_kAlign, style.textAlign.name);
        await prefs.setString(
            _kLyricsEffect, lyricsEffectModeToId(style.lyricsEffect));
        await prefs.setString(
            _kSourceVisibility, style.sourceVisibility.name);
        await prefs.setString(
            _kTranslationVisibility, style.translationVisibility.name);
        // Phím tương thích kiểu cũ: giữ ghi để app/phiên bản cũ đọc được.
        await prefs.setBool(_kShowTranslation, style.showTranslation);
      } catch (_) {}
    });
    _saveTail = save;
    return save;
  }

  static KaraokeDisplayMode? _displayModeFromString(String? value) {
    for (final mode in KaraokeDisplayMode.values) {
      if (mode.name == value) return mode;
    }
    return null;
  }

  static SubtitleVisibility? _visibilityFromString(String? value) {
    if (value == null) return null;
    for (final v in SubtitleVisibility.values) {
      if (v.name == value) return v;
    }
    return null;
  }

  static Color? _colorFromInt(int? v) => v == null ? null : Color(v);
  static TextAlign? _alignFromString(String? s) {
    if (s == null) return null;
    for (final a in TextAlign.values) {
      if (a.name == s) return a;
    }
    return null;
  }
}
