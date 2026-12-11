import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/analytics/bindings/analytics_data.dart';
import 'package:beecount/pages/main/analytics/widgets/analytics_trend.dart';
import 'package:beecount/pages/transaction/search_page.dart';
import 'package:beecount/providers.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('趋势柱选中后左右拖动逐格切换，抬手后保留选中', (tester) async {
    final data = AnalyticsResult(
      categories: const [],
      series: List.generate(
          30, (i) => (day: DateTime(2026, 11, i + 1), total: i + 1.0)),
      start: DateTime(2026, 11),
      end: DateTime(2026, 12),
      count: 30,
      total: 465,
      average: 15.5,
      empty: false,
    );
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: beeTheme(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            height: 330,
            child: ListView(
              controller: scroll,
              children: [
                AnalyticsTrend(
                  data: data,
                  scope: 'month',
                  title: '支出趋势',
                  unit: 'CNY',
                  averageLabel: '日均 15.50',
                  formatValue: (value) => value.toStringAsFixed(2),
                  onAverage: () {},
                ),
                const SizedBox(height: 500),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final plot = find.byKey(const ValueKey('column-chart-plot'));
    final detail = find.byKey(const ValueKey('column-point-detail'));
    final fifthBar = find.byKey(const ValueKey('column-bar-4'));
    await tester.drag(plot, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(detail, findsNothing);

    await tester.tap(fifthBar);
    await tester.pump();
    expect(find.text('11.05\n5.00'), findsOneWidget);

    final gesture = await tester.startGesture(tester.getCenter(plot));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(find.text('11.05\n5.00'), findsOneWidget);
    await gesture.moveBy(const Offset(5, 0));
    await tester.pump();
    expect(find.text('11.06\n6.00'), findsOneWidget);
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    expect(find.text('11.07\n7.00'), findsOneWidget);
    await gesture.moveBy(const Offset(-50, 0));
    await tester.pump();
    expect(find.text('11.05\n5.00'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('11.05\n5.00'), findsOneWidget);

    final edge = await tester.startGesture(tester.getCenter(plot));
    await edge.moveBy(const Offset(-220, 0));
    await tester.pump();
    expect(find.text('11.01\n1.00'), findsOneWidget);
    await edge.moveBy(const Offset(25, 0));
    await tester.pump();
    expect(find.text('11.02\n2.00'), findsOneWidget);
    await edge.up();
    await tester.pumpAndSettle();

    await tester.drag(plot, const Offset(0, -65));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(find.text('11.02\n2.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (scope, startDay, expectedStart, expectedEnd) in [
    ('month', 1, DateTime(2026, 11, 5), DateTime(2026, 11, 5)),
    ('year', 1, DateTime(2026, 11), DateTime(2026, 11, 30)),
    ('year', 10, DateTime(2026, 11, 10), DateTime(2026, 12, 9)),
  ]) {
    testWidgets('趋势柱长按 1.25 秒打开对应的明细日期 $scope/$startDay', (tester) async {
      final db = BeeDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final isMonthly = scope == 'month';
      final data = AnalyticsResult(
        categories: const [],
        series: isMonthly
            ? [
                (day: DateTime(2026, 11, 5), total: 80.0),
                (day: DateTime(2026, 11, 6), total: 200.0),
              ]
            : [
                (month: DateTime(2026, 11), total: 80.0),
                (month: DateTime(2026, 12), total: 200.0),
              ],
        start: isMonthly ? DateTime(2026, 11) : DateTime(2026, 1, startDay),
        end: DateTime(2027, 1, startDay),
        count: 2,
        total: 280,
        average: 140,
        empty: false,
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          repositoryProvider.overrideWithValue(LocalRepository(db)),
          currentLedgerIdProvider.overrideWith((ref) => 1),
          currentLedgerProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(
          theme: beeTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(children: [
              AnalyticsTrend(
                data: data,
                scope: scope,
                title: 'Trend',
                unit: 'CNY',
                averageLabel: 'Average 140',
                formatValue: (value) => value.toStringAsFixed(2),
                onAverage: () {},
              ),
              const SizedBox(height: 900),
            ]),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      final firstBar = find.byKey(const ValueKey('column-bar-0'));
      final lastBar = find.byKey(const ValueKey('column-bar-1'));
      final page = find.byType(SearchPage);
      if (isMonthly) {
        final unselected = await tester.startGesture(tester.getCenter(lastBar));
        await tester.pump(const Duration(milliseconds: 1250));
        expect(page, findsNothing);
        await unselected.cancel();
      }
      await tester.tap(firstBar);
      await tester.pump();
      if (isMonthly) {
        final scrubbing = await tester.startGesture(tester.getCenter(firstBar));
        await scrubbing.moveBy(const Offset(40, 0));
        await tester.pump(const Duration(milliseconds: 1250));
        expect(page, findsNothing);
        await scrubbing.up();
        final scrolling = await tester.startGesture(tester.getCenter(firstBar));
        await scrolling.moveBy(const Offset(0, -45));
        await tester.pump(const Duration(milliseconds: 1250));
        expect(page, findsNothing);
        await scrolling.up();
        await tester.ensureVisible(firstBar);
        await tester.pumpAndSettle();
      }
      final press = await tester.startGesture(tester.getCenter(firstBar));
      await tester.pump(const Duration(milliseconds: 1249));
      expect(page, findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      await press.up();
      await tester.pumpAndSettle();
      final details = tester.widget<SearchPage>(page);
      expect(details.showAll, isTrue);
      expect(details.initialFilter.start, expectedStart);
      expect(details.initialFilter.end, expectedEnd);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('column-point-detail')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }

  for (final width in [320.0, 411.428571, 440.0]) {
    for (final language in ['zh', 'en']) {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        testWidgets('趋势周期按钮无溢出 $width $language ${brightness.name}',
            (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final data = AnalyticsResult(
            categories: const [],
            series: [
              (day: DateTime(2026, 11, 1), total: 12000.0),
              (day: DateTime(2026, 11, 2), total: 1200.0),
              (day: DateTime(2026, 11, 3), total: 23.6),
            ],
            start: DateTime(2026, 11, 1),
            end: DateTime(2026, 11, 4),
            count: 3,
            total: 13223.6,
            average: 4407.8667,
            empty: false,
          );
          var previous = 0, next = 0;
          for (final scale in [1.0, 1.4]) {
            await tester.pumpWidget(MaterialApp(
              locale: Locale(language),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: beeTheme(brightness: brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(19),
                  child: AnalyticsTrend(
                    data: data,
                    scope: 'month',
                    title: language == 'en' ? 'Income trend' : '收入趋势',
                    unit: 'CNY',
                    averageLabel: 'Daily Avg ¥4,407.87',
                    formatValue: (value) => value.toStringAsFixed(2),
                    onAverage: () {},
                    onPrevious: () => previous++,
                    onNext: () => next++,
                  ),
                ),
              ),
            ));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final context = tester.element(find.byType(AnalyticsTrend));
            final l = AppLocalizations.of(context);
            await tester.tap(find.byTooltip(l.v4InsightsPreviousPeriod));
            await tester.tap(find.byTooltip(l.v4InsightsNextPeriod));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          expect(previous, 2);
          expect(next, 2);
        });
      }
    }
  }
}
