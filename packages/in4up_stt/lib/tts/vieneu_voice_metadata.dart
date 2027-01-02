// packages/in4up_stt/lib/tts/vieneu_voice_metadata.dart
//
// VIENEU-VOICE-INFO-001 (THƯ-45) — metadata của giọng đọc: giới tính, miền,
// phong cách, thứ tự gợi ý (featured), tên cũ (alias), và ID lưu trữ.
//
// Vì sao phải có một tầng riêng thay vì đọc JSON rải rác ở từng màn:
//   * Engine đang bỏ TOÀN BỘ metadata khi cài preset (`parseVieneuPresets` chỉ
//     giữ tên + mã âm thanh) ⇒ UI chỉ còn cái tên, người dùng phải đoán
//     «Trúc Ly» là nam hay nữ, miền nào, hợp đọc truyện hay đọc tin.
//   * Cùng một cái tên có thể xuất hiện ở HAI catalog khác nhau với metadata
//     khác nhau. Theo THƯ-45: danh sách Nano do Owner cung cấp ghi Mỹ Duyên /
//     Đức Trí là miền Bắc, còn asset Turbo ghi miền Nam; alias Turbo
//     (`Anh Khôi` → `Thiện Minh`, `Minh Quân` → `Hải Đăng`,
//     `Mạnh Dũng` → `Quốc Tuấn`) KHÔNG áp dụng cho Nano. Vì vậy mọi tra cứu
//     ở đây đều nằm trong MỘT profile (`VieneuVoiceProfile`) — không có hàm
//     nào trộn hai catalog, và ID lưu trữ của profile không mặc định được
//     namespace để hai giọng trùng tên không ghi đè thư mục của nhau.
//
// Nguyên tắc dữ liệu (đúng yêu cầu «không đoán»):
//   * Chỉ nhận giá trị nguồn thật sự có. Giới tính lạ/rỗng ⇒ `unknown`;
//     miền lạ ⇒ `unknown`; phong cách lạ ⇒ `unknown`. KHÔNG suy từ tên giọng,
//     không suy từ mô tả, không suy từ ngôn ngữ.
//   * `description` của asset là chuỗi của nhà phát hành — giữ nguyên ở
//     [VieneuVoiceInfo.assetDescription] để đối chiếu, nhưng UI không hiển thị
//     nó như chrome (nó là tiếng Việt tự do, không qua được cổng i18n).
//   * JSON hỏng / thiếu `presets` ⇒ catalog RỖNG (`malformed == true`), không
//     ném lỗi: một file hỏng không được làm sập danh sách giọng đang có trên
//     máy người dùng.
//
// Không có Flutter, không có plugin: chạy được trên VM trong test.

import 'dart:convert';

import 'vieneu_nano_catalog.dart' show kVieneuNanoDiskPrefix;
import 'vieneu_tts_paths.dart' show kVieneuDefaultVoiceId, sanitizeVieneuVoiceId;

/// Một profile giọng (một catalog riêng). Turbo và Nano là HAI roster độc lập.
enum VieneuVoiceProfile {
  /// VieNeu v3 Turbo — catalog đang đóng gói trong app
  /// (`assets/tts/vieneu/voices_v3_turbo.json`).
  turboV3,

  /// VieNeu v3 Nano — THƯ-46 (`VIENEU-NANO-001`) đã nhập catalog riêng
  /// (`vieneu_nano_catalog.dart`: id logic `nano/<tên>`, thư mục `nano__<tên>`).
  /// Ở đây chỉ khai báo NAMESPACE cho metadata và KHÔNG sinh giọng ảo: app chưa
  /// đóng gói `voices_v3_nano.json` (xem [assetPath]), và danh sách/âm thanh
  /// Nano vẫn do THƯ-46 quyết định.
  nanoV3,
}

extension VieneuVoiceProfileInfo on VieneuVoiceProfile {
  /// Định danh bền vững của profile (dùng cho prefs/log, không phải tên UI).
  String get id => switch (this) {
        VieneuVoiceProfile.turboV3 => 'vieneu_v3_turbo',
        VieneuVoiceProfile.nanoV3 => 'vieneu_v3_nano',
      };

