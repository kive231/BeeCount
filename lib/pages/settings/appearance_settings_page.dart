import 'dart:async';

import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../providers/feature_highlight_providers.dart';
import 'appearance/bindings/appearance_dialogs.dart';
import 'appearance/skin_editor.dart';
import '../../skins/premium_skins.dart';
import '../main/home/widgets/home_overview.dart'
    show homeBrandPreferenceInitProvider, homeBrandVisibleProvider;
import '../shared/branding/bee_artwork.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import '../../styles/header_skins.dart' show headerSkinById;
import '../../utils/currencies.dart';
import '../shared/selectors/currency_picker_sheet.dart';
import '../shared/widgets/feature_dot.dart';
import '../currency/exchange_rate_page.dart';
import 'app_lock_settings_page.dart';
import 'font_settings_page.dart';
import 'header_skin_page.dart';
import 'language_settings_page.dart';
import 'personalize_page.dart';
import 'widget_management_page.dart';

/// Original preference providers and routes; only presentation is replaced.
class AppearanceSettingsPage extends ConsumerStatefulWidget {
  const AppearanceSettingsPage({super.key});
  @override
  ConsumerState<AppearanceSettingsPage> createState() =>
      _AppearanceSettingsPageState();
}

class _AppearanceSettingsPageState
    extends ConsumerState<AppearanceSettingsPage> {
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) markAnchorVisited(ref, 'personalize');
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  String _summaryStyleLabel(AppLocalizations l, BeeHomeSummaryStyle style) =>
      switch (style) {
        BeeHomeSummaryStyle.full => l.v4HomeSummaryFull,
        BeeHomeSummaryStyle.compact => l.v4HomeSummaryCompact,
        BeeHomeSummaryStyle.sliding => l.v4HomeSummarySliding,
      };

  Future<void> _chooseSummaryStyle() async {
    final l = AppLocalizations.of(context);
    final current = ref.read(homeSummaryStyleProvider);
    final options = [
      (
        BeeHomeSummaryStyle.full,
        l.v4HomeSummaryFullDescription,
        'PanelsTopLeft'
      ),
      (
        BeeHomeSummaryStyle.compact,
        l.v4HomeSummaryCompactDescription,
        'ChartPie'
      ),
      (
        BeeHomeSummaryStyle.sliding,
        l.v4HomeSummarySlidingDescription,
        'Ellipsis'
      ),
    ];
    final selected = await showBeeSheet<BeeHomeSummaryStyle>(context,
        title: l.v4HomeSummaryStyle, child: Builder(builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final accent = theme.colorScheme.primary;
      final surfaces = BeeCardTheme.of(sheetContext);
      return ListView.separated(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          separatorBuilder: (_, __) => const SizedBox(height: 4),
          itemCount: options.length,
          itemBuilder: (_, index) {
            final (style, description, icon) = options[index];
            final active = style == current;
            return Material(
                borderRadius: BorderRadius.circular(12),
                color: active
                    ? Color.alphaBlend(
                        accent.withValues(alpha: .14), surfaces.overlay)
                    : Colors.transparent,
                child: BeeMenuRow(
                    title: l
                        .v4HomeSummaryStyleOption(_summaryStyleLabel(l, style)),
                    subtitle: description,
                    selected: active,
                    leading: Container(
                        height: 32,
                        decoration: BoxDecoration(
                            color: active ? surfaces.overlay : surfaces.soft,
                            borderRadius: BorderRadius.circular(9)),
                        child: Center(child: BeeLineIcon(icon, size: 17))),
                    trailing: active
                        ? CircleAvatar(
                            radius: 10,
                            backgroundColor: accent,
                            child: BeeLineIcon('Check',
                                size: 14, color: theme.colorScheme.onPrimary))
                        : BeeLineIcon('Circle',
                            size: 20, color: theme.dividerColor),
                    onTap: () => Navigator.of(sheetContext).pop(style)));
          });
    }));
    if (selected == null || selected == current || !context.mounted) return;
    await setHomeSummaryStyle(ref, selected);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        language = ref.watch(languageProvider),
        mode = ref.watch(themeModeProvider),
        skinId = ref.watch(headerSkinProvider);
    final showDetails = ref.watch(showSettingDetailsProvider);
    final navigationMode = ref.watch(navigationBarModeProvider);
    ref.watch(homeSummaryPreferenceInitProvider);
    ref.watch(homeBrandPreferenceInitProvider);
    final summaryStyle = ref.watch(homeSummaryStyleProvider);
    final paid = ref.watch(premiumSkinsProvider);
    final paidSkin = paid.selectedSkin;
    final currentSkin = activeSkinId(skinId, paid);
    final modeNames = [
      l.appearanceThemeModeSystem,
      l.appearanceThemeModeLight,
      l.appearanceThemeModeDark
    ];
    final languageName = language == null
        ? l.languageSystemDefault
        : switch (language.languageCode) {
            'zh' => l.languageChinese,
            'en' => l.languageEnglish,
            'ko' => '한국어',
            'ru' => 'Русский',
            _ => language.languageCode,
          };
    void open(Widget page) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    Widget entry(
            String icon, String title, String subtitle, VoidCallback action,
            {bool dot = false}) =>
        BeeMenuRow(
            title: title,
            subtitle: showDetails ? subtitle : null,
            leading: dot
                ? FeatureDot(anchor: 'header_skin', child: BeeLineIcon(icon))
                : BeeLineIcon(icon),
            onTap: action);
    Widget group(List<Widget> rows) => BeeSurface(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const BeeDivider(inset: 12, height: .6),
            rows[i]
          ]
        ]));
    Future<void> choose<T>(
        String title,
        T selected,
        List<({T value, String title, String? subtitle, String icon})> options,
        ValueChanged<T> save) async {
      final value = await showAppearanceChoice<T>(context,
          title: title, selected: selected, options: options);
      if (mounted && value != null) save(value);
    }

    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: l.appearanceSettingsPageTitle, leading: const BackButton()),
      Expanded(
          child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(17),
              children: [
            // Keep the switch rows mounted as the description appears.
            if (showDetails)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(l.appearanceSettingsPageSubtitle,
                      style: TextStyle(
                          fontSize: 12, color: Theme.of(context).hintColor)))
            else
              const SizedBox.shrink(),
            group([
              entry(
                  'SunMoon',
                  l.appearanceThemeMode,
                  modeNames[mode.index],
                  () => choose(
                      l.appearanceThemeMode,
                      mode,
                      [
                        for (final value in ThemeMode.values)
                          (
                            value: value,
                            title: modeNames[value.index],
                            subtitle: null,
                            icon: ['Settings2', 'Sun', 'Moon'][value.index]
                          )
                      ],
                      (v) => ref.read(themeModeProvider.notifier).state = v)),
              entry('Palette', l.personalizeTitle, l.personalizeSubtitle,
                  () => open(const PersonalizePage())),
              if (ref.watch(headerSkinsEnabledProvider))
                entry(
                    'Image',
                    l.headerSkinTitle,
                    paidSkin != null
                        ? premiumSkinName(context, paidSkin)
                        : headerSkinById(currentSkin)?.nameOf(l) ??
                            l.headerSkinNone,
                    () => open(const HeaderSkinPage()),
                    dot: true),
              if (ref.watch(headerSkinsEnabledProvider))
                entry(
                    'SlidersHorizontal',
                    skinAdjustmentTitle(context),
                    l.appearanceCardMaterialSummary(
                        ((paidSkin != null
                                    ? paid.appearance.transparency
                                    : 1 -
                                        BeePageMaterial.normalizeOpacity(ref
                                            .watch(skinCardOpacityProvider))) *
                                100)
                            .round(),
                        (paidSkin != null
                                ? paid.appearance.blur
                                : BeePageMaterial.normalizeBlur(
                                    ref.watch(skinCardBlurProvider)))
                            .round()),
                    () => showSkinEditor(context, currentSkin,
                        editingActive: true)),
              entry('Maximize', l.mineDisplayScale, l.mineDisplayScaleSubtitle,
                  () => open(const FontSettingsPage())),
            ]),
            const SizedBox(height: 16),
            group([
              BeeMenuRow(
                title: l.v4HomeSummaryStyle,
                leading: const BeeLineIcon('PanelsTopLeft'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(_summaryStyleLabel(l, summaryStyle),
                      style: TextStyle(
                          fontSize: 11, color: Theme.of(context).hintColor)),
                  const SizedBox(width: 6),
                  const BeeLineIcon('ChevronRight', size: 16),
                ]),
                onTap: _chooseSummaryStyle,
              ),
              _AppearancePreferenceToggle(
                title: l.v4HomeBrandShow,
                leading: BeeIcon(
                    size: 18, color: Theme.of(context).colorScheme.primary),
                preference: homeBrandVisibleProvider,
              ),
            ]),
            const SizedBox(height: 16),
            group([
              LayoutBuilder(builder: (context, bounds) {
                final selector = BeeSegmented<NavigationBarMode>(
                  value: navigationMode,
                  dense: true,
                  pill: true,
                  items: [
                    BeeSegment(
                        NavigationBarMode.tiled, l.appearanceNavigationBarTiled,
                        icon: Icons.view_week_outlined),
                    BeeSegment(NavigationBarMode.capsule,
                        l.appearanceNavigationBarCapsule,
                        icon: Icons.view_agenda_outlined),
                  ],
                  onChanged: (value) => ref
                      .read(navigationBarModeProvider.notifier)
                      .state = value,
                );
                final selectorWidth =
                    (l.localeName.startsWith('zh') ? 140 : 180) *
                        MediaQuery.textScalerOf(context).scale(13) /
                        13;
                final fitsInline = selectorWidth <= bounds.maxWidth * .58;
                final row = BeeMenuRow(
                  title: l.appearanceNavigationBarMode,
                  leading: const BeeLineIcon('PanelsTopLeft'),
                  trailing: fitsInline
                      ? SizedBox(width: selectorWidth, child: selector)
                      : null,
                );
                if (fitsInline) return row;
                return Column(children: [
                  row,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: selector,
                  ),
                ]);
              }),
              _AppearancePreferenceToggle(
                  title: l.appearanceShowSettingDetails,
                  leading: const BeeLineIcon('Info'),
                  preference: showSettingDetailsProvider),
              entry(
                  'Banknote',
                  l.appearanceAmountFormat,
                  ref.watch(compactAmountProvider)
                      ? l.appearanceAmountFormatCompact
                      : l.appearanceAmountFormatFull,
                  () => choose(
                      l.appearanceAmountFormat,
                      ref.read(compactAmountProvider),
                      [
                        (
                          value: false,
                          title: l.appearanceAmountFormatFull,
                          subtitle: l.appearanceAmountFormatFullDesc,
                          icon: 'List'
                        ),
                        (
                          value: true,
                          title: l.appearanceAmountFormatCompact,
                          subtitle: l.appearanceAmountFormatCompactDesc,
                          icon: 'Minimize'
                        )
                      ],
                      (v) =>
                          ref.read(compactAmountProvider.notifier).state = v)),
              _AppearancePreferenceToggle(
                  title: l.appearanceShowTransactionTime,
                  leading: const BeeLineIcon('Clock'),
                  subtitle:
                      showDetails ? l.appearanceShowTransactionTimeDesc : null,
                  preference: showTransactionTimeProvider),
              entry(
                  'PencilLine',
                  l.appearanceNoteDisplay,
                  ref.watch(noteDisplayModeProvider) == 'note'
                      ? l.appearanceNoteDisplayNote
                      : l.appearanceNoteDisplayCategory,
                  () => choose(
                      l.appearanceNoteDisplay,
                      ref.read(noteDisplayModeProvider),
                      [
                        (
                          value: 'category',
                          title: l.appearanceNoteDisplayCategory,
                          subtitle: l.appearanceNoteDisplayCategoryDesc,
                          icon: 'Tag'
                        ),
                        (
                          value: 'note',
                          title: l.appearanceNoteDisplayNote,
                          subtitle: l.appearanceNoteDisplayNoteDesc,
                          icon: 'PencilLine'
                        )
                      ],
                      (v) => ref.read(noteDisplayModeProvider.notifier).state =
                          v)),
              entry(
                  'History',
                  l.appearanceNoteHistory,
                  noteHistorySummary(ref, l),
                  () => showNoteHistoryPreferences(context)),
              entry(
                  'Palette',
                  l.appearanceColorScheme,
                  ref.watch(incomeExpenseColorSchemeProvider)
                      ? l.appearanceColorSchemeOn
                      : l.appearanceColorSchemeOff,
                  () => choose(
                      l.appearanceColorScheme,
                      ref.read(incomeExpenseColorSchemeProvider),
                      [
                        (
                          value: true,
                          title: l.appearanceColorSchemeOn,
                          subtitle: l.appearanceColorSchemeOnDesc,
                          icon: 'TrendingUp'
                        ),
                        (
                          value: false,
                          title: l.appearanceColorSchemeOff,
                          subtitle: l.appearanceColorSchemeOffDesc,
                          icon: 'TrendingDown'
                        )
                      ],
                      (v) => ref
                          .read(incomeExpenseColorSchemeProvider.notifier)
                          .state = v)),
            ]),
            const SizedBox(height: 16),
            group([
              entry(
                  'Coins',
                  l.baseCurrencyLabel,
                  displayCurrency(
                      ref.watch(baseCurrencyProvider).toUpperCase(), context),
                  _pickCurrency),
              entry(
                  'ArrowLeftRight',
                  l.exchangeRatePageTitle,
                  l.exchangeRateEntrySubtitle,
                  () => open(const ExchangeRatePage())),
            ]),
            const SizedBox(height: 16),
            group([
              entry('Languages', l.mineLanguageSettings, languageName,
                  () => open(const LanguageSettingsPage())),
              entry('Grid2x2', l.widgetManagement, l.widgetManagementDesc,
                  () => open(const WidgetManagementPage())),
              entry('Lock', l.appLockTitle, l.appLockDesc,
                  () => open(const AppLockSettingsPage())),
            ]),
          ])),
    ]));
  }

  Future<void> _pickCurrency() async {
    final selected = await showCurrencyPickerSheet(context,
        selected: ref.read(baseCurrencyProvider).toUpperCase(),
        primaryColor: ref.read(primaryColorProvider));
    if (selected != null && mounted) {
      await applyBaseCurrencySelection(context, ref, selected);
    }
  }
}

