import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_bar.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_pages.dart';
import 'package:beecount/providers/theme_providers.dart';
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
    GestureLongPressStartCallback? onRecordHold,
    double safeArea = 0,
    Locale locale = const Locale('zh'),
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
        locale: locale,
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
                extendBody: true,
                body: LedgerTabPages(
                  index: value,
                  pages: pages,
                  navigationOverlap: LedgerTabBar.barHeight / 2,
                ),
                bottomNavigationBar: LedgerTabBar(
                  currentIndex: value,
                  primaryColor: Colors.blue,
                  isDark: false,
                  bottomPadding: safeArea,
                  l10n: AppLocalizations.of(context),
                  onTabTap: (tab) => index.value = tab,
                  onCenterTap: onRecord,
                  onCenterLongPressStart: onRecordHold,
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

  Finder tab(int index) => find.byKey(ValueKey('ledger-tab-$index'));
  final record = find.byKey(const ValueKey('ledger-record'));

  testWidgets('四个主页面的内容边界统一在悬浮导航栏中线', (tester) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await mount(tester, index);
    final dock = find.byType(LedgerTabBar);
    final dockBounds = tester.getRect(dock);
    final capsule = find.byKey(const ValueKey('ledger-navigation-capsule'));
    expect(tester.getBottomLeft(capsule).dy, dockBounds.bottom - 12);
    expect(tester.getBottomLeft(record).dy, dockBounds.bottom - 12);
    final dockTop = dockBounds.top;
    for (var tab = 0; tab < 4; tab++) {
      index.value = tab;
      await tester.pumpAndSettle();
      final viewport = inPages(ClipRect).first;
      expect(tester.getBottomLeft(viewport).dy,
          dockTop + LedgerTabBar.barHeight / 2);
      expect(
          MediaQuery.paddingOf(tester.element(find.byType(IndexedStack)))
              .bottom,
          LedgerTabBar.barHeight / 2);
    }
  });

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

    await tester.tap(tab(1));
    await tester.pump();
    expect(find.text('洞察内容'), findsOneWidget);
    expect(fade(), closeTo(.60, .01));
    expect(slide(), closeTo(8, .01));
    await tester.pump(const Duration(milliseconds: 80));
    expect(fade(), allOf(greaterThan(.60), lessThan(1)));

    await tester.tap(tab(3));
    await tester.pump();
    expect(find.text('我的内容'), findsOneWidget);
    await tester.tap(tab(0));
    await tester.pump();
    expect(slide(), closeTo(-8, .01));
    await tester.pumpAndSettle();
    expect(fade(), 1);
    expect(slide(), 0);
    expect(scroll.position.pixels, savedOffset);

    await tester.tap(record);
    expect(records, 1);
    expect(index.value, 0);
  });

  testWidgets('旧入口收窄、新入口展开，记账圆按钮固定在右侧', (tester) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    var holds = 0;
    await mount(tester, index, onRecordHold: (_) => holds++);
    final expanded = tester.getSize(tab(0)).width;
    final collapsed = tester.getSize(tab(1)).width;
    final fixedRecord = tester.getRect(record);
    expect(expanded, closeTo(collapsed * 1.75, .01));
    expect(fixedRecord.size, const Size(56, 56));
    expect(fixedRecord.left, greaterThan(tester.getTopRight(tab(3)).dx));
    final fades = inDock(AnimatedOpacity);
    expect(tester.widgetList<AnimatedOpacity>(fades).map((w) => w.opacity),
        [1, 0, 0, 0]);
    expect(
        tester
            .widgetList<AnimatedOpacity>(fades)
            .every((w) => w.duration == const Duration(milliseconds: 160)),
        isTrue);

    await tester.tapAt(tester.getTopLeft(tab(1)) + const Offset(4, 2));
    await tester.pump();
    expect(index.value, 1);
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getSize(tab(0)).width,
        allOf(greaterThan(collapsed), lessThan(expanded)));
    expect(tester.getSize(tab(1)).width,
        allOf(greaterThan(collapsed), lessThan(expanded)));
    expect(tester.getRect(record), fixedRecord);
    expect(
        tester
            .widgetList<AnimatedContainer>(inDock(AnimatedContainer))
            .every((w) => w.duration == const Duration(milliseconds: 240)),
        isTrue);

    index.value = 3;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.getSize(tab(0)).width, closeTo(collapsed, .01));
    expect(tester.getSize(tab(3)).width, closeTo(expanded, .01));
    expect(tester.getRect(record), fixedRecord);
    await tester.longPress(record);
    expect(holds, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('平铺恢复五个等宽入口，切回胶囊时保留选中页', (tester) async {
    final index = ValueNotifier(1);
    addTearDown(index.dispose);
    var records = 0;
    var holds = 0;
    await mount(tester, index,
        onRecord: () => records++, onRecordHold: (_) => holds++);
    final dock = find.byType(LedgerTabBar);
    final mode = ProviderScope.containerOf(tester.element(dock))
        .read(navigationBarModeProvider.notifier);
    final capsule = find.byKey(const ValueKey('ledger-navigation-capsule'));
    final tiled = find.byKey(const ValueKey('ledger-navigation-tiled'));

    mode.state = NavigationBarMode.tiled;
    await tester.pumpAndSettle();
    expect(capsule, findsNothing);
    expect(tiled, findsOneWidget);
    expect(find.text('洞察内容'), findsOneWidget);
    for (final entry in [tab(0), tab(1), tab(2), tab(3), record]) {
      expect(tester.getSize(entry).width, tester.getSize(tiled).width / 5);
    }
    expect(tester.getCenter(record).dx, tester.getCenter(tiled).dx);
    expect(find.text('记账'), findsOneWidget);
    await tester.tap(tab(2));
    await tester.pumpAndSettle();
    await tester.tap(record);
    await tester.longPress(record);
    expect(records, 1);
    expect(holds, 1);

    mode.state = NavigationBarMode.capsule;
    await tester.pumpAndSettle();
    expect(tiled, findsNothing);
    expect(capsule, findsOneWidget);
    expect(find.text('资产内容'), findsOneWidget);
    expect(
        tester.getCenter(record).dx, greaterThan(tester.getCenter(tab(3)).dx));
  });

  testWidgets('320dp 窄屏和安全区保留原图标字号及完整点击范围', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final index = ValueNotifier(2);
    addTearDown(index.dispose);
    await mount(tester, index, safeArea: 34, locale: const Locale('en'));
    for (var i = 0; i < 4; i++) {
      expect(tester.getSize(tab(i)).width, greaterThanOrEqualTo(44 - .01));
      expect(tester.getSize(tab(i)).height, 56);
    }
    final caption = tester.widget<Text>(find.text('Assets'));
    expect(caption.style?.fontSize, 12);
    expect(tester.getSize(record), const Size(56, 56));
    expect(tester.getBottomLeft(record).dy, 568 - 34);
    expect(tester.takeException(), isNull);
  });

  testWidgets('系统减弱动态时页面和高亮即时到位', (tester) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await mount(tester, index, reduceMotion: true);

    index.value = 2;
    await tester.pump();
    expect(find.text('资产内容'), findsOneWidget);
    expect(tester.widget<Opacity>(inPages(Opacity).first).opacity, 1);
    expect(tester.getSize(tab(2)).width,
        closeTo(tester.getSize(tab(0)).width * 1.75, .01));
    for (final highlight
        in tester.widgetList<AnimatedOpacity>(inDock(AnimatedOpacity))) {
      expect(highlight.duration, Duration.zero);
    }
    for (final highlight
        in tester.widgetList<AnimatedContainer>(inDock(AnimatedContainer))) {
      expect(highlight.duration, Duration.zero);
    }
  });
}
