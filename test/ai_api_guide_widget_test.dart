// test/ai_api_guide_widget_test.dart
//
// THƯ 60 (AI-API-GUIDE-001) — WIDGET TEST cho sổ "Hướng dẫn lấy API":
//   • mặc định THU GỌN, mở/đóng từng nhóm, không request mạng chỉ khi mở mục;
//   • màn hẹp (320dp) + text scale 1.5 không overflow;
//   • link chính thức chỉ gọi launcher khi bấm nút (fake platform, không mở
//     trình duyệt thật trên host);
//   • 3 preset dùng LẠI luồng form cũ, các nguồn khác chỉ tham khảo;
//   • không đổi provider/key/routing/sync chỉ do xem hướng dẫn;
//   • locale ≠ vi dùng đúng hệ thống i18n (không lộ tiếng Việt);
//   • accessibility: nút có Semantics button + nhãn, vùng chạm >= 40dp.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/screens/settings/ai_api_guide_data.dart';
import 'package:in4up/screens/settings/ai_providers_screen.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// Seam thuần Dart cho `launchUrl` — không gọi `xdg-open` thật trên host.
class _FakeUrlLauncherPlatform extends UrlLauncherPlatform {
  _FakeUrlLauncherPlatform();

  final List<String> calls = [];

  @override
  Null get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    calls.add(url);
    return true;
  }
}

final RegExp _vietnameseOnly = RegExp(
  r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậ]|[ẻẽẹềếểễệ]|[ỉĩị]|'
  r'[ỏọồốổỗộờớởỡợ]|[ủũụừứửữự]|[ỳỷỹỵ]',
);

const _mainKey = Key('ai-api-guide-main');

