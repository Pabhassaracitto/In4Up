// Tab **Nhớ**: 7 tiện ích là đối tượng, có ghim/thứ tự, và **gỡ không mất**.
//
// Trước bản này thanh trên của tab Nhớ là một `Row` cứng trong
// `memory_top_bar.dart`: 3 chip + 4 nút icon, thứ tự viết trong mã, không gỡ/không
// dời được. Test này khoá ba tính chất của bản mới:
//   1. **Một nguồn**: hàng ngoài, ngăn tổng và test cùng đọc `kMemoryUtilities`.
//   2. **Gỡ ≠ mất**: gỡ khỏi hàng ngoài chỉ đưa vào ngăn; tiện ích vẫn trong
//      `rail.items` nên ngăn tổng vẫn dựng được nó.
//   3. **Không chôn cửa**: «Thêm» là `alwaysPinned` — gỡ nó là mất đường vào ngăn
//      tổng, tức mất mọi thứ đã gỡ.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_storage.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_store.dart';
import 'package:in4up/screens/memory_mode/models/memory_rail.dart';
import 'package:in4up/screens/memory_mode/models/memory_utility.dart';

const List<String> _defaultOutside = <String>[
  MemoryUtilityId.srs,
  MemoryUtilityId.cram,
  MemoryUtilityId.difficult,
  MemoryUtilityId.stats,
  MemoryUtilityId.reviewSettings,
  MemoryUtilityId.more,
];

void main() {
  group('danh sách tiện ích — một nguồn duy nhất', () {
    test('8 mục, id không trùng, đủ 7 tiện ích + cửa «Thêm»', () {
      expect(kMemoryUtilities.length, 8);
      final ids = kMemoryUtilities.map((u) => u.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'id trùng ⇒ ghim nhầm ô');
      expect(
        ids,
        <String>[
          MemoryUtilityId.srs,
          MemoryUtilityId.cram,
          MemoryUtilityId.difficult,
          MemoryUtilityId.stats,
          MemoryUtilityId.autoRead,
          MemoryUtilityId.reviewSettings,
          MemoryUtilityId.sort,
          MemoryUtilityId.more,
        ],
      );
    });

    test('chỉ «Thêm» là cửa bắt buộc', () {
      expect(
        kMemoryUtilities
            .where((u) => u.alwaysPinned)
            .map((u) => u.id)
            .toList(),
        <String>[MemoryUtilityId.more],
      );
    });

    test('mặc định dùng ĐÚNG sức chứa hàng ngoài, không tràn', () {
      final pinned = kMemoryUtilities
          .where((u) => u.defaultPinned || u.alwaysPinned)
          .length;
      expect(pinned, kUtilityRailMaxOutside,
          reason: 'mặc định phải vừa hàng ngoài — tràn thì mở app đã thấy lỗi');
    });

    test('memoryUtilityById: tra đúng; id lạ trả null, không ném', () {
      expect(memoryUtilityById(MemoryUtilityId.sort)?.label, 'Sắp xếp');
      expect(memoryUtilityById('khong_ton_tai'), isNull);
    });
  });

  group('MemoryRail — ghim, gỡ, dời, về mặc định', () {
    test('mở lần đầu: 6 ô ngoài đúng thứ tự, 2 ô trong ngăn', () {
      final rail = MemoryRail.memoryForTest();
      expect(rail.outsideIds, _defaultOutside);
      expect(
        rail.inside.map((item) => item.id).toList(),
        <String>[MemoryUtilityId.autoRead, MemoryUtilityId.sort],
      );
      expect(rail.isAtDefaults, isTrue);
    });

    test('gỡ một ô ⇒ vào ngăn, KHÔNG mất khỏi danh sách', () {
      final rail = MemoryRail.memoryForTest();
      expect(rail.unpin(MemoryUtilityId.stats), isTrue);
      expect(rail.outsideIds, isNot(contains(MemoryUtilityId.stats)));
      expect(rail.inside.map((i) => i.id), contains(MemoryUtilityId.stats));
      // Vẫn còn trong danh sách ⇒ ngăn tổng dựng được nó ⇒ chức năng còn.
      expect(rail.items.any((i) => i.id == MemoryUtilityId.stats), isTrue);
    });

    test('«Thêm» không gỡ được: gỡ là mất cửa vào ngăn tổng', () {
      final rail = MemoryRail.memoryForTest();
      expect(rail.unpin(MemoryUtilityId.more), isFalse);
      expect(rail.blockedReason, isNotNull);
      expect(rail.outsideIds, contains(MemoryUtilityId.more));
    });

    test('ghim khi hàng ngoài đầy ⇒ chặn và nói rõ vì sao', () {
      final rail = MemoryRail.memoryForTest();
      expect(rail.outside.length, kUtilityRailMaxOutside);
      expect(rail.pin(MemoryUtilityId.autoRead), isFalse);
      expect(rail.blockedReason, contains('Tối đa $kUtilityRailMaxOutside'));
    });

    test('dời thứ tự có hiệu lực; «Về mặc định» trả lại đúng ban đầu', () {
      final rail = MemoryRail.memoryForTest();
      expect(rail.move(MemoryUtilityId.stats, -1), isTrue);
      final ids = rail.outsideIds;
      expect(ids.indexOf(MemoryUtilityId.stats),
          lessThan(ids.indexOf(MemoryUtilityId.difficult)));
      expect(rail.isAtDefaults, isFalse);

      rail.resetToDefaults();
      expect(rail.isAtDefaults, isTrue);
      expect(rail.outsideIds, _defaultOutside);
    });

    test('trạng thái nhớ qua lần mở sau (cùng khoá lưu)', () async {
      final storage = MemoryUtilityRailStorage();
      final first = MemoryRail.memoryForTest(storage: storage);
      first.unpin(MemoryUtilityId.difficult);
      first.move(MemoryUtilityId.reviewSettings, -1);
      // `unpin`/`move` lưu bất đồng bộ ⇒ chờ một nhịp cho ghi xong.
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final second = MemoryRail.memoryForTest(storage: storage);
      await second.load();
      expect(second.outsideIds, isNot(contains(MemoryUtilityId.difficult)));
      expect(
        second.outsideIds.indexOf(MemoryUtilityId.reviewSettings),
        lessThan(second.outsideIds.indexOf(MemoryUtilityId.stats)),
      );
      expect(second.isAtDefaults, isFalse);
    });
  });
}
