import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/services/dict_css_policy.dart';
import 'package:in4up/features/dictionary/services/dict_original_html.dart';

Uint8List pcmWav() {
  final bytes = Uint8List(44 + 800);
  final data = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, 'RIFF'.codeUnits);
  data.setUint32(4, bytes.length - 8, Endian.little);
  bytes.setRange(8, 12, 'WAVE'.codeUnits);
  bytes.setRange(12, 16, 'fmt '.codeUnits);
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 8000, Endian.little);
  data.setUint32(28, 8000, Endian.little);
  data.setUint16(32, 1, Endian.little);
  data.setUint16(34, 8, Endian.little);
  bytes.setRange(36, 40, 'data'.codeUnits);
  data.setUint32(40, 800, Endian.little);
  return bytes;
}

final Uint8List png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

void main() {
  test('keeps inert dictionary markup and removes active content', () {
    final html = DictOriginalHtml.build(
      definition: '<script>alert(1)</script>'
          '<p class="sense" style="color:#ffcc00; background:url(https://evil/x)">'
          'meaning<img src="my%20pic.png" onerror="alert(2)">'
          '<a href="https://evil">word</a></p>'
          '<iframe src="https://evil">frame</iframe>',
      stylesheet: '.sense{font-weight:bold}',
      images: {'my pic.png': png},
    );
    expect(html, isNot(contains('<script')));
    expect(html, isNot(contains('alert(')));
    expect(html, isNot(contains('onerror')));
    expect(html, isNot(contains('iframe')));
    expect(html, isNot(contains('https://evil')));
    expect(html, contains('class="sense"'));
    expect(html, contains('color:#ffcc00'));
    expect(html, contains('data:image/png;base64,'));
    expect(html, contains('.sense{font-weight:bold}'));
    expect(html, contains("default-src 'none'"));
    expect(html, contains('word'));
  });

  test('rejects invalid or unexpected images instead of linking them', () {
    final html = DictOriginalHtml.build(
      definition: '<img src="bad.png"><img src="https://evil/a.png">',
      stylesheet: '',
      images: {
        'bad.png': Uint8List.fromList(List.filled(32, 7)),
      },
    );
    expect(html, isNot(contains('data:image')));
    expect(html, isNot(contains('evil')));
  });

  test('renders validated MDD audio once, without network or autoplay', () {
    final wav = pcmWav();
    final html = DictOriginalHtml.build(
      definition: '<a href="sound://voice.wav">play</a>'
          '<audio src="sound://voice.wav"><source src="sound://bad.mp3"></audio>',
      stylesheet: '',
      audio: {
        'voice.wav': wav,
        'bad.mp3': Uint8List.fromList(<int>[1, 2, 3]),
      },
    );
    expect(html, contains('<audio controls preload="none"'));
    expect(html, contains('data:audio/wav;base64,'));
    expect('audio controls'.allMatches(html).length, 1);
    expect(html, contains('media-src data:'));
    expect(html, isNot(contains('sound://')));
    expect(html, isNot(contains('autoplay')));
    expect(html, isNot(contains('data:audio/mpeg')));
  });

  test('CSS sanitizer removes imports, URLs and bindings but keeps typography', () {
    final css = DictCssPolicy.sanitizeStylesheet(
      '@import url(https://evil/x.css); '
      '@font-face{src:url(https://evil/font.woff)} '
      '.x{color:#ffcc00; background:url(https://evil/a.png); '
      'behavior:url(#default#time2)} '
      'body{background-image:expression(alert(1))}'
      '/* </style><script>alert(2)</script> */',
    );
    expect(css, isNot(contains('@import')));
    expect(css, isNot(contains('@font-face')));
    expect(css, isNot(contains('url(')));
    expect(css, isNot(contains('behavior')));
    expect(css, isNot(contains('expression')));
    expect(css, contains('color:#ffcc00'));
    expect(css, isNot(contains('<')));
    expect(css, isNot(contains('>')));
  });
}
