import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/components/common/bannerCom.dart';
import 'package:transientmobile/styles/theme.dart';
import 'package:transientmobile/utils/NetImage.dart';

void main() {
  testWidgets('banner caches images and requests a fresh list on each mount',
      (tester) async {
    final old = Http().dio;
    addTearDown(() => Http().dio = old);
    var requests = 0;
    var result = Completer<Map<String, dynamic>>();
    Http().dio = Dio()
      ..interceptors
          .add(InterceptorsWrapper(onRequest: (options, handler) async {
        requests++;
        handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: await result.future));
      }));
    Future<void> mount() => tester.pumpWidget(ProviderScope(
            child: MaterialApp(
          theme: buildAppTheme(Brightness.dark, Colors.green),
          home: const Scaffold(body: BannerWidget()),
        )));
    await mount();
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
    result.complete({
      'code': 200,
      'data': {
        'banners': [
          {'title': '湖畔', 'imgUrl': ''}
        ]
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('湖畔'), findsOneWidget);
    expect(tester.widget<NetImage>(find.byType(NetImage)).cache, isTrue);
    await tester.pumpWidget(const SizedBox());
    result = Completer();
    await mount();
    expect(find.text('湖畔'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    result.complete({'code': 500});
    await tester.pumpAndSettle();
    expect(find.text('湖畔'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox());
    result = Completer();
    await mount();
    result.complete({
      'code': 200,
      'data': {'banners': []}
    });
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('湖畔'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(requests, 3);
    expect(tester.takeException(), isNull);
  });
}
