import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/common/user_avatar.dart';

void main() {
  testWidgets('avatar respects size and only handles taps when enabled',
      (tester) async {
    var avatarTaps = 0;
    var parentTaps = 0;
    for (final size in [22.0, 64.0, null]) {
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: GestureDetector(
            onTap: () => parentTaps++,
            child: size == null
                ? const UserAvatar(fallback: Icon(Icons.person))
                : UserAvatar(
                    size: size,
                    fallback: const Icon(Icons.person),
                    onTap: () => avatarTaps++),
          ),
        ),
      ));
      final avatar = find.byType(UserAvatar);
      expect(tester.getSize(avatar), Size.square(size ?? 40));
      final before = avatarTaps;
      await tester.tap(avatar);
      expect(avatarTaps, before + (size == null ? 0 : 1));
      expect(parentTaps, size == null ? 1 : 0);
    }
  });
}
