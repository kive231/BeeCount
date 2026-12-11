import 'dart:convert';
import 'dart:io';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final f = jsonDecode(File('test/fixtures/v4-insights-card-geometry.json')
      .readAsStringSync()) as Map;
  for (final item in f['cases'] as List) {
    // Review chrome is a 1px border. Native logical size uses the declared
    // outer phone width; CSS padding/font/optical track values are independent.
    final size = Size(
        (item['width'] as num).toDouble() + 2, item['width'] > 350 ? 844 : 568);
    testWidgets('用户批准A稿：汇总字体/内边距/紧凑Tab光学高度 $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final side = (item['sideInset'] as num).toDouble();
      await t.pumpWidget(MaterialApp(
          theme: beeTheme(),
          home: Scaffold(
              body: Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: BeeAnalyticsSummary(
                      period: '2026年10月',
                      viewLabel: '支出',
                      totalLabel: '总支出',
                      total: '¥3,286.50',
                      countLabel: '记账笔数',
                      count: '26笔',
                      averageLabel: '日均支出',
                      average: '¥131.46',
                      views: const [
                        BeeSegment('expense', '支出'),
                        BeeSegment('income', '收入'),
                        BeeSegment('balance', '结余')
                      ],
                      selectedView: 'expense',
                      onViewChanged: (_) {},
                      onPeriod: () {})))));
      final summary = find.byType(BeeAnalyticsSummary);
      expect(t.getSize(summary).width, size.width - side * 2);
      final hero = find.descendant(
          of: summary,
          matching: find.byWidgetPredicate(
              (w) => w is Text && w.textSpan?.toPlainText() == '¥3,286.50'));
      expect(t.widget<Text>(hero).style!.fontSize, item['heroFont']);
      expect(
          t.widget<BeeSurface>(find.byType(BeeSurface)).padding,
          EdgeInsets.fromLTRB((item['summaryPadding'] as num).toDouble(), 16,
              (item['summaryPadding'] as num).toDouble(), 17));
      expect(t.getSize(find.byKey(const ValueKey('compact-tab-track'))).height,
          item['metricTrackHeight']);
      expect(t.getSize(find.byType(BeeCompactTabs<String>)).height, 40);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('分类占比按图例绘制全部扇区，环心只显示选中项', (t) async {
    var selected = 0;
    const shares = [
      BeeAnalyticsShare(label: '购物消费', fraction: .42, valueLabel: '42%'),
      BeeAnalyticsShare(label: '餐饮美食', fraction: .28, valueLabel: '28%'),
      BeeAnalyticsShare(label: '交通出行', fraction: .12, valueLabel: '12%'),
      BeeAnalyticsShare(
          label: '其他分类', fraction: .18, valueLabel: '18%', isOther: true),
    ];
    for (final brightness in Brightness.values) {
      selected = 0;
      await t.pumpWidget(MaterialApp(
        theme: beeTheme(brightness: brightness),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => BeeAnalyticsProportion(
              items: shares,
              selected: selected,
              onSelected: (i) => setState(() => selected = i),
              hint: '点选分类，查看它在总额中的占比',
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      final chart = find.byType(BeeAnalyticsProportion);
      final ring = find.descendant(
        of: chart,
        matching: find
            .byWidgetPredicate((w) => w is CustomPaint && w.painter != null),
      );
      final context = t.element(chart);
      final card = BeeCardTheme.of(context);
      final accent = Theme.of(context).colorScheme.primary;
      final expectedColors = [
        accent,
        Color.lerp(accent, card.surface, .36),
        Color.lerp(accent, card.surface, .52),
        card.soft,
      ];
      final arcs = paints..arc(color: card.soft);
      for (var i = 0; i < shares.length; i++) {
        final row = find.byKey(ValueKey('analytics-share-$i'));
        final dot = find.descendant(
          of: row,
          matching: find.byWidgetPredicate((w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle),
        );
        final color =
            (t.widget<Container>(dot).decoration! as BoxDecoration).color;
        expect(
            color,
            shares[i].isOther
                ? Theme.of(context).hintColor.withValues(alpha: .25)
                : expectedColors[i]);
        arcs.arc(color: expectedColors[i]);
      }
      expect(ring, arcs);
      expect(ring, paintsExactlyCountTimes(#drawArc, 5));
      expect(find.descendant(of: ring, matching: find.text('42%')),
          findsOneWidget);
      expect(
          find.descendant(of: ring, matching: find.text('28%')), findsNothing);

      await t.tap(find.byKey(const ValueKey('analytics-share-1')));
      await t.pumpAndSettle();
      expect(find.descendant(of: ring, matching: find.text('28%')),
          findsOneWidget);
      expect(
          find.descendant(of: ring, matching: find.text('42%')), findsNothing);
      expect(ring, arcs);

      await t.tap(find.byKey(const ValueKey('analytics-share-3')));
      await t.pumpAndSettle();
      expect(find.descendant(of: ring, matching: find.text('18%')),
          findsOneWidget);
      expect(ring, arcs);
    }
  });

  testWidgets('进度底槽不会继承宿主Material种子的紫色', (t) async {
    await t.pumpWidget(MaterialApp(
        theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple)
                .copyWith(primary: const Color(0xfffacb16))),
        home: const Scaffold(
            body: BeeProgress(value: .365, label: '餐饮', trailing: '1200'))));
    expect(
        t
            .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator))
            .backgroundColor,
        const Color(0xfff3f4f5));
  });
}
