import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'random_access_source.dart';
import 'ripemd128.dart';

/// A typed MDD error whose short [code] can be shown to the user without
/// exposing paths or dictionary contents.
class MddFormatException extends FormatException {
  final String code;
  MddFormatException(this.code, String message) : super(message);
}

/// A deliberately limited MDict 2.0 resource reader. This is not a renderer.
/// The caller owns [source], must serialize operations, and must close it.
/// Only the key-block index is loaded at open; key and record blocks are
/// decoded on demand, so large resource archives do not require a key map in
/// memory. Keywords inside the index may be obfuscated (MDict `Encrypted="2"`).
class MddReader {
  static const int maxMetadataBytes = 64 * 1024 * 1024;
  static const int maxBlockBytes = 16 * 1024 * 1024;
  static const int maxAssetBytes = 8 * 1024 * 1024;
  static const int maxEntries = 5000000;
  static const int maxBlocks = 262144;
  static const int maxLinearScans = 256;

  final RandomAccessSource source;
  final List<_KeyBlock> _keyBlocks;
  final List<_RecordBlock> _blocks;
  final int _recordsSize;
  final bool _encryptedIndex;

  int? _cacheIndex;
  Map<String, _Range>? _cacheEntries;
  final Map<int, int> _blockStarts = <int, int>{};

  MddReader._(this.source, this._keyBlocks, this._blocks, this._recordsSize,
      this._encryptedIndex);

  /// Only relative MDD keys are accepted; this never resolves filesystem paths.
  /// Percent escapes are rejected rather than decoded (avoids encoded traversal).
  static String? normalizeKey(String key) {
    if (key.length > 1024 || key.contains('%') || key.contains('\u0000')) {
      return null;
    }
    var value = key.replaceAll('\\', '/');
    if (value.startsWith('/')) value = value.substring(1);
    if (value.isEmpty || value.startsWith('/') || value.contains(':') ||
        value.contains('?') || value.contains('#')) return null;
    final parts = value.split('/');
    if (parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
      return null;
    }
    return parts.join('/').toLowerCase();
  }