  /// Tiền tố ID lưu trữ của các preset KHÔNG phải giọng mặc định.
  ///
  /// Turbo giữ nguyên `preset_` vì ID này đã nằm trong prefs, khoá cache TTS
  /// và thư mục `_builtin_voices/` của người dùng cũ — đổi là mất giọng đã
  /// chọn. Nano dùng `nano__` — ĐÚNG bằng `kVieneuNanoDiskPrefix` của THƯ-46
  /// (`vieneu_nano_catalog.dart`), để metadata và thư mục giọng thật của Nano
  /// không bao giờ lệch namespace (và `Mỹ Duyên` của Nano không trỏ vào
  /// `preset_Mỹ Duyên` của Turbo).
  String get presetIdPrefix => switch (this) {
        VieneuVoiceProfile.turboV3 => 'preset_',
        VieneuVoiceProfile.nanoV3 => kVieneuNanoDiskPrefix,
      };

  /// ID lưu trữ RIÊNG của giọng mặc định, `null` = dùng luật chung
  /// `presetIdPrefix + tên đã sanitize`.
  ///
  /// Turbo phải giữ đúng ID cũ `minh_quan_pro` (nằm trong prefs người dùng),
  /// còn Nano không có di sản nào để bảo vệ: giọng mặc định Nano dùng chính
  /// thư mục `nano__<tên>` như THƯ-46 đang tạo (xem `VieneuNanoVoice.diskId`).
  String? get defaultStorageId => switch (this) {
        VieneuVoiceProfile.turboV3 => kVieneuDefaultVoiceId,
        VieneuVoiceProfile.nanoV3 => null,
      };

  /// Asset đóng gói của profile, `null` khi app chưa có (Nano).
  String? get assetPath => switch (this) {
        VieneuVoiceProfile.turboV3 => 'assets/tts/vieneu/voices_v3_turbo.json',
        VieneuVoiceProfile.nanoV3 => null,
      };
}

/// Giới tính giọng đọc. `unknown` = nguồn KHÔNG cung cấp (không phải «đoán là nam»).
enum VieneuVoiceGender {
  male,
  female,
  unknown;

  /// Khoá ổn định (dùng chung với `TtsVoice.gender` của các engine khác).
  String get id => switch (this) {
        VieneuVoiceGender.male => 'male',
        VieneuVoiceGender.female => 'female',
        VieneuVoiceGender.unknown => 'unknown',
      };

  static VieneuVoiceGender parse(Object? raw) {
    if (raw is! String) return VieneuVoiceGender.unknown;
    switch (raw.trim().toLowerCase()) {
      case 'male':
        return VieneuVoiceGender.male;
      case 'female':
        return VieneuVoiceGender.female;
      default:
        // Không đoán: `m`, `f`, `nam`, `nữ`, `boy`… đều là `unknown` cho tới
        // khi nguồn nói rõ.
        return VieneuVoiceGender.unknown;
    }
  }
}

/// Miền giọng (Bắc / Trung / Nam).
enum VieneuVoiceRegion {
  north,
  central,
  south,
  unknown;

  String get id => switch (this) {
        VieneuVoiceRegion.north => 'north',
        VieneuVoiceRegion.central => 'central',
        VieneuVoiceRegion.south => 'south',
        VieneuVoiceRegion.unknown => 'unknown',
      };

  /// Nhận cả nhãn tiếng Việt trong asset (`Bắc`, `Trung`, `Nam`) và dạng
  /// ASCII (`bac`, `trung`, `nam`) / tiếng Anh (`north`…). Dấu được gộp trước
  /// khi so, nên `BẮC` và `Bắc` cùng một miền. Giá trị khác ⇒ `unknown`.
  static VieneuVoiceRegion parse(Object? raw) {
    if (raw is! String) return VieneuVoiceRegion.unknown;
    switch (_fold(raw)) {
      case 'bac':
      case 'mien bac':
      case 'north':
        return VieneuVoiceRegion.north;
      case 'trung':
      case 'mien trung':
      case 'central':
        return VieneuVoiceRegion.central;
      case 'nam':
      case 'mien nam':
      case 'south':
        return VieneuVoiceRegion.south;
      default:
        return VieneuVoiceRegion.unknown;
    }
  }
}

