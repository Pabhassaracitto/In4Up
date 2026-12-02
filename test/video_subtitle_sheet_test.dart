import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/video/services/subtitle_parser.dart';
import 'package:in4up/features/video/services/video_cue_translation_session.dart';
import 'package:in4up/features/video/widgets/video_subtitle_sheet.dart';
import 'package:in4up/features/video/widgets/video_subtitle_overlay.dart';
import 'package:video_player/video_player.dart';

void main() {
  const cues = [
    SubtitleCue(start: Duration(seconds: 1), end: Duration(seconds: 3), text: 'First sentence'),
    SubtitleCue(start: Duration(seconds: 5), end: Duration(seconds: 7), text: 'Second sentence'),
  ];

  test('new instructions have a fallback for every supported priority locale', () {
    const keys = [
      'Dịch phụ đề',
      'Dịch tiếp',
      'Các câu được dịch lần lượt và có thể dùng mạng. Bản dịch hiển thị tạm, không sửa phụ đề. Khi hủy, yêu cầu đang chạy có thể chưa dừng ngay.',
      'Một số câu chưa dịch được hoặc trùng ngôn ngữ đích. Hãy kiểm tra cài đặt rồi thử lại.',
      'Học câu',
      'Chọn từ hoặc cụm để tra; dịch dùng phần đã chọn hoặc cả câu và có thể sử dụng mạng.',
      'Tạo lời trong tab Nghe',
      'Xuất toàn bộ âm thanh, chọn mở trong tab Nghe, rồi dùng Tạo lời. Lời tạo ở tab Nghe chưa tự gắn vào video.',
      'Lời tạo tự động',
      'Tạo lời offline bằng model Whisper đã cài. Lời tự động có thể sai; video và phụ đề gốc không thay đổi.',
      'Không nhận diện được lời nói',
      'Không tìm thấy FFmpeg',
      'Bắt đầu (giây)',
      'Kết thúc (giây)',
      'Kiểm tra nội dung và thời gian câu.',
      'Không lưu được lời tạo tự động',
      'Model này chỉ nhận tiếng Anh. Hãy chọn English hoặc model đa ngữ.',
      'Video đã thay đổi trong khi tạo lời. Hãy thử lại.',
      'Tạo lời mới?',
      'Lời mới sẽ thay phần phụ đề đang hiển thị sau khi tạo thành công. Phụ đề gốc không bị thay đổi; bản lời tạo trước đó có thể khôi phục.',
      'Khôi phục lời trước',
    ];
    for (final key in keys) {
      for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja', 'de']) {
        expect(AppUITranslations.translate(key, locale), isNot(key), reason: '$locale: $key');
      }
    }
  });

  testWidgets('overlay displays original and optional translated text verbatim', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: VideoSubtitleOverlay(
      text: 'Lời gốc', translation: 'Translated text',
    ))));
    expect(find.text('Lời gốc'), findsOneWidget);
    expect(find.text('Translated text'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: VideoSubtitleOverlay(text: 'Lời gốc'))));
    expect(find.text('Lời gốc'), findsOneWidget);
    expect(find.text('Translated text'), findsNothing);
  });

  testWidgets('highlights the current cue and seeks to a tapped sentence',
      (tester) async {
    final player = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(duration: Duration(seconds: 10), position: Duration(seconds: 1)),
    );
    addTearDown(player.dispose);
    Duration? sought;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VideoSubtitleSheet(cues: cues, player: player, onSeek: (p) => sought = p),
      ),
    ));
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'First sentence')).selected, isTrue);
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'Second sentence')).selected, isFalse);

    await tester.tap(find.text('Second sentence'));
    expect(sought, const Duration(seconds: 5));
    player.value = player.value.copyWith(position: const Duration(seconds: 5));
    await tester.pump();
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'First sentence')).selected, isFalse);
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'Second sentence')).selected, isTrue);

    player.value = player.value.copyWith(position: const Duration(seconds: 4));
    await tester.pump();
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'Second sentence')).selected, isFalse);
  });

  testWidgets('translation requires consent, preserves cues and can be hidden', (tester) async {
    final player = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(duration: Duration(seconds: 10), position: Duration(seconds: 1)),
    );
    addTearDown(player.dispose);
    final calls = <String>[];
    Duration? sought;
    Widget build(List<SubtitleCue> values) => MaterialApp(home: Scaffold(body: VideoSubtitleSheet(
      cues: values,
      player: player,
      onSeek: (value) => sought = value,
      translationTarget: 'English',
      translateCue: (text) async { calls.add(text); return 'Translated: $text'; },
    )));
    await tester.pumpWidget(build(cues));
    expect(calls, isEmpty);
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Translate').last);
    await tester.pumpAndSettle();
    expect(calls, ['First sentence', 'Second sentence']);
    expect(find.text('Translated: First sentence'), findsOneWidget);
    expect(find.text('Translated: Second sentence'), findsOneWidget);
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'First sentence')).selected, isTrue);
    await tester.tap(find.text('Second sentence'));
    expect(sought, const Duration(seconds: 5));
    await tester.tap(find.text('Hide translation'));
    await tester.pump();
    expect(find.text('Translated: First sentence'), findsNothing);
    await tester.tap(find.text('Show translation'));
    await tester.pump();
    expect(find.text('Translated: First sentence'), findsOneWidget);
    // A different source must never inherit the prior cue's translation.
    await tester.pumpWidget(build(const [
      SubtitleCue(start: Duration(seconds: 1), end: Duration(seconds: 3), text: 'Changed sentence'),
    ]));
    expect(find.text('Translated: First sentence'), findsNothing);
    expect(find.text('Changed sentence'), findsOneWidget);
  });

  testWidgets('snapshot survives reopening and hiding is shared with overlay', (tester) async {
    final player = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(duration: Duration(seconds: 10), position: Duration(seconds: 1)),
    );
    addTearDown(player.dispose);
    VideoCueTranslationSnapshot? snapshot;
    var calls = 0;
    Widget buildSheet() => MaterialApp(home: Scaffold(body: VideoSubtitleSheet(
      cues: cues,
      player: player,
      onSeek: (_) {},
      translationKey: 'AUTO|VI',
      initialTranslation: snapshot,
      onTranslationChanged: (value) => snapshot = value,
      translateCue: (text) async { calls++; return 'Translated: $text'; },
    )));
    await tester.pumpWidget(buildSheet());
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Translate').last);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(snapshot!.atPosition(cues, 'AUTO|VI', const Duration(seconds: 1)), 'Translated: First sentence');
    await tester.tap(find.text('Hide translation'));
    await tester.pump();
    expect(snapshot!.atPosition(cues, 'AUTO|VI', const Duration(seconds: 1)), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(buildSheet());
    expect(find.text('Translated: First sentence'), findsNothing);
    await tester.tap(find.text('Show translation'));
    await tester.pump();
    expect(find.text('Translated: First sentence'), findsOneWidget);
    expect(snapshot!.atPosition(cues, 'AUTO|VI', const Duration(seconds: 1)), 'Translated: First sentence');
    expect(calls, 2, reason: 'reopening the sheet must not issue translation requests');
  });

  testWidgets('study and seek are distinct actions for each cue', (tester) async {
    final player = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(duration: Duration(seconds: 10)),
    );
    addTearDown(player.dispose);
    int? studied;
    Duration? sought;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VideoSubtitleSheet(
      cues: cues,
      player: player,
      onSeek: (value) => sought = value,
      onStudy: (value) => studied = value,
    ))));
    await tester.tap(find.byTooltip('Study sentence').last);
    expect(studied, 1);
    expect(sought, isNull);
    await tester.tap(find.text('First sentence'));
    expect(sought, const Duration(seconds: 1));
  });

  testWidgets('generated transcript offers edit and source selection', (tester) async {
    final player = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(duration: Duration(seconds: 10)),
    );
    addTearDown(player.dispose);
    int? edited;
    var toggled = false;
    var restored = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VideoSubtitleSheet(
      cues: cues,
      player: player,
      onSeek: (_) {},
      usingGenerated: true,
      onEdit: (index) => edited = index,
      onToggleSource: () => toggled = true,
      onRestorePrevious: () => restored = true,
    ))));
    expect(find.text('Auto-generated transcript'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit').first);
    expect(edited, 0);
    await tester.tap(find.text('Original'));
    expect(toggled, isTrue);
    await tester.tap(find.text('Restore previous transcript'));
    expect(restored, isTrue);
  });

  testWidgets('empty subtitles show an empty state and optional Listen action',
      (tester) async {
    final player = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(duration: Duration(seconds: 10)),
    );
    addTearDown(player.dispose);
    var opened = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VideoSubtitleSheet(
          cues: const [],
          player: player,
          onSeek: (_) {},
          onCreateInListen: () => opened = true,
        ),
      ),
    ));
    expect(find.text('No subtitles'), findsOneWidget);
    await tester.tap(find.text('Create transcript in Listen'));
    expect(opened, isTrue);
  });
}