  /// Decode one URI-encoded markup reference, then validate it as an MDD key.
  /// This never resolves a filesystem path or a URL. Reject nested escapes,
  /// traversal and all unsafe components after decoding.
  static String? normalizeReference(String reference) {
    try {
      return normalizeKey(Uri.decodeComponent(reference));
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  /// Opens a 2.0 MDD index. An obfuscated keyword index (`Encrypted="2"`) is
  /// decoded locally; files requiring a password (`Encrypted="1"`) are refused.
  /// Throws [MddFormatException] for malformed/unsupported files and propagates
  /// source/permission failures.
  static Future<MddReader> open(RandomAccessSource source) async {
    final length = await source.length;
    var position = 0;
    Future<Uint8List> read(int count) async {
      if (count < 0 || count > maxMetadataBytes || position > length - count) {
        throw MddFormatException('MDD_TRUNCATED', 'MDD range exceeds file size');
      }
      final bytes = await source.readAt(position, count);
      if (bytes.length != count) {
        throw MddFormatException('MDD_TRUNCATED', 'Truncated MDD');
      }
      position += count;
      return bytes;
    }

    final headerLength = _Cursor(await read(4)).u32();
    if (headerLength < 2 || headerLength > 65536 || headerLength.isOdd) {
      throw MddFormatException('MDD_HEADER', 'Invalid MDD header');
    }
    final headerBytes = await read(headerLength);
    final checksum = _Cursor(await read(4)).u32le();
    if (_adler(headerBytes) != checksum) {
      throw MddFormatException('MDD_HEADER', 'Bad MDD header checksum');
    }
    final header = _utf16(headerBytes).replaceAll('\u0000', '');
    String? attribute(String name) =>
        RegExp('$name="([^"]*)"').firstMatch(header)?.group(1);
    if (!header.startsWith('<Library_Data') ||
        attribute('GeneratedByEngineVersion') != '2.0') {
      throw MddFormatException('MDD_VERSION',
          'Unsupported MDD format: ${attribute('GeneratedByEngineVersion') ?? '?'}');
    }
    final encryptedText = attribute('Encrypted') ?? '0';
    final encrypted = encryptedText == 'No'
        ? 0
        : encryptedText == 'Yes'
            ? 1
            : int.tryParse(encryptedText);
    if (encrypted == null || encrypted < 0 || encrypted > 3) {
      throw MddFormatException('MDD_HEADER', 'Unsupported MDD encryption flag');
    }
    // Bit 1 encrypts the key header with a password-derived Salsa20 key. Bit 2
    // only obfuscates the key index with a checksum-derived key, which is
    // recoverable without user credentials and is supported below.
    if ((encrypted & 1) != 0) {
      throw MddFormatException('MDD_PROTECTED',
          'MDD key header requires a dictionary password');
    }
    final encryptedIndex = (encrypted & 2) != 0;

    final numbers = await read(40);
    if (_adler(numbers) != _Cursor(await read(4)).u32()) {
      throw MddFormatException('MDD_INDEX', 'Bad MDD key header checksum');
    }
    final n = _Cursor(numbers);
    final keyBlockCount = n.u64();
    final entryCount = n.u64();
    final indexSize = n.u64();
    final indexStoredSize = n.u64();
    final keysStoredSize = n.u64();
    if (keyBlockCount < 1 ||
        keyBlockCount > maxBlocks ||
        entryCount > maxEntries ||
        indexSize > maxMetadataBytes ||
        indexStoredSize > maxMetadataBytes ||
        keysStoredSize > length - position) {
      throw MddFormatException(
          'MDD_KEY_LIMIT', 'MDD key index exceeds limits');
    }
    final storedIndex = await read(indexStoredSize);
    final index = _Cursor(_decodeBlock(
        encryptedIndex ? _decryptKeyIndex(storedIndex) : storedIndex, indexSize));
    final keyBlocks = <_KeyBlock>[];
    var totalKeys = 0;
    var totalStored = 0;
    var keyDisk = position;
    for (var i = 0; i < keyBlockCount; i++) {
      final count = index.u64();
      final first = index.readText();
      final last = index.readText();
      final stored = index.u64();
      final unpacked = index.u64();
      if (stored > maxBlockBytes || unpacked > maxBlockBytes ||
          keyDisk > length - stored) {
        throw MddFormatException(
            'MDD_KEY_LIMIT', 'MDD key block exceeds limits');
      }
      totalKeys += count;
      totalStored += stored;
      keyBlocks.add(_KeyBlock(count, stored, unpacked, keyDisk,
          normalizeKey(_utf16(first)), normalizeKey(_utf16(last))));
      keyDisk += stored;
    }
    if (!index.done ||
        totalKeys != entryCount ||
        totalStored != keysStoredSize) {
      throw MddFormatException('MDD_KEY_LIMIT', 'Inconsistent MDD key index');
    }
    position = keyDisk;

    final rec = _Cursor(await read(32));
    final recCount = rec.u64();
    final recEntries = rec.u64();
    final infoSize = rec.u64();
    final recStoredSize = rec.u64();
    if (recCount > maxBlocks ||
        recEntries != entryCount ||
        infoSize != recCount * 16 ||
        infoSize > maxMetadataBytes) {
      throw MddFormatException('MDD_INDEX', 'Invalid MDD record index');
    }
    final info = _Cursor(await read(infoSize));
    final recordsDisk = position;
    var disk = position;
    var unpackedOffset = 0;
    final blocks = <_RecordBlock>[];
    for (var i = 0; i < recCount; i++) {
      final stored = info.u64();
      final unpacked = info.u64();
      if (stored < 8 ||
          stored > maxBlockBytes ||
          unpacked > maxBlockBytes ||
          disk > length - stored) {
        throw MddFormatException(
            'MDD_INDEX', 'MDD record block exceeds limits');
      }
      blocks.add(_RecordBlock(disk, stored, unpackedOffset, unpacked));
      disk += stored;
      unpackedOffset += unpacked;
    }
    if (!info.done || disk - recordsDisk != recStoredSize) {
      throw MddFormatException('MDD_INDEX', 'Inconsistent MDD records');
    }
    return MddReader._(source, List.unmodifiable(keyBlocks),
        List.unmodifiable(blocks), unpackedOffset, encryptedIndex);
  }

  /// Returns null for a missing/unsafe key; blocks are decoded on demand.
  /// An asset spanning multiple blocks is assembled with a strict size cap.
  Future<Uint8List?> readResource(String key,
      {int maxBytes = maxAssetBytes}) async {
    if (maxBytes < 0 || maxBytes > maxAssetBytes) {
      throw ArgumentError.value(maxBytes);
    }
    final name = normalizeKey(key);
    if (name == null) return null;
    final entries = await _lookup(name);
    final range = entries?[name];
    if (range == null) return null;
    final size = range.end - range.start;
    if (size < 0) {
      throw MddFormatException('MDD_INDEX', 'Invalid MDD record range');
    }
    if (size > maxBytes) {
      throw MddFormatException('MDD_KEY_LIMIT', 'MDD asset exceeds limit');
    }
    if (size == 0) return Uint8List(0);
    final first = _recordBlockFor(range.start);
    if (first < 0) {
      throw MddFormatException('MDD_INDEX', 'MDD record start is missing');
    }
    final out = BytesBuilder(copy: false);
    for (var i = first; i < _blocks.length; i++) {
      final block = _blocks[i];
      if (block.offset >= range.end) break;
      if (block.offset + block.unpacked > range.start) {
        final bytes = await source.readAt(block.disk, block.stored);
        if (bytes.length != block.stored) {
          throw MddFormatException('MDD_TRUNCATED', 'Truncated MDD record');
        }
        final data = _decodeBlock(bytes, block.unpacked);
        final start = range.start > block.offset ? range.start - block.offset : 0;
        final end = range.end < block.offset + block.unpacked
            ? range.end - block.offset
            : block.unpacked;
        out.add(Uint8List.sublistView(data, start, end));
      }
    }
    final result = out.takeBytes();
    if (result.length != size) {
      throw MddFormatException('MDD_INDEX', 'Incomplete MDD record');
    }
    return result;
  }

  int _recordBlockFor(int offset) {
    var low = 0;
    var high = _blocks.length - 1;
    var found = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final block = _blocks[mid];
      if (block.offset + block.unpacked > offset) {
        found = mid;
        high = mid - 1;
      } else {
        low = mid + 1;
      }
    }
    if (found < 0) return -1;
    return found;
  }

  /// Locates a key block using its first/last keyword. Falls back to a bounded
  /// scan only when a dictionary omits those bounds. The block map is cached so
  /// audio and image lookup do not repeatedly parse the same block.
  Future<Map<String, _Range>?> _lookup(String name) async {
    if (_keyBlocks.isEmpty) return null;
    var low = 0;
    var high = _keyBlocks.length - 1;
    var candidate = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final block = _keyBlocks[mid];
      final first = block.firstKey;
      final last = block.lastKey;
      if (first == null || last == null) {
        candidate = -1;
        break;
      }
      if (name.compareTo(first) < 0) {
        high = mid - 1;
      } else if (name.compareTo(last) > 0) {
        low = mid + 1;
      } else {
        candidate = mid;
        break;
      }
    }
    if (candidate >= 0) return _entriesForBlock(candidate);
    final first = _keyBlocks.first.firstKey;
    final last = _keyBlocks.last.lastKey;
    if (first != null && last != null &&
        (name.compareTo(first) < 0 || name.compareTo(last) > 0)) {
      return null;
    }
    final limit = _keyBlocks.length < maxLinearScans
        ? _keyBlocks.length
        : maxLinearScans;
    for (var i = 0; i < limit; i++) {
      final entries = await _entriesForBlock(i);
      if (entries != null && entries.containsKey(name)) return entries;
    }
    return null;
  }

