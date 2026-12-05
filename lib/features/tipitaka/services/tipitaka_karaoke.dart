// lib/features/tipitaka/services/tipitaka_karaoke.dart
//
// TPI-LEARN-002 F3/F9 — chữ karaoke cho trình đọc Tipiṭaka.
//
// F3 (cũ): TTS đọc theo cụm (`splitKaraokeClusters`), mỗi cụm một lệnh
// `speak` — highlight đúng thứ tự nhưng âm đứt quãng.
// F9 (#21): TTS đọc TRỌN chunk (âm mượt); `karaokeClusterForProgress` map
// tiến trình phát (0..1) → index cụm theo trọng số ký tự để highlight nhảy
// đúng vị trí đang đọc. Hàm thuần Dart để test CI không cần widget tree.

import 'dart:math' as math;

/// Số từ tối đa trong một cụm karaoke. Nhỏ enough để highlight nhạy,
/// lớn enough để ít nhảy (cụm = đơn vị highlight theo tiến trình phát).
const int kKaraokeWordsPerCluster = 4;

/// Tách văn bản hiển thị thành token từ — bỏ mọi khoảng trắng thừa,
/// xuống dòng coi như khoảng trắng. Cùng tokenization với
/// `splitKaraokeClusters` nên chỉ số token khớp tuyệt đối hai phía.
List<String> karaokeTokens(String text) => text
    .replaceAll('\n', ' ')
    .split(RegExp(r'\s+'))
    .where((token) => token.isNotEmpty)
    .toList(growable: false);

/// Chia [text] thành cụm từ theo thứ tự đọc — cụm cuối có thể ngắn hơn.
/// Văn bản rỗng ⇒ danh sách rỗng (không có gì để đọc/khớp).
List<String> splitKaraokeClusters(
  String text, {
  int maxWords = kKaraokeWordsPerCluster,
}) {
  if (maxWords <= 0) return const [];
  final tokens = karaokeTokens(text);
  final clusters = <String>[];
  for (var i = 0; i < tokens.length; i += maxWords) {
    final end = math.min(i + maxWords, tokens.length);
    clusters.add(tokens.sublist(i, end).join(' '));
  }
  return clusters;
}

/// Cụm chứa token thứ [tokenIndex] (0-based) — khớp cách chia ở trên:
/// nhóm [0, maxWords) là cụm 0, [maxWords, 2·maxWords) là cụm 1, …
int karaokeClusterOfToken(
  int tokenIndex, {
  int maxWords = kKaraokeWordsPerCluster,
}) {
  if (tokenIndex < 0 || maxWords <= 0) return 0;
  return tokenIndex ~/ maxWords;
}

/// TPI-LEARN-002 F9 (#21) — chọn CỤM theo tiến trình phát (0..1): tích lũy
/// trọng số ký tự (+1 khoảng trắng giữa cụm — khớp văn bản đang hiển thị)
/// và trả về index mà `progress` chưa vượt, clamp về `0..len-1`.
/// Thuần — unit-test được, không đụng AudioPlayer.
int karaokeClusterForProgress(double progress, List<String> clusters) {
  if (clusters.isEmpty) return 0;
  var total = 0;
  for (final cluster in clusters) {
    total += cluster.length + 1;
  }
  if (total == 0) return 0;
  final target = progress.clamp(0.0, 1.0) * total;
  var accumulated = 0;
  for (var i = 0; i < clusters.length; i++) {
    accumulated += clusters[i].length + 1;
    if (target <= accumulated) return i;
  }
  return clusters.length - 1;
}

/// Trạng thái karaoke đang chạy — truyền vào renderer của đoạn đang phát.
class TipitakaKaraoke {
  /// Các cụm của chunk TTS hiện tại (rỗng = tắt).
  final List<String> clusters;

  /// Cụm đang được đọc (0-based); -1 = chưa cụm nào (chunk vừa đổi).
  final int activeIndex;

  /// Chunk hiện tại là Pāli ⇒ highlight khối Pāli (không phải bản dịch).
  final bool isPali;

  /// Mã ngôn ngữ của chunk (`hi` = Pāli qua giọng Hindi, khác = bản dịch).
  final String languageCode;

  const TipitakaKaraoke({
    required this.clusters,
    required this.activeIndex,
    required this.isPali,
    required this.languageCode,
  });

  bool get isActive => clusters.isNotEmpty && activeIndex >= 0;

  /// Token thứ [tokenIndex] đã được đọc chưa (cụm chứa nó ≤ cụm đang phát).
  bool isTokenSpoken(int tokenIndex) =>
      isActive && karaokeClusterOfToken(tokenIndex) <= activeIndex;
}
