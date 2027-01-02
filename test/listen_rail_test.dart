import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_storage.dart';
import 'package:in4up/screens/listen_mode/models/listen_rail.dart';
import 'package:in4up/screens/listen_mode/models/listen_utility.dart';

ListenRail _rail([UtilityRailStorage? storage]) =>
    ListenRail.memoryForTest(storage: storage ?? MemoryUtilityRailStorage());

void main() {
  group('ListenRail — hàng ngoài mặc định', () {
    test('đủ 5 ô, đúng thứ tự chuẩn Apple Podcasts Studio', () {
      final rail = _rail();
      expect(rail.outsideIds, <String>[
        ListenUtilityId.speed,
        ListenUtilityId.loop,
        ListenUtilityId.lyrics,
        ListenUtilityId.soundlist,
        ListenUtilityId.more,
      ]);
      expect(rail.inside, isEmpty);
      expect(rail.isAtDefaults, isTrue);
    });

    test('khoá lưu riêng của phòng nghe', () {
      expect(_rail().storageKey, 'listen_rail_v1');
    });

    test('trần hàng ngoài đúng mô hình đã chốt (6)', () {
      expect(_rail().maxOutside, 6);
    });
  });

  group('ListenRail — gỡ ô không làm mất chức năng', () {
    test('gỡ «Lặp» được: rời hàng ngoài, vẫn còn trong ngăn tổng', () {
      final rail = _rail();
      expect(rail.unpin(ListenUtilityId.loop), isTrue);
      expect(rail.outsideIds, isNot(contains(ListenUtilityId.loop)));
      expect(rail.inside.map((item) => item.id), contains(ListenUtilityId.loop));
      expect(rail.byId(ListenUtilityId.loop), isNotNull);
    });

    test('gỡ «Lời thoại» được (đã có «Tạo & sửa lời AI» + LRC Editor ở tổng)',
        () {
      final rail = _rail();
      expect(rail.unpin(ListenUtilityId.lyrics), isTrue);
      expect(rail.inside.map((item) => item.id),
          contains(ListenUtilityId.lyrics));
    });

    test('«Thêm» là cửa bắt buộc: gỡ bị chặn + có lý do', () {
      final rail = _rail();
      expect(rail.unpin(ListenUtilityId.more), isFalse);
      expect(rail.blockedReason, isNotNull);
      expect(rail.outsideIds, contains(ListenUtilityId.more));
    });

    test('«Tốc độ» và «Âm mục» nay GỠ ĐƯỢC (ngăn tổng đã có điều khiển tương đương)',
        () {
      final rail = _rail();
      expect(rail.unpin(ListenUtilityId.speed), isTrue);
      expect(rail.unpin(ListenUtilityId.soundlist), isTrue);
      expect(
        rail.inside.map((item) => item.id),
        containsAll(<String>[
          ListenUtilityId.speed,
          ListenUtilityId.soundlist,
        ]),
      );
    });

    test('thử gỡ cả 5 ô: hàng ngoài KHÔNG BAO GIỜ rỗng', () {
      final rail = _rail();
      for (final item in rail.items) {
        rail.unpin(item.id);
      }
      expect(rail.outsideIds, isNotEmpty);
      expect(rail.outsideIds, contains(ListenUtilityId.more));
    });

    test('ghim lại ô đã gỡ: về cuối hàng ngoài', () {
      final rail = _rail();
      rail.unpin(ListenUtilityId.loop);
      expect(rail.pin(ListenUtilityId.loop), isTrue);
      expect(rail.outsideIds.last, ListenUtilityId.loop);
    });
  });

  group('ListenRail — thứ tự & về mặc định', () {
    test('move đổi chỗ, reset trả lại thứ tự gốc', () {
      final rail = _rail();
      expect(rail.move(ListenUtilityId.soundlist, -1), isTrue);
      expect(rail.outsideIds[2], ListenUtilityId.soundlist);
      expect(rail.isAtDefaults, isFalse);
      rail.resetToDefaults();
      expect(rail.isAtDefaults, isTrue);
      expect(rail.outsideIds[2], ListenUtilityId.lyrics);
    });

    test('reset cũng ghim lại ô đã gỡ', () {
      final rail = _rail();
      rail.unpin(ListenUtilityId.loop);
      rail.resetToDefaults();
      expect(rail.outsideIds, contains(ListenUtilityId.loop));
      expect(rail.inside, isEmpty);
    });

    test('thử gỡ 5 ô rồi reset: đủ 5 ô trở lại', () {
      final rail = _rail();
      for (final item in rail.items) {
        rail.unpin(item.id);
      }
      rail.resetToDefaults();
      expect(rail.outside.length, 5);
    });
  });

  group('ListenRail — nhớ trạng thái', () {
    test('ghim/gỡ + thứ tự được đọc lại ở lần mở sau', () async {
      final storage = MemoryUtilityRailStorage();
      final first = _rail(storage);
      first.unpin(ListenUtilityId.loop);
      first.move(ListenUtilityId.soundlist, -1);
      await Future<void>.delayed(Duration.zero);

      final second = _rail(storage);
      await second.load();
      expect(second.outsideIds, isNot(contains(ListenUtilityId.loop)));
      expect(second.outsideIds.first, ListenUtilityId.speed);
      expect(second.inside.map((item) => item.id),
          contains(ListenUtilityId.loop));
    });
  });

  group('ListenUtilityId — khoá ổn định', () {
    test('5 id khác nhau và có tiền tố listen.', () {
      const ids = <String>[
        ListenUtilityId.speed,
        ListenUtilityId.loop,
        ListenUtilityId.lyrics,
        ListenUtilityId.soundlist,
        ListenUtilityId.more,
      ];
      expect(ids.toSet().length, 5);
      expect(ids.every((id) => id.startsWith('listen.')), isTrue);
    });
  });
}
