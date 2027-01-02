// test/tts/support/vieneu_voice_info_checks.dart — VIENEU-VOICE-INFO-001 (THƯ-45)
//
// Máy bắt cho việc «hiển thị đầy đủ thông tin để chọn giọng đọc»:
//   1. Parser/catalog đọc ASSET THẬT: 25 preset Turbo, giới tính/miền/phong
//      cách, 10 featured, giọng mặc định, alias cũ — và KHÔNG hardcode 25 như
//      giới hạn runtime (thêm/bớt giọng vẫn parse đúng).
//   2. Dữ liệu hỏng/thiếu/lạ: không ném lỗi, không đoán, không sinh giọng ảo.
//   3. Namespace profile: fixture Turbo + Nano có TÊN TRÙNG nhưng khác miền và
//      khác alias (Mỹ Duyên, Đức Trí, Minh Quân, Anh Khôi, Mạnh Dũng) — metadata
//      và ID lưu trữ không rò giữa hai profile; Nano chưa có asset thì không có
//      giọng ảo.
//   4. Hiển thị: nhãn giới tính/miền/phong cách + «chưa có thông tin»; đủ 8
//      locale (không rơi về tiếng Việt ở locale ≠ vi); giọng người dùng tạo
//      không bị phân loại.
//   5. Widget thật của lối chọn giọng dùng chung (`showVoicePickerSheet`): chữ
//      đúng, không lộ ID lưu trữ, không hiện 'unknown', chọn xong trả đúng ID,
//      chịu được màn 320×640 + phóng chữ 1.6×, có semantics cho TalkBack.
//
// Tách thành thư viện có hàm đăng ký để dùng lại từ file test ĐÃ nối vào CI
// (`test/tts/vieneu_state_contract_test.dart`) mà không phải sửa
// `.github/workflows/app_analyze.yml` (workflow là file của hub — nam châm).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/features/tts/engines/tts_engine.dart';
import 'package:in4up/features/tts/reader_voice_preference.dart';
import 'package:in4up/features/tts/voice_metadata_display.dart';
import 'package:in4up/features/tts/widgets/voice_picker_sheet.dart';
import 'package:in4up_stt/tts/vieneu_nano_catalog.dart'
    show kVieneuNanoDiskPrefix, parseVieneuNanoCatalog;
import 'package:in4up_stt/tts/vieneu_tts_paths.dart'
    show kVieneuDefaultVoiceId, sanitizeVieneuVoiceId;
import 'package:in4up_stt/tts/vieneu_voice_metadata.dart';

/// Ký tự chỉ có trong tiếng Việt (không trùng chữ có dấu của fr/es/pt/it).
final RegExp _viOnly = RegExp(
  r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậ]|[ẻẽẹềếểễệ]|[ỉĩị]|[ỏọồốổỗộờớởỡợ]|[ủũụừứửữự]|[ỳỷỹỵ]',
);

const List<String> _priorityLocales = <String>[
  'en',
  'hi',
  'zh',
  'zh_TW',
  'si',
  'my',
  'th',
  'ja',
];

/// Toàn bộ nhãn MỚI do THƯ-45 thêm vào `tool/priority_native_pack.json`.
const List<String> _newUiLabels = <String>[
  'Giọng nam',
  'Giọng nữ',
  'Miền Bắc',
  'Miền Trung',
  'Miền Nam',
  'Phong cách tự nhiên',
  'Phong cách kể chuyện',
  'Phong cách tin tức',
  'Chưa có thông tin về giọng (giới tính, miền, phong cách)',
  'Gợi ý: nghe và đọc thông thường',
  'Gợi ý: truyện và bài kể dài',
  'Gợi ý: bản tin và thông báo',
  'Giọng do bạn tạo',
];

String _read(String path) => File(path).readAsStringSync();

/// Dịch như UI thật nhưng cho locale chỉ định (test thuần, không cần context).
VoiceTextTranslator _tr(String locale) =>
    (String source) => AppUITranslations.translate(source, locale);

/// Fixture GIẢ ĐỘC LẬP (synthetic) để kiểm namespace hai profile — KHÔNG phải
/// asset production và KHÔNG phải roster đã xác minh. Chỉ phản ánh đúng những
/// gì Owner nêu trong THƯ-45: giới tính + miền cho cả 11 giọng, và phong cách
/// **chỉ** ở 7 giọng Owner ghi rõ «tin tức»/«truyện». Bốn giọng Adam, Trúc Ly,
/// Minh Quân, Mạnh Dũng Owner KHÔNG nêu phong cách ⇒ fixture để trống (cố ý),
/// vừa là ca kiểm «thiếu metadata thì UI không được suy».
/// THƯ-46 chịu trách nhiệm thẩm định asset Nano thật.
const String _nanoOwnerFixture = '''
{
  "meta": {
    "note": "SYNTHETIC test fixture — không phải asset production; chỉ giới tính/miền như Owner nêu, phong cách chỉ khi Owner ghi rõ"
  },
  "default_voice": "Adam",
  "presets": {
    "Adam": {"gender": "male", "region": "Nam"},
    "Ái Hân": {"gender": "female", "region": "Nam", "style": "tin_tuc"},
    "Mỹ Duyên": {"gender": "female", "region": "Bắc", "style": "doc_truyen"},
    "Đức Trí": {"gender": "male", "region": "Bắc", "style": "doc_truyen"},
    "Hữu Quân": {"gender": "male", "region": "Bắc", "style": "tin_tuc"},
    "Xuân Tiên": {"gender": "female", "region": "Bắc", "style": "tin_tuc"},
    "Mai Anh": {"gender": "female", "region": "Bắc", "style": "tin_tuc"},
    "Trúc Ly": {"gender": "female", "region": "Bắc"},
    "Anh Khôi": {"gender": "male", "region": "Bắc", "style": "doc_truyen"},
    "Minh Quân": {"gender": "male", "region": "Bắc"},
    "Mạnh Dũng": {"gender": "male", "region": "Bắc"}
  }
}
''';

/// Fixture giả thứ hai: kiểm alias riêng của Nano KHÔNG được lấy alias Turbo
/// (`Anh Khôi` → Thiện Minh…). Tên «Ân Nam» là giả, không có trong danh sách
/// Owner; fixture cố ý không khai phong cách vì test này không cần.
const String _nanoWithOwnAliasFixture = '''
{
  "default_voice": "Adam",
  "presets": {
    "Adam": {"gender": "male", "region": "Nam"},
    "Ân Nam": {"gender": "male", "region": "Bắc", "aliases": ["Anh Khôi"]}
  }
}
''';

TtsVoice _voice({
  String id = 'v1',
  String name = 'V1',
  String language = 'vi-VN',
  String gender = 'unknown',
  String engine = 'vieneu_tts',
  String? origin,
  bool isNeural = true,
  String? region,
  String? style,
  String? voiceProfile,
  int? featured,
}) =>
    TtsVoice(
      id: id,
      name: name,
      language: language,
      gender: gender,
      engine: engine,
      origin: origin,
      isNeural: isNeural,
      region: region,
      style: style,
      voiceProfile: voiceProfile,
      featured: featured,
    );

