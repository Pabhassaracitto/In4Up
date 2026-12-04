import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/screens/memory_mode/widgets/remember_sanctuary_bar.dart';

void main() {
  final understand =
      File('lib/screens/understand_mode/understand_workspace_screen.dart')
          .readAsStringSync();
  final understandHeader =
      File('lib/screens/understand_mode/widgets/understand_workspace_header.dart')
          .readAsStringSync();
  final read = File('lib/screens/read_mode/read_mode_screen.dart').readAsStringSync();
  final shell = File('lib/screens/main_shell.dart').readAsStringSync();
  final auth = File('lib/services/auth_service.dart').readAsStringSync();
  final colored =
      File('lib/screens/read_mode/widgets/colored_text_widget.dart')
          .readAsStringSync();
  final storage = File('lib/services/reader_display_settings.dart').readAsStringSync();
  final textProvider = File('lib/providers/text_provider.dart').readAsStringSync();

  test('Hiểu tools do người dùng gập/mở, không tự ẩn theo timer', () {
    expect(understand, isNot(contains('AutoHideInfoBanner')));
    expect(understand, contains('understand_tools_expanded_v1'));
    expect(understandHeader, contains('onToggleExpanded'));
  });

  test('Tab Nghe nhớ trạng thái công cụ; thư viện full ẩn chrome nguồn', () {
    expect(shell, contains('listen_workspace_tools_expanded_v1'));
    expect(shell, contains('listenLibraryFull'));
    expect(shell, contains('if (!listenLibraryFull)'));
  });

  test('Sprint 1 UI compact — bỏ chồng thanh đáy, thống nhất MiniPlayer & bỏ prose thừa', () {
    final memoryScreen =
        File('lib/screens/memory_mode/memory_mode_screen.dart').readAsStringSync();
    final memoryTopBar =
        File('lib/screens/memory_mode/widgets/memory_top_bar.dart').readAsStringSync();
    final homeScreen =
        File('lib/screens/home/home_screen.dart').readAsStringSync();
    final writeScreen =
        File('lib/screens/read_mode/write_studio_screen.dart').readAsStringSync();
    final listenScreen =
        File('lib/screens/listen_mode/listen_mode_screen.dart').readAsStringSync();
    final shellSettings =
        File('lib/screens/settings/shell_ui_settings_screen.dart').readAsStringSync();

    // Không chồng MemoryBottomBar lên trên BottomNav của MainShell;
    // 3 chế độ ôn (SRS / Nhồi / Khó) nằm gọn trong MemoryTopBar.
    expect(memoryScreen, isNot(contains('MemoryBottomBar')));
    expect(memoryTopBar, contains('ReviewMode.spaced'));
    expect(memoryTopBar, contains('ReviewMode.cram'));
    expect(memoryTopBar, contains('ReviewMode.difficult'));

    // Thống nhất 1 MiniPlayer duy nhất ở MainShell, bỏ _GlobalMiniPlayer riêng ở Home.
    expect(homeScreen, isNot(contains('_GlobalMiniPlayer')));
    expect(shell, contains('if (_currentTab == _PrimaryTab.listen && _listenModeIndex == 0)'));

    // Tab Hiểu không render chồng 2 header (MainShell + UnderstandWorkspaceHeader).
    expect(shell, contains('showWorkspaceHeader: false'));
    expect(understandHeader, isNot(contains('Comprehension Workspace')));

    // Bỏ các câu hướng dẫn văn xuôi chiếm diện tích cố định.
    expect(listenScreen, isNot(contains('Kéo để')));
    expect(writeScreen, isNot(contains('_TipCard(')));
    expect(shellSettings, isNot(contains('Ưu tiên cho người dùng nâng cao')));
  });

  test('Sprint 2 UI — Calm Bento Home, thanh bài tập Viết 1 hàng & Quick Actions đóng tức thì', () {
    final homeScreen =
        File('lib/screens/home/home_screen.dart').readAsStringSync();
    final writeScreen =
        File('lib/screens/read_mode/write_studio_screen.dart').readAsStringSync();
    final writeWidgets =
        File('lib/screens/read_mode/write_studio_widgets.dart').readAsStringSync();
    final toolsOverlay =
        File('lib/screens/tools/tools_overlay_v2.dart').readAsStringSync();

    // Home bỏ HebbianInputCard trùng Mic với FAB, giữ I4U AI Chat + Studio submodes.
    expect(homeScreen, isNot(contains('HebbianInputCard(')));
    expect(homeScreen, contains("'I4U AI Chat'"));
    expect(homeScreen, contains('_StudioPillTile('));

    // WriteStudio dùng thanh cuộn ngang có icon thay cho lưới Wrap 2 cột.
    expect(writeScreen, isNot(contains('Widget _buildLineNavigator')));
    expect(writeWidgets, contains('final IconData icon;'));

    // ToolsOverlayV2 dùng PopScope + tìm kiếm + đóng nhanh không chờ stagger.
    expect(toolsOverlay, isNot(contains('WillPopScope(')));
    expect(toolsOverlay, contains('PopScope('));
    expect(toolsOverlay, contains('_buildSearchBar()'));

    // MainShell dùng vector _titleIcon thay cho chuỗi emoji tiêu đề.
    expect(shell, contains('IconData? get _titleIcon'));
    expect(shell, isNot(contains("'🎧 Nghe'")));
  });

  test('Sprint 3 Design System, >=11sp typography, >=44pt touch targets & non-destructive bubbles', () {
    final mainDart = File('lib/main.dart').readAsStringSync();
    final appColors = File('lib/core/theme/app_colors.dart').readAsStringSync();
    final appTypography =
        File('lib/core/theme/app_typography.dart').readAsStringSync();
    final appSpacing =
        File('lib/core/theme/app_spacing.dart').readAsStringSync();
    final collapsibleBar =
        File('lib/widgets/collapsible_action_bar.dart').readAsStringSync();
    final actionButton = File(
            'lib/widgets/workspace_navigation/workspace_action_button.dart')
        .readAsStringSync();
    final wordlistBubble = File(
            'lib/screens/tools/word_list/wordlist_bubble.dart')
        .readAsStringSync();
    final liveCaptionBubble =
        File('lib/features/cabin/widgets/live_caption_bubble.dart')
            .readAsStringSync();
    final miniPlayer =
        File('lib/screens/listen_mode/widgets/mini_player.dart')
            .readAsStringSync();
    final wordListScreen =
        File('lib/screens/tools/word_list/word_list_screen.dart')
            .readAsStringSync();

    // Design System tokens wired to ThemeData.
    expect(mainDart, contains('AppTheme.dark()'));
    expect(appColors, contains('bgBase'));
    expect(appColors, contains('surfaceElevated'));
    expect(appColors, contains('surfaceModal'));
    expect(appTypography, contains('minReadableSize = 11.0'));
    expect(appSpacing, contains('minTouchTarget = 44.0'));

    // >= 44pt touch targets on shared toolbars & action buttons.
    expect(collapsibleBar, contains('AppSpacing.minTouchTarget'));
    expect(actionButton, contains('AppSpacing.minTouchTarget'));

    // WordlistBubble: body tap expands/collapses; explicit 44pt stop button stops playback.
    expect(wordlistBubble, contains('_handleBodyTap'));
    expect(wordlistBubble, contains('wordlistBubbleStopButtonKey'));
    expect(wordlistBubble, contains('AppSpacing.minTouchTarget'));
    expect(wordlistBubble, isNot(contains('fontSize: 10')));

    // LiveCaptionBubble: localized fallback, >=11sp typography, 44pt close target.
    expect(liveCaptionBubble, contains("context.uiText('Đang nghe cabin...')"));
    expect(liveCaptionBubble, contains('AppSpacing.minTouchTarget'));
    expect(liveCaptionBubble, isNot(contains('fontSize: 9')));

    // MiniPlayer & WordListScreen: cleaned i18n leaks & micro-fonts.
    expect(miniPlayer, isNot(contains("'Select Mode'")));
    expect(miniPlayer, isNot(contains("'Phat Phap'")));
    expect(miniPlayer, isNot(contains('fontSize: 9')));
    expect(wordListScreen, isNot(contains("_menuItem('settings', Icons.tune, 'Options')")));
    expect(wordListScreen, isNot(contains('fontSize: 9')));
  });

  test('Sprint 4 repo-wide >=11sp floor, >=40pt icon targets, SafeArea sheets & localized tooltips/hints', () {
    final fontRe = RegExp(r'fontSize:\s*([0-9]+(?:\.[0-9]+)?)\b');
    final boxRe = RegExp(
      r'BoxConstraints\(\s*minWidth:\s*(\d+)\s*,\s*minHeight:\s*(\d+)\s*\)',
    );
    final viRe = RegExp(
      r'[ăâđêôơưáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵĂÂĐÊÔƠƯÁÀẢÃẠ]',
    );

    final subElevenFonts = <String>[];
    final tinyBoxes = <String>[];
    final unwrappedProps = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();

      for (final m in fontRe.allMatches(content)) {
        final v = double.parse(m.group(1)!);
        if (v < 11.0) {
          subElevenFonts.add('${entity.path}: ${m.group(0)}');
        }
      }

      for (final m in boxRe.allMatches(content)) {
        final w = int.parse(m.group(1)!);
        final h = int.parse(m.group(2)!);
        if ((w < 40 || h < 40) && !(w <= 22 && h <= 22)) {
          tinyBoxes.add('${entity.path}: ${w}x$h');
        }
      }

      for (final prop in const ['tooltip', 'labelText', 'hintText']) {
        final propRe = RegExp("\\b$prop:\\s*(['\"][^'\"\\n]+['\"])");
        for (final m in propRe.allMatches(content)) {
          if (viRe.hasMatch(m.group(1)!)) {
            unwrappedProps.add('${entity.path}: $prop: ${m.group(1)}');
          }
        }
      }
    }

    expect(subElevenFonts, isEmpty,
        reason: 'Repo-wide typography floor must stay >= 11sp');
    expect(tinyBoxes, isEmpty,
        reason: 'Interactive BoxConstraints must not shrink below 40pt');
    expect(unwrappedProps, isEmpty,
        reason: 'Vietnamese tooltip/labelText/hintText must use context.uiText');

    // Nền đến từ HỆ TOKEN, không vẽ tay — trên MainShell, HomeScreen,
    // Understand. Từ GLASS-TAB-003 có hai nguồn hợp lệ:
    //   AppColors.bgBase     — tĩnh, cho chỗ bắt buộc phải là hằng (`const`)
    //   AppSurfaceTone.base  — động, đổi theo mức đậm nền người dùng chọn
    // Pin chuỗi tuyệt đối `contains('AppColors.bgBase')` sẽ đỏ oan khi ai đó
    // đổi một bề mặt sang bản động — mà đó chính là điều ta MUỐN xảy ra.
    // Nên pin Ý ĐỊNH: một trong hai nguồn, và không được là mã màu trần.
    final homeScreen = File('lib/screens/home/home_screen.dart').readAsStringSync();
    final understandScreen =
        File('lib/screens/understand_mode/understand_mode_screen.dart')
            .readAsStringSync();
    bool usesSurface(String src, {required String token, required String tone}) =>
        src.contains('AppColors.$token') || src.contains('AppSurfaceTone.$tone');
    expect(usesSurface(shell, token: 'bgBase', tone: 'base'), isTrue,
        reason: 'MainShell phải lấy nền canvas từ hệ token');
    expect(usesSurface(shell, token: 'surfaceElevated', tone: 'elevated'), isTrue,
        reason: 'MainShell phải lấy nền elevated từ hệ token');
    expect(usesSurface(homeScreen, token: 'bgBase', tone: 'base'), isTrue,
        reason: 'HomeScreen phải lấy nền canvas từ hệ token');
    expect(usesSurface(understandScreen, token: 'surfaceElevated', tone: 'elevated'),
        isTrue, reason: 'Understand phải lấy nền elevated từ hệ token');
  });

  test('Read full library ẩn header nguồn, nhưng giữ affordance Công cụ đọc', () {
    expect(shell, contains('readLibraryFull'));
    expect(shell, contains('if (!readLibraryFull && _readModeIndex == 0)'));
    expect(read, contains("context.uiText('Công cụ đọc')"));
  });

  test('web sign-in dùng popup, không dùng redirect state/sessionStorage', () {
    expect(auth, contains('if (kIsWeb) return _signInWithGoogleWeb()'));
    expect(auth, contains('auth.signInWithPopup(provider)'));
  });

  test('từ đang chọn vẫn giữ màu grammar; tap nhanh phát âm và mở thông tin', () {
    expect(colored, contains('selected && grammarResolved == null'));
    expect(colored, contains('if (_range != null) _exitSelection(clearProvider: true)'));
    expect(colored, contains('_speak(index)'));
    expect(colored, contains('_openMiniPop(context, index)'));
  });

  test('mặc định Đọc là độ khó + chỉ màu chữ; nhãn mức độ có thể tắt', () {
    expect(textProvider, contains('ColorMode _colorMode = ColorMode.difficulty'));
    expect(storage, contains('WordColorStyle _wordColorStyle = WordColorStyle.textOnly'));
    expect(storage, contains('reader_show_color_mode_details'));
    expect(colored, contains('_colorModeDetailLabel(word, colorMode)'));
  });

  group('I4U Design 2 P0 — Tab Hiểu & Tab Nhớ chuẩn Apple HIG (PLAN-063 / ADR-0069)', () {
    test('Tab Hiểu: ẩn ShellMiniPlayer lặp, nối onLineLongPress, tạo LRC tại chỗ & thanh 5 điểm chạm tĩnh >= 44pt', () {
      final understandScreen =
          File('lib/screens/understand_mode/understand_mode_screen.dart')
              .readAsStringSync();
      final speedChip =
          File('lib/screens/understand_mode/widgets/speed_chip.dart')
              .readAsStringSync();

      expect(shell, contains('if (_currentTab == _PrimaryTab.understand)'));
      expect(shell, contains('showingUnderstandPlayer'));
      expect(understandScreen, contains('onLineLongPress:'));
      expect(understandScreen, contains('_loopSentenceFromLrcLine'));
      expect(understandScreen, contains("Key('understand-missing-lrc-view')"));
      expect(understandScreen, isNot(contains('Hãy tạo LRC từ Tab Nghe')));
      expect(understandScreen, contains("Key('understand-studio-5slot-bar')"));
      expect(understandScreen, contains("Key('understand-studio-ab-loop')"));
      expect(understandScreen, isNot(contains('scrollDirection: Axis.horizontal')));
      expect(speedChip, contains('BoxConstraints(minWidth: 44, minHeight: 44)'));
    });

    test('Tab Nhớ: tách loa từng thẻ khỏi Tự đọc toàn cục, nối lại 3 sheet mồ côi, Undo xóa & khử 0xFF0D0D1A', () {
      final topBar =
          File('lib/screens/memory_mode/widgets/memory_top_bar.dart')
              .readAsStringSync();
      final cardWidget =
          File('lib/screens/memory_mode/widgets/memory_card_widget.dart')
              .readAsStringSync();
      final gardenView =
          File('lib/screens/memory_mode/widgets/memory_garden_view.dart')
              .readAsStringSync();
      final listView =
          File('lib/screens/memory_mode/widgets/memory_list_view.dart')
              .readAsStringSync();
      final presenter =
          File('lib/screens/memory_mode/widgets/flashcard_presenter.dart')
              .readAsStringSync();
      final wordDetail =
          File('lib/screens/memory_mode/sheets/word_detail_sheet.dart')
              .readAsStringSync();
      final reviewSettings =
          File('lib/screens/memory_mode/sheets/review_settings_sheet.dart')
              .readAsStringSync();
      final statsSheet =
          File('lib/screens/memory_mode/sheets/memory_stats_sheet.dart')
              .readAsStringSync();
      final painter =
          File('lib/screens/memory_mode/painters/garden_painter.dart')
              .readAsStringSync();

      // Loa cục bộ trên từng thẻ gọi speakItem (ưu tiên đoạn cắt gốc + fallback speakOnce), còn công tắc toàn cục nằm ở TopBar.
      expect(cardWidget, contains('MemoryVocabAudio.instance.speakItem(item'));
      expect(cardWidget, isNot(contains('MemoryVocabAudio.instance.toggleFor')));
      expect(topBar, contains("Key('memory-top-auto-read')"));
      expect(topBar, contains("Key('memory-top-review-settings')"));
      expect(topBar, contains("Key('memory-top-stats')"));

      // Cả 3 sheet mồ côi đã được nối sống lại + Undo khi xóa + lưới O(N).
      expect(gardenView, contains('buildAdaptiveGardenRows(items)'));
      expect(gardenView, isNot(contains('_DueIndicator')));
      expect(gardenView, contains('WordDetailSheet.show('));
      expect(gardenView, contains('controller.restoreItem('));
      expect(listView, contains('WordDetailSheet.show('));
      expect(listView, contains('controller.restoreItem('));
      expect(presenter, contains("Key('memory-review-settings')"));
      expect(presenter, contains('showMeaningFirst: controller.showMeaningFirst'));

      // Toàn bộ memory_mode đã khử mã màu nền tím đen 0xFF0D0D1A cũ.
      for (final src in [wordDetail, reviewSettings, statsSheet, painter]) {
        expect(src, isNot(contains('0xFF0D0D1A')));
      }
    });

    test('Quy tắc vàng #5 — toàn bộ chuỗi mới của Design 2 P0 phủ đủ 8 ngôn ngữ ưu tiên', () {
      const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];
      const keys = [
        'Hạt giống',
        'Hoa',
        'Ôn nhanh',
        'Lặp lại ngắt quãng',
        'Tắt tự đọc từ vựng',
        'Bật tự đọc từ vựng',
        'Chế độ Vườn',
        'Chế độ Danh sách',
        'Đã xóa "{value0}" khỏi vườn',
        'Thêm âm thanh',
        'Thêm văn bản',
        'Văn bản chưa có mốc thời gian (LRC)',
        'Đã lặp câu đã chọn',
        'Tua lùi 10 giây',
        'Tua tới 10 giây',
        'Cách đặt lặp A–B',
        'Nhấn giữ câu muốn lặp',
      ];
      for (final key in keys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: 'Thiếu pack cho "$key"');
        for (final locale in locales) {
          expect(
            (entry![locale] ?? '').trim().isNotEmpty,
            isTrue,
            reason: '"$key" thiếu locale $locale',
          );
        }
      }
      expect(
        AppUITranslations.translate('Đã xóa "serenity" khỏi vườn', 'en'),
        'Removed "serenity" from garden',
      );
      expect(
        AppUITranslations.translate('sau 5 ngày', 'en'),
        'in 5 days',
      );
    });
  });

  group('ADR-0069 / PLAN-063 — Gói P1 (Tab Hiểu & Tab Nhớ)', () {
    testWidgets('P1.2: RememberSanctuaryBar chuyển 3 ngăn mượt mà và không tràn ở bề rộng 320dp', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var current = RememberSanctuarySegment.words;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return RememberSanctuaryBar(
                  selected: current,
                  wordsCount: 42,
                  reciteCount: 7,
                  soundCount: 15,
                  onSelected: (next) => setState(() => current = next),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(rememberSanctuaryBarKey), findsOneWidget);
      expect(find.byKey(rememberSanctuaryWordsKey), findsOneWidget);
      expect(find.byKey(rememberSanctuaryReciteKey), findsOneWidget);
      expect(find.byKey(rememberSanctuarySoundKey), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(rememberSanctuaryReciteKey));
      await tester.pump();
      expect(current, RememberSanctuarySegment.learnByHeart);

      await tester.tap(find.byKey(rememberSanctuarySoundKey));
      await tester.pump();
      expect(current, RememberSanctuarySegment.soundGlossary);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    test('P1.1 / P1.2 / P1.3: nối cầu đồng bộ Vocabulary⇄Memory, 3 ngăn Sanctuary & cổng đa phương thức Tab Hiểu', () {
      final rememberWorkspace =
          File('lib/screens/memory_mode/remember_workspace_screen.dart')
              .readAsStringSync();
      final memoryScreen =
          File('lib/screens/memory_mode/memory_mode_screen.dart')
              .readAsStringSync();
      final memoryController =
          File('lib/screens/memory_mode/controllers/memory_controller.dart')
              .readAsStringSync();
      final understandScreen =
          File('lib/screens/understand_mode/understand_mode_screen.dart')
              .readAsStringSync();
      final aiLauncher =
          File('lib/screens/understand_mode/services/understand_ai_coach_launcher.dart')
              .readAsStringSync();

      // P1.1: Đồng bộ hai chiều + một nguồn sự thật cho dueCount trên MainShell & RememberWorkspace.
      expect(memoryController, contains('int syncWithVocabulary('));
      expect(memoryController, contains('VocabularyBridge.syncDetailsForWord('));
      expect(memoryScreen, contains('controller.syncWithVocabulary('));
      expect(rememberWorkspace, contains('computeUnifiedRememberCounts('));
      expect(shell, contains('computeUnifiedRememberCounts('));

      // P1.2: Không gian 3 ngăn nhúng trực tiếp không đẻ thêm AppBar lồng nhau.
      expect(rememberWorkspace, contains('RememberSanctuaryBar('));
      expect(rememberWorkspace, contains('LearnByHeartHubScreen(embedded: true)'));
      expect(rememberWorkspace, contains('SoundListScreen(embedded: true)'));

      // P1.3: Mở khóa Tab Hiểu cho cả Text-only lẫn Audio-only + fallback AI Coach.
      expect(understandScreen, contains('resolveUnderstandInputMode('));
      expect(understandScreen, contains("Key('understand-text-only-view')"));
      expect(understandScreen, contains("Key('understand-audio-only-cta')"));
      expect(understandScreen, contains("Key('understand-text-only-shadowing-picker')"));
      expect(aiLauncher, contains('resolveUnderstandAiLines('));
    });

    test('Quy tắc vàng #5 — toàn bộ chuỗi mới của Design 2 P1 phủ đủ 8 ngôn ngữ ưu tiên', () {
      const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];
      const keys = [
        'Từ & Khái niệm',
        'Thuộc lòng',
        'Âm mục',
        'Đang học từ văn bản (chưa có âm thanh)',
        'Đọc câu đang chọn',
        'Nghe TTS',
        'Đã mở âm thanh — chưa có văn bản',
        'Tạo phụ đề tự động bằng AI hoặc nạp tệp văn bản để đồng bộ từng câu ngay tại đây',
        'Chọn câu văn bản để luyện phát âm (mẫu TTS)',
      ];
      for (final key in keys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: 'Thiếu pack cho "$key"');
        for (final locale in locales) {
          expect(
            (entry![locale] ?? '').trim().isNotEmpty,
            isTrue,
            reason: '"$key" thiếu locale $locale',
          );
        }
      }
      expect(
        AppUITranslations.translate('Từ & Khái niệm', 'en'),
        'Words & Concepts',
      );
      expect(
        AppUITranslations.translate('Nghe TTS', 'ja'),
        'TTS再生',
      );
    });
  });

  group('ADR-0069 / PLAN-063 — Gói P2 (Inline Sentence Inspector & Native Audio Clips)', () {
    test('P2.1 & P2.2: nối InlineSentenceInspector trong Tab Hiểu (0% xung đột karaoke_*) + phát đoạn cắt gốc & mở nguồn 1 chạm trên Thẻ Nhớ', () {
      final understandScreen =
          File('lib/screens/understand_mode/understand_mode_screen.dart')
              .readAsStringSync();
      final inspector =
          File('lib/screens/understand_mode/widgets/inline_sentence_inspector.dart')
              .readAsStringSync();
      final wordDetail =
          File('lib/screens/memory_mode/sheets/word_detail_sheet.dart')
              .readAsStringSync();
      final presenter =
          File('lib/screens/memory_mode/widgets/flashcard_presenter.dart')
              .readAsStringSync();
      final audioService =
          File('lib/screens/memory_mode/services/memory_vocab_audio.dart')
              .readAsStringSync();
      final launcher =
          File('lib/screens/memory_mode/services/memory_source_launcher.dart')
              .readAsStringSync();

      // P2.1: Inline Sentence Inspector neo gọn trong understand_mode.
      expect(understandScreen, contains('InlineSentenceInspector('));
      expect(understandScreen, contains("Key('understand-toggle-inspector')"));
      expect(inspector, contains("Key('understand-inline-inspector')"));
      expect(inspector, contains("Key('understand-inspector-plant-word')"));
      expect(inspector, contains('StructureSection('));

      // P2.2: Ưu tiên phát đoạn cắt gốc [audioStart..audioEnd] + fallback BCP-47 TTS + 1-tap reopen.
      expect(audioService, contains('Future<bool> speakItem('));
      expect(audioService, contains('resolveBcp47LanguageTag('));
      expect(wordDetail, contains("Key('memory-detail-play-clip')"));
      expect(wordDetail, contains("Key('memory-detail-open-source')"));
      expect(presenter, contains("Key('memory-flashcard-play-clip')"));
      expect(presenter, contains("Key('memory-flashcard-open-source')"));
      expect(launcher, contains('ShellNavigationRequest.openUnderstand()'));
    });

    test('Quy tắc vàng #5 — toàn bộ chuỗi mới của Design 2 P2 phủ đủ 8 ngôn ngữ ưu tiên', () {
      const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];
      const keys = [
        'Nghe câu gốc',
        'Đọc TTS',
        'Mở đoạn nghe',
        'Mở nguồn Tipiṭaka',
        'Giải phẫu câu',
        'Từ & Cụm',
        'Ngữ pháp',
        'Hỏi Sara',
        'Gieo vào Vườn Nhớ',
        'Gieo cả câu',
        'Đã gieo vào Vườn Nhớ kèm ngữ cảnh câu',
        'Giải thích tại chỗ',
        'Mở hội thoại đầy đủ',
      ];
      for (final key in keys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: 'Thiếu pack cho "$key"');
        for (final locale in locales) {
          expect(
            (entry![locale] ?? '').trim().isNotEmpty,
            isTrue,
            reason: '"$key" thiếu locale $locale',
          );
        }
      }
      expect(
        AppUITranslations.translate('Giải phẫu câu', 'en'),
        'Sentence Inspector',
      );
      expect(
        AppUITranslations.translate('Nghe câu gốc', 'ja'),
        '元の音声クリップを再生',
      );
    });

    test('Real-device polish: _SpeedPanel không lồng scroll kép, Tab Hiểu bù đáy extendBody & MascotBubble nổi trên nav', () {
      final listenScreen =
          File('lib/screens/listen_mode/listen_mode_screen.dart')
              .readAsStringSync();
      final speedControl =
          File('lib/widgets/speed_control.dart').readAsStringSync();
      final understandScreen =
          File('lib/screens/understand_mode/understand_mode_screen.dart')
              .readAsStringSync();
      final mascotVis =
          File('lib/features/mascot/mascot_bubble_visibility.dart')
              .readAsStringSync();

      // 1. Tab Nghe: _SpeedPanel không tự bọc SingleChildScrollView lần 2 bên
      // trong _buildInlinePanel, đảm bảo cuộn tới đủ 2 hàng Fast & Ultra Fast (1.5x -> 10.0x).
      final speedPanelStart = listenScreen.indexOf('class _SpeedPanel');
      final speedPanelEnd = listenScreen.indexOf('class _SleepPanel');
      expect(speedPanelStart, greaterThan(-1));
      expect(speedPanelEnd, greaterThan(speedPanelStart));
      final speedPanelBlock =
          listenScreen.substring(speedPanelStart, speedPanelEnd);
      expect(speedPanelBlock, contains('return const SpeedControlWidget();'));
      expect(speedPanelBlock, isNot(contains('SingleChildScrollView(')));
      expect(speedControl, contains("'Fast'"));
      expect(speedControl, contains("'Ultra Fast'"));
      expect(speedControl, contains('[4.0, 5.0, 6.0, 8.0, 10.0]'));

      // 2. Tab Hiểu: bù khoảng đáy _effectiveBottomSafeInset cho cả 4 nhánh
      // (Guide, Sync 5-slot, Text-only, Shadowing) + giới hạn chiều cao Inspector.
      expect(understandScreen, contains('double _effectiveBottomSafeInset('));
      expect(understandScreen, contains('maxHeight: inspectorMaxH'));

      // 3. Linh vật Sara mặc định bật (true) và neo trên vùng bottomNavigationBar.
      expect(mascotVis, contains('bool _visible = true;'));
      expect(shell, contains('MediaQuery.paddingOf(bodyContext).bottom'));
      expect(shell, contains('bottom: mascotBottom'));
    });
  });
}
