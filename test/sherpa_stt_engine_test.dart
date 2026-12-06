import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/models/stt_result.dart';
import 'package:in4up_stt/sherpa_model_manager.dart';
import 'package:in4up_stt/stt_engine_sherpa.dart';

void main() {
  group('Sherpa PCM Conversion Tests', () {
    test('pcm16ToFloat32 converts silence correctly', () {
      // 4 samples of silence (16-bit 0)
      final pcmBytes = Uint8List(8);
      final floats = pcm16ToFloat32(pcmBytes);

      expect(floats.length, 4);
      for (final s in floats) {
        expect(s, closeTo(0.0, 0.0001));
      }
    });

    test('pcm16ToFloat32 converts full-scale amplitudes correctly', () {
      // 2 samples: +32767, -32768 in little endian
      final pcmBytes = Uint8List(4);
      final bd = ByteData.sublistView(pcmBytes);
      bd.setInt16(0, 32767, Endian.little);
      bd.setInt16(2, -32768, Endian.little);

      final floats = pcm16ToFloat32(pcmBytes);
      expect(floats.length, 2);
      expect(floats[0], closeTo(32767 / 32768.0, 0.0001));
      expect(floats[1], closeTo(-1.0, 0.0001));
    });

    test('pcm16ToFloat32 handles empty byte list gracefully', () {
      final floats = pcm16ToFloat32([]);
      expect(floats.length, 0);
    });
  });

  group('Sherpa Model Paths & Profiles Tests', () {
    test('SherpaModelPaths fromOptions creates valid config', () {
      final options = {
        'sherpaModels': {
          'encoder': '/path/to/encoder.onnx',
          'decoder': '/path/to/decoder.onnx',
          'joiner': '/path/to/joiner.onnx',
          'tokens': '/path/to/tokens.txt',
          'numThreads': 4,
          'isStreaming': true,
        }
      };

      final paths = SherpaModelPaths.fromOptions(options);
      expect(paths, isNotNull);
      expect(paths!.encoder, '/path/to/encoder.onnx');
      expect(paths.decoder, '/path/to/decoder.onnx');
      expect(paths.joiner, '/path/to/joiner.onnx');
      expect(paths.tokens, '/path/to/tokens.txt');
      expect(paths.numThreads, 4);
      expect(paths.isStreaming, isTrue);
    });

    test('online recognizer identity changes with every model component', () {
      SherpaModelPaths make({
        String encoder = 'enc',
        String decoder = 'dec',
        String joiner = 'join',
        String tokens = 'tokens',
        int threads = 2,
      }) => SherpaModelPaths(
            encoder: encoder,
            decoder: decoder,
            joiner: joiner,
            tokens: tokens,
            numThreads: threads,
            isStreaming: true,
          );
      final identity = make().onlineIdentity;
      expect(make().onlineIdentity, identity);
      expect(make(encoder: 'other').onlineIdentity, isNot(identity));
      expect(make(decoder: 'other').onlineIdentity, isNot(identity));
      expect(make(joiner: 'other').onlineIdentity, isNot(identity));
      expect(make(tokens: 'other').onlineIdentity, isNot(identity));
      expect(make(threads: 4).onlineIdentity, isNot(identity));
    });

    test('SherpaModelPaths returns null on incomplete options', () {
      final options = {
        'sherpaModels': {
          'encoder': '/path/to/encoder.onnx',
          // missing decoder, joiner, tokens
        }
      };

      final paths = SherpaModelPaths.fromOptions(options);
      expect(paths, isNull);
    });

    test(
        'Predefined ASR profiles contain VI, EN, Parakeet + ASR-CATALOG '
        'configurations', () {
      final profiles = SherpaModelManager.predefinedAsrProfiles;
      expect(profiles.length, 17);

      final vi = profiles.firstWhere((p) => p.language == 'vi');
      expect(vi.id, 'asr-vi-30M-int8');
      expect(vi.isStreaming, isFalse);
      expect(vi.approxSizeMB, 32);
      expect(vi.downloadUrl, contains('zipformer-vi-30M-int8'));

      // Profile chuyên EN (Zipformer streaming) đứng trước Parakeet.
      final en = profiles.firstWhere((p) => p.language == 'en');
      expect(en.id, 'asr-en-20M-streaming-int8');
      expect(en.isStreaming, isTrue);
      expect(en.approxSizeMB, 20);
      expect(en.downloadUrl, contains('streaming-zipformer-en-20M'));

      // PARAKEET-001 — model offline đa ngữ, tải + import + xoá như Zipformer.
      final parakeet = profiles.firstWhere((p) => p.id == kParakeetProfileId);
      expect(parakeet.isStreaming, isFalse);
      expect(parakeet.isMultilingual, isTrue);
      expect(parakeet.approxSizeMB, 670);
      expect(parakeet.downloadUrl, contains('nemo-parakeet-tdt-0.6b-v3-int8'));
      expect(parakeet.archiveName,
          'sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8.tar.bz2');
      expect(parakeet.languages, containsAll(['en', 'fr', 'de', 'es']));
    });

    test('SherpaAsrInfo state management', () {
      final asrInfo = SherpaAsrInfo(
        profileStates: {
          'asr-vi-30M-int8': const SherpaModelInfo(
            status: SherpaModelStatus.ready,
            localPath: '/data/models/vi',
          ),
          'asr-en-20M-streaming-int8': const SherpaModelInfo(
            status: SherpaModelStatus.downloading,
            downloadProgress: 0.45,
          ),
        },
      );

      expect(asrInfo.isReady('asr-vi-30M-int8'), isTrue);
      expect(asrInfo.stateFor('asr-vi-30M-int8').localPath, '/data/models/vi');

      expect(asrInfo.isReady('asr-en-20M-streaming-int8'), isFalse);
      expect(asrInfo.stateFor('asr-en-20M-streaming-int8').isDownloading, isTrue);
      expect(asrInfo.stateFor('asr-en-20M-streaming-int8').downloadProgress, 0.45);

      expect(asrInfo.isReady('unknown_profile'), isFalse);
    });

    test('isStreamingEncoderOnnx identifies streaming vs non-streaming metadata', () {
      final tempDir = Directory.systemTemp.createTempSync('sherpa_test_');
      try {
        final streamingFile = File('${tempDir.path}/encoder_streaming.onnx');
        streamingFile.writeAsStringSync('model_type=zipformer2;encoder_dims=192,256,384,512;query_head_dims=32');

        final nonStreamingFile = File('${tempDir.path}/encoder_non_streaming.onnx');
        nonStreamingFile.writeAsStringSync('comment=non-streaming zipformer2;model_type=zipformer2');

        expect(SherpaModelManager.isStreamingEncoderOnnx(streamingFile.path), isTrue);
        expect(SherpaModelManager.isStreamingEncoderOnnx(nonStreamingFile.path), isFalse);
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });
  });

  group('SttResult isFinal compatibility tests', () {
    test('SttResult defaults isFinal to true', () {
      final res = SttResult(
        fullText: 'Test text',
        segments: const [],
        engineUsed: SttEngineType.sherpa,
        language: 'en',
        processingTime: Duration.zero,
        audioFingerprint: '',
      );

      expect(res.isFinal, isTrue);
      expect(res.fullText, 'Test text');
    });

    test('SttResult supports partial results with isFinal false', () {
      final res = SttResult(
        fullText: 'Partial speech',
        segments: const [],
        engineUsed: SttEngineType.sherpa,
        language: 'vi',
        processingTime: Duration.zero,
        audioFingerprint: '',
        isFinal: false,
      );

      expect(res.isFinal, isFalse);
      expect(res.fullText, 'Partial speech');
    });
  });
}