/// Phong cách / chất giọng theo nhãn của nhà phát hành.
enum VieneuVoiceStyle {
  /// `tu_nhien` — đọc tự nhiên.
  natural,

  /// `doc_truyen` — kể/đọc truyện.
  storytelling,

  /// `tin_tuc` — bản tin.
  news,
  unknown;

  String get id => switch (this) {
        VieneuVoiceStyle.natural => 'natural',
        VieneuVoiceStyle.storytelling => 'storytelling',
        VieneuVoiceStyle.news => 'news',
        VieneuVoiceStyle.unknown => 'unknown',
      };

  /// Nhãn gốc trong asset là `tu_nhien` / `doc_truyen` / `tin_tuc`. Nhận thêm
  /// dạng có khoảng trắng và tiếng Anh; KHÔNG suy từ `description`.
  static VieneuVoiceStyle parse(Object? raw) {
    if (raw is! String) return VieneuVoiceStyle.unknown;
    final folded = _fold(raw).replaceAll('_', ' ');
    switch (folded) {
      case 'tu nhien':
      case 'doc tu nhien':
      case 'natural':
        return VieneuVoiceStyle.natural;
      case 'doc truyen':
      case 'ke chuyen':
      case 'ke truyen':
      case 'storytelling':
      case 'story':
        return VieneuVoiceStyle.storytelling;
      case 'tin tuc':
      case 'ban tin':
      case 'news':
        return VieneuVoiceStyle.news;
      default:
        return VieneuVoiceStyle.unknown;
    }
  }
}