Widget _host(
  Widget child, {
  double width = 360,
  double height = 780,
  double textScale = 1.0,
  Locale locale = const Locale('vi'),
}) {
  return MaterialApp(
    locale: locale,
    theme: AppTheme.dark(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
}

Future<void> _expand(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late _FakeUrlLauncherPlatform launcher;
  late UrlLauncherPlatform previousLauncher;
  final usedPresets = <String>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AiProviderStore.instance.ensureLoaded();
    usedPresets.clear();
    previousLauncher = UrlLauncherPlatform.instance;
    launcher = _FakeUrlLauncherPlatform();
    UrlLauncherPlatform.instance = launcher;
  });

  tearDown(() {
    UrlLauncherPlatform.instance = previousLauncher;
  });

  Widget _guide() => buildQuickStartForTest(onUsePreset: (p) {
        usedPresets.add(p.id);
      });

  group('AI-API-GUIDE-001 — widget sổ thu gọn', () {
    testWidgets('mặc định thu gọn: không nhóm/nguồn nào dựng, không gọi mạng',
        (tester) async {
      await tester.pumpWidget(_host(_guide()));
      await tester.pumpAndSettle();

      expect(find.byKey(_mainKey), findsOneWidget);
      expect(find.text(kAiApiGuideTitle), findsOneWidget);
      for (final g in aiApiGuideGroups) {
        expect(find.byKey(Key('ai-api-guide-group-${g.kind.name}')),
            findsNothing);
        for (final e in g.entries) {
          expect(find.byKey(Key('ai-api-guide-entry-${e.name}')), findsNothing);
        }
      }
      expect(find.text(kAiApiGuideBillingCaveat), findsNothing);
      expect(launcher.calls, isEmpty);
      // 3 preset cũ vẫn hiển thị đầy đủ, không bị ẩn.
      for (final p in aiProviderPresets) {
        expect(find.text(p.label), findsWidgets);
      }
    });

    testWidgets('mở sổ → 4 nhóm đóng sẵn; mở/đóng nhóm từng nhóm',
        (tester) async {
      await tester.pumpWidget(_host(_guide()));
      await tester.pumpAndSettle();

      await _expand(tester, _mainKey);
      expect(find.byType(ExpansionTile), findsNWidgets(5));
      for (final g in aiApiGuideGroups) {
        expect(find.byKey(Key('ai-api-guide-group-${g.kind.name}')),
            findsOneWidget);
        expect(find.text(g.title), findsOneWidget);
      }
      expect(find.text(kAiApiGuideBillingCaveat), findsOneWidget);
      expect(find.text(kAiApiGuidePrivacyCaveat), findsOneWidget);
      expect(find.text(kAiApiGuideFailoverCaveat), findsOneWidget);
      expect(launcher.calls, isEmpty, reason: 'Mở sổ không được gọi launchUrl');

      await _expand(tester, const Key('ai-api-guide-group-cloud'));
      expect(
          find.byKey(const Key('ai-api-guide-entry-Google AI Studio (Gemini)')),
          findsOneWidget);
      expect(find.byKey(const Key('ai-api-guide-entry-Cloudflare Workers AI')),
          findsOneWidget);
      expect(
          find.byKey(const Key('ai-api-guide-entry-NVIDIA NIM')), findsNothing);

      // Đóng nhóm cloud → nguồn biến mất, rồi mở nhóm devTools.
      await _expand(tester, const Key('ai-api-guide-group-cloud'));
      expect(
          find.byKey(const Key('ai-api-guide-entry-Google AI Studio (Gemini)')),
          findsNothing);
      await _expand(tester, const Key('ai-api-guide-group-devTools'));
      expect(find.byKey(const Key('ai-api-guide-entry-Cerebras')),
          findsOneWidget);
      expect(launcher.calls, isEmpty);
    });

    testWidgets('link chính thức + 3 preset tái dùng luồng form; nguồn khác chỉ tham khảo',
        (tester) async {
      await tester.pumpWidget(_host(_guide()));
      await tester.pumpAndSettle();
      await _expand(tester, _mainKey);
      await _expand(tester, const Key('ai-api-guide-group-cloud'));

      final gemini = find.byKey(
          const Key('ai-api-guide-entry-Google AI Studio (Gemini)'));
      final geminiLink = find.descendant(
          of: gemini, matching: find.text('Mở trang lấy API key'));
      expect(geminiLink, findsOneWidget);
      await tester.tap(geminiLink);
      await tester.pumpAndSettle();
      expect(launcher.calls.last, 'https://aistudio.google.com/app/apikey');

      final geminiUse = find.descendant(
          of: gemini, matching: find.text('Dùng nhà cung cấp này'));
      expect(geminiUse, findsOneWidget);
      await tester.tap(geminiUse);
      await tester.pumpAndSettle();
      expect(usedPresets, ['gemini']);

      final cloudflare =
          find.byKey(const Key('ai-api-guide-entry-Cloudflare Workers AI'));
      expect(
        find.descendant(
          of: cloudflare,
          matching: find.text(kAiApiGuideReferenceOnly),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cloudflare,
          matching: find.text('Dùng nhà cung cấp này'),
        ),
        findsNothing,
      );
      final cfLink = find.descendant(
          of: cloudflare, matching: find.text(kAiApiGuideOpenLink));
      await tester.tap(cfLink);
      await tester.pumpAndSettle();
      expect(launcher.calls.last,
          'https://developers.cloudflare.com/workers-ai/platform/pricing/');
    });

    testWidgets('xem hướng dẫn không đổi provider/key/routing/sync',
        (tester) async {
      final beforeIds =
          AiProviderStore.instance.providers.map((p) => p.id).toList();
      final beforeUpdatedAt = AiProviderStore.instance.updatedAtMs;
      final beforeRouting = AiProviderStore.instance.routing;
      await tester.pumpWidget(_host(_guide()));
      await tester.pumpAndSettle();
      await _expand(tester, _mainKey);
      for (final g in aiApiGuideGroups) {
        await _expand(tester, Key('ai-api-guide-group-${g.kind.name}'));
      }

      expect(AiProviderStore.instance.providers.map((p) => p.id).toList(),
          beforeIds);
      expect(AiProviderStore.instance.updatedAtMs, beforeUpdatedAt);
      expect(AiProviderStore.instance.routing, beforeRouting);
      // Sổ hướng dẫn không chứa nút đồng bộ / không đẩy cấu hình lên Firebase.
      expect(find.text('Đẩy lên Firebase'), findsNothing);
      expect(find.text('Tải từ Firebase'), findsNothing);
      expect(usedPresets, isEmpty);
      // Không có key thật nào trong UI hướng dẫn.
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        expect(t.data ?? '', isNot(contains('sk-')));
        expect(t.data ?? '', isNot(contains('AIza')));
      }
    });

    testWidgets('màn hẹp 320dp + textScale 1.5: mở hết nhóm không overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_host(
        _guide(),
        width: 320,
        height: 640,
        textScale: 1.5,
      ));
      await tester.pumpAndSettle();
      await _expand(tester, _mainKey);
      for (final g in aiApiGuideGroups) {
        await _expand(tester, Key('ai-api-guide-group-${g.kind.name}'));
        expect(tester.takeException(), isNull, reason: g.kind.name);
      }
      expect(find.byType(ExpansionTile), findsNWidgets(5));
      expect(launcher.calls, isEmpty);
    });

    testWidgets('accessibility: nút có Semantics button, nhãn, vùng chạm >= 40dp',
        (tester) async {
      await tester.pumpWidget(_host(_guide()));
      await tester.pumpAndSettle();
      await _expand(tester, _mainKey);
      await _expand(tester, const Key('ai-api-guide-group-cloud'));

      final buttons = find.byType(TextButton);
      expect(buttons, findsWidgets);
      for (int i = 0; i < buttons.evaluate().length; i++) {
        final node = tester.getSemantics(buttons.at(i));
        expect(node.hasFlag(SemanticsFlag.isButton), isTrue, reason: ' nút $i');
        expect(node.label.isNotEmpty, isTrue, reason: 'nút $i');
        expect(tester.getSize(buttons.at(i)).height, greaterThanOrEqualTo(40),
            reason: 'nút $i');
      }
    });

    for (final locale in [
      const Locale('en'),
      const Locale('hi'),
      const Locale('zh'),
      const Locale('zh_TW'),
      const Locale('si'),
    ]) {
      testWidgets('locale ${locale.languageCode}${locale.countryCode ?? ''}: không lộ tiếng Việt',
          (tester) async {
        await tester.pumpWidget(_host(_guide(), locale: locale));
        await tester.pumpAndSettle();
        await _expand(tester, _mainKey);
        for (final g in aiApiGuideGroups) {
          await _expand(tester, Key('ai-api-guide-group-${g.kind.name}'));
        }

        final strings = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
        expect(strings, isNotEmpty);
        for (final s in strings) {
          expect(_vietnameseOnly.hasMatch(s), isFalse,
              reason: '$locale còn tiếng Việt: $s');
        }
        expect(
          tester.widget<Text>(find.text(kAiApiGuideTitle)).data,
          AppUITranslations.translate(kAiApiGuideTitle, locale.toString()),
        );
      });
    }
  });
}

