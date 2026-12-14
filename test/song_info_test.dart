import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/music/song_info.dart';
import 'package:transientmobile/service/search_repository.dart';

void main() {
  testWidgets('专辑较长时保留箭头，点开后才请求歌曲介绍', (tester) async {
    var calls = 0;
    final album = '专辑名称' * 8;
    await tester.pumpWidget(ProviderScope(
        overrides: [
          songDetailsProvider('42').overrideWith((ref) async {
            calls++;
            return {
              'desc': '作品简介',
              'types': [
                {'name': '民谣'}
              ]
            };
          }),
        ],
        child: MaterialApp(
            home: Scaffold(
                body: SizedBox(
                    width: 165,
                    child: SongInfo(
                        song: MediaItem(
                            id: '42',
                            title: '故梦寒',
                            artist: '尹昔眠',
                            album: album)))))));
    expect(find.text('尹昔眠 · $album'), findsOneWidget);
    expect(calls, 0);
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text(album), findsOneWidget);
    expect(find.text('民谣'), findsOneWidget);
    expect(find.text('作品简介'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
