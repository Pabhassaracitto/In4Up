// test/files/home_widgets_test.dart — PLAN-050 · ADR-0040
//
// Bộ kiểm thử tự động cho hệ thống Home Screen Widgets, App Icon Shortcuts,
// Quick Settings Tiles và Bộ định tuyến hành động 1-chạm (`in4up://action|nav`).
//
// Đặt trong `test/files/` để cổng CI `app_analyze.yml` (`flutter test test/files`)
// luôn chạy tự động trên mọi lần đẩy nhánh `arena/**`.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/services/dict_deep_link.dart';
import 'package:in4up/features/home_widgets/models/widget_action_link.dart';
import 'package:in4up/features/home_widgets/models/widget_quick_action.dart';
import 'package:in4up/features/home_widgets/models/widget_snapshot.dart';
import 'package:in4up/features/home_widgets/models/widget_srs_journal.dart';
import 'package:in4up/features/home_widgets/services/home_widget_bridge.dart';
import 'package:in4up/features/home_widgets/services/spotlight_selector.dart';
import 'package:in4up/features/home_widgets/services/widget_action_router.dart';
import 'package:in4up/features/home_widgets/services/widget_snapshot_builder.dart';
import 'package:in4up/features/home_widgets/services/widget_srs_reconciler.dart';
import 'package:in4up/models/learning_activity.dart';
import 'package:in4up/models/skill_review_data.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';

class _FakeWidgetActionHost implements WidgetActionHost {
  bool ready = true;
  final List<WidgetActionRequest> received = <WidgetActionRequest>[];

  @override
  bool get isReady => ready;

  @override
  Future<void> dispatchWidgetAction(WidgetActionRequest request) async {
    received.add(request);
  }
}

// Bộ ký tự CHỈ tồn tại trong tiếng Việt (khớp `locale_chrome_no_vietnamese_test.dart`
// và `tool/lang_ui_inventory.py`), không bắt nhầm dấu tiếng Pháp (`Compréhension`).
final RegExp _vietnameseDiacriticRegex = RegExp(
  r'[đĐơƠưƯảạằắẳẵặầấẩẫậẻẽẹềếểễệỉĩịỏọồốổỗộờớởỡợủũụừứửữựỳỷỹỵ]',
);

LearningStreakSnapshot _sampleStreak({
  int streak = 7,
  bool activeToday = true,
}) {
  final days = <LearningDayActivity>[
    LearningDayActivity(
      dayKey: '2026-11-19',
      counts: const <LearningActivityKind, int>{
        LearningActivityKind.vocabulary: 3,
      },
    ),
    LearningDayActivity(
      dayKey: '2026-11-20',
    ),
    LearningDayActivity(
      dayKey: '2026-11-21',
      counts: const <LearningActivityKind, int>{
        LearningActivityKind.readingMinutes: 10,
      },
    ),
    LearningDayActivity(
      dayKey: '2026-11-22',
      counts: const <LearningActivityKind, int>{
        LearningActivityKind.shadowing: 4,
      },
    ),
    LearningDayActivity(
      dayKey: '2026-11-23',
      counts: const <LearningActivityKind, int>{
        LearningActivityKind.learnByHeart: 5,
      },
    ),
    LearningDayActivity(
      dayKey: '2026-11-24',
      counts: const <LearningActivityKind, int>{
        LearningActivityKind.readingMinutes: 15,
      },
    ),
    LearningDayActivity(
      dayKey: '2026-11-25',
      counts: const <LearningActivityKind, int>{
        LearningActivityKind.readingMinutes: 18,
        LearningActivityKind.vocabulary: 6,
      },
    ),
  ];
  return LearningStreakSnapshot(
    streak: streak,
    activeToday: activeToday,
    today: activeToday ? days.last : LearningDayActivity.empty('2026-11-25'),
    recentDays: days,
  );
}

