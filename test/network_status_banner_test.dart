import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/widgets/network_status_banner.dart';

const notice = '网络未连接，请开启 Wi-Fi 或移动网络';

Widget host(Stream<ConnectivityResult> changes,
    Future<ConnectivityResult> Function() check,
    {String page = 'Home',
    Future<void> Function(bool restored)? onNetworkAvailable}) {
  return MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(padding: EdgeInsets.only(top: 24)),
      child: NetworkStatusBanner(
        connectivityChanges: changes,
        onNetworkAvailable: onNetworkAvailable,
        checkConnectivity: check,
        child: Scaffold(body: Text(page)),
      ),
    ),
  );
}

void main() {
  testWidgets('offline notice persists across pages until connectivity returns',
      (tester) async {
    final changes = StreamController<ConnectivityResult>.broadcast(sync: true);
    Future<ConnectivityResult> check() async => ConnectivityResult.none;
    await tester.pumpWidget(host(changes.stream, check));
    await tester.pump();
    expect(find.text(notice), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text(notice), findsOneWidget);
    await tester.pumpWidget(host(changes.stream, check, page: 'Settings'));
    expect(find.text(notice), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    final bannerBottom = tester.getBottomLeft(find.byType(Material).first).dy;
    expect(tester.getTopLeft(find.byType(Scaffold)).dy,
        greaterThanOrEqualTo(bannerBottom));
    changes.add(ConnectivityResult.mobile);
    await tester.pump();
    expect(find.text(notice), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    changes.add(ConnectivityResult.none);
    await tester.pump();
    expect(find.text(notice), findsOneWidget);
    changes.add(ConnectivityResult.wifi);
    await tester.pump();
    expect(find.text(notice), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(changes.hasListener, isFalse);
    await changes.close();
  });

  testWidgets('online events refresh once per recovery and after resume',
      (tester) async {
    final changes = StreamController<ConnectivityResult>.broadcast(sync: true);
    final events = <bool>[];
    var current = ConnectivityResult.wifi;
    await tester.pumpWidget(host(changes.stream, () async => current,
        onNetworkAvailable: (restored) async => events.add(restored)));
    await tester.pump();
    expect(events, [false], reason: '初次在线时补取缺失配置');
    changes.add(ConnectivityResult.mobile);
    await tester.pump();
    expect(events, [false], reason: '在线网络类型变化不应重复请求');
    changes.add(ConnectivityResult.none);
    changes.add(ConnectivityResult.wifi);
    changes.add(ConnectivityResult.wifi);
    await tester.pump();
    expect(events, [false, true]);
    changes.add(ConnectivityResult.none);
    await tester.pump();
    current = ConnectivityResult.mobile;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(events, [false, true, true]);
    await tester.pumpWidget(const SizedBox());
    await changes.close();
  });

  testWidgets('live network events override stale initial checks',
      (tester) async {
    final changes = StreamController<ConnectivityResult>.broadcast(sync: true);
    final initial = Completer<ConnectivityResult>();
    await tester.pumpWidget(host(changes.stream, () => initial.future));
    changes.add(ConnectivityResult.none);
    await tester.pump();
    expect(find.text(notice), findsOneWidget);
    initial.complete(ConnectivityResult.wifi);
    await tester.pump();
    expect(find.text(notice), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await changes.close();
  });

  testWidgets(
      'resume checks connectivity again and disposal ignores late checks',
      (tester) async {
    final changes = StreamController<ConnectivityResult>.broadcast(sync: true);
    var result = ConnectivityResult.wifi;
    var checks = 0;
    Future<ConnectivityResult> check() async {
      checks++;
      return result;
    }

    await tester.pumpWidget(host(changes.stream, check));
    await tester.pump();
    expect(find.text(notice), findsNothing);
    result = ConnectivityResult.none;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(checks, 2);
    expect(find.text(notice), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await changes.close();

    final pending = Completer<ConnectivityResult>();
    await tester.pumpWidget(host(const Stream.empty(), () => pending.future));
    await tester.pumpWidget(const SizedBox());
    pending.complete(ConnectivityResult.none);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
