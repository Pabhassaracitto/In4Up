// PSRC-UPDATE-001 — test cho phần so sánh phiên bản.
//
// Đây là phần DUY NHẤT của tính năng cập nhật có thể sai một cách âm thầm:
// so sánh chuỗi phiên bản. Nếu nó sai theo hướng "luôn báo có bản mới",
// người dùng bị làm phiền mỗi lần mở app. Nếu sai theo hướng "không bao giờ
// báo", cả tính năng vô dụng mà không ai biết. Cả hai đều không lộ ra qua
// mắt — nên phải khoá bằng test.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/services/app_version.dart';

void main() {
  group('parse — đọc được mọi định dạng repo thật đang dùng', () {
    test('tag GitHub: "1.36.1"', () {
      final v = AppVersion.tryParse('1.36.1')!;
      expect(v.major, 1);
      expect(v.minor, 36);
      expect(v.patch, 1);
      expect(v.build, isNull);
      expect(v.short, '1.36.1');
      expect(v.full, '1.36.1');
    });

    test('pubspec có số build: "1.36.1+41"', () {
      final v = AppVersion.tryParse('1.36.1+41')!;
      expect(v.short, '1.36.1');
      expect(v.full, '1.36.1+41');
      expect(v.build, 41);
    });

    test('tên release: "Release 1.36.1"', () {
      final v = AppVersion.tryParse('Release 1.36.1')!;
      expect(v.short, '1.36.1', reason: 'chữ phía trước phải bị bỏ qua');
    });

    test('tiền tố v: "v1.36.1"', () {
      expect(AppVersion.tryParse('v1.36.1')!.short, '1.36.1');
    });

    test('tên có SỐ trong tên app: "In4Up v1.36.1" không đọc thành 4.0.0', () {
      // Lỗi thật đã đo được: mẫu regex lỏng lẻo bắt số 4 trong «In4Up» và
      // cho ra phiên bản 4.0.0 — app sẽ tự nhủ "mình mới hơn bản 1.36.1" và
      // KHÔNG BAO GIỜ báo có bản mới, im lặng vĩnh viễn. Phải ưu tiên mẫu
      // đủ ba phần.
      final v = AppVersion.tryParse('In4Up v1.36.1')!;
      expect(v.major, 1, reason: 'số 4 trong "In4Up" không được là major');
      expect(v.short, '1.36.1');
    });

    test('thiếu patch: "1.36" hiểu là 1.36.0', () {
      final v = AppVersion.tryParse('1.36')!;
      expect(v.patch, 0);
      expect(v.short, '1.36.0');
    });

    test('bản thử nghiệm: "1.37.0-beta.2"', () {
      final v = AppVersion.tryParse('1.37.0-beta.2')!;
      expect(v.short, '1.37.0');
      expect(v.isStable, isFalse);
      expect(v.preRelease, ['beta', '2']);
    });

    test('thử nghiệm + build: "1.37.0-beta.2+43"', () {
      final v = AppVersion.tryParse('1.37.0-beta.2+43')!;
      expect(v.preRelease, ['beta', '2']);
      expect(v.build, 43, reason: 'dấu + phải tách trước dấu - trong đuôi');
    });

    test('rác thì trả null, KHÔNG ném lỗi', () {
      // Dữ liệu này đến từ mạng. "Không đọc được" là trạng thái phải xử lý
      // được, không phải ngoại lệ làm sập màn cài đặt.
      expect(AppVersion.tryParse(null), isNull);
      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse('   '), isNull);
      expect(AppVersion.tryParse('không có số nào'), isNull);
    });
  });

  group('so sánh — theo SemVer', () {
    int cmp(String a, String b) =>
        AppVersion.tryParse(a)!.compareTo(AppVersion.tryParse(b)!);

    test('major quyết định trước', () {
      expect(cmp('2.0.0', '1.99.99'), greaterThan(0));
      expect(cmp('1.99.99', '2.0.0'), lessThan(0));
    });

    test('minor rồi patch', () {
      expect(cmp('1.37.0', '1.36.99'), greaterThan(0));
      expect(cmp('1.36.2', '1.36.1'), greaterThan(0));
    });

    test('so sánh SỐ, không so sánh CHUỖI', () {
      // Lỗi kinh điển: '1.9.0' < '1.10.0' theo chuỗi là SAI. Số học đúng.
      expect(cmp('1.10.0', '1.9.0'), greaterThan(0));
      expect(cmp('1.36.10', '1.36.9'), greaterThan(0));
    });

    test('bản chính thức mới hơn bản thử nghiệm cùng số', () {
      expect(cmp('1.37.0', '1.37.0-beta.2'), greaterThan(0),
          reason: 'SemVer: 1.37.0 > 1.37.0-beta.2');
      expect(cmp('1.37.0-beta.2', '1.37.0'), lessThan(0));
    });

    test('beta.2 < beta.10 (số học trong đuôi)', () {
      expect(cmp('1.37.0-beta.10', '1.37.0-beta.2'), greaterThan(0));
    });
  });

  group('isOutdatedBy — chỉ báo khi THẬT SỰ mới hơn', () {
    bool outdated(String current, String candidate) =>
        AppVersion.tryParse(current)!.isOutdatedBy(AppVersion.tryParse(candidate)!);

    test('bản mới hơn → true', () {
      expect(outdated('1.36.1+41', '1.37.0'), isTrue);
      expect(outdated('1.36.1', '1.36.2'), isTrue);
    });

    test('bản cũ hơn → false (không "báo nâng cấp" xuống)', () {
      expect(outdated('1.37.0', '1.36.1'), isFalse);
    });

    test('cùng số phiên bản, khác số build → KHÔNG báo', () {
      // Quyết định có chủ đích: người dùng không phân biệt 1.36.1+41 với
      // 1.36.1+42, và bắt họ tải lại file 200 MB để nhận thay đổi không
      // nhìn thấy được là việc xấu. Chỉ báo khi major.minor.patch lớn hơn.
      expect(outdated('1.36.1+41', '1.36.1+42'), isFalse);
      expect(outdated('1.36.1+41', '1.36.1'), isFalse);
    });

    test('đang chạy beta cùng số với bản chính thức → vẫn nâng được', () {
      // canBeUpgradedTo dùng cho trường hợp này: người dùng đang ở
      // `1.37.0-beta.2`, bản chính thức `1.37.0` đã ra ⇒ nên nhắc họ,
      // vì bản chính thức sửa lỗi của chính bản beta đó.
      final beta = AppVersion.tryParse('1.37.0-beta.2')!;
      final stable = AppVersion.tryParse('1.37.0')!;
      expect(beta.isOutdatedBy(stable), isFalse,
          reason: 'cùng số phiên bản nên isOutdatedBy trả false');
      expect(beta.canBeUpgradedTo(stable), isTrue,
          reason: 'nhưng canBeUpgradedTo phải cho qua vì beta → chính thức');
    });

    test('bản chính thức KHÔNG bị nhắc lên beta cùng số', () {
      final stable = AppVersion.tryParse('1.37.0')!;
      final beta = AppVersion.tryParse('1.37.0-beta.2')!;
      expect(stable.canBeUpgradedTo(beta), isFalse);
    });
  });

  group('hiển thị', () {
    test('full giữ số build, short bỏ — người dùng thấy short', () {
      final v = AppVersion.tryParse('1.36.1+41')!;
      expect(v.short, '1.36.1');
      expect(v.full, '1.36.1+41');
    });

    test('raw giữ nguyên chuỗi gốc để hiện lại đúng những gì đọc được', () {
      expect(AppVersion.tryParse('v1.36.1')!.raw, 'v1.36.1');
    });
  });
}
