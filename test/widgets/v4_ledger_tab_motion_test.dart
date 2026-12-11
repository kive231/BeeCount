import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_bar.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> mount(
    WidgetTester tester,
    ValueNotifier<int> index, {
    bool reduceMotion = false,
    VoidCallback? onRecord,
  }) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final pages = [
      ListView.builder(
        controller: controller,
        itemExtent: 50,
        itemCount: 40,
        itemBuilder: (context, index) => Text('流水 $index'),
      ),
      const Center(child: Text('洞察内容')),
      const Center(child: Text('资产内容')),
      const Center(child: Text('我的内容')),
    ];
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(builder: (context) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (context, value, _) => Scaffold(
                body: LedgerTabPages(index: value, pages: pages),
                bottomNavigationBar: LedgerTabBar(
                  currentIndex: value,
                  primaryColor: Colors.blue,
                  isDark: false,
                  bottomPadding: 0,
                  l10n: AppLocalizations.of(context),
                  onTabTap: (tab) => index.value = tab,
                  onCenterTap: onRecord,
                ),
              ),
            ),
          );
        }),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder inPages(Type type) => find.descendant(
        of: find.byType(LedgerTabPages),
        matching: find.byType(type),
      );

  Finder inDock(Type type) => find.descendant(
        of: find.byType(LedgerTabBar),
        matching: find.byType(type),
      );

  testWidgets('切换即时选中，快速转向并保留滚动位置和记账入口', (tester) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    var records = 0;
    await mount(tester, index, onRecord: () => records++);
    await tester.drag(find.byType(ListView), const Offset(0, -460));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final savedOffset = scroll.position.pixels;
    expect(savedOffset, greaterThan(0));

    double fade() => tester.widget<Opacity>(inPages(Opacity).first).opacity;
    double slide() => tester
        .widget<Transform>(inPages(Transform).first)
        .transform
        .getTranslation()
        .x;

    await tester.tap(find.text('洞察'));
    await tester.pump();
    expect(find.text('洞察内容'), findsOneWidget);
    expect(fade(), closeTo(.60, .01));
    expect(slide(), closeTo(8, .01));
    await tester.pump(const Duration(milliseconds: 80));
    expect(fade(), allOf(greaterThan(.60), lessThan(1)));

    await tester.tap(find.text('我的'));
    await tester.pump();
    expect(find.text('我的内容'), findsOneWidget);
    await tester.tap(find.text('明细'));
    await tester.pump();
    expect(slide(), closeTo(-8, .01));
    await tester.pumpAndSettle();
    expect(fade(), 1);
    expect(slide(), 0);
    expect(scroll.position.pixels, savedOffset);

    await tester.tap(find.text('记账'));
    expect(records, 1);
    expect(index.value, 0);
  });

  testWidgets('高亮同侧滑动，跨记账只在两侧显隐', (tester) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await mount(tester, index);

    final pairs = inDock(AnimatedAlign);
    final left = find.descendant(
      of: pairs.first,
      matching: find.byType(DecoratedBox),
    );
    final recordCenter = tester.getCenter(find.text('记账')).dx;
    final start = tester.getCenter(left).dx;
    index.value = 1;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    final moving = tester.getCenter(left).dx;
    await tester.pumpAndSettle();
    final arrived = tester.getCenter(left).dx;
    expect(moving, allOf(greaterThan(start), lessThan(arrived)));
    expect(tester.getTopRight(left).dx, lessThan(recordCenter));

    index.value = 3;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    expect(tester.getCenter(left).dx, closeTo(arrived, .01));
    final right = find.descendant(
      of: pairs.last,
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getTopLeft(right).dx, greaterThan(recordCenter));
    expect(
      tester
          .widgetList<AnimatedOpacity>(inDock(AnimatedOpacity))
          .map((widget) => widget.opacity),
      [0, 1],
    );
  });

  testWidgets('系统减弱动态时页面和高亮即时到位', (tester) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await mount(tester, index, reduceMotion: true);

    index.value = 2;
    await tester.pump();
    expect(find.text('资产内容'), findsOneWidget);
    expect(tester.widget<Opacity>(inPages(Opacity).first).opacity, 1);
    for (final highlight
        in tester.widgetList<AnimatedOpacity>(inDock(AnimatedOpacity))) {
      expect(highlight.duration, Duration.zero);
    }
    for (final highlight
        in tester.widgetList<AnimatedAlign>(inDock(AnimatedAlign))) {
      expect(highlight.duration, Duration.zero);
    }
  });
}
