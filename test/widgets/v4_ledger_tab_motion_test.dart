import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_bar.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_pages.dart';
import 'package:beecount/providers/theme_providers.dart';
import 'package:beecount/theme.dart';
import 'package:beecount_ui/beecount_ui.dart';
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
    bool accessibleNavigation = false,
    VoidCallback? onRecord,
    GestureLongPressStartCallback? onRecordHold,
    double safeArea = 0,
    Locale locale = const Locale('zh'),
    Brightness brightness = Brightness.light,
    Color primaryColor = Colors.blue,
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
        theme: brightness == Brightness.dark
            ? applyBeeCardTheme(BeeTheme.darkTheme())
            : null,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(builder: (context) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
              accessibleNavigation: accessibleNavigation,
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
                  primaryColor: primaryColor,
                  isDark: brightness == Brightness.dark,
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

  Finder tab(int index) => find.byKey(ValueKey('ledger-tab-$index'));
  final record = find.byKey(const ValueKey('ledger-record'));

  Finder inTab(int index, Type type) =>
      find.descendant(of: tab(index), matching: find.byType(type));

  double labelOpacity(WidgetTester t, int index) =>
      t.widget<Opacity>(inTab(index, Opacity).first).opacity;

  Color highlightColor(WidgetTester t, int index) =>
      (t.widget<DecoratedBox>(inTab(index, DecoratedBox).first).decoration
              as BoxDecoration)
          .color!;

  double highlightOpacity(WidgetTester t, int index) =>
      highlightColor(t, index).a;

  double pressScale(WidgetTester t, int index) =>
      t.widget<Transform>(inTab(index, Transform).first).transform.entry(0, 0);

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
    await mount(tester, index,
        accessibleNavigation: true, onRecord: () => records++);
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

  testWidgets('第一项到第四项按压、宽度、文字和背景按指定时序切换', (t) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    var holds = 0;
    // Android accessibility services can enable navigation without reducing motion.
    await mount(t, index,
        accessibleNavigation: true, onRecordHold: (_) => holds++);

    double width(int i) => t.getSize(tab(i)).width;
    double clipWidth(int i) => t.getSize(inTab(i, ClipRect).first).width;
    final collapsed = width(1);
    final expanded = width(0);
    final fixedRecord = t.getRect(record);
    final targetBeforePress = t.getRect(tab(3));
    final oldText = inTab(0, Text);
    final newText = inTab(3, Text);
    final oldTextWidth = t.getSize(oldText).width;
    final newTextWidth = t.getSize(newText).width;
    final oldFullClip = clipWidth(0);
    final press = await t.startGesture(
      t.getTopLeft(tab(3)) + const Offset(4, 2),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 30));
    const pressCurve = Cubic(.2, .75, .25, 1);
    expect(pressScale(t, 3),
        closeTo(1 - .045 * pressCurve.transform(30 / 75), .0001));
    await t.pump(const Duration(milliseconds: 45));
    expect(pressScale(t, 3), closeTo(.955, .0001));
    expect(pressScale(t, 0), 1);
    expect(t.getRect(tab(3)), targetBeforePress);
    expect(index.value, 0);
    expect(highlightOpacity(t, 0), 1);
    expect(highlightOpacity(t, 3), 0);
    expect(expanded, closeTo(collapsed * 1.75, .01));

    await press.up();
    await t.pump();
    expect(index.value, 3);
    expect(width(0), expanded);
    expect(width(3), collapsed);
    await t.pump(const Duration(milliseconds: 80));
    final layout = Curves.ease.transform(80 / 220);
    final fade = Curves.ease.transform(80 / 160);
    final fill = Curves.ease.transform(80 / 240);
    expect(width(0), closeTo(expanded - (expanded - collapsed) * layout, .01));
    expect(width(3), closeTo(collapsed + (expanded - collapsed) * layout, .01));
    expect(clipWidth(0), closeTo(oldFullClip * (1 - layout), .01));
    expect(clipWidth(3), closeTo((newTextWidth + 7) * layout, .01));
    expect(t.getSize(oldText).width, oldTextWidth);
    expect(t.getSize(newText).width, newTextWidth);
    expect(labelOpacity(t, 0), closeTo(1 - fade, .0001));
    expect(labelOpacity(t, 3), closeTo(fade, .0001));
    expect(highlightOpacity(t, 0), closeTo(1 - fill, .0001));
    expect(highlightOpacity(t, 3), closeTo(fill, .0001));
    expect(pressScale(t, 3),
        closeTo(.955 + .045 * pressCurve.transform(80 / 145), .0001));

    for (final middle in [1, 2]) {
      expect(width(middle), collapsed);
      expect(clipWidth(middle), 0);
      expect(highlightOpacity(t, middle), 0);
    }
    expect(t.getRect(record), fixedRecord);

    await t.pump(const Duration(milliseconds: 65));
    expect(pressScale(t, 3), 1);
    await t.pump(const Duration(milliseconds: 15));
    expect(labelOpacity(t, 0), 0);
    expect(labelOpacity(t, 3), 1);
    expect(width(3), lessThan(expanded));

    await t.pump(const Duration(milliseconds: 60));
    expect(width(0), closeTo(collapsed, .01));
    expect(width(3), closeTo(expanded, .01));
    expect(highlightOpacity(t, 3), lessThan(1));
    await t.pump(const Duration(milliseconds: 20));
    expect(highlightOpacity(t, 0), 0);
    expect(highlightOpacity(t, 3), 1);
    expect(t.getRect(record), fixedRecord);
    await t.longPress(record);
    expect(holds, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('深色胶囊选中图标和文字可辨识，高亮随选中项切换', (t) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await mount(t, index,
        brightness: Brightness.dark, primaryColor: const Color(0xff1565c0));

    final capsule = t.widget<DecoratedBox>(
        find.byKey(const ValueKey('ledger-navigation-capsule')));
    final surface =
        (capsule.decoration as BoxDecoration).color!.withValues(alpha: 1);
    void expectSelected(int tabIndex) {
      final fill = highlightColor(t, tabIndex);
      final icon = t.widget<Icon>(inTab(tabIndex, Icon));
      final label = t.widget<Text>(inTab(tabIndex, Text));
      expect(fill.a, 1);
      expect(fill.computeLuminance() - surface.computeLuminance(),
          greaterThan(.02));
      expect(icon.color, label.style!.color);
      expect(
          (icon.color!.computeLuminance() + .05) /
              (fill.computeLuminance() + .05),
          greaterThanOrEqualTo(4.5));
    }

    expectSelected(0);
    await t.tap(tab(2));
    await t.pump();
    await t.pump(const Duration(milliseconds: 80));
    expect(highlightOpacity(t, 0), inExclusiveRange(0, 1));
    expect(highlightOpacity(t, 2), inExclusiveRange(0, 1));
    expect(highlightOpacity(t, 1), 0);
    await t.pumpAndSettle();
    expectSelected(2);
    expect(t.widget<Icon>(inTab(0, Icon)).color, Colors.white70);
    expect(highlightOpacity(t, 0), 0);
  });

  testWidgets('连续点击从当前帧改向，导航宽度守恒', (t) async {
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await mount(t, index);
    List<double> widths() =>
        [for (var i = 0; i < 4; i++) t.getSize(tab(i)).width];
    List<double> labels() => [for (var i = 0; i < 4; i++) labelOpacity(t, i)];
    List<double> backgrounds() =>
        [for (var i = 0; i < 4; i++) highlightOpacity(t, i)];
    double total() => widths().reduce((a, b) => a + b);
    final totalWidth = total();
    final recordBounds = t.getRect(record);

    await t.tap(tab(1));
    await t.pump();
    await t.pump(const Duration(milliseconds: 72));
    final before = (widths(), labels(), backgrounds());
    expect(before.$2[1], allOf(greaterThan(0), lessThan(1)));
    await t.tap(tab(3));
    await t.pump();
    expect(index.value, 3);
    expect(widths(), before.$1);
    expect(labels(), before.$2);
    expect(backgrounds(), before.$3);
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 40));
      expect(total(), closeTo(totalWidth, .001));
      expect(t.getRect(record), recordBounds);
      expect(highlightOpacity(t, 2), 0);
    }
    await t.pumpAndSettle();
    expect(backgrounds(), [0, 0, 0, 1]);
    expect(labels(), [0, 0, 0, 1]);
    expect(t.takeException(), isNull);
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
    expect(labelOpacity(tester, 0), 0);
    expect(labelOpacity(tester, 2), 1);
    expect(highlightOpacity(tester, 0), 0);
    expect(highlightOpacity(tester, 2), 1);
    final press = await tester.startGesture(tester.getCenter(tab(3)));
    await tester.pump(const Duration(milliseconds: 75));
    expect(pressScale(tester, 3), 1);
    expect(index.value, 2);
    await press.up();
    await tester.pump();
    expect(index.value, 3);
    expect(labelOpacity(tester, 3), 1);
    expect(highlightOpacity(tester, 3), 1);
  });
}