  Future<Map<String, _Range>?> _entriesForBlock(int index) async {
    if (_cacheIndex == index) return _cacheEntries;
    final block = _keyBlocks[index];
    final data = _Cursor(_decodeBlock(
        await source.readAt(block.disk, block.stored), block.unpacked));
    final keys = <_Key>[];
    var lastOffset = -1;
    for (var i = 0; i < block.count; i++) {
      final offset = data.u64();
      final raw = data.zeroText();
      if (offset < lastOffset) {
        throw MddFormatException('MDD_KEY_LIMIT', 'Unordered MDD keys');
      }
      lastOffset = offset;
      keys.add(_Key(normalizeKey(_utf16(raw)), offset));
    }
    if (!data.done) {
      throw MddFormatException('MDD_KEY_LIMIT', 'Invalid MDD key block');
    }
    var end = index + 1 < _keyBlocks.length
        ? await _firstOffset(index + 1)
        : _recordsSize;
    final entries = <String, _Range>{};
    for (var i = keys.length - 1; i >= 0; i--) {
      final key = keys[i];
      if (i < keys.length - 1 && key.offset < keys[i + 1].offset) {
        end = keys[i + 1].offset;
      }
      if (key.name != null) {
        if (entries.containsKey(key.name)) {
          throw MddFormatException('MDD_KEY_LIMIT', 'Duplicate MDD key');
        }
        if (end < key.offset) {
          throw MddFormatException('MDD_INDEX', 'Invalid MDD record offsets');
        }
        entries[key.name!] = _Range(key.offset, end);
      }
    }
    _cacheIndex = index;
    _cacheEntries = entries;
    return entries;
  }

