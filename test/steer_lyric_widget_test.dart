import 'package:animated_particles/animated_particles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/music/steerLyricWidget.dart';

Widget host(String text, {bool reduceMotion = false, double width = 320}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Center(
        child: SizedBox(
          width: width,
          height: 120,
          child: ParticleLyricText(text: text),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('new lyrics show immediately and only old lyrics dissolve',
      (tester) async {
    const oldLine = 'A long lyric line that must fit the cover';
    await tester.pumpWidget(host(oldLine, width: 160));
    final controller =
        tester.widget<ParticleField>(find.byType(ParticleField)).controller;
    expect(find.text(oldLine), findsOneWidget);
    expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition).last)
            .opacity
            .value,
        0);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));

    // 模拟歌词稳定显示几秒后再换句，覆盖 ticker 恢复时的补帧。
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(host('Next line', width: 160));
    expect(find.text('Next line'), findsOneWidget);
    expect(find.text(oldLine), findsNothing);
    expect(controller.isRunning, isTrue);
    final points = controller.engine.points;
    for (var i = 0; i < points.length; i += 2) {
      expect(points[i], inInclusiveRange(15, 145));
      expect(points[i + 1], inInclusiveRange(7, 53));
    }
    expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition).last)
            .opacity
            .value,
        1);
    final initialPoints = points.toList();
    for (var frame = 0; frame < 18; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final opacity = tester
        .widget<FadeTransition>(find.byType(FadeTransition).last)
        .opacity
        .value;
    expect(opacity, greaterThan(0.7), reason: '旧歌词应先散开，不能在动画中段已经消失');
    var moved = false;
    var sideways = 0;
    for (var i = 0; i < points.length; i += 2) {
      expect(points[i], inInclusiveRange(0, 160));
      expect(points[i + 1], inInclusiveRange(0, 120));
      expect(points[i + 1], greaterThanOrEqualTo(initialPoints[i + 1]),
          reason: '所有粒子应向下移动');
      moved |= points[i + 1] - initialPoints[i + 1] > 0.1;
      if ((points[i] - initialPoints[i]).abs() > 1) sideways++;
    }
    expect(moved, isTrue, reason: '粒子应逐步移动，而不是只有文字淡出');
    expect(sideways, greaterThan(controller.particleCount ~/ 2),
        reason: '多数粒子应随风侧向飘移，而不是笔直下落');
    for (var frame = 0; frame < 18; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      [for (var i = 1; i < points.length; i += 2) points[i]].any((y) => y > 60),
      isTrue,
      reason: '下方新增空间应允许粒子飘出原来的 60px 歌词区域',
    );
    await tester.pump(const Duration(milliseconds: 80));
    expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition).last)
            .opacity
            .value,
        0);
    expect(find.text('Next line'), findsOneWidget);
    await tester.pumpWidget(host('', width: 160));
    expect(find.text('暂无歌词'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('short lyrics skip dissolve and clear the previous particles',
      (tester) async {
    double opacity() => tester
        .widget<FadeTransition>(find.byType(FadeTransition).last)
        .opacity
        .value;

    await tester.pumpWidget(host('Stable line'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(host('Short line'));
    expect(opacity(), 1);
    // 让短句也完成采样，确保跳过由显示时长决定，而非采样未完成。
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(opacity(), greaterThan(0));
    await tester.pumpWidget(host('Another short line'));
    expect(find.text('Another short line'), findsOneWidget);
    expect(opacity(), 0, reason: '短句切换时应立即清掉旧的粒子残影');
    await tester.pump(const Duration(milliseconds: 200));
    expect(opacity(), 0);

    // 快速切换后，停留足够久的歌词仍可正常消散。
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(host('Final line'));
    expect(opacity(), 1);
    final controller =
        tester.widget<ParticleField>(find.byType(ParticleField)).controller;
    final before = controller.engine.points.toList();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.engine.points.toList(), isNot(equals(before)),
        reason: '恢复消散后粒子仍应正常移动');
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('rapid changes and disposal do not wait for sampling',
      (tester) async {
    await tester.pumpWidget(host('First line'));
    await tester.pumpWidget(host('Next line'));
    expect(find.text('Next line'), findsOneWidget);
    await tester.pumpWidget(host('Seek backwards'));
    expect(find.text('Seek backwards'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion displays only the current lyric', (tester) async {
    await tester.pumpWidget(host('Current line', reduceMotion: true));
    expect(find.text('Current line'), findsOneWidget);
    await tester.pumpWidget(host('New line', reduceMotion: true));
    expect(find.text('Current line'), findsNothing);
    expect(find.text('New line'), findsOneWidget);
    await tester.pumpWidget(host('', reduceMotion: true));
    expect(find.text('New line'), findsNothing);
    expect(find.text('暂无歌词'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    expect(tester.takeException(), isNull);
  });
}
