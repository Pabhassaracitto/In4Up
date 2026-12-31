// lib/screens/read_mode/widgets/read_focus_view.dart
//
// READ-FOCUS-003 — vùng đọc của chế độ «Một dòng» nay là chế độ TẬP TRUNG.
//
// Khác biệt so với bản cũ (đo được, xem services/read_focus_policy.dart):
//   1. dòng đang đọc: 1.6× cỡ chữ, nền alpha 0.22, viền 0.55 dày 2 — trước là
//      0.08 / 0.25;
//   2. dòng phụ giữ cỡ thường, không làm mờ (opacity 1.0) để chữ đủ tương phản
//      trên nền đọc; vẫn giữ ngữ cảnh câu trước/sau và chạm để nhảy như danh sách;
//   3. dòng đang đọc luôn được đưa về GIỮA vùng đọc (alignment 0.5) — trước
//      đây chế độ này không có danh sách để cuộn nên dòng nằm sát trên;
//   4. nút chuyển câu xuống ĐÁY vùng đọc, cao 56 dp (xem
//      read_focus_sentence_nav.dart).
//
// Dùng chênh lệch cỡ chữ + nền/viền của dòng chính thay cho alpha toàn hàng:
// giữ chữ phụ ở độ tương phản AA sau khi palette nền đã chọn màu đọc được.
//
// Chọn «dải nút ở đáy» thay vì «vuốt dọc để chuyển câu»: vùng đọc đã dùng
// vuốt dọc để CUỘN và giữ-kéo để CHỌN NHIỀU TỪ (READ-SELECT-002) — thêm một
// cử chỉ vuốt dọc nữa sẽ giành gesture với hai thứ đang chạy tốt.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/language/localized_material.dart';
import '../../../core/theme/surface_tone.dart';
import '../../../providers/text_provider.dart';
import '../../../utils/system_insets.dart';
import '../controllers/read_mode_controller.dart';
import '../services/playback_controller.dart';
import '../services/read_background_resolver.dart';
import 'read_focus_sentence_nav.dart';
import 'text_line_widget.dart';

class ReadFocusView extends StatefulWidget {
  const ReadFocusView({super.key, this.bottomChromePresent = true});

  /// READ-EDGE-AUDIT-001 (THƯ 25): `false` = không có chrome đáy nào bên
  /// dưới (dock/toolbar đang ẩn hoặc bị gộp) ⇒ cả khối Focus phải tự chừa
  /// cụm đáy + thanh điều hướng, nếu không nút «Câu trước/sau» nằm sau thanh
  /// điều hướng. `true` (mặc định) = chrome bên dưới đã chừa rồi — chừa thêm
  /// là cộng đúp. Dải chừa nằm TRONG [ColoredBox] nên đúng màu nền đọc.
  final bool bottomChromePresent;

  @override
  State<ReadFocusView> createState() => _ReadFocusViewState();
}

class _ReadFocusViewState extends State<ReadFocusView> {
  /// Cuộn riêng của chế độ tập trung — danh sách thường dùng
  /// `_scrollController` của màn Đọc, hai chế độ không cùng tồn tại nên không
  /// tranh nhau.
  final ScrollController _scroll = ScrollController();

  /// Dòng đã căn giữa gần nhất (tránh gọi `ensureVisible` mỗi frame).
  int _centeredOn = -1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Đưa dòng [index] về giữa vùng đọc (alignment 0.5) — «luôn ở giữa màn
  /// hình (không phải sát đáy)» theo thư giao việc.
  void _centerOn(int index) {
    if (!mounted) return;
    final key = context.read<ReadModeController>().lineKey(index);
    final lineContext = key.currentContext;
    if (lineContext == null) return;
    Scrollable.ensureVisible(
      lineContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _scheduleCenter(int index) {
    if (index == _centeredOn) return;
    _centeredOn = index;
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerOn(index));
  }

  /// Chuyển câu: đang phát thì `skip` để TTS/audio đi cùng, đang dừng thì chỉ
  /// đổi dòng hiện tại (giữ nguyên hành vi của bản cũ).
  void _move(int delta, {required bool followPlayback, required int index}) {
    final textProvider = context.read<TextProvider>();
    final playback = context.read<PlaybackController>();
    if (followPlayback) {
      playback.skip(delta);
      return;
    }
    textProvider.setCurrentLine(index + delta);
  }

  @override
  Widget build(BuildContext context) {
    final textProvider = context.watch<TextProvider>();
    final playback = context.read<PlaybackController>();
    final controller = context.read<ReadModeController>();
    final lineCount = textProvider.lines.length;
    if (lineCount == 0) return const SizedBox.shrink();

    return ValueListenableBuilder<int>(
      valueListenable: playback.activeLineNotifier,
      builder: (context, activeLine, _) {
        final followPlayback = controller.autoSyncEnabled &&
            playback.isRunning &&
            activeLine >= 0 &&
            activeLine < lineCount;
        final index = followPlayback
            ? activeLine
            : textProvider.currentLineIndex.clamp(0, lineCount - 1).toInt();
        _scheduleCenter(index);

        final column = Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                // Đệm dọc để dòng đầu / dòng cuối vẫn căn giữa được.
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                itemCount: lineCount,
                itemBuilder: (context, i) => TextLineWidget(
                  key: controller.lineKey(i),
                  index: i,
                  scrollController: _scroll,
                  focusMode: true,
                  dimmed: i != index,
                ),
              ),
            ),
            ReadFocusSentenceNav(
              index: index,
              lineCount: lineCount,
              previousLabel: context.uiText('Câu trước'),
              nextLabel: context.uiText('Câu sau'),
              onPrevious: index > 0
                  ? () => _move(
                        -1,
                        followPlayback: followPlayback,
                        index: index,
                      )
                  : null,
              onNext: index + 1 < lineCount
                  ? () => _move(
                        1,
                        followPlayback: followPlayback,
                        index: index,
                      )
                  : null,
            ),
          ],
        );

        return ColoredBox(
          color: readBackgroundPalette(context)?.surface ?? AppSurfaceTone.base,
          // READ-EDGE-AUDIT-001: chừa đáy NGAY TRONG nền đọc (không bọc
          // ngoài ⇒ dải chừa không lộ màu nền khác của shell).
          child: widget.bottomChromePresent
              ? column
              : BottomSafeArea(child: column),
        );
      },
    );
  }
}