void main() {
  group('PLAN-050 · WidgetActionDeepLink URI parser & security', () {
    test('parses all 1-tap actions and query flags across schemes', () {
      final dictBlank = WidgetActionDeepLink.parse('in4up://dict');
      expect(dictBlank?.kind, WidgetActionKind.dictSearch);
      expect(dictBlank?.autoFocus, isTrue);

      final voice = WidgetActionDeepLink.parse(
        'in4up://action/voice_capture?autostart=1&src=widget',
      );
      expect(voice?.kind, WidgetActionKind.voiceCapture);
      expect(voice?.autoStart, isTrue);
      expect(voice?.source, 'widget');

      final ocr = WidgetActionDeepLink.parse('i4u://action/ocr_scan?src=qs');
      expect(ocr?.kind, WidgetActionKind.ocrScan);
      expect(ocr?.source, 'qs');

      final screenTranslate = WidgetActionDeepLink.parse(
        'in4up://action/screen_translate?src=qs_tile',
      );
      expect(screenTranslate?.kind, WidgetActionKind.screenTranslate);

      final reviewLhb = WidgetActionDeepLink.parse(
        'in4up://action/review_due?mode=lhb&src=widget',
      );
      expect(reviewLhb?.kind, WidgetActionKind.reviewDue);
      expect(reviewLhb?.reviewMode, WidgetReviewMode.learnByHeart);

      final resumeListen = WidgetActionDeepLink.parse(
        'https://in4up.app/action/resume_listen?autoplay=1&src=widget',
      );
      expect(resumeListen?.kind, WidgetActionKind.resumeListen);
      expect(resumeListen?.autoPlay, isTrue);

      final resumeRead = WidgetActionDeepLink.parse(
        'in4up://action/resume_read?src=widget',
      );
      expect(resumeRead?.kind, WidgetActionKind.resumeRead);

      final settings = WidgetActionDeepLink.parse(
        'in4up://action/widget_settings',
      );
      expect(settings?.kind, WidgetActionKind.widgetSettings);

      // §6 (owner 2026-11-24) — «+ Từ» trên widget: mở ô nhập từ, có thể kèm
      // sẵn từ khi đến từ "Chia sẻ tới In4Up".
      final addBlank = WidgetActionDeepLink.parse(
        'in4up://action/add_word?src=widget',
      );
      expect(addBlank?.kind, WidgetActionKind.addWord);
      expect(addBlank?.wordHint, isNull);

      final addWord = WidgetActionDeepLink.parse(
        'in4up://action/add_word?w=mindfulness&src=share',
      );
      expect(addWord?.kind, WidgetActionKind.addWord);
      expect(addWord?.wordHint, 'mindfulness');
      expect(addWord?.source, 'share');
    });

    test('§6 — hai từ khác nhau trong cùng một giây KHÔNG bị nuốt', () {
      // `dedupSignature` từng thiếu `wordHint`; thêm hai từ liên tiếp sẽ mất
      // từ thứ hai. Test khoá lại đúng lỗi đó.
      final a = WidgetActionDeepLink.parse('in4up://action/add_word?w=alpha');
      final b = WidgetActionDeepLink.parse('in4up://action/add_word?w=beta');
      expect(a, isNotNull);
      expect(b, isNotNull);
      expect(a!.dedupSignature, isNot(b!.dedupSignature));
    });

    test('parses studio navigation targets and rejects unknown targets', () {
      for (final target in WidgetStudioTarget.values) {
        final req = WidgetActionDeepLink.parse(
          'in4up://nav/studio?target=${target.wireName}&src=widget',
        );
        expect(req?.kind, WidgetActionKind.openStudio);
        expect(req?.studioTarget, target);
      }

      expect(
        WidgetActionDeepLink.parse('in4up://nav/studio?target=root_shell_exec'),
        isNull,
      );
      expect(
        WidgetActionDeepLink.parse('in4up://action/delete_all_files'),
        isNull,
      );
      expect(
        WidgetActionDeepLink.parse('in4up://action/${'a' * 600}'),
        isNull,
      );
    });

    test('preserves 100% compatibility with DictDeepLink word & file URIs', () {
      // Explicit word query must NOT be intercepted by WidgetActionDeepLink.
      expect(
        WidgetActionDeepLink.parse('in4up://dict?w=mindfulness'),
        isNull,
      );
      expect(
        DictDeepLink.parse('in4up://dict?w=mindfulness')?.value,
        'mindfulness',
      );

      // Explicit file open URI must NOT be intercepted by WidgetActionDeepLink.
      expect(
        WidgetActionDeepLink.parse('in4up://open?path=/storage/book.pdf'),
        isNull,
      );
      expect(
        DictDeepLink.parse('in4up://open?path=/storage/book.pdf')?.kind,
        DictDeepLinkKind.file,
      );
    });
  });

  group('PLAN-050 · WidgetActionRouter cold-start queue & dedup', () {
    test('queues cold-start actions before host attaches and suppresses duplicates', () async {
      var now = DateTime.utc(2026, 11, 25, 10, 0, 0);
      final router = WidgetActionRouter(clock: () => now);
      final host = _FakeWidgetActionHost()..ready = false;

      expect(
        router.tryHandleRawUri('in4up://action/voice_capture?autostart=1'),
        isTrue,
      );
      // Duplicate intent within 300ms (e.g. launcher + onNewIntent double fire)
      now = now.add(const Duration(milliseconds: 300));
      expect(
        router.tryHandleRawUri('in4up://action/voice_capture?autostart=1'),
        isTrue,
      );
      expect(router.pendingCount, 1);

      // Distinct action queued right behind it
      expect(router.tryHandleRawUri('in4up://action/ocr_scan'), isTrue);
      expect(router.pendingCount, 2);

      // Attach ready host → drains in exact FIFO order
      host.ready = true;
      router.attachHost(host);
      await Future<void>.delayed(Duration.zero);

      expect(host.received.length, 2);
      expect(host.received[0].kind, WidgetActionKind.voiceCapture);
      expect(host.received[1].kind, WidgetActionKind.ocrScan);

      // Tapping same button 2 seconds later is allowed again
      now = now.add(const Duration(seconds: 2));
      router.tryHandleRawUri('in4up://action/voice_capture?autostart=1');
      await Future<void>.delayed(Duration.zero);
      expect(host.received.length, 3);
    });
  });

  group('PLAN-050 · Quick Bar customization & platform fallback', () {
    test('normalizes 3 quick bar slots and filters Android-only Screen Translate on iOS/Desktop', () {
      final androidDefaults = WidgetQuickActionId.defaultQuickBarSlots(
        isAndroid: true,
      );
      expect(androidDefaults, <WidgetQuickActionId>[
        WidgetQuickActionId.voiceCapture,
        WidgetQuickActionId.ocrScan,
        WidgetQuickActionId.screenTranslate,
      ]);

      final nonAndroidNormalized = WidgetQuickActionId.normalizeSlots(
        const <String>['voice_capture', 'screen_translate'],
        isAndroid: false,
      );
      expect(nonAndroidNormalized.length, 3);
      expect(
        nonAndroidNormalized.contains(WidgetQuickActionId.screenTranslate),
        isFalse,
      );
      expect(
        nonAndroidNormalized.contains(WidgetQuickActionId.aiChat),
        isTrue,
      );
    });
  });

  group('PLAN-050 · WidgetSnapshotBuilder (SM-2 3-skill rule, <8KB cap, Rule #5 i18n)', () {
    test('keeps 3 SM-2 skills strictly separate and enforces < 8 KB JSON budget', () {
      final heavyWords = List<WordEntry>.generate(
        25,
        (index) => WordEntry(
          id: 'word_$index',
          word: 'sati_$index',
          phonetic: 'ˈsʌti',
          meaning: 'Chánh niệm tỉnh giác sâu sắc ' * 12,
          example: 'Satiปัฏฐาน 4 — câu ví dụ rất dài để thử giới hạn bộ nhớ ' * 10,
          understand: 0.2,
          listen: 0.65,
          read: 0.95,
        ),
      );

      final snapshot = WidgetSnapshotBuilder.build(
        localeCode: 'vi',
        streakSnapshot: _sampleStreak(),
        dueWords: heavyWords,
        fallbackWords: heavyWords,
        dueLhbCount: 3,
        listenSource: const WidgetListenSourceInput(
          title: 'Pháp thoại Buổi Sáng',
          position: Duration(minutes: 12, seconds: 34),
          duration: Duration(minutes: 45),
          isPlaying: true,
        ),
        readSource: const WidgetReadSourceInput(
          title: 'Nikaya_Tap_1.pdf',
          currentUnit: 42,
          totalUnits: 320,
          isPdf: true,
        ),
        isAndroid: true,
        nowEpochMs: 1764064800000,
      );

      expect(snapshot.labels.spotlightHeader, 'TỪ VỰNG NỔI BẬT');
      final encoded = snapshot.toEncodedJson();
      final utf8Bytes = utf8.encode(encoded);
      expect(utf8Bytes.length, lessThanOrEqualTo(WidgetSnapshot.maxEncodedBytes));

      final decoded = WidgetSnapshot.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );
      expect(decoded.srs.dueVocabCount, 25);
      expect(decoded.srs.dueLhbCount, 3);
      expect(decoded.srs.deck, isNotEmpty);

      // Golden Rule #2: 3 skills remain distinct (0.2 vs 0.65 vs 0.95)!
      final firstCard = decoded.srs.deck.first;
      expect(firstCard.understandScore, closeTo(0.2, 0.001));
      expect(firstCard.listenScore, closeTo(0.65, 0.001));
      expect(firstCard.readScore, closeTo(0.95, 0.001));
      expect(firstCard.understandDots, 1);
      expect(firstCard.listenDots, 2);
      expect(firstCard.readDots, 3);
    });

    test('Rule #5: zero Vietnamese chrome leak across all priority & fallback non-vi locales', () {
      const localesToVerify = <String>[
        'en',
        'hi',
        'zh',
        'zh_TW',
        'si',
        'my',
        'th',
        'ja',
        'fr',
        'de',
      ];

      final userCard = WordEntry(
        id: 'u1',
        word: 'impermanence',
        meaning: 'vô thường (ghi chú riêng của người dùng)',
        understand: 0.8,
        listen: 0.4,
        read: 0.1,
      );

      for (final locale in localesToVerify) {
        final snap = WidgetSnapshotBuilder.build(
          localeCode: locale,
          streakSnapshot: _sampleStreak(),
          dueWords: <WordEntry>[userCard],
          fallbackWords: <WordEntry>[userCard],
          dueLhbCount: 2,
          listenSource: const WidgetListenSourceInput(
            title: 'Morning Audio',
            isPlaying: false,
          ),
          readSource: const WidgetReadSourceInput(
            title: 'Book.pdf',
            currentUnit: 12,
            totalUnits: 100,
            isPdf: true,
          ),
          isAndroid: true,
          nowEpochMs: 1764064800000,
        );

        final chromeValues = <String>[
          snap.labels.searchHint,
          snap.labels.continueHeader,
          snap.labels.continueEmptyHint,
          snap.labels.openReadLabel,
          snap.labels.openListenLabel,
          snap.labels.gardenHeader,
          snap.labels.srsEmptyHint,
          snap.labels.flipShowLabel,
          snap.labels.flipHideLabel,
          snap.labels.nextCardLabel,
          snap.labels.reviewNowLabel,
          snap.labels.streakHeader,
          snap.labels.skillUnderstand,
          snap.labels.skillListen,
          snap.labels.skillRead,
          snap.labels.dueCountBadge,
          snap.labels.rateAgainLabel,
          snap.labels.rateSeenNextLabel,
          snap.labels.rateLaterLabel,
          snap.labels.rateMasteredLabel,
          snap.labels.undoLabel,
          snap.labels.tapToFlipHint,
          snap.labels.dueUnitLabel,
          snap.labels.allDoneBadge,
          snap.labels.spotlightHeader,
          snap.labels.spotlightEmptyHint,
          snap.labels.spotlightReasonLapse,
          snap.labels.spotlightReasonFresh,
          snap.labels.spotlightReasonFading,
          snap.labels.spotlightNextLabel,
          snap.streak.headline,
          snap.streak.todaySummary,
          snap.streak.weekWindowSummary,
          snap.streak.ctaLabel,
          snap.resume.listen!.subtitle,
          snap.resume.read!.subtitle,
          for (final slot in snap.quickSlots) slot.label,
          for (final sp in snap.spotlight) sp.reasonLabel,
        ];

        for (final value in chromeValues) {
          expect(
            _vietnameseDiacriticRegex.hasMatch(value),
            isFalse,
            reason: 'Locale "$locale" leaked Vietnamese chrome: "$value"',
          );
        }

        // User-owned vocabulary meaning MUST stay untouched!
        expect(
          snap.srs.deck.first.meaning,
          'vô thường (ghi chú riêng của người dùng)',
        );
      }
    });
  });

  group('PLAN-050 · Native Android/iOS manifest, RemoteViews & i18n resource gates', () {
    test('AndroidManifest, RemoteViews XMLs, strings_widgets.xml and iOS shortcuts satisfy all safety contracts', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('com.in4up.widgets.QuickBarWidgetProvider'));
      expect(
        manifest,
        contains('com.in4up.widgets.ContinueLearningWidgetProvider'),
      );
      expect(manifest, contains('com.in4up.widgets.FlashcardSrsWidgetProvider'));
      expect(manifest, contains('com.in4up.widgets.StreakPulseWidgetProvider'));
      expect(manifest, contains('com.in4up.widgets.WordSpotlightWidgetProvider'));
      expect(manifest, contains('com.in4up.widgets.ACTION_GRADE_AGAIN'));
      expect(manifest, contains('com.in4up.widgets.ACTION_GRADE_LATER'));
      expect(manifest, contains('com.in4up.widgets.ACTION_GRADE_MASTERED'));
      expect(manifest, contains('com.in4up.widgets.ACTION_UNDO_GRADE'));
      expect(manifest, contains('com.in4up.widgets.ACTION_SPOTLIGHT_NEXT'));
      expect(manifest, contains('com.in4up.widgets.ACTION_SPOTLIGHT_MASTERED'));
      expect(manifest, contains('com.in4up.widgets.ScreenTranslateTileService'));
      expect(manifest, contains('com.in4up.widgets.VoiceCaptureTileService'));
      expect(manifest, contains('android:resource="@xml/shortcuts"'));
      expect(manifest, contains('android:host="action"'));
      expect(manifest, contains('android:host="nav"'));

      // Default Android values/strings_widgets.xml MUST be English (zero Vietnamese)
      final defaultStrings = File(
        'android/app/src/main/res/values/strings_widgets.xml',
      ).readAsStringSync();
      expect(_vietnameseDiacriticRegex.hasMatch(defaultStrings), isFalse);

      // RemoteViews layouts MUST NOT use bare <View> (API 31+ only) or app:* namespace
      final layoutFiles = <String>[
        'android/app/src/main/res/layout/widget_quick_bar.xml',
        'android/app/src/main/res/layout/widget_continue_learning.xml',
        'android/app/src/main/res/layout/widget_flashcard_srs.xml',
        'android/app/src/main/res/layout/widget_streak_pulse.xml',
        'android/app/src/main/res/layout/widget_word_spotlight.xml',
      ];
      for (final path in layoutFiles) {
        final xml = File(path).readAsStringSync();
        expect(
          RegExp(r'<\s*View\b').hasMatch(xml),
          isFalse,
          reason: '$path must not use bare <View> in RemoteViews (minSdk 24)',
        );
        expect(
          xml.contains('xmlns:app=') || xml.contains('app:'),
          isFalse,
          reason: '$path must not use AppCompat app:* attributes in RemoteViews',
        );
      }

      // iOS Info.plist & AppDelegate.swift declare Home Screen Quick Actions
      final iosPlist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(iosPlist, contains('UIApplicationShortcutItems'));
      expect(iosPlist, contains('com.in4up.shortcut.dict_search'));

      final iosDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(iosDelegate, contains('performActionFor shortcutItem'));
      expect(iosDelegate, contains('"in4up/home_widget"'));
      expect(iosDelegate, contains('WidgetCenter.shared.reloadAllTimelines()'));
    });

    test('P4: resource-level pinning & tool shortcut deep links parse safely and reject path traversal', () {
      final readPin = WidgetActionDeepLink.parse(
        'in4up://action/resume_read?id=doc_8f14e45fceea167a&src=pin_doc',
      );
      expect(readPin, isNotNull);
      expect(readPin!.kind, WidgetActionKind.resumeRead);
      expect(readPin.resourceId, 'doc_8f14e45fceea167a');
      expect(readPin.source, 'pin_doc');

      final audioPin = WidgetActionDeepLink.parse(
        'in4up://action/resume_listen?id=audio_098f6bcd4621&autoplay=1&src=pin_audio',
      );
      expect(audioPin, isNotNull);
      expect(audioPin!.kind, WidgetActionKind.resumeListen);
      expect(audioPin.resourceId, 'audio_098f6bcd4621');
      expect(audioPin.autoPlay, isTrue);

      // Path traversal or slash injection in `id` must be stripped to null
      final traversal = WidgetActionDeepLink.parse(
        'in4up://action/resume_read?id=../../etc/passwd',
      );
      expect(traversal, isNotNull);
      expect(traversal!.resourceId, isNull);

      // Every whitelisted tool in ToolsOverlayV2 maps to a valid 1-tap deep link
      for (final toolId in WidgetActionDeepLink.allowedToolIds) {
        final spec = HomeWidgetBridge.shortcutSpecForToolId(toolId);
        expect(spec, isNotNull, reason: 'Missing shortcut spec for $toolId');
        final parsed = WidgetActionDeepLink.parse(spec!.deepLink);
        expect(
          parsed,
          isNotNull,
          reason: 'Tool $toolId produced unparseable deep link ${spec.deepLink}',
        );
      }

      // Unknown / injected tool IDs must be rejected
      expect(
        WidgetActionDeepLink.parse('in4up://action/tool?id=arbitrary_exec'),
        isNull,
      );
      expect(HomeWidgetBridge.shortcutSpecForToolId('arbitrary_exec'), isNull);
    });

    test('P4: iOS WidgetKit extension target, pbxproj UUID graph, App Group entitlements & Swift contracts are valid', () {
      final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      expect(pbx, contains('In4UpWidgetsExtension.appex'));
      expect(pbx, contains('PRODUCT_BUNDLE_IDENTIFIER = com.in4up.In4UpWidgets;'));
      expect(pbx, contains('dstSubfolderSpec = 13;'));
      expect(pbx, contains('AppIntents.framework in Frameworks'));
      expect(pbx, contains('ATTRIBUTES = (Weak, );'));

      // Verify zero dangling 24-hex PBX UUID references in project.pbxproj
      final definedMatches = RegExp(
        r'^\t\t([0-9A-F]{24})\b(?:\s*/\*.*?\*/)?\s*=\s*\{',
        multiLine: true,
      ).allMatches(pbx);
      final definedIds = definedMatches.map((m) => m.group(1)!).toSet();
      expect(
        definedIds.length,
        definedMatches.length,
        reason: 'Duplicate 24-hex PBX UUIDs in project.pbxproj',
      );
      final referencedIds = RegExp(r'\b([0-9A-F]{24})\b')
          .allMatches(pbx)
          .map((m) => m.group(1)!)
          .toSet();
      expect(referencedIds.difference(definedIds), isEmpty);

      // Entitlements & WidgetKit Info.plist
      final runnerEnt = File('ios/Runner/Runner.entitlements').readAsStringSync();
      final widgetEnt =
          File('ios/In4UpWidgets/In4UpWidgets.entitlements').readAsStringSync();
      expect(runnerEnt, contains('group.com.in4up.shared'));
      expect(widgetEnt, contains('group.com.in4up.shared'));

      final widgetPlist = File('ios/In4UpWidgets/Info.plist').readAsStringSync();
      expect(widgetPlist, contains('com.apple.widgetkit-extension'));
      expect(widgetPlist, contains(r'$(FLUTTER_BUILD_NAME)'));
      expect(widgetPlist, contains(r'$(FLUTTER_BUILD_NUMBER)'));

      // Verify all 8 Swift files of In4UpWidgets exist, preserve 3 separate skills,
      // guard iOS 16/17 APIs for iOS 15.0 deployment target, and have zero Vietnamese fallback leaks
      const swiftFiles = <String>[
        'ios/In4UpWidgets/WidgetModels.swift',
        'ios/In4UpWidgets/WidgetStore.swift',
        'ios/In4UpWidgets/WidgetIntents.swift',
        'ios/In4UpWidgets/QuickBarWidget.swift',
        'ios/In4UpWidgets/ContinueLearningWidget.swift',
        'ios/In4UpWidgets/FlashcardSrsWidget.swift',
        'ios/In4UpWidgets/StreakPulseWidget.swift',
        'ios/In4UpWidgets/WordSpotlightWidget.swift',
        'ios/In4UpWidgets/In4UpWidgetsBundle.swift',
      ];
      for (final path in swiftFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final src = file.readAsStringSync();
        expect(
          _vietnameseDiacriticRegex.hasMatch(src),
          isFalse,
          reason: '$path must keep English fallbacks (Rule #5)',
        );
      }

      final flashcardSwift =
          File('ios/In4UpWidgets/FlashcardSrsWidget.swift').readAsStringSync();
      expect(flashcardSwift, contains('understandDots'));
      expect(flashcardSwift, contains('listenDots'));
      expect(flashcardSwift, contains('readDots'));
      expect(flashcardSwift, contains('FlipFlashcardIntent'));
      expect(flashcardSwift, contains('NextFlashcardIntent'));
      expect(flashcardSwift, contains('GradeFlashcardAgainIntent'));
      expect(flashcardSwift, contains('GradeFlashcardLaterIntent'));
      expect(flashcardSwift, contains('GradeFlashcardMasteredIntent'));
      expect(
        flashcardSwift,
        contains('#available(iOSApplicationExtension 17.0, *)'),
      );

      final spotlightSwift =
          File('ios/In4UpWidgets/WordSpotlightWidget.swift').readAsStringSync();
      expect(spotlightSwift, contains('in4up_word_spotlight'));
      expect(spotlightSwift, contains('NextSpotlightWordIntent'));
      expect(spotlightSwift, contains('MasterSpotlightWordIntent'));

      final androidPlugin = File(
        'android/app/src/main/kotlin/com/in4up/widgets/HomeWidgetPlugin.kt',
      ).readAsStringSync();
      final iosDelegate =
          File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(androidPlugin, contains('"drainSrsJournal"'));
      expect(androidPlugin, contains('"word_spotlight"'));
      expect(iosDelegate, contains('"drainSrsJournal"'));
      expect(iosDelegate, contains('"word_spotlight"'));
    });
  });

  group('PLAN-054 · ADR-0048: In-Widget Micro-SRS Grading & Word Spotlight', () {
    test('Golden Rule #2: applyWidgetOutcomeToEntry updates visual skills via SM-2 without touching listenData', () {
      final past = DateTime.utc(2026, 11, 20, 8, 0);
      final now = DateTime.utc(2026, 11, 25, 10, 0);

      final entry = WordEntry(
        id: 'w_sati',
        word: 'sati',
        meaning: 'chánh niệm',
        understandData: SkillReviewData(
          score: 0.5,
          repetitions: 2,
          interval: 3,
          nextReview: past,
          totalReviews: 4,
          correctReviews: 3,
        ),
        listenData: SkillReviewData(
          score: 0.42,
          repetitions: 3,
          interval: 5,
          nextReview: past,
          totalReviews: 7,
          correctReviews: 5,
        ),
        readData: SkillReviewData(
          score: 0.6,
          repetitions: 1,
          interval: 1,
          nextReview: past,
          totalReviews: 2,
          correctReviews: 2,
        ),
      );

      // 1) `later` (Good recall q=4): advances understandData & due readData; listenData MUST stay untouched!
      expect(
        VocabularyProvider.applyWidgetOutcomeToEntry(
          entry,
          outcome: 'later',
          actedAt: now,
        ),
        isTrue,
      );
      expect(entry.understandData.repetitions, greaterThan(2));
      expect(entry.readData.repetitions, greaterThan(1));
      expect(entry.listenData.score, closeTo(0.42, 0.0001));
      expect(entry.listenData.repetitions, 3);
      expect(entry.listenData.totalReviews, 7);
      expect(entry.isRetiredFromWidget, isFalse);

      // 2) `mastered`: retires word from widget/auto-due queue without deleting or faking listenData!
      expect(
        VocabularyProvider.applyWidgetOutcomeToEntry(
          entry,
          outcome: 'mastered',
          actedAt: now,
        ),
        isTrue,
      );
      expect(entry.isRetiredFromWidget, isTrue);
      expect(entry.isDue, isFalse);
      expect(entry.listenData.score, closeTo(0.42, 0.0001));
      expect(entry.listenData.totalReviews, 7);

      // Additive JSON round-trip preserves widgetRetiredAt & glanceCount
      entry.glanceCount = 5;
      final roundTrip = WordEntry.fromJson(entry.toJson());
      expect(roundTrip.isRetiredFromWidget, isTrue);
      expect(roundTrip.glanceCount, 5);

      // 3) `again` (q=1): clears retirement and resets understandData repetitions to 0
      expect(
        VocabularyProvider.applyWidgetOutcomeToEntry(
          entry,
          outcome: 'again',
          actedAt: now,
        ),
        isTrue,
      );
      expect(entry.isRetiredFromWidget, isFalse);
      expect(entry.understandData.repetitions, 0);
      expect(entry.listenData.totalReviews, 7);
    });

    test('SpotlightSelector prioritizes lapse (45%), fresh <=48h (30%), fading (25%) and excludes retired words', () {
      final now = DateTime.utc(2026, 11, 25, 12, 0);
      final words = <WordEntry>[
        // Retired word — MUST be excluded
        WordEntry(
          id: 'retired_1',
          word: 'mastered_word',
          meaning: 'đã thuộc lòng',
          widgetRetiredAt: now.subtract(const Duration(hours: 2)),
        ),
        // Blind-spot / low-accuracy words (`lapse`)
        for (int i = 0; i < 6; i++)
          WordEntry(
            id: 'lapse_$i',
            word: 'lapse_word_$i',
            meaning: 'nghĩa điểm mù $i',
            createdAt: now.subtract(const Duration(days: 14)),
            understandData: SkillReviewData(
              score: 0.15,
              totalReviews: 5,
              correctReviews: 1,
            ),
          ),
        // Newly saved words in last 48h (`fresh`)
        for (int i = 0; i < 5; i++)
          WordEntry(
            id: 'fresh_$i',
            word: 'fresh_word_$i',
            meaning: 'nghĩa mới lưu $i',
            createdAt: now.subtract(Duration(hours: 4 + i)),
            understandData: SkillReviewData(
              score: 0.5,
              totalReviews: 1,
              correctReviews: 1,
            ),
          ),
        // Older due/fading words (`fading`, mastery >= 0.4 so not blindSpot)
        for (int i = 0; i < 5; i++)
          WordEntry(
            id: 'fading_$i',
            word: 'fading_word_$i',
            meaning: 'nghĩa sắp phai $i',
            createdAt: now.subtract(const Duration(days: 20)),
            understandData: SkillReviewData(
              score: 0.65,
              totalReviews: 6,
              correctReviews: 5,
              nextReview: now.subtract(const Duration(days: 1)),
            ),
            listenData: SkillReviewData(score: 0.60),
            readData: SkillReviewData(score: 0.60),
          ),
      ];

      final picked = SpotlightSelector.select(words, maxItems: 10, now: now);
      expect(picked.length, 10);
      expect(picked.any((c) => c.entry.id == 'retired_1'), isFalse);

      final lapseCount =
          picked.where((c) => c.reason == SpotlightSalienceReason.lapse).length;
      final freshCount =
          picked.where((c) => c.reason == SpotlightSalienceReason.fresh).length;
      final fadingCount = picked
          .where((c) => c.reason == SpotlightSalienceReason.fading)
          .length;

      expect(lapseCount, 5);
      expect(freshCount, 3);
      expect(fadingCount, 2);
    });

    test('HomeWidgetSrsReconciler deduplicates eventIds idempotently across batches', () async {
      final reconciler = HomeWidgetSrsReconciler();
      reconciler.resetForTest();

      final appliedIds = <String>[];
      final rawJson = jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'eventId': 'evt_1',
          'wordId': 'w_1',
          'word': 'metta',
          'outcome': 'later',
          'actedAtEpochMs': 1764060000100,
        },
        // Duplicate inside same payload
        <String, Object?>{
          'eventId': 'evt_1',
          'wordId': 'w_1',
          'word': 'metta',
          'outcome': 'later',
          'actedAtEpochMs': 1764060000100,
        },
        <String, Object?>{
          'eventId': 'evt_2',
          'wordId': 'w_2',
          'word': 'karuna',
          'outcome': 'mastered',
          'actedAtEpochMs': 1764060000200,
        },
      ]);

      final parsed = WidgetSrsJournalEvent.parseJournalJson(rawJson);
      expect(parsed.length, 2);

      final firstRun = await reconciler.reconcileEvents(
        events: parsed,
        applyToVocab: (event) {
          appliedIds.add('${event.eventId}:${event.outcome.wireName}');
          return true;
        },
        persistIds: false,
      );
      expect(firstRun, 2);
      expect(appliedIds, <String>['evt_1:later', 'evt_2:mastered']);

      // Re-reconciling the same events MUST be a strict no-op (0 double-grades)
      final secondRun = await reconciler.reconcileEvents(
        events: parsed,
        applyToVocab: (event) {
          appliedIds.add('DUPLICATE_${event.eventId}');
          return true;
        },
        persistIds: false,
      );
      expect(secondRun, 0);
      expect(appliedIds.length, 2);
    });

    test('quick_grade fallback deep-link parses valid outcomes and rejects unknown outcomes', () {
      final valid = WidgetActionDeepLink.parse(
        'in4up://action/quick_grade?id=word_42&w=resilient&outcome=mastered&src=ios_widget',
      );
      expect(valid, isNotNull);
      expect(valid!.kind, WidgetActionKind.quickGrade);
      expect(valid.resourceId, 'word_42');
      expect(valid.wordHint, 'resilient');
      expect(valid.quickOutcome, 'mastered');

      expect(
        WidgetActionDeepLink.parse(
          'in4up://action/quick_grade?id=word_42&outcome=invalid_grade',
        ),
        isNull,
      );
    });
  });
}