/// Gộp dấu tiếng Việt + hạ chữ thường + gộp khoảng trắng. Chỉ dùng để SO KHỚP
/// nhãn đã biết, không dùng để hiển thị.
String _fold(String raw) {
  const map = <String, String>{
    'a': 'àáảãạăằắẳẵặâầấẩẫậ',
    'e': 'èéẻẽẹêềếểễệ',
    'i': 'ìíỉĩị',
    'o': 'òóỏõọôồốổỗộơờớởỡợ',
    'u': 'ùúủũụưừứửữự',
    'y': 'ỳýỷỹỵ',
    'd': 'đ',
  };
  final buffer = StringBuffer();
  for (final rune in raw.trim().toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    var replaced = char;
    map.forEach((plain, accented) {
      if (accented.contains(char)) replaced = plain;
    });
    buffer.write(replaced);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Một giọng trong MỘT profile, kèm mọi thứ nguồn thật sự nói về nó.
class VieneuVoiceInfo {
  const VieneuVoiceInfo({
    required this.profile,
    required this.name,
    required this.storageId,
    this.gender = VieneuVoiceGender.unknown,
    this.region = VieneuVoiceRegion.unknown,
    this.style = VieneuVoiceStyle.unknown,
    this.featured,
    this.isDefault = false,
    this.aliases = const <String>[],
    this.assetDescription,
  });

  /// Profile sở hữu thông tin này — mọi tra cứu phải khớp profile.
  final VieneuVoiceProfile profile;

  /// Tên hiển thị chuẩn (key trong `presets` của asset).
  final String name;

  /// ID lưu trữ trên đĩa / trong prefs (xem [VieneuVoiceProfileInfo]).
  final String storageId;

  final VieneuVoiceGender gender;
  final VieneuVoiceRegion region;
  final VieneuVoiceStyle style;

  /// Thứ tự gợi ý của biên tập viên (1..10), `null` nếu không featured.
  final int? featured;

  /// Là `default_voice` của chính profile này.
  final bool isDefault;

  /// Tên cũ vẫn phải chọn đúng giọng này (alias của RIÊNG profile).
  final List<String> aliases;

  /// `description` nguyên văn của asset — dữ liệu nguồn, KHÔNG phải chuỗi UI.
  final String? assetDescription;

  /// Nguồn có nói được điều gì về giọng này không? `false` ⇒ UI phải ghi
  /// «chưa có thông tin» thay vì bịa.
  bool get hasAnyAttribute => gender != VieneuVoiceGender.unknown ||
      region != VieneuVoiceRegion.unknown ||
      style != VieneuVoiceStyle.unknown;

  VieneuVoiceInfo copyWith({
    VieneuVoiceGender? gender,
    VieneuVoiceRegion? region,
    VieneuVoiceStyle? style,
    int? featured,
    bool? isDefault,
    List<String>? aliases,
    String? assetDescription,
  }) =>
      VieneuVoiceInfo(
        profile: profile,
        name: name,
        storageId: storageId,
        gender: gender ?? this.gender,
        region: region ?? this.region,
        style: style ?? this.style,
        featured: featured ?? this.featured,
        isDefault: isDefault ?? this.isDefault,
        aliases: aliases ?? this.aliases,
        assetDescription: assetDescription ?? this.assetDescription,
      );

  @override
  String toString() => 'VieneuVoiceInfo(${profile.id}/$name → $storageId, '
      '${gender.id}, ${region.id}, ${style.id})';
}

/// Catalog giọng của MỘT profile, đọc từ JSON của nguồn (asset hoặc fixture).
///
/// Không giữ dữ liệu âm thanh: `speaker_emb`/`codes` vẫn do
/// `vieneu_voice_import.dart` xử lý. Ở đây chỉ có metadata để hiển thị.
class VieneuVoiceCatalog {
  VieneuVoiceCatalog._({
    required this.profile,
    required List<VieneuVoiceInfo> voices,
    required this.defaultVoiceName,
    required this.malformed,
    required Map<String, List<String>> droppedAliases,
  })  : voices = List<VieneuVoiceInfo>.unmodifiable(voices),
        droppedAliases = Map<String, List<String>>.unmodifiable(
          droppedAliases.map((key, value) =>
              MapEntry(key, List<String>.unmodifiable(value))),
        ) {
    for (final voice in this.voices) {
      _byStorageId[voice.storageId] = voice;
      _byName[voice.name] = voice;
    }
  }

  /// Catalog rỗng (ví dụ chưa có asset của profile) — KHÔNG sinh giọng ảo.
  factory VieneuVoiceCatalog.empty(VieneuVoiceProfile profile) =>
      VieneuVoiceCatalog._(
        profile: profile,
        voices: const <VieneuVoiceInfo>[],
        defaultVoiceName: null,
        malformed: false,
        droppedAliases: const <String, List<String>>{},
      );

  /// Đọc JSON dạng upstream: `{meta, default_voice, presets: {tên: {...}}}`.
  ///
  /// Chấp nhận thêm khoá `voices` (một số mirror đổi tên). Bỏ qua preset
  /// không phải Map hoặc có tên rỗng. Không ném lỗi với JSON hỏng.
  factory VieneuVoiceCatalog.parse(
    String text, {
    required VieneuVoiceProfile profile,
    String? defaultStorageId,
  }) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      return VieneuVoiceCatalog._(
        profile: profile,
        voices: const <VieneuVoiceInfo>[],
        defaultVoiceName: null,
        malformed: true,
        droppedAliases: const <String, List<String>>{},
      );
    }
    if (decoded is! Map) {
      return VieneuVoiceCatalog._(
        profile: profile,
        voices: const <VieneuVoiceInfo>[],
        defaultVoiceName: null,
        malformed: true,
        droppedAliases: const <String, List<String>>{},
      );
    }
    final presets = decoded['presets'] ?? decoded['voices'];
    final defaultName = _nonEmpty(decoded['default_voice']);
    if (presets is! Map) {
      return VieneuVoiceCatalog._(
        profile: profile,
        voices: const <VieneuVoiceInfo>[],
        defaultVoiceName: defaultName,
        malformed: true,
        droppedAliases: const <String, List<String>>{},
      );
    }

    final defaultId = defaultStorageId ?? profile.defaultStorageId;
    final voices = <VieneuVoiceInfo>[];
    final seenNames = <String>{};
    final seenIds = <String>{};
    for (final entry in presets.entries) {
      final name = _nonEmpty(entry.key);
      final value = entry.value;
      if (name == null || value is! Map) continue;
      if (!seenNames.add(name)) continue;
      final isDefault = defaultName != null && name == defaultName;
      // Luật chung của profile; profile có ID mặc định riêng (Turbo:
      // `minh_quan_pro`) thì giọng mặc định dùng ID đó để không mất lựa chọn
      // đã lưu của người dùng cũ.
      final generalId = '${profile.presetIdPrefix}${sanitizeVieneuVoiceId(name)}';
      final storageId = isDefault ? (defaultId ?? generalId) : generalId;
      if (storageId.isEmpty) continue;
      // Hai tên khác nhau có thể sanitize về CÙNG một ID (`A/B` và `A:B`).
      // Giữ giọng đầu tiên: không được để giọng sau ghi đè dữ liệu đã cài.
      if (!seenIds.add(storageId)) continue;
      voices.add(VieneuVoiceInfo(
        profile: profile,
        name: name,
        storageId: storageId,
        gender: VieneuVoiceGender.parse(value['gender']),
        region: VieneuVoiceRegion.parse(value['region']),
        style: VieneuVoiceStyle.parse(value['style']),
        featured: _featuredRank(value['featured']),
        isDefault: isDefault,
        aliases: _aliases(value['aliases']),
        assetDescription: _nonEmpty(value['description']),
      ));
    }

    // Alias chỉ được trỏ tới MỘT giọng canonical của profile này. Alias trùng
    // tên một giọng khác ⇒ bỏ (không âm thầm đổi giọng người dùng đã chọn).
    final canonicalNames = voices.map((voice) => voice.name).toSet();
    final dropped = <String, List<String>>{};
    final resolved = <VieneuVoiceInfo>[];
    for (final voice in voices) {
      final kept = <String>[];
      for (final alias in voice.aliases) {
        if (canonicalNames.contains(alias) || alias == voice.name) {
          dropped.putIfAbsent(voice.name, () => <String>[]).add(alias);
          continue;
        }
        kept.add(alias);
      }
      resolved.add(kept.length == voice.aliases.length
          ? voice
          : voice.copyWith(aliases: kept));
    }

    return VieneuVoiceCatalog._(
      profile: profile,
      voices: resolved,
      defaultVoiceName: defaultName,
      malformed: false,
      droppedAliases: dropped,
    );
  }

  /// `null` thay vì ném lỗi — dùng ở chỗ không muốn một asset hỏng làm chết
  /// danh sách giọng đang có trên máy.
  static VieneuVoiceCatalog? tryParse(
    String? text, {
    required VieneuVoiceProfile profile,
    String? defaultStorageId,
  }) {
    if (text == null) return null;
    final catalog = VieneuVoiceCatalog.parse(
      text,
      profile: profile,
      defaultStorageId: defaultStorageId,
    );
    return catalog.malformed ? null : catalog;
  }

  final VieneuVoiceProfile profile;

  /// Giọng theo đúng thứ tự trong nguồn (không sắp lại — thứ tự gợi ý nằm ở
  /// [featured]).
  final List<VieneuVoiceInfo> voices;

  /// `default_voice` của nguồn, `null` nếu nguồn không khai.
  final String? defaultVoiceName;

  /// JSON hỏng / mất hẳn `presets`.
  final bool malformed;

  /// Alias bị bỏ vì trùng tên một giọng canonical khác (giữ để test/đối chiếu).
  final Map<String, List<String>> droppedAliases;

  final Map<String, VieneuVoiceInfo> _byStorageId = <String, VieneuVoiceInfo>{};
  final Map<String, VieneuVoiceInfo> _byName = <String, VieneuVoiceInfo>{};

  bool get isEmpty => voices.isEmpty;

  VieneuVoiceInfo? get defaultVoice =>
      defaultVoiceName == null ? null : _byName[defaultVoiceName];

  /// Giọng được biên tập gợi ý, theo thứ tự `featured` 1..10.
  List<VieneuVoiceInfo> get featured {
    final ranked = voices.where((voice) => voice.featured != null).toList()
      ..sort((a, b) => a.featured!.compareTo(b.featured!));
    return List<VieneuVoiceInfo>.unmodifiable(ranked);
  }

  List<String> get storageIds =>
      List<String>.unmodifiable(voices.map((voice) => voice.storageId));

  Map<String, VieneuVoiceInfo> get byStorageIdIndex =>
      Map<String, VieneuVoiceInfo>.unmodifiable(_byStorageId);

  /// Tra theo ID lưu trữ (đường engine dùng khi quét thư mục giọng).
  VieneuVoiceInfo? byStorageId(String? id) {
    final key = id?.trim() ?? '';
    if (key.isEmpty) return null;
    return _byStorageId[key];
  }

  /// Tra theo tên hiển thị (đúng từng ký tự trước, rồi không phân biệt
  /// hoa/thường + dấu).
  VieneuVoiceInfo? byName(String name) {
    final key = name.trim();
    if (key.isEmpty) return null;
    final exact = _byName[key];
    if (exact != null) return exact;
    final folded = _fold(key);
    for (final voice in voices) {
      if (_fold(voice.name) == folded) return voice;
    }
    return null;
  }

  /// Tra một chuỗi bất kỳ người dùng/nguồn đưa vào: ID lưu trữ → tên chuẩn →
  /// tên cũ (alias). CHỈ trong profile này; alias của profile khác không bao
  /// giờ được trả về.
  VieneuVoiceInfo? resolve(String raw) {
    final key = raw.trim();
    if (key.isEmpty) return null;
    final byId = _byStorageId[key];
    if (byId != null) return byId;
    final canonical = byName(key);
    if (canonical != null) return canonical;
    final folded = _fold(key);
    for (final voice in voices) {
      for (final alias in voice.aliases) {
        if (_fold(alias) == folded) return voice;
      }
    }
    return null;
  }
}