class _AppearancePreferenceToggle extends ConsumerStatefulWidget {
  const _AppearancePreferenceToggle({
    required this.title,
    required this.leading,
    required this.preference,
    this.subtitle,
  });

  final String title;
  final Widget leading;
  final String? subtitle;
  final StateProvider<bool> preference;

  @override
  ConsumerState<_AppearancePreferenceToggle> createState() =>
      _AppearancePreferenceToggleState();
}

class _AppearancePreferenceToggleState
    extends ConsumerState<_AppearancePreferenceToggle> {
  bool? _pendingValue;
  Timer? _applyTimer;

  void _setValue(bool value) {
    final preference = ref.read(widget.preference.notifier);
    if (MediaQuery.disableAnimationsOf(context)) {
      _applyTimer?.cancel();
      setState(() => _pendingValue = null);
      preference.state = value;
      return;
    }

    setState(() => _pendingValue = value);
    _applyTimer?.cancel();
    // Let the Material 3 switch finish its 300 ms motion before refreshing
    // descriptions or transaction rows that observe this preference.
    _applyTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _pendingValue = null);
      // A tap also takes effect if the user leaves while the switch is moving.
      if (preference.mounted) preference.state = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(widget.preference);
    return BeeToggleRow(
      title: widget.title,
      leading: widget.leading,
      subtitle: widget.subtitle,
      value: _pendingValue ?? value,
      onChanged: _setValue,
    );
  }
}
