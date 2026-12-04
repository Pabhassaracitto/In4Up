import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/services/saf_model_folder_service.dart';
import 'package:in4up/services/text_device_channel.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_voice_import.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getTemporaryPath() async => root;
}

String _codes() => '${List.generate(3, (_) => List.generate(16, (i) => i).join(' ')).join('\n')}\n';
String _embedding() => List.filled(192, '0.1').join(',');

void _test(String name, Future<void> Function() run) {
  test(name, () async {
    try {
      await run();
    } catch (error) {
      // Make the failure available even when CI artifact hosts are blocked.
      // ignore: avoid_print
      print('\n::error title=VieNeu v1.32::$name: ${error.toString().replaceAll('\n', '%0A')}');
      rethrow;
    }
  });
}

void registerVieneuV132Checks() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('VieNeu v1.32 real import data', () {
    late Directory temp;
    setUp(() async => temp = await Directory.systemTemp.createTemp('vieneu_v132_'));
    tearDown(() async => temp.delete(recursive: true));

    _test('all 25 shipped upstream presets have real 16-codebook data and embeddings', () async {
      final text = File('assets/tts/vieneu/voices_v3_turbo.json').readAsStringSync();
      final voices = parseVieneuPresets(text);
      expect(voices.length, 25);
      expect(voices.map((voice) => voice.id).toSet().length, 25);
      expect(voices.any((voice) => voice.name == 'Hải Đăng'), isTrue);
      for (final voice in voices) {
        expect(voice.codes, isNotNull);
        expect(voice.embedding!.trim().split(','), hasLength(192));
        expect(voice.codes!.trim().split('\n').first.split(' '), hasLength(16));
      }
      final root = Directory(p.join(temp.path, 'voices'));
      await root.create();
      await File(p.join(root.path, 'voices_v3_turbo.json')).writeAsString(text);
      final result = await importVieneuVoiceTree(root, Directory(p.join(temp.path, 'out')));
      expect(result.imported, hasLength(25));
      final again = await importVieneuVoiceTree(root, Directory(p.join(temp.path, 'out')));
      expect(again.found, hasLength(25));
      expect(again.imported, isEmpty);
    });

    _test('flat multi-voice folder becomes separate selectable voice folders', () async {
      final source = Directory(p.join(temp.path, '1794900777486'));
      await source.create();
      await File(p.join(source.path, 'Alice.txt')).writeAsString(_embedding());
      await File(p.join(source.path, 'Bob.txt')).writeAsString(_embedding());
      final target = Directory(p.join(temp.path, 'out'));
      final report = await importVieneuVoiceTree(source, target);
      expect(report.imported, {'Alice', 'Bob'});
      expect(await File(p.join(target.path, 'Alice', 'speaker.emb.txt')).exists(), isTrue);
      expect(await File(p.join(target.path, 'Bob', 'speaker.emb.txt')).exists(), isTrue);
    });

    _test('WAV transcript pairs are not mistaken for codes or all merged', () async {
      for (final name in ['Alice', 'Bob']) {
        await File(p.join(temp.path, '$name.wav')).writeAsBytes(List.filled(8192, 0));
        await File(p.join(temp.path, '$name.txt')).writeAsString('Đây là lời nói tham chiếu.');
        await File(p.join(temp.path, '$name.pt')).writeAsBytes([80, 75, 3, 4]);
      }
      final voices = await readVieneuVoiceFolder(temp);
      expect(voices.map((voice) => voice.id).toSet(), {'Alice', 'Bob'});
      expect(voices.every((voice) => voice.sample != null && voice.codes == null), isTrue);
    });

    _test('canonical ref_codes and speaker.emb remain one voice', () async {
      await File(p.join(temp.path, 'ref_codes.txt')).writeAsString(_codes());
      await File(p.join(temp.path, 'speaker.emb.txt')).writeAsString(_embedding());
      final voices = await readVieneuVoiceFolder(temp);
      expect(voices, hasLength(1));
      expect(voices.single.codes, isNotNull);
      expect(voices.single.embedding, isNotNull);
    });

    _test('bundle scanner does not stop when parent also contains a voice', () async {
      await File(p.join(temp.path, 'Alice.txt')).writeAsString(_embedding());
      final nested = Directory(p.join(temp.path, 'nested', 'Bob'));
      await nested.create(recursive: true);
      await File(p.join(nested.path, 'ref_codes.txt')).writeAsString(_codes());
      final out = Directory(p.join(temp.path, '_out'));
      final result = await importVieneuVoiceTree(temp, out);
      expect(result.imported, {'Alice', 'Bob'});
    });

    _test('repairs old timestamp group without deleting any originals', () async {
      final group = Directory(p.join(temp.path, '1794900777486'));
      await group.create();
      await File(p.join(group.path, 'Alice.txt')).writeAsString(_embedding());
      await File(p.join(group.path, 'Bob.txt')).writeAsString(_embedding());
      await splitLegacyVieneuVoices(temp);
      expect(await File(p.join(group.path, 'Alice.txt')).exists(), isTrue);
      expect(await File(p.join(group.path, '.vieneu_split')).exists(), isTrue);
      expect(await File(p.join(temp.path, '1794900777486__Alice', 'speaker.emb.txt')).exists(), isTrue);
      await splitLegacyVieneuVoices(temp);
      expect(await temp.list().length, 3);
    });

    _test('CSV is normalized to whitespace; ragged/transcript/invalid code data rejected', () async {
      expect(normalizeVieneuCodes(_codes().replaceAll(' ', ',')), _codes());
      expect(normalizeVieneuCodes('1 2 3'), isNull);
      expect(normalizeVieneuCodes('lời tham chiếu'), isNull);
      expect(normalizeVieneuCodes([List.filled(16, 1024)]), isNull);
      expect(parseVieneuPresets('{"presets":{"fake":{"speaker_emb":[0,0]}}}'), isEmpty);
    });

    _test('codes-only clone imports its nested original WAV, not a second voice', () async {
      final clone = Directory(p.join(temp.path, 'OldClone'));
      final samples = Directory(p.join(clone.path, 'samples'));
      await samples.create(recursive: true);
      await File(p.join(clone.path, 'ref_codes.txt')).writeAsString(_codes());
      await File(p.join(samples.path, 'original.wav')).writeAsBytes(List.filled(8192, 0));
      final target = Directory(p.join(temp.path, '_out'));
      final report = await importVieneuVoiceTree(clone, target);
      expect(report.found, {'OldClone'});
      expect(await File(p.join(target.path, 'OldClone', 'sample.wav')).length(), 8192);
    });

    _test('SAF root keeps the selected voice name rather than the staging timestamp', () async {
      await File(p.join(temp.path, 'ref_codes.txt')).writeAsString(_codes());
      final target = Directory(p.join(temp.path, '_out'));
      final report = await importVieneuVoiceTree(temp, target, rootName: 'Giọng riêng');
      expect(report.found, {'Giọng riêng'});
    });

    _test('real import repairs placeholders but does not replace an existing valid voice', () async {
      final target = Directory(p.join(temp.path, 'Alice'));
      await target.create();
      await File(p.join(target.path, 'ref_codes.txt')).writeAsString('# placeholder');
      final input = VieneuImportVoice('Alice', 'Alice')..codes = _codes();
      expect(await writeVieneuImportVoice(input, target), isTrue);
      expect(await File(p.join(target.path, 'ref_codes.txt')).readAsString(), _codes());
      input.codes = _codes().replaceAll('16', '17');
      expect(await writeVieneuImportVoice(input, target), isFalse);
      expect(await File(p.join(target.path, 'ref_codes.txt')).readAsString(), _codes());
    });

    _test('native synthesis errors survive the worker response boundary', () async {
      expect(() => decodeVieneuSynthesisResponse({'ok': false,
        'error': 'VieNeu speaker encoder requires non-empty audio'}),
        throwsA(isA<StateError>().having((e) => e.message, 'native error', contains('requires non-empty audio'))));
      expect(() => decodeVieneuSynthesisResponse({'ok': true, 'wav': ''}), throwsStateError);
      final result = decodeVieneuSynthesisResponse({'ok': true, 'wav': base64Encode([1, 2]), 'sampleRate': 48000});
      expect(result.wavBytes, [1, 2]);
    });
  });

  group('VieNeu Android SAF staging', () {
    late Directory temp;
    late PathProviderPlatform original;
    setUp(() async {
      temp = await Directory.systemTemp.createTemp('vieneu_saf_');
      original = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(temp.path);
    });
    tearDown(() async {
      TextDeviceChannel.invokeOverride = null;
      PathProviderPlatform.instance = original;
      await temp.delete(recursive: true);
    });
    _test('content URI file hierarchy survives staging, then imports as two voices', () async {
      TextDeviceChannel.invokeOverride = (method, [args]) async {
        if (method == 'pickFolder') return 'content://provider/tree/primary%3AVoices';
        if (method == 'scanTree') return [
          {'uri': 'content://provider/alice', 'relativePath': 'Alice/speaker.emb.txt'},
          {'uri': 'content://provider/bob', 'relativePath': 'Bob/speaker.emb.txt'},
        ];
        if (method == 'copyDocumentToPath') {
          final path = args!['destination'];
          final file = File(path as String);
          await file.parent.create(recursive: true);
          await file.writeAsString(_embedding());
          return true;
        }
        return null;
      };
      final staged = await SafModelFolderService.pickAndStage(extensions: ['txt', 'wav', 'json', 'gguf', 'bin']);
      expect(staged.isStaged, isTrue);
      final result = await importVieneuVoiceTree(staged.stagingDir!, Directory(p.join(temp.path, 'out')));
      expect(result.imported, {'Alice', 'Bob'});
      await SafModelFolderService.deleteStaging(staged.stagingDir);
      expect(await staged.stagingDir!.exists(), isFalse);
    });
    _test('cancel stays cancelled and permission failure is not an empty-folder success', () async {
      TextDeviceChannel.invokeOverride = (method, [args]) async => null;
      expect((await SafModelFolderService.pickAndStage(extensions: ['txt'])).outcome, SafModelFolderOutcome.cancelled);
      TextDeviceChannel.invokeOverride = (method, [args]) async {
        if (method == 'pickFolder') return 'content://provider/tree/voices';
        throw PlatformException(code: 'PERMISSION_LOST', message: 'Permission lost');
      };
      expect((await SafModelFolderService.pickAndStage(extensions: ['txt'])).outcome, SafModelFolderOutcome.failed);
    });
  });
}
