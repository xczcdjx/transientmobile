import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/utils/formatDate.dart';

void main() {
  test('最近播放按分钟、小时、天、周和自然月展示', () {
    final date = DateTime(2026, 6, 15, 13, 25);
    for (final entry in {
      const Duration(seconds: 59): '刚刚',
      const Duration(minutes: 3): '3分钟前',
      const Duration(hours: 2): '2小时前',
      const Duration(days: 5): '5天前',
      const Duration(days: 7): '一周前',
      const Duration(days: 14): '两周前',
      const Duration(days: 29): '四周前',
    }.entries) {
      expect(date.toUtc().timeAgo(now: date.add(entry.key)), entry.value);
    }
    expect(date.timeAgo(now: DateTime(2026, 7, 16)), '1个月前');
    expect(date.timeAgo(now: DateTime(2026, 8, 16)), '2个月前');
  });

  test('跨年和闰月月底，严格超过三个月才显示本地日期时间', () {
    final date = DateTime(2023, 11, 30, 13, 25);
    final deadline = DateTime(2024, 2, 29, 13, 25);
    expect(date.timeAgo(now: deadline), '3个月前');
    expect(
      date.timeAgo(now: deadline.add(const Duration(seconds: 1))),
      '2023-11-30 13:25',
    );
  });
}
