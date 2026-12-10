import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
// FileInfo's public API uses package:file (provided by flutter_cache_manager).
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/utils/NetImage.dart';

class _Cache implements BaseCacheManager {
  final ready = Completer<void>();
  int reads = 0;
  @override
  Stream<FileResponse> getFileStream(String url,
      {String? key,
      Map<String, String>? headers,
      bool withProgress = false}) async* {
    reads++;
    await ready.future;
    yield FileInfo(const LocalFileSystem().file('assets/images/logo.png'),
        FileSource.Cache, DateTime.now().add(const Duration(days: 1)), url);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('cached image avoids flash; slow loads still show a placeholder',
      (tester) async {
    final cache = _Cache();
    final container = ProviderContainer(overrides: [
      netImageCacheManagerProvider.overrideWithValue(cache),
    ]);
    addTearDown(container.dispose);
    Widget mount(bool visible) => UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            home: Center(
                child: visible
                    ? const NetImage(
                        url: 'https://example.com/cache-test.png',
                        cache: true,
                        width: 60,
                        height: 60)
                    : const SizedBox())));
    await tester.pumpWidget(mount(true));
    final image =
        tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    expect(image.fadeInDuration, Duration.zero);
    expect(image.fadeOutDuration, Duration.zero);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    cache.ready.complete();
    // Let the real file read and PNG decoder finish outside the fake clock.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.broken_image), findsNothing);
    expect(cache.reads, 1);
    await tester.pumpWidget(mount(false));
    await tester.pumpWidget(mount(true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(cache.reads, 1); // The decoded memory cache is reused on remount.
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    PaintingBinding.instance.imageCache.clear();
  });
}