/// Metadata của catalog cho MỘT giọng đã lưu trên máy (nguồn duy nhất cho UI).
///
/// Chỉ trả về khi CẢ BA điều kiện đều đúng:
///   1. giọng đó là giọng ĐÓNG SẴN (`origin == 'preset'`) — dữ liệu giọng người
///      dùng import/clone là của người dùng, không tự phân loại;
///   2. catalog có đúng ID lưu trữ đó;
///   3. tên hiển thị đi kèm không mâu thuẫn với tên canonical (khi có tên).
///
/// Điều kiện (3) chặn ca người dùng tự đặt thư mục trùng ID preset nhưng đổi
/// tên: gán nhãn giới tính/miền/phong cách của preset lúc đó là thông tin SAI.
VieneuVoiceInfo? vieneuCatalogMetadataFor({
  required VieneuVoiceCatalog? catalog,
  required String voiceId,
  required String origin,
  String? storedName,
}) {
  if (catalog == null || origin != 'preset') return null;
  final info = catalog.byStorageId(voiceId);
  if (info == null) return null;
  final name = storedName?.trim() ?? '';
  if (name.isEmpty) return info;
  if (_fold(name) != _fold(info.name)) return null;
  return info;
}

/// Hai catalog PHẢI không dùng chung ID lưu trữ (nếu chung, giọng của profile
/// này sẽ ghi đè thư mục giọng của profile kia). Trả về danh sách ID trùng để
/// test/báo cáo; rỗng = an toàn.
List<String> vieneuStorageIdCollisions(
  Iterable<VieneuVoiceCatalog> catalogs,
) {
  final owner = <String, VieneuVoiceProfile>{};
  final collisions = <String>[];
  for (final catalog in catalogs) {
    for (final voice in catalog.voices) {
      final previous = owner[voice.storageId];
      if (previous != null && previous != voice.profile) {
        collisions.add('${voice.storageId} (${previous.id} ↔ ${voice.profile.id})');
      } else if (previous == null) {
        owner[voice.storageId] = voice.profile;
      }
    }
  }
  return collisions;
}

String? _nonEmpty(Object? raw) {
  if (raw is! String) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

int? _featuredRank(Object? raw) {
  int? value;
  if (raw is int) {
    value = raw;
  } else if (raw is num) {
    value = raw == raw.roundToDouble() ? raw.toInt() : null;
  } else if (raw is String) {
    value = int.tryParse(raw.trim());
  }
  if (value == null || value < 1) return null;
  return value;
}

List<String> _aliases(Object? raw) {
  if (raw is String) {
    final alias = raw.trim();
    return alias.isEmpty ? const <String>[] : <String>[alias];
  }
  if (raw is! List) return const <String>[];
  final aliases = <String>[];
  for (final item in raw) {
    if (item is! String) continue;
    final alias = item.trim();
    if (alias.isEmpty || aliases.contains(alias)) continue;
    aliases.add(alias);
  }
  return List<String>.unmodifiable(aliases);
}
