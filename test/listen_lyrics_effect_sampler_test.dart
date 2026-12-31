// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — lấy mẫu hình chữ + bầy hạt.
//
// Máy kiểm này chứng minh ba điều thư 53 đòi:
//   1. Lấy mẫu đọc ĐÚNG paragraph đang hiển thị: điểm nằm trong khung chữ,
//      không rỗng với tiếng Việt có dấu / Pāḷi-combining / CJK / emoji.
//   2. Có trần: dòng quá dài ⇒ `null` (chữ thường), số điểm ≤ `maxPoints`,
//      cache ≤ `cacheLimit`.
//   3. Xác định: cùng nội dung + cùng tham số ⇒ cùng điểm (hạt không nhảy).
//
// Toàn bộ là test widget vì cần `RenderParagraph` thật của Flutter.

import 'dart:ui' show Offset;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/services/lyrics_effect_timing.dart';
import 'package:in4up/widgets/lyrics_effects/lyrics_effect_particle_field.dart';
import 'package:in4up/widgets/lyrics_effects/paragraph_point_sampler.dart';

Future<RenderParagraph> pumpParagraph(
  WidgetTester tester,
  String text, {
  double width = 280,
  double fontSize = 17,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: fontSize, color: Colors.white),
            ),
          ),
        ),
      ),
    ),
  );
  return tester.renderObject<RenderParagraph>(find.text(text));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ParagraphPointSampler', () {
    testWidgets('tiếng Việt có dấu: có điểm, nằm trong khung chữ', (
      tester,
    ) async {
      const text = 'Thương yêu và hiểu rõ chính mình';
      final paragraph = await pumpParagraph(tester, text);
      final sampler = ParagraphPointSampler();

      final points = sampler.sample(paragraph, step: 7, maxPoints: 400);
      expect(points, isNotNull);
      expect(points!.length, greaterThan(20));
      expect(points.length, lessThanOrEqualTo(400));
      for (final point in points) {
        expect(point.dx, inInclusiveRange(-1, paragraph.size.width + 1));
        expect(point.dy, inInclusiveRange(-1, paragraph.size.height + 1));
      }
    });

    testWidgets('Pāḷi + combining, CJK và emoji đều lấy được mẫu', (
      tester,
    ) async {
      final sampler = ParagraphPointSampler();
      for (final text in <String>['Buddhaṃ saraṇaṃ gacchāmi', '静かな夜の読書', 'An 🍃 lành']) {
        final paragraph = await pumpParagraph(tester, text, width: 320);
        final points = sampler.sample(paragraph, step: 8, maxPoints: 300);
        expect(points, isNotNull, reason: 'không lấy được mẫu cho "$text"');
        expect(points!.isNotEmpty, isTrue, reason: 'rỗng với "$text"');
      }
    });

    testWidgets('chuỗi rỗng/khoảng trắng ⇒ null (chữ thường)', (tester) async {
      final sampler = ParagraphPointSampler();
      const text = '   ';
      final paragraph = await pumpParagraph(tester, text);
      expect(sampler.sample(paragraph), isNull);
    });

    testWidgets('dòng quá dài ⇒ null thay vì treo khung hình', (tester) async {
      final sampler = ParagraphPointSampler();
      final text = 'một dòng rất dài ' * 40; // > ngưỡng ký tự
      final paragraph = await pumpParagraph(tester, text, width: 320);
      expect(
        sampler.sample(paragraph, maxCharacters: 120),
        isNull,
      );
    });

    testWidgets('xác định: hai lần lấy ra cùng điểm', (tester) async {
      const text = 'Hơi thở vào, hơi thở ra';
      final paragraph = await pumpParagraph(tester, text);
      final sampler = ParagraphPointSampler();
      final first = sampler.sample(paragraph, step: 7, maxPoints: 200)!;
      final second = sampler.sample(paragraph, step: 7, maxPoints: 200)!;
      expect(second.length, first.length);
      for (var i = 0; i < first.length; i++) {
        expect(second[i], first[i]);
      }
    });

    testWidgets('cache có trần, không giữ vô hạn', (tester) async {
      final sampler = ParagraphPointSampler(cacheLimit: 2);
      for (final text in <String>['Một', 'Hai dòng', 'Ba dòng nữa']) {
        final paragraph = await pumpParagraph(tester, text);
        sampler.sample(paragraph, step: 9, maxPoints: 120);
      }
      expect(sampler.cacheSize, lessThanOrEqualTo(2));
      sampler.clear();
      expect(sampler.cacheSize, 0);
    });
  });

  group('LyricsEffectParticleField', () {
    List<Offset> targets({int count = 60}) => List<Offset>.generate(
          count,
          (i) => Offset(10 + (i % 10) * 12, 8 + (i ~/ 10) * 9),
        );

    LyricsEffectParticleField build({
      LyricsEffectMode mode = LyricsEffectMode.goldDust,
      int maxParticles = 900,
    }) =>
        LyricsEffectParticleField.fromTargets(
          targets: targets(),
          size: const Size(240, 60),
          mode: mode,
          maxParticles: maxParticles,
        )!;

    test('plain / rỗng ⇒ null', () {
      expect(
        LyricsEffectParticleField.fromTargets(
          targets: targets(),
          size: const Size(240, 60),
          mode: LyricsEffectMode.plain,
          maxParticles: 900,
        ),
        isNull,
      );
      expect(
        LyricsEffectParticleField.fromTargets(
          targets: const <Offset>[],
          size: const Size(240, 60),
          mode: LyricsEffectMode.goldDust,
          maxParticles: 900,
        ),
        isNull,
      );
    });

    test('trần hạt được tôn trọng', () {
      final field = build(maxParticles: 25);
      expect(field.count, lessThanOrEqualTo(25));
    });

    test('hội tụ xong ⇒ hạt nằm đúng điểm mẫu', () {
      final field = build();
      const frame = LyricsEffectFrame(
        phase: LyricsEffectPhase.converge,
        progress: 1,
        overall: .45,
        textOpacity: 1,
      );
      for (var i = 0; i < field.count; i++) {
        final position = field.positionOf(i, frame);
        final target = field.targetOf(i);
        expect((position - target).distance, lessThan(.001));
      }
    });

    test('đầu pha hội tụ ⇒ hạt còn ở xa đích', () {
      final field = build();
      const frame = LyricsEffectFrame(
        phase: LyricsEffectPhase.converge,
        progress: 0,
        overall: 0,
        textOpacity: .55,
      );
      var farCount = 0;
      for (var i = 0; i < field.count; i++) {
        if ((field.positionOf(i, frame) - field.targetOf(i)).distance > 1) {
          farCount++;
        }
      }
      expect(farCount, greaterThan(field.count ~/ 2));
    });

    test('pha giữ: hạt lượn quanh đích, không bay đi', () {
      final field = build();
      const frame = LyricsEffectFrame(
        phase: LyricsEffectPhase.hold,
        progress: .5,
        overall: .6,
        textOpacity: 1,
      );
      for (var i = 0; i < field.count; i++) {
        expect(
          (field.positionOf(i, frame) - field.targetOf(i)).distance,
          lessThan(4),
        );
      }
    });

    test('xác định: cùng đầu vào ⇒ cùng bầy hạt', () {
      final a = build();
      final b = build();
      const frame = LyricsEffectFrame(
        phase: LyricsEffectPhase.converge,
        progress: .3,
        overall: .1,
        textOpacity: .8,
      );
      for (var i = 0; i < a.count; i++) {
        expect(a.positionOf(i, frame), b.positionOf(i, frame));
      }
    });

    test('lá vẽ bằng đoạn thẳng, bụi vẽ bằng điểm', () {
      final dust = build();
      final leaf = build(mode: LyricsEffectMode.leafLetters);
      expect(
        LyricsEffectParticleField.floatsPerParticle(LyricsEffectMode.goldDust),
        2,
      );
      expect(
        LyricsEffectParticleField.floatsPerParticle(
          LyricsEffectMode.leafLetters,
        ),
        4,
      );
      expect(dust.bufferFor(0).length,
          dust.slotsFor(0) * 2);
      expect(leaf.bufferFor(0).length, leaf.slotsFor(0) * 4);
      expect(dust.slotsFor(0) + dust.slotsFor(1), dust.count);
    });

    test('độ đục bầy hạt giảm dần khi phân tán', () {
      const start = LyricsEffectFrame(
        phase: LyricsEffectPhase.disperse,
        progress: 0,
        overall: .8,
        textOpacity: 1,
      );
      const end = LyricsEffectFrame(
        phase: LyricsEffectPhase.disperse,
        progress: 1,
        overall: 1,
        textOpacity: 1,
      );
      expect(
        LyricsEffectParticleField.alphaFor(start),
        greaterThan(LyricsEffectParticleField.alphaFor(end)),
      );
      expect(LyricsEffectParticleField.alphaFor(end), lessThanOrEqualTo(.01));
    });
  });
}
