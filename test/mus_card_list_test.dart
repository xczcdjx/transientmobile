import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/common/music/musCardCom.dart';
import 'package:transientmobile/models/req/recent_up_entity.dart';

void main() {
  testWidgets('点击封面时传回原始歌曲和对应索引', (tester) async {
    final items = List.generate(
      2,
      (i) => RecentUpEntity(
        id: i + 10,
        name: '歌曲$i',
        duration: 180,
        createDate: DateTime(2026),
      ),
    );
    RecentUpEntity? selected;
    int? selectedIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MusCardList<RecentUpEntity>(
            items: items,
            cardBuilder: (item) =>
                MusCardListCls(id: item.id.toString(), tit: item.name),
            onClick: (item, index) {
              selected = item;
              selectedIndex = index;
            },
          ),
        ),
      ),
    );
    expect(find.text('歌曲1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.music_note).at(1));
    expect(selected, same(items[1]));
    expect(selectedIndex, 1);
  });
}
