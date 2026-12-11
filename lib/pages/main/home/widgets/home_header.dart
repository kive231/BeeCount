import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../settings/personalize_page.dart' show headerStyleProvider;
import '../../../../providers.dart';
import '../../../shared/appearance/primary_header.dart';
import 'home_overview.dart';

/// App-owned availability and callbacks around the controlled home identity and
/// summary. Navigation and financial data are not moved into presentation packages.
class HomeHeaderBinding extends ConsumerWidget {
  const HomeHeaderBinding(
      {super.key,
      required this.jumping,
      required this.onMonth,
      required this.onLedger,
      required this.onAI,
      required this.onSearch});
  final bool jumping;
  final VoidCallback onMonth, onLedger, onAI, onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    ref.watch(headerStyleProvider);
    final ai = ref.watch(aiAssistantEnabledProvider).valueOrNull ?? true;
    return PrimaryHeader(
        title: '',
        showTitleSection: false,
        padding: const EdgeInsets.fromLTRB(17, 6, 17, 8),
        content: HomeOverview(
            jumping: jumping,
            onMonthTap: onMonth,
            onLedgerTap: onLedger,
            actions: [
              if (ai)
                Tooltip(
                    message: l.aiChatTitle,
                    child: TextButton.icon(
                        onPressed: onAI,
                        style: TextButton.styleFrom(
                            minimumSize: const Size(40, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            foregroundColor: Color.lerp(
                                Theme.of(context).colorScheme.primary,
                                Theme.of(context).colorScheme.onSurface,
                                .4)),
                        icon: const BeeLineIcon('Sparkles', size: 18),
                        label: const Text('AI',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600)))),
              BeeIconButton(
                  label: l.homeSearch,
                  icon: const BeeLineIcon('Search', size: 21),
                  onPressed: onSearch),
            ]));
  }
}