  Future<int> _firstOffset(int index) async {
    final cached = _blockStarts[index];
    if (cached != null) return cached;
    final block = _keyBlocks[index];
    final data = _Cursor(_decodeBlock(
        await source.readAt(block.disk, block.stored), block.unpacked));
    if (block.count < 1) {
      throw MddFormatException('MDD_KEY_LIMIT', 'Empty MDD key block');
    }
    final offset = data.u64();
    _blockStarts[index] = offset;
    return offset;
  }

  bool get hasEncryptedIndex => _encryptedIndex;
  int get keyBlockCount => _keyBlocks.length;
}

class _KeyBlock {
  final int count, stored, unpacked, disk;
  final String? firstKey, lastKey;
  const _KeyBlock(this.count, this.stored, this.unpacked, this.disk,
      this.firstKey, this.lastKey);
}

class _Key {
  final String? name;
  final int offset;
  _Key(this.name, this.offset);
}

class _Range {
  final int start, end;
  _Range(this.start, this.end);
}

class _RecordBlock {
  final int disk, stored, offset, unpacked;
  _RecordBlock(this.disk, this.stored, this.offset, this.unpacked);
}

class _Cursor {
  final Uint8List data;
  int pos = 0;
  _Cursor(this.data);
  bool get done => pos == data.length;
  Uint8List take(int count) {
    if (count < 0 || count > data.length - pos) {
      throw MddFormatException('MDD_TRUNCATED', 'Truncated MDD metadata');
    }
    final result = Uint8List.sublistView(data, pos, pos + count);
    pos += count;
    return result;
  }

  int u16() {
    final b = take(2);
    return b[0] * 256 + b[1];
  }

  int u32() {
    final b = take(4);
    return ByteData.sublistView(b).getUint32(0);
  }

  int u32le() {
    final b = take(4);
    return ByteData.sublistView(b).getUint32(0, Endian.little);
  }

  int u64() {
    final hi = u32();
    final lo = u32();
    if (hi > 0x7fffffff) {
      throw MddFormatException('MDD_TRUNCATED', 'MDD integer too large');
    }
    return hi * 0x100000000 + lo;
  }

  Uint8List readText() {
    final length = u16();
    final bytes = take(length * 2);
    final terminator = take(2);
    if (terminator[0] != 0 || terminator[1] != 0) {
      throw MddFormatException('MDD_KEY_LIMIT', 'Invalid MDD key index');
    }
    return bytes;
  }

  Uint8List zeroText() {
    final start = pos;
    while (true) {
      final unit = take(2);
      if (unit[0] == 0 && unit[1] == 0) break;
      if (pos - start > 2048) {
        throw MddFormatException('MDD_KEY_LIMIT', 'MDD key too long');
      }
    }
    return Uint8List.sublistView(data, start, pos - 2);
  }
}

String _utf16(Uint8List bytes) {
  if (bytes.length.isOdd) {
    throw MddFormatException('MDD_KEY_LIMIT', 'Invalid UTF-16');
  }
  final units = <int>[];
  for (var i = 0; i < bytes.length; i += 2) {
    units.add(bytes[i] | bytes[i + 1] << 8);
  }
  return String.fromCharCodes(units);
}

int _adler(List<int> bytes) {
  var a = 1, b = 0;
  for (final byte in bytes) {
    a = (a + byte) % 65521;
    b = (b + a) % 65521;
  }
  return (b << 16) | a;
}

class _LimitedSink implements Sink<List<int>> {
  final int limit;
  final BytesBuilder output = BytesBuilder(copy: false);
  int length = 0;
  _LimitedSink(this.limit);
  @override
  void add(List<int> chunk) {
    length += chunk.length;
    if (length > limit) {
      throw MddFormatException(
          'MDD_KEY_LIMIT', 'MDD decompression exceeds limit');
    }
    output.add(chunk);
  }

  @override
  void close() {}
}