TtsVoice _fromInfo(VieneuVoiceInfo info, {String? origin = 'preset'}) => _voice(
      id: info.storageId,
      name: info.name,
      gender: info.gender.id,
      origin: origin,
      region: info.region.id,
      style: info.style.id,
      voiceProfile: info.profile.id,
      featured: info.featured,
    );

Widget _host(
  Widget child, {
  Locale locale = const Locale('vi'),
  double textScale = 1.0,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const <Locale>[
      Locale('vi'),
      Locale('en'),
      Locale('hi'),
      Locale('zh'),
      Locale.fromSubtags(languageCode: 'zh', countryCode: 'TW'),
      Locale('si'),
      Locale('my'),
      Locale('th'),
      Locale('ja'),
    ],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData.dark(useMaterial3: true),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: inner!,
    ),
    home: child,
  );
}

/// Mở bảng chọn giọng THẬT (không mock) để kiểm chữ/ID mà người dùng thấy.
Future<ReaderVoicePreference?> _openPicker(
  WidgetTester tester, {
  required List<TtsVoice> voices,
  String? selectedVoiceId,
  Locale locale = const Locale('vi'),
  double textScale = 1.0,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  ReaderVoicePreference? result;
  await tester.pumpWidget(_host(
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async {
              result = await showVoicePickerSheet(
                context,
                title: 'Giọng đọc',
                engineId: 'vieneu_tts',
                voices: voices,
                inheritLabel: 'Kế thừa',
                selectedVoiceId: selectedVoiceId,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
    locale: locale,
    textScale: textScale,
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return result;
}

void registerVieneuVoiceInfoChecks() {
  // Sheet kính (BackdropFilter) không cần cho kiểm chữ; tắt để widget test
  // chạy trên engine test ổn định.
  setUp(() => AppGlassSettings.enabled.value = false);
  tearDown(() => AppGlassSettings.enabled.value = true);

  group('THƯ-45 · catalog Turbo đọc ASSET THẬT', () {
    final text = _read('assets/tts/vieneu/voices_v3_turbo.json');
    final asset = jsonDecode(text) as Map<String, dynamic>;
    final presets = asset['presets'] as Map<String, dynamic>;
    final catalog = VieneuVoiceCatalog.parse(
      text,
      profile: VieneuVoiceProfile.turboV3,
    );

    test('25 preset, không hardcode: đọc đúng số của asset', () {
      expect(catalog.malformed, isFalse);
      expect(catalog.voices.length, presets.length);
      expect(catalog.voices.length, 25);
      expect(catalog.storageIds.toSet().length, 25);
    });

    test('giới tính / miền / phong cách đếm đúng nguồn', () {
      int count(VieneuVoiceGender gender) =>
          catalog.voices.where((v) => v.gender == gender).length;
      int countRegion(VieneuVoiceRegion region) =>
          catalog.voices.where((v) => v.region == region).length;
      int countStyle(VieneuVoiceStyle style) =>
          catalog.voices.where((v) => v.style == style).length;

      expect(count(VieneuVoiceGender.male), 14);
      expect(count(VieneuVoiceGender.female), 11);
      expect(count(VieneuVoiceGender.unknown), 0);
      expect(countRegion(VieneuVoiceRegion.north), 15);
      expect(countRegion(VieneuVoiceRegion.central), 2);
      expect(countRegion(VieneuVoiceRegion.south), 8);
      expect(countRegion(VieneuVoiceRegion.unknown), 0);
      expect(countStyle(VieneuVoiceStyle.natural), 11);
      expect(countStyle(VieneuVoiceStyle.storytelling), 10);
      expect(countStyle(VieneuVoiceStyle.news), 4);
      expect(countStyle(VieneuVoiceStyle.unknown), 0);
    });

    test('giọng mặc định Hải Đăng giữ ID lưu trữ cũ', () {
      expect(catalog.defaultVoiceName, 'Hải Đăng');
      expect(asset['default_voice'], catalog.defaultVoiceName);
      final info = catalog.defaultVoice!;
      expect(info.storageId, 'minh_quan_pro');
      expect(info.isDefault, isTrue);
      expect(info.gender, VieneuVoiceGender.male);
      expect(info.region, VieneuVoiceRegion.north);
      expect(info.aliases, containsAll(<String>['Minh Quân Pro', 'Minh Quân']));
    });

    test('10 featured xếp 1..10, không mất giọng nào', () {
      final featured = catalog.featured;
      expect(featured.length, 10);
      expect(featured.map((v) => v.featured).toList(),
          List<int>.generate(10, (i) => i + 1));
      expect(featured.first.name, 'Adam bựa');
      expect(featured.last.name, 'Ngọc Trân');
      expect(catalog.voices.length, featured.length + 15);
    });

    test('ví dụ nam/nữ Bắc–Trung–Nam và ba phong cách', () {
      final trucLy = catalog.byName('Trúc Ly')!;
      expect(trucLy.gender, VieneuVoiceGender.female);
      expect(trucLy.region, VieneuVoiceRegion.north);
      expect(trucLy.style, VieneuVoiceStyle.natural);

      final quangSon = catalog.byName('Quang Sơn')!;
      expect(quangSon.gender, VieneuVoiceGender.male);
      expect(quangSon.region, VieneuVoiceRegion.central);

      final ngocTran = catalog.byName('Ngọc Trân')!;
      expect(ngocTran.gender, VieneuVoiceGender.female);
      expect(ngocTran.region, VieneuVoiceRegion.central);

      final thuyDung = catalog.byName('Thùy Dung')!;
      expect(thuyDung.gender, VieneuVoiceGender.female);
      expect(thuyDung.region, VieneuVoiceRegion.south);
      expect(thuyDung.style, VieneuVoiceStyle.news);

      final ducTri = catalog.byName('Đức Trí')!;
      expect(ducTri.gender, VieneuVoiceGender.male);
      expect(ducTri.region, VieneuVoiceRegion.south);
      expect(ducTri.style, VieneuVoiceStyle.storytelling);
    });

    test('alias cũ chọn đúng preset, tra theo ID/tên/không dấu', () {
      expect(catalog.resolve('Minh Quân')!.name, 'Hải Đăng');
      expect(catalog.resolve('Minh Quân Pro')!.name, 'Hải Đăng');
      expect(catalog.resolve('Anh Khôi')!.name, 'Thiện Minh');
      expect(catalog.resolve('Mạnh Dũng')!.name, 'Quốc Tuấn');
      expect(catalog.resolve('minh_quan_pro')!.name, 'Hải Đăng');
      expect(catalog.resolve('trúc ly')!.name, 'Trúc Ly');
      expect(catalog.resolve('TRÚC LY')!.name, 'Trúc Ly');
      expect(catalog.resolve('Bắc'), isNull);
      expect(catalog.resolve(''), isNull);
    });

    test('ID lưu trữ ổn định: mặc định = minh_quan_pro, còn lại preset_<tên>', () {
      expect(catalog.byName('Trúc Ly')!.storageId, 'preset_Trúc Ly');
      expect(catalog.byStorageId('preset_Trúc Ly')!.name, 'Trúc Ly');
      expect(catalog.byStorageId('minh_quan_pro')!.isDefault, isTrue);
      expect(catalog.byStorageId('preset_Hải Đăng'), isNull);
    });

    test('description của asset là DỮ LIỆU, không phải nguồn phân loại', () {
      // Ngọc Huyền: description ghi «Giọng đọc tự nhiên» (không có chữ «Phong
      // cách»), nhưng parser lấy trường `style` — không đoán từ câu chữ.
      final ngocHuyen = catalog.byName('Ngọc Huyền')!;
      expect(ngocHuyen.style, VieneuVoiceStyle.natural);
      expect(ngocHuyen.assetDescription, isNotNull);
      // Không giọng nào bị đổi giới tính vì tên/description.
      for (final voice in catalog.voices) {
        expect(voice.gender, isNot(VieneuVoiceGender.unknown),
            reason: '${voice.name} có gender trong asset');
      }
    });
  });

  group('THƯ-45 · parser chịu được dữ liệu thiếu/lạ/hỏng', () {
    test('JSON hỏng hoặc sai hình dạng ⇒ catalog rỗng, KHÔNG ném', () {
      for (final broken in <String>['', '{', '[]', 'null', '"x"', '{"a":1}']) {
        final catalog = VieneuVoiceCatalog.parse(
          broken,
          profile: VieneuVoiceProfile.turboV3,
        );
        expect(catalog.malformed, isTrue, reason: broken);
        expect(catalog.voices, isEmpty, reason: broken);
        expect(catalog.resolve('Hải Đăng'), isNull, reason: broken);
      }
      expect(
        VieneuVoiceCatalog.tryParse('{', profile: VieneuVoiceProfile.turboV3),
        isNull,
      );
      expect(
        VieneuVoiceCatalog.tryParse(null, profile: VieneuVoiceProfile.turboV3),
        isNull,
      );
    });

    test('thiếu trường / giá trị lạ ⇒ unknown, không đoán', () {
      final catalog = VieneuVoiceCatalog.parse(
        jsonEncode({
          'presets': {
            'Chỉ Có Tên': <String, Object?>{},
            'Giới Tính Lạ': {'gender': 'm', 'region': 'Bắc Kinh', 'style': 'x'},
            'Chuỗi Rỗng': {'gender': '', 'region': '', 'style': ''},
            'Số Thay Chữ': {'gender': 1, 'region': 2, 'style': 3},
            'Hợp Lệ': {'gender': 'FEMALE', 'region': 'bắc', 'style': 'tin_tuc'},
          },
        }),
        profile: VieneuVoiceProfile.turboV3,
      );
      final onlyName = catalog.byName('Chỉ Có Tên')!;
      expect(onlyName.gender, VieneuVoiceGender.unknown);
      expect(onlyName.region, VieneuVoiceRegion.unknown);
      expect(onlyName.style, VieneuVoiceStyle.unknown);
      expect(onlyName.hasAnyAttribute, isFalse);

      for (final name in <String>['Giới Tính Lạ', 'Chuỗi Rỗng', 'Số Thay Chữ']) {
        final voice = catalog.byName(name)!;
        expect(voice.gender, VieneuVoiceGender.unknown, reason: name);
        expect(voice.region, VieneuVoiceRegion.unknown, reason: name);
        expect(voice.style, VieneuVoiceStyle.unknown, reason: name);
      }

      final valid = catalog.byName('Hợp Lệ')!;
      expect(valid.gender, VieneuVoiceGender.female);
      expect(valid.region, VieneuVoiceRegion.north);
      expect(valid.style, VieneuVoiceStyle.news);
    });

    test('featured: chỉ nhận số nguyên ≥ 1; sai ⇒ bỏ, không sắp lại giọng', () {
      final catalog = VieneuVoiceCatalog.parse(
        jsonEncode({
          'presets': {
            'A': {'featured': 2},
            'B': {'featured': 0},
            'C': {'featured': -3},
            'D': {'featured': '4'},
            'E': {'featured': 'x'},
            'F': {'featured': 1.5},
          },
        }),
        profile: VieneuVoiceProfile.turboV3,
      );
      expect(catalog.voices.map((v) => v.name).toList(),
          <String>['A', 'B', 'C', 'D', 'E', 'F']);
      expect(catalog.byName('A')!.featured, 2);
      expect(catalog.byName('D')!.featured, 4);
      for (final name in <String>['B', 'C', 'E', 'F']) {
        expect(catalog.byName(name)!.featured, isNull, reason: name);
      }
      // Sắp theo rank tăng dần: A (2) trước D (4); giọng không có rank bị loại.
      expect(catalog.featured.map((v) => v.name).toList(), <String>['A', 'D']);
    });

    test('alias trùng tên một giọng canonical khác ⇒ BỎ (không đổi giọng)', () {
      final catalog = VieneuVoiceCatalog.parse(
        jsonEncode({
          'presets': {
            'Một': {'aliases': ['Hai']},
            'Hai': {},
            'Ba': {'aliases': ['Một', 'Bốn', 7, '', 'Bốn']},
          },
        }),
        profile: VieneuVoiceProfile.turboV3,
      );
      expect(catalog.droppedAliases['Một'], contains('Hai'));
      expect(catalog.resolve('Hai')!.name, 'Hai');
      expect(catalog.byName('Một')!.aliases, isEmpty);
      // Alias trùng tên chính nó bị bỏ; alias hợp lệ giữ, trùng lặp gộp.
      expect(catalog.droppedAliases['Ba'], contains('Một'));
      expect(catalog.byName('Ba')!.aliases, <String>['Bốn']);
      expect(catalog.resolve('Bốn')!.name, 'Ba');
    });

    test('hai tên sanitize về cùng ID ⇒ chỉ giữ giọng đầu', () {
      final catalog = VieneuVoiceCatalog.parse(
        jsonEncode({
          'presets': {
            'A/B': {},
            'A:B': {},
            'Khác': {},
          },
        }),
        profile: VieneuVoiceProfile.turboV3,
      );
      expect(catalog.voices.length, 2);
      expect(catalog.resolve('A/B')!.name, 'A/B');
      expect(catalog.byName('A:B'), isNull);
    });

    test('catalog thêm/bớt giọng vẫn chạy — 25 không phải giới hạn runtime', () {
      final presets = <String, Object?>{};
      for (var i = 0; i < 40; i++) {
        presets['Giọng $i'] = {'gender': i.isEven ? 'male' : 'female'};
      }
      final big = VieneuVoiceCatalog.parse(
        jsonEncode({'presets': presets}),
        profile: VieneuVoiceProfile.turboV3,
      );
      expect(big.voices.length, 40);

      final small = VieneuVoiceCatalog.parse(
        jsonEncode({
          'presets': {
            'Duy Nhất': {'gender': 'female', 'region': 'Trung'},
          },
        }),
        profile: VieneuVoiceProfile.turboV3,
      );
      expect(small.voices.length, 1);
      expect(small.defaultVoice, isNull,
          reason: 'nguồn không khai default ⇒ không tự chọn');
      expect(small.voices.single.storageId, 'preset_Duy Nhất');
    });
  });

  group('THƯ-45 · namespace profile Turbo ↔ Nano', () {
    final turbo = VieneuVoiceCatalog.parse(
      _read('assets/tts/vieneu/voices_v3_turbo.json'),
      profile: VieneuVoiceProfile.turboV3,
    );
    final nano = VieneuVoiceCatalog.parse(
      _nanoOwnerFixture,
      profile: VieneuVoiceProfile.nanoV3,
    );

    test('cùng tên KHÁC miền: Mỹ Duyên / Đức Trí', () {
      expect(turbo.byName('Mỹ Duyên')!.region, VieneuVoiceRegion.south);
      expect(nano.byName('Mỹ Duyên')!.region, VieneuVoiceRegion.north);
      expect(turbo.byName('Đức Trí')!.region, VieneuVoiceRegion.south);
      expect(nano.byName('Đức Trí')!.region, VieneuVoiceRegion.north);
      // Cùng tên nhưng KHÔNG phải cùng giọng/embedding.
      expect(turbo.byName('Mỹ Duyên')!.storageId,
          isNot(nano.byName('Mỹ Duyên')!.storageId));
      expect(turbo.byName('Mỹ Duyên')!.profile, VieneuVoiceProfile.turboV3);
      expect(nano.byName('Mỹ Duyên')!.profile, VieneuVoiceProfile.nanoV3);
    });

    test('alias Turbo KHÔNG áp dụng cho Nano', () {
      // Turbo: Anh Khôi là alias của Thiện Minh.
      expect(turbo.resolve('Anh Khôi')!.name, 'Thiện Minh');
      // Nano: Anh Khôi là preset riêng (nam Bắc, truyện).
      final nanoAnhKhoi = nano.resolve('Anh Khôi')!;
      expect(nanoAnhKhoi.name, 'Anh Khôi');
      expect(nanoAnhKhoi.profile, VieneuVoiceProfile.nanoV3);
      expect(nanoAnhKhoi.gender, VieneuVoiceGender.male);
      expect(nanoAnhKhoi.region, VieneuVoiceRegion.north);

      // Minh Quân / Mạnh Dũng: Turbo là alias, Nano là preset riêng.
      expect(turbo.resolve('Minh Quân')!.name, 'Hải Đăng');
      expect(nano.resolve('Minh Quân')!.name, 'Minh Quân');
      expect(turbo.resolve('Mạnh Dũng')!.name, 'Quốc Tuấn');
      expect(nano.resolve('Mạnh Dũng')!.name, 'Mạnh Dũng');
    });

    test('alias riêng của Nano không rò sang Turbo', () {
      final nanoAlias = VieneuVoiceCatalog.parse(
        _nanoWithOwnAliasFixture,
        profile: VieneuVoiceProfile.nanoV3,
      );
      expect(nanoAlias.resolve('Anh Khôi')!.name, 'Ân Nam');
      // Turbo vẫn trả giọng của chính nó (Thiện Minh), không thấy Ân Nam.
      expect(turbo.resolve('Anh Khôi')!.name, 'Thiện Minh');
      expect(turbo.byName('Ân Nam'), isNull);
      expect(nanoAlias.byName('Thiện Minh'), isNull);
    });

    test('ID lưu trữ không trùng giữa hai profile', () {
      expect(vieneuStorageIdCollisions(<VieneuVoiceCatalog>[turbo, nano]),
          isEmpty);
      // Nano dùng ĐÚNG tiền tố của THƯ-46 (`kVieneuNanoDiskPrefix`), không phải
      // một namespace thứ hai do THƯ-45 tự nghĩ ra.
      expect(VieneuVoiceProfile.nanoV3.presetIdPrefix, kVieneuNanoDiskPrefix);
      expect(nano.byName('Mỹ Duyên')!.storageId,
          '$kVieneuNanoDiskPrefix${sanitizeVieneuVoiceId('Mỹ Duyên')}');
      expect(turbo.byName('Mỹ Duyên')!.storageId.startsWith('preset_'), isTrue);
      // Giọng mặc định: Turbo giữ ID cũ, Nano theo luật chung `nano__<tên>`.
      expect(turbo.defaultVoice!.storageId, kVieneuDefaultVoiceId);
      expect(nano.defaultVoice!.storageId, '${kVieneuNanoDiskPrefix}Adam');
      expect(nano.defaultVoice!.storageId,
          isNot(turbo.defaultVoice!.storageId));
    });

    test('tương tác THƯ-46: cùng một asset Nano ⇒ cùng thư mục, không nhãn bịa', () {
      // Asset Nano THẬT (THƯ-46) có `speaker_emb[192]` và `style[50][256]` là
      // MA TRẬN âm học, KHÔNG phải nhãn phong cách. Hai điều phải đúng:
      //   1. thư mục metadata tính ra TRÙNG `VieneuNanoVoice.diskId` của THƯ-46;
      //   2. ma trận đó KHÔNG bị đọc thành «phong cách» (không nhãn/không gợi ý).
      final name = 'Mỹ Duyên';
      final asset = jsonEncode(<String, Object?>{
        'default_voice': name,
        'presets': <String, Object?>{
          name: <String, Object?>{
            'gender': 'female',
            'description': 'giọng nữ miền Bắc',
            'speaker_emb': List<double>.generate(192, (i) => (i % 7) * 0.01),
            'style': List<List<double>>.generate(
              50,
              (r) => List<double>.generate(256, (c) => ((r + c) % 5) * 0.001),
            ),
          },
        },
      });
      final real = parseVieneuNanoCatalog(asset);
      expect(real.voices.length, 1);
      final mine = VieneuVoiceCatalog.parse(
        asset,
        profile: VieneuVoiceProfile.nanoV3,
      );
      final info = mine.defaultVoice!;
      expect(info.storageId, real.voices.first.diskId);
      expect(info.gender, VieneuVoiceGender.female);
      // Ma trận style KHÔNG phải nhãn phong cách.
      expect(info.style, VieneuVoiceStyle.unknown);
      final voice = _fromInfo(info);
      expect(voiceUsageHintFor(voice), isNull);
      expect(voiceSecondaryLineFor(voice), isNot(contains('Gợi ý')));
      // Miền: asset Nano của THƯ-46 chưa có trường này ⇒ «chưa có thông tin»,
      // không suy từ tên/description «miền Bắc».
      expect(info.region, VieneuVoiceRegion.unknown);
      expect(voiceMetadataLineFor(voice), 'Giọng nữ');
    });

    test('rà MAPPING đầy đủ: 25 preset, ID duy nhất, round-trip tên/ID/alias', () {
      // HUB yêu cầu rà độc lập: không chỉ vài ví dụ, mà toàn bộ catalog.
      final ids = turbo.voices.map((v) => v.storageId).toList();
      expect(ids.toSet().length, ids.length, reason: 'ID lưu trữ phải duy nhất');
      expect(turbo.voices.length, 25);
      for (final info in turbo.voices) {
        expect(info.storageId.trim(), isNotEmpty, reason: info.name);
        // Tra ngược từ ID lưu trữ ra đúng giọng đó (nguồn cho prefs/engine).
        expect(turbo.byStorageId(info.storageId)!.name, info.name);
        // Tra từ tên (không phân biệt hoa/thường, có/không dấu).
        expect(turbo.resolve(info.name)!.name, info.name);
        expect(turbo.resolve(info.name.toUpperCase())!.name, info.name);
        // Giọng mặc định dùng ID cũ; các giọng khác dùng tiền tố preset_.
        if (info.isDefault) {
          expect(info.storageId, kVieneuDefaultVoiceId);
          expect(info.storageId, 'minh_quan_pro');
        } else {
          expect(info.storageId.startsWith('preset_'), isTrue,
              reason: '${info.name} → ${info.storageId}');
        }
        // Alias của chính giọng đó phải trỏ về nó, không trỏ sang giọng khác.
        for (final alias in info.aliases) {
          expect(turbo.resolve(alias)!.name, info.name,
              reason: 'alias «$alias» của ${info.name}');
        }
      }
      // Alias trùng tên canonical khác phải bị loại, không âm thầm đổi giọng.
      expect(turbo.droppedAliases, isEmpty);
    });

    test('guard metadata: chỉ giọng đóng sẵn + tên khớp canonical', () {
      // Hàm thuần engine dùng để quyết định gắn metadata (không cần plugin).
      // 1) Giọng đóng sẵn, ID + tên khớp ⇒ có metadata.
      final trucLy = vieneuCatalogMetadataFor(
        catalog: turbo,
        voiceId: 'preset_Trúc Ly',
        origin: 'preset',
        storedName: 'Trúc Ly',
      );
      expect(trucLy!.name, 'Trúc Ly');
      expect(trucLy.region, VieneuVoiceRegion.north);
      // 2) Giọng CLONE dù ID/tên trùng hệt ⇒ KHÔNG metadata.
      expect(
        vieneuCatalogMetadataFor(
          catalog: turbo,
          voiceId: 'preset_Trúc Ly',
          origin: 'cloned',
          storedName: 'Trúc Ly',
        ),
        isNull,
      );
      // 3) Người dùng đổi tên trong thư mục trùng ID preset ⇒ KHÔNG metadata
      //    (nhãn của preset sẽ là thông tin sai cho giọng đó).
      expect(
        vieneuCatalogMetadataFor(
          catalog: turbo,
          voiceId: 'preset_Trúc Ly',
          origin: 'preset',
          storedName: 'Giọng của tôi',
        ),
        isNull,
      );
      // 4) ID không có trong catalog ⇒ không bịa.
      expect(
        vieneuCatalogMetadataFor(
          catalog: turbo,
          voiceId: 'preset_Không Tồn Tại',
          origin: 'preset',
          storedName: 'Không Tồn Tại',
        ),
        isNull,
      );
      // 5) Catalog hỏng/rỗng ⇒ null, không ném.
      expect(
        vieneuCatalogMetadataFor(
          catalog: null,
          voiceId: 'minh_quan_pro',
          origin: 'preset',
          storedName: 'Hải Đăng',
        ),
        isNull,
      );
      // 6) Giọng mặc định giữ ID cũ, tên canonical «Hải Đăng».
      final haiDang = vieneuCatalogMetadataFor(
        catalog: turbo,
        voiceId: 'minh_quan_pro',
        origin: 'preset',
        storedName: 'Hải Đăng',
      );
      expect(haiDang!.isDefault, isTrue);
      // 7) Không có tên để đối chiếu ⇒ vẫn nhận theo ID (nguồn duy nhất).
      expect(
        vieneuCatalogMetadataFor(
          catalog: turbo,
          voiceId: 'minh_quan_pro',
          origin: 'preset',
        )!.name,
        'Hải Đăng',
      );
      // 8) Engine PHẢI dùng đúng hàm này — pin chống tái phát.
      final engine =
          File('lib/features/tts/engines/vieneu_tts_engine.dart').readAsStringSync();
      expect(engine, contains('vieneuCatalogMetadataFor('));
      expect(engine, isNot(contains("origin == 'preset' ? catalog?.byStorageId")));
    });

    test('giọng NGƯỜI DÙNG trùng tên preset không lấy metadata preset', () {
      // Ca thật: người dùng import/clone một giọng tự đặt tên «Trúc Ly».
      // Catalog có giọng cùng tên, nhưng engine chỉ gắn metadata cho giọng
      // đóng sẵn (origin == 'preset'), nên UI không được hiện metadata preset.
      final presetInfo = turbo.byName('Trúc Ly')!;
      final userVoice = _voice(
        id: 'trúc_ly_của_tôi',
        name: 'Trúc Ly',
        origin: 'cloned',
        gender: 'unknown',
      );
      final labels = voiceLabelSetFor(userVoice);
      expect(labels.isUserCreated, isTrue);
      expect(labels.attributes, isEmpty);
      expect(voiceMetadataLineFor(userVoice), 'Giọng do bạn tạo');
      expect(voiceUsageHintFor(userVoice), isNull);
      // Không có dấu hiệu nào của preset trong nhãn của giọng người dùng.
      expect(voiceMetadataLineFor(userVoice), isNot(contains('Miền')));
      expect(voiceMetadataLineFor(userVoice), isNot(contains('Phong cách')));
      expect(voiceMetadataLineFor(userVoice),
          isNot(contains(presetInfo.storageId)));
    });

    test('Nano chưa có asset ⇒ KHÔNG sinh giọng ảo', () {
      expect(VieneuVoiceProfile.nanoV3.assetPath, isNull,
          reason: 'THƯ-46 mới thẩm định/integrate Nano');
      expect(
        VieneuVoiceCatalog.tryParse(
          null,
          profile: VieneuVoiceProfile.nanoV3,
        ),
        isNull,
      );
      final empty = VieneuVoiceCatalog.empty(VieneuVoiceProfile.nanoV3);
      expect(empty.isEmpty, isTrue);
      expect(empty.defaultVoice, isNull);
      expect(empty.resolve('Adam'), isNull);
      expect(empty.byName('Mỹ Duyên'), isNull);
      expect(empty.storageIds, isEmpty);
      // Và danh sách Turbo vẫn nguyên vẹn.
      expect(turbo.voices.length, 25);
    });

    test('licence/ghi chú: fixture là dữ liệu GIẢ, asset Nano chưa có', () {
      // Khoá lại sự thật: file asset Nano KHÔNG có trong cây mã nguồn hôm nay,
      // nên fixture trong test là dữ liệu giả độc lập — không phải roster đã
      // xác minh, không phải asset production.
      expect(File('assets/tts/vieneu/voices_v3_nano.json').existsSync(), isFalse);
      expect(VieneuVoiceProfile.nanoV3.assetPath, isNull);
      expect(_nanoOwnerFixture, contains('SYNTHETIC test fixture'));
    });

    test('fixture chỉ gán phong cách khi Owner nêu — 4 giọng kia để trống', () {
      // Owner nêu giới tính + miền cho cả 11 giọng, nhưng CHỈ nêu phong cách
      // («tin tức»/«truyện») cho 7 giọng. Không được tự thêm cho 4 giọng còn
      // lại: đó là bịa metadata cho một catalog chưa xác minh.
      for (final name in <String>['Adam', 'Trúc Ly', 'Minh Quân', 'Mạnh Dũng']) {
        final info = nano.byName(name)!;
        expect(info.style, VieneuVoiceStyle.unknown, reason: '$name không có style');
        // Giới tính/miền (Owner CÓ nêu) vẫn giữ đúng.
        expect(info.gender, isNot(VieneuVoiceGender.unknown), reason: name);
        expect(info.region, isNot(VieneuVoiceRegion.unknown), reason: name);
        final voice = _fromInfo(info);
        expect(voiceLabelSetFor(voice).usageStyle, VieneuVoiceStyle.unknown);
        expect(voiceUsageHintFor(voice), isNull, reason: '$name không được có gợi ý');
        expect(voiceSecondaryLineFor(voice), isNot(contains('Gợi ý')), reason: name);
        // Nhãn vẫn có giới tính/miền — chỉ thiếu phong cách, không suy.
        expect(voiceMetadataLineFor(voice), contains('Miền'));
        expect(voiceMetadataLineFor(voice), isNot(contains('Phong cách')));
      }
      // Giọng CÓ nguồn phong cách thì vẫn hiện + gợi ý đúng nhãn.
      final aiHan = nano.byName('Ái Hân')!;
      expect(aiHan.style, VieneuVoiceStyle.news);
      expect(voiceUsageHintFor(_fromInfo(aiHan)),
          'Gợi ý: bản tin và thông báo');
    });
  });

  group('THƯ-45 · nhãn hiển thị (thuần logic)', () {
    test('suy nhãn từ metadata có thật, không suy từ tên/locale', () {
      final labels = voiceLabelSetFor(_voice(
        name: 'Mỹ Duyên',
        gender: 'female',
        region: 'south',
        style: 'doc_truyen',
        voiceProfile: 'vieneu_v3_turbo',
      ));
      expect(labels.attributes, <VoiceAttribute>[
        VoiceAttribute.genderFemale,
        VoiceAttribute.regionSouth,
        VoiceAttribute.styleStorytelling,
      ]);
      expect(labels.usageStyle, VieneuVoiceStyle.storytelling);
      expect(labels.hasCatalogMetadata, isTrue);
      expect(labels.isUserCreated, isFalse);
    });

    test('nhận nhãn miền nguyên văn của asset (Bắc/Trung/Nam)', () {
      expect(
        voiceLabelSetFor(_voice(region: 'Bắc')).attributes,
        <VoiceAttribute>[VoiceAttribute.regionNorth],
      );
      expect(
        voiceLabelSetFor(_voice(region: 'Trung')).attributes,
        <VoiceAttribute>[VoiceAttribute.regionCentral],
      );
      expect(
        voiceLabelSetFor(_voice(region: 'Nam')).attributes,
        <VoiceAttribute>[VoiceAttribute.regionSouth],
      );
    });

    test('Piper/Edge/giọng hệ thống: không bịa giới tính từ chữ «neural»', () {
      final piper = voiceLabelSetFor(_voice(
        engine: 'piper_tts',
        gender: 'neural',
        name: 'vi_VN-vais1000-medium (Việt, nữ)',
        language: 'vi-VN',
      ));
      expect(piper.attributes, isEmpty);
      expect(piper.isUserCreated, isFalse);
      expect(piper.usageStyle, VieneuVoiceStyle.unknown);
      expect(piper.hasCatalogMetadata, isFalse);
      // Tên có chữ «nữ» cũng KHÔNG được dùng để gán giới tính.
      expect(piper.attributes, isNot(contains(VoiceAttribute.genderFemale)));
    });

    test('giọng người dùng tạo: không phân loại, nhãn riêng', () {
      final cloned = voiceLabelSetFor(_voice(
        engine: 'vieneu_tts',
        origin: 'cloned',
        name: 'Giọng tôi',
        gender: 'female',
        region: 'north',
        style: 'tu_nhien',
      ));
      expect(cloned.isUserCreated, isTrue);
      // Engine không đặt metadata catalog cho giọng clone (xem engine), nên
      // nhãn «giọng do bạn tạo» được dùng thay vì tự phân loại.
      final clonedVoice = _voice(origin: 'cloned', name: 'Giọng tôi');
      expect(voiceLabelSetFor(clonedVoice).isUserCreated, isTrue);
      expect(voiceLabelSetFor(clonedVoice).attributes, isEmpty);
    });

    test('dấu giới tính: không khai thì KHÔNG mặc định là nữ', () {
      expect(voiceGenderMark(_voice(gender: 'male')), '♂');
      expect(voiceGenderMark(_voice(gender: 'female')), '♀');
      expect(voiceGenderMark(_voice(gender: 'unknown')), '');
      expect(voiceGenderMark(_voice(gender: 'neural')), '');
    });

    test('gợi ý công dụng chỉ theo nhãn phong cách, không hứa hơn', () {
      final vi = _tr('vi');
      expect(voiceUsageHintFor(_voice(style: 'tu_nhien'), vi),
          'Gợi ý: nghe và đọc thông thường');
      expect(voiceUsageHintFor(_voice(style: 'doc_truyen'), vi),
          'Gợi ý: truyện và bài kể dài');
      expect(voiceUsageHintFor(_voice(style: 'tin_tuc'), vi),
          'Gợi ý: bản tin và thông báo');
      expect(voiceUsageHintFor(_voice(), vi), isNull);
      expect(voiceUsageHintSource(VieneuVoiceStyle.unknown), isNull);
      // Locale khác: gợi ý dịch theo cùng nguồn, không rơi về tiếng Việt.
      expect(voiceUsageHintFor(_voice(style: 'tin_tuc'), _tr('zh')),
          '适合新闻与公告');
    });

    test('thiếu phong cách ⇒ KHÔNG suy gợi ý (mọi giọng thiếu style)', () {
      // Quy tắc chung, không chỉ fixture: style không có nguồn thì không nhãn
      // phong cách, không câu gợi ý, không suy từ tên/locale/description.
      final turbo = VieneuVoiceCatalog.parse(
        _read('assets/tts/vieneu/voices_v3_turbo.json'),
        profile: VieneuVoiceProfile.turboV3,
      );
      final nano = VieneuVoiceCatalog.parse(
        _nanoOwnerFixture,
        profile: VieneuVoiceProfile.nanoV3,
      );
      var checked = 0;
      for (final catalog in <VieneuVoiceCatalog>[turbo, nano]) {
        for (final info in catalog.voices) {
          if (info.style != VieneuVoiceStyle.unknown) continue;
          checked++;
          final voice = _fromInfo(info);
          expect(voiceLabelSetFor(voice).usageStyle, VieneuVoiceStyle.unknown);
          expect(voiceUsageHintFor(voice), isNull, reason: info.name);
          expect(voiceSecondaryLineFor(voice), isNot(contains('Gợi ý')),
              reason: info.name);
          expect(voiceLabelSetFor(voice).attributes.where((a) =>
              a == VoiceAttribute.styleNatural ||
              a == VoiceAttribute.styleStorytelling ||
              a == VoiceAttribute.styleNews), isEmpty, reason: info.name);
        }
      }
      expect(checked, greaterThanOrEqualTo(4),
          reason: 'fixture Nano có 4 giọng cố ý thiếu phong cách');
      // Và một giọng hoàn toàn không có metadata: không nhãn, không gợi ý.
      final blank = _voice(name: 'Lạ', gender: 'unknown');
      expect(voiceUsageHintFor(blank), isNull);
      expect(voiceSecondaryLineFor(blank), isNot(contains('Gợi ý')));
      expect(voiceMetadataLineFor(blank),
          'Chưa có thông tin về giọng (giới tính, miền, phong cách)');
    });

    test('dòng metadata không bao giờ rỗng và không lộ ID lưu trữ', () {
      final vi = _tr('vi');
      final turboInfo = VieneuVoiceCatalog.parse(
        _read('assets/tts/vieneu/voices_v3_turbo.json'),
        profile: VieneuVoiceProfile.turboV3,
      ).defaultVoice!;
      final line = voiceMetadataLineFor(_fromInfo(turboInfo), vi);
      expect(line, 'Giọng nam · Miền Bắc · Phong cách tự nhiên');
      expect(line.contains('minh_quan_pro'), isFalse);

      expect(
        voiceMetadataLineFor(_voice(name: 'X'), vi),
        'Chưa có thông tin về giọng (giới tính, miền, phong cách)',
      );
      expect(
        voiceMetadataLineFor(_voice(origin: 'cloned'), vi),
        'Giọng do bạn tạo',
      );
      // Dòng phụ kỹ thuật luôn có ngôn ngữ, kèm gợi ý khi có.
      expect(
        voiceSecondaryLineFor(_voice(style: 'tin_tuc', language: 'vi-VN'), vi),
        'vi-VN · neural · Gợi ý: bản tin và thông báo',
      );
      // Không có style ⇒ không bịa gợi ý.
      expect(voiceSecondaryLineFor(_voice(language: 'en-US'), vi), 'en-US · neural');
    });

    test('ID lưu trữ trên thanh chọn nhanh đổi thành TÊN, không lộ mã', () {
      // VieNeu: luật ID đã biết ⇒ quy đổi được mà không cần đọc đĩa.
      expect(storedVoiceDisplayName('vieneu_tts', 'minh_quan_pro'), 'Hải Đăng');
      expect(storedVoiceDisplayName('vieneu_tts', 'preset_Trúc Ly'), 'Trúc Ly');
      expect(storedVoiceDisplayName('vieneu_tts', ' preset_Quang Sơn '), 'Quang Sơn');
      // Engine khác: ID thường đã là tên (Piper) ⇒ giữ nguyên, không cắt bừa.
      expect(storedVoiceDisplayName('piper_tts', 'vi_VN-vais1000-medium'),
          'vi_VN-vais1000-medium');
      expect(storedVoiceDisplayName('edge_tts', 'vi-VN-HoaiMyNeural'),
          'vi-VN-HoaiMyNeural');
      // Rỗng/khoảng trắng ⇒ rỗng để UI tự quyết định «Mặc định».
      expect(storedVoiceDisplayName('vieneu_tts', null), '');
      expect(storedVoiceDisplayName('vieneu_tts', '   '), '');
      // ID lạ không khớp luật nào ⇒ trả nguyên, không đoán tên.
      expect(storedVoiceDisplayName('vieneu_tts', 'my_clone_01'), 'my_clone_01');
      expect(storedVoiceDisplayName('vieneu_tts', 'preset_'), 'preset_');
    });
  });

  group('THƯ-45 · i18n: 8 locale, không rơi về tiếng Việt', () {
    test('mọi nhãn mới có bản dịch đủ 8 locale và không còn tiếng Việt', () {
      for (final label in _newUiLabels) {
        final english = AppUITranslations.translate(label, 'en');
        expect(english, isNot(label), reason: 'thiếu en cho «$label»');
        expect(_viOnly.hasMatch(english), isFalse,
            reason: 'en còn tiếng Việt: $label → $english');
        for (final locale in _priorityLocales) {
          final value = AppUITranslations.translate(label, locale);
          expect(value.trim(), isNotEmpty, reason: '$label [$locale]');
          expect(_viOnly.hasMatch(value), isFalse,
              reason: 'Rule #5: $label [$locale] → $value');
        }
        // Locale không ưu tiên (de/fr/es…) rơi về English, KHÔNG về tiếng Việt.
        for (final locale in <String>['de', 'fr', 'es', 'ar', 'bn']) {
          final value = AppUITranslations.translate(label, locale);
          expect(_viOnly.hasMatch(value), isFalse,
              reason: 'Rule #5: $label [$locale] → $value');
          expect(value, english, reason: '$label [$locale] phải fallback en');
        }
      }
    });

    test('locale vi giữ nguyên nguồn', () {
      for (final label in _newUiLabels) {
        expect(AppUITranslations.translate(label, 'vi'), label);
      }
    });
  });

  group('THƯ-45 · widget: bảng chọn giọng dùng chung', () {
    final catalog = VieneuVoiceCatalog.parse(
      _read('assets/tts/vieneu/voices_v3_turbo.json'),
      profile: VieneuVoiceProfile.turboV3,
    );

    testWidgets('tên + giới tính/miền/phong cách hiện đúng, không có «unknown»',
        (tester) async {
      final voices = <TtsVoice>[
        _fromInfo(catalog.byName('Quang Sơn')!),
        _fromInfo(catalog.byName('Ngọc Trân')!),
        _fromInfo(catalog.byName('Thùy Dung')!),
      ];
      await _openPicker(tester, voices: voices);

      expect(find.text('Quang Sơn'), findsOneWidget);
      expect(find.text('Giọng nam · Miền Trung · Phong cách tự nhiên'),
          findsOneWidget);
      expect(find.text('Giọng nữ · Miền Trung · Phong cách tự nhiên'),
          findsOneWidget);
      expect(find.text('Giọng nữ · Miền Nam · Phong cách tin tức'),
          findsOneWidget);
      expect(find.textContaining('Gợi ý: bản tin và thông báo'), findsOneWidget);
      expect(find.textContaining('unknown'), findsNothing);
      expect(find.textContaining('neural · neural'), findsNothing);
    });

    testWidgets('giọng chưa có thông tin và giọng người dùng tạo', (tester) async {
      final voices = <TtsVoice>[
        _voice(id: 'piper_x', name: 'piper_x', gender: 'neural',
            engine: 'piper_tts'),
        _voice(id: 'cloned_1', name: 'Giọng tôi', origin: 'cloned'),
      ];
      await _openPicker(tester, voices: voices);

      expect(find.text('Chưa có thông tin về giọng (giới tính, miền, phong cách)'),
          findsOneWidget);
      expect(find.text('Giọng do bạn tạo'), findsOneWidget);
      expect(find.textContaining('neural · neural'), findsNothing);
    });

    testWidgets('thiếu phong cách: sheet KHÔNG hiện «Phong cách»/«Gợi ý»',
        (tester) async {
      // Đúng ca HUB nêu: chỉ có giới tính + miền (Adam/Trúc Ly/Minh Quân/Mạnh
      // Dũng trong fixture Nano). UI phải hiện đúng 2 thông tin đó và KHÔNG
      // tự thêm phong cách hay câu gợi ý.
      final voices = <TtsVoice>[
        _voice(id: 'preset_Trúc Ly', name: 'Trúc Ly', gender: 'female',
            region: 'north'),
        _voice(id: 'preset_Adam', name: 'Adam', gender: 'male', region: 'south'),
      ];
      await _openPicker(tester, voices: voices);

      expect(find.text('Giọng nữ · Miền Bắc'), findsOneWidget);
      expect(find.text('Giọng nam · Miền Nam'), findsOneWidget);
      expect(find.textContaining('Phong cách'), findsNothing);
      expect(find.textContaining('Gợi ý'), findsNothing);
    });

    testWidgets('chọn xong trả đúng ID lưu trữ cho engine', (tester) async {
      final info = catalog.byName('Mỹ Duyên')!;
      final captured = await _captureSelection(
        tester,
        voices: <TtsVoice>[_fromInfo(info)],
        tapText: 'Mỹ Duyên',
      );
      expect(captured, isNotNull);
      expect(captured!.engine, 'vieneu_tts');
      expect(captured.voice, info.storageId);
      expect(captured.voice, isNot(info.name));
      expect(captured.locale, 'vi-VN');
    });

    testWidgets('chọn «kế thừa» không đổi giọng (voice null)', (tester) async {
      final captured = await _captureSelection(
        tester,
        voices: <TtsVoice>[_fromInfo(catalog.byName('Trúc Ly')!)],
        tapText: 'Kế thừa',
      );
      expect(captured, isNotNull);
      expect(captured!.voice, isNull);
    });

    testWidgets('màn 320×640 + phóng chữ 1.6×: không tràn, chữ vẫn đủ',
        (tester) async {
      final voices = <TtsVoice>[
        _fromInfo(catalog.byName('Adam bựa')!),
        _fromInfo(catalog.byName('Ngọc Trân')!),
        _voice(id: 'cloned_1', name: 'Giọng tôi', origin: 'cloned'),
      ];
      await _openPicker(
        tester,
        voices: voices,
        textScale: 1.6,
        size: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Giọng nam · Miền Bắc'), findsOneWidget);
      expect(find.textContaining('Giọng nữ · Miền Trung'), findsOneWidget);
      // Màn thấp + chữ lớn ⇒ mục thứ ba nằm dưới đáy danh sách: cuộn tới nó
      // (đúng thao tác người dùng) thay vì đòi nó hiện sẵn.
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(find.text('Giọng do bạn tạo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('locale en: nhãn dịch sang English, không còn tiếng Việt',
        (tester) async {
      await _openPicker(
        tester,
        voices: <TtsVoice>[_fromInfo(catalog.byName('Quang Sơn')!)],
        locale: const Locale('en'),
      );
      expect(find.text('Male voice · Central accent · Natural style'),
          findsOneWidget);
      expect(find.textContaining('Suggested for everyday listening and reading'),
          findsOneWidget);
    });

    testWidgets('TalkBack: một nhãn semantics đọc trọn thông tin giọng',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(
        Scaffold(
          body: VoiceAttributeChips(voice: _fromInfo(catalog.byName('Trúc Ly')!)),
        ),
      ));
      final node = tester.getSemantics(find.byType(VoiceAttributeChips));
      expect(
        node.label,
        contains('Giọng nữ · Miền Bắc · Phong cách tự nhiên'),
      );
      expect(find.text('Giọng nữ'), findsOneWidget);
      expect(find.text('Miền Bắc'), findsOneWidget);
      expect(find.text('Phong cách tự nhiên'), findsOneWidget);
      // WidgetTester đòi dispose TRƯỚC khi kết thúc test (tearDown là quá muộn).
      handle.dispose();
    });

    testWidgets('giọng không rõ: chip «chưa có thông tin» thay vì đoán',
        (tester) async {
      await tester.pumpWidget(_host(
        Scaffold(body: VoiceAttributeChips(voice: _voice(gender: 'unknown'))),
      ));
      expect(
        find.text('Chưa có thông tin về giọng (giới tính, miền, phong cách)'),
        findsOneWidget,
      );
      expect(find.text('Giọng nam'), findsNothing);
      expect(find.text('Giọng nữ'), findsNothing);
    });
  });
}

/// Mở bảng chọn giọng và ghi lại giá trị nó trả về (không mock widget).
Future<ReaderVoicePreference?> _captureSelection(
  WidgetTester tester, {
  required List<TtsVoice> voices,
  required String tapText,
  Locale locale = const Locale('vi'),
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  ReaderVoicePreference? captured;
  await tester.pumpWidget(_host(
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async {
              captured = await showVoicePickerSheet(
                context,
                title: 'Giọng đọc',
                engineId: 'vieneu_tts',
                voices: voices,
                inheritLabel: 'Kế thừa',
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
    locale: locale,
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(tapText));
  await tester.pumpAndSettle();
  return captured;
}
