// test/tts/vieneu_nano_install_plan_test.dart
//
// THU-46 / VIENEU-NANO-001 WP1 — lát installer thuần: consent, dung lượng,
// checksum đã ghim, tiến độ, hủy. Không mạng, không tệp hệ thống.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/tts/vieneu_nano_install_plan.dart';

// SHA-256("abc") và Git blob ID("hello\n") — lấy bằng sha256sum và git hash-object.
const _sha256Abc = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
const _blobHello = 'ce013625030ba8dba906f756967f9e9ca394464a';

Uint8List _b(String s) => Uint8List.fromList(utf8.encode(s));

NanoModelFile _f(String name, {int bytes = 3, String? sha, String? blob}) =>
    NanoModelFile(name: name, bytes: bytes, sha256Hex: sha, gitBlobSha1Hex: blob);

const int _gb = 1024 * 1024 * 1024;

void main() {
  group('PSRC-VIENEU-NANO — installer', () {
    test('không có consent thì từ chối, kể cả khi đủ dung lượng', () {
      final d = planNanoInstall(
        files: [_f('a.onnx', sha: _sha256Abc)],
        consentGiven: false,
        freeDiskBytes: 10 * _gb,
      );
      expect(d.allowed, isFalse);
      expect(d.refusal, NanoInstallRefusal.noConsent);
    });

    test('thiếu dung lượng (kể cả biên an toàn) thì từ chối và báo số liệu', () {
      final d = planNanoInstall(
        files: [_f('a.onnx', bytes: 100, sha: _sha256Abc)],
        consentGiven: true,
        freeDiskBytes: 100 + kNanoInstallSafetyMarginBytes - 1,
      );
      expect(d.allowed, isFalse);
      expect(d.refusal, NanoInstallRefusal.insufficientDisk);
      expect(d.totalBytes, 100);
      expect(d.requiredBytes, 100 + kNanoInstallSafetyMarginBytes);
    });

    test('đủ dung lượng đúng ngưỡng thì cho phép', () {
      final d = planNanoInstall(
        files: [_f('a.onnx', bytes: 100, sha: _sha256Abc)],
        consentGiven: true,
        freeDiskBytes: 100 + kNanoInstallSafetyMarginBytes,
      );
      expect(d.allowed, isTrue);
      expect(d.refusal, isNull);
    });

    test('tệp không có checksum ghim nào thì từ chối', () {
      final d = planNanoInstall(
        files: [_f('ok.onnx', sha: _sha256Abc), _f('bad.onnx')],
        consentGiven: true,
        freeDiskBytes: 10 * _gb,
      );
      expect(d.allowed, isFalse);
      expect(d.refusal, NanoInstallRefusal.unpinnedFile);
      expect(d.offendingFile, 'bad.onnx');
    });

    test('checksum ghim sai định dạng bị coi như không ghim', () {
      final d = planNanoInstall(
        files: [_f('x.onnx', sha: 'ABC')],
        consentGiven: true,
        freeDiskBytes: 10 * _gb,
      );
      expect(d.refusal, NanoInstallRefusal.unpinnedFile);
    });

    test('manifest rỗng, trùng tên hoặc dung lượng <= 0 thì từ chối', () {
      NanoInstallDecision run(List<NanoModelFile> files) => planNanoInstall(
            files: files,
            consentGiven: true,
            freeDiskBytes: 10 * _gb,
          );
      expect(run(const []).refusal, NanoInstallRefusal.invalidManifest);
      expect(
        run([_f('a', sha: _sha256Abc), _f('a', sha: _sha256Abc)]).refusal,
        NanoInstallRefusal.invalidManifest,
      );
      expect(run([_f('z', bytes: 0, sha: _sha256Abc)]).refusal, NanoInstallRefusal.invalidManifest);
    });

    test('tổng dung lượng là tổng các tệp', () {
      final d = planNanoInstall(
        files: [_f('a', bytes: 10, sha: _sha256Abc), _f('b', bytes: 32, blob: _blobHello)],
        consentGiven: true,
        freeDiskBytes: 10 * _gb,
      );
      expect(d.allowed, isTrue);
      expect(d.totalBytes, 42);
    });
  });

  group('PSRC-VIENEU-NANO — kiểm checksum', () {
    test('SHA-256 khớp và lệch', () {
      expect(verifyNanoSha256(_b('abc'), _sha256Abc), isTrue);
      expect(verifyNanoSha256(_b('abd'), _sha256Abc), isFalse);
    });

    test('ghim không phải hex thường 64 ký tự thì luôn sai', () {
      expect(verifyNanoSha256(_b('abc'), _sha256Abc.toUpperCase()), isFalse);
      expect(verifyNanoSha256(_b('abc'), 'abc'), isFalse);
    });

    test('Git blob ID khớp với git hash-object', () {
      expect(verifyNanoGitBlobSha1(_b('hello\n'), _blobHello), isTrue);
      expect(verifyNanoGitBlobSha1(_b('hello'), _blobHello), isFalse);
    });

    test('verifyNanoFile: sai kích thước bị loại trước khi băm', () {
      final file = _f('a', bytes: 4, sha: _sha256Abc);
      expect(verifyNanoFile(file, _b('abc')), isFalse);
    });

    test('verifyNanoFile ưu tiên SHA-256, rồi đến Git blob', () {
      expect(verifyNanoFile(_f('a', bytes: 3, sha: _sha256Abc), _b('abc')), isTrue);
      expect(verifyNanoFile(_f('b', bytes: 6, blob: _blobHello), _b('hello\n')), isTrue);
      expect(verifyNanoFile(_f('c', bytes: 3), _b('abc')), isFalse);
    });
  });

  group('PSRC-VIENEU-NANO — tiến độ và hủy', () {
    test('tiến độ kẹp vào [0,1], tổng không xác định trả 0', () {
      expect(nanoDownloadFraction(0, 100), 0);
      expect(nanoDownloadFraction(50, 100), 0.5);
      expect(nanoDownloadFraction(150, 100), 1);
      expect(nanoDownloadFraction(-5, 100), 0);
      expect(nanoDownloadFraction(10, 0), 0);
    });

    test('token hủy chuyển sang đã hủy và không quay lại', () {
      final t = NanoCancelToken();
      expect(t.isCancelled, isFalse);
      t.cancel();
      expect(t.isCancelled, isTrue);
      t.cancel();
      expect(t.isCancelled, isTrue);
    });
  });
}