Uint8List _decodeBlock(Uint8List bytes, int expected) {
  if (expected > MddReader.maxBlockBytes || bytes.length < 8) {
    throw MddFormatException('MDD_TRUNCATED', 'Invalid MDD block');
  }
  final cursor = _Cursor(bytes);
  final type = cursor.u32le();
  final checksum = cursor.u32();
  final payload = cursor.take(bytes.length - 8);
  Uint8List result;
  if (type == 0) {
    result = payload;
  } else if (type == 2) {
    final sink = _LimitedSink(expected);
    try {
      final decoder = ZLibDecoder().startChunkedConversion(sink);
      for (var i = 0; i < payload.length; i += 1024) {
        decoder.add(Uint8List.sublistView(
            payload, i, i + 1024 < payload.length ? i + 1024 : payload.length));
      }
      decoder.close();
    } on FormatException {
      throw MddFormatException('MDD_COMPRESSION', 'Invalid zlib block');
    }
    result = sink.output.takeBytes();
  } else if (type == 1) {
    throw MddFormatException(
        'MDD_COMPRESSION', 'LZO-compressed MDD blocks are not supported yet');
  } else {
    throw MddFormatException(
        'MDD_COMPRESSION', 'Unsupported MDD compression type');
  }
  if (result.length != expected) {
    throw MddFormatException(
        'MDD_COMPRESSION', 'MDD block length does not match the index');
  }
  if (_adler(result) != checksum) {
    throw MddFormatException('MDD_CORRUPT', 'Bad MDD block checksum');
  }
  return result;
}

/// Decrypt MDict's obfuscated keyword index (`Encrypted="2"`). The 8-byte
/// compression/checksum header stays clear; only the payload is nibble-swapped.
Uint8List _decryptKeyIndex(Uint8List block) {
  if (block.length < 8) {
    throw MddFormatException('MDD_INDEX', 'Encrypted MDD index is truncated');
  }
  final type = ByteData.sublistView(block).getUint32(0, Endian.little);
  if (type == 0) return block;
  final key = ripemd128(<int>[
    block[4], block[5], block[6], block[7], 0x95, 0x36, 0x00, 0x00,
  ]);
  final out = Uint8List.fromList(block);
  var previous = 0x36;
  for (var i = 8; i < block.length; i++) {
    final cipher = block[i];
    final swapped = ((cipher >> 4) | (cipher << 4)) & 0xff;
    out[i] = swapped ^ previous ^ (i - 8) ^ key[(i - 8) % key.length];
    previous = cipher;
  }
  return out;
}

/// Searches explicitly selected parts in caller-provided order, closing each
/// handle even on failure. A broken part is not silently treated as missing.
class MddParts {
  static const int maxParts = 64;
  final List<Future<RandomAccessSource> Function()> _openers;

  MddParts(List<Future<RandomAccessSource> Function()> openers)
      : _openers = List.unmodifiable(openers) {
    if (_openers.length > maxParts) throw ArgumentError('Too many MDD parts');
  }

  /// Resolve a small batch in one pass. Each part is indexed at most once for
  /// this operation; no index survives a source close/relink/revocation.
  Future<List<Uint8List?>> readResources(List<String> keys,
      {int maxItemBytes = MddReader.maxAssetBytes,
      int maxTotalBytes = MddReader.maxAssetBytes}) async {
    if (keys.length > 4 ||
        maxItemBytes < 0 ||
        maxItemBytes > MddReader.maxAssetBytes ||
        maxTotalBytes < 0 ||
        maxTotalBytes > MddReader.maxAssetBytes) {
      throw ArgumentError('Invalid MDD batch limits');
    }
    final names = keys.map(MddReader.normalizeKey).toList();
    final pending = names.whereType<String>().toSet();
    final found = <String, Uint8List>{};
    var total = 0;
    for (final open in _openers) {
      if (pending.isEmpty) break;
      final source = await open();
      try {
        final reader = await MddReader.open(source);
        for (final name in pending.toList()) {
          final bytes =
              await reader.readResource(name, maxBytes: maxItemBytes);
          if (bytes == null) continue;
          total += bytes.length;
          if (total > maxTotalBytes) {
            throw MddFormatException(
                'MDD_KEY_LIMIT', 'MDD batch exceeds limit');
          }
          found[name] = bytes;
          pending.remove(name);
        }
      } finally {
        await source.close();
      }
    }
    return [for (final name in names) name == null ? null : found[name]];
  }

  Future<Uint8List?> readResource(String key) async =>
      (await readResources([key])).single;
}
