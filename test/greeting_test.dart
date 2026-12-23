import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/extensions/greeting.dart';

void main() {
  test('问候语在每个时段边界切换，深夜跨年后仍持续到早上五点', () {
    for (final (hour, before, after) in [
      (5, '夜深了', '早上好'),
      (12, '早上好', '中午好'),
      (14, '中午好', '下午好'),
      (19, '下午好', '晚上好'),
      (23, '晚上好', '夜深了'),
    ]) {
      final boundary = DateTime(2026, 12, 31, hour);
      final previous = boundary.subtract(const Duration(seconds: 1));
      expect(previous.greeting, (text: before, nextChange: boundary));
      expect(boundary.greeting.text, after);
    }
    expect(
      DateTime(2026, 12, 31, 23).greeting.nextChange,
      DateTime(2027, 1, 1, 5),
    );
  });
}
