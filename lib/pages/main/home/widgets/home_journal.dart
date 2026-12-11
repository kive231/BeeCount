import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import '../../../../l10n/app_localizations.dart';

class HomeJournalFrame extends StatelessWidget {
  const HomeJournalFrame(
      {super.key,
      required this.child,
      this.onAllTransactions,
      required this.onCalendar,
      required this.onFilter,
      required this.onBatch});
  final Widget child;
  final VoidCallback onCalendar, onFilter, onBatch;
  final VoidCallback? onAllTransactions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
        padding: const EdgeInsets.fromLTRB(17, 5, 17, 0),
        child: BeeSurface(
            padding: const EdgeInsets.fromLTRB(15, 4, 15, 9),
            child: Column(children: [
              BeeTransactionStreamHeader(
                  title: l10n.v4HomeAllTransactions,
                  onTitleTap: onAllTransactions,
                  actions: [
                    BeeIconButton(
                        label: l10n.calendarTitle,
                        icon: const BeeLineIcon('CalendarDays', size: 17),
                        onPressed: onCalendar),
                    BeeIconButton(
                        label: l10n.searchFilterTitle,
                        icon: const BeeLineIcon('SlidersHorizontal', size: 17),
                        onPressed: onFilter),
                    TextButton(
                        onPressed: onBatch,
                        style: TextButton.styleFrom(
                            minimumSize: const Size(36, 44),
                            padding: EdgeInsets.zero),
                        child: Text(l10n.v4HomeBatch,
                            style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context).hintColor))),
                  ]),
              Expanded(child: child),
            ])));
  }
}
