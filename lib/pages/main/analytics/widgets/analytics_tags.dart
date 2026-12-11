import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/repositories/tag_repository.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../utils/format_money.dart';
import '../../../transaction/search/bindings/transaction_search.dart';
import '../../../transaction/search_page.dart';

final analyticsTagTotalsProvider = StreamProvider.autoDispose.family<
    List<TagTotal>,
    ({int ledgerId, DateTime start, DateTime end})>((ref, scope) => ref
    .watch(repositoryProvider)
    .watchTagTotals(ledgerId: scope.ledgerId, start: scope.start, end: scope.end));

String _percent(double fraction, bool hide) =>
    hide ? '****' : '${(fraction * 100).toStringAsFixed(1)}%';

class AnalyticsTagPie extends StatefulWidget {
  const AnalyticsTagPie(
      {super.key, required this.tags, required this.total, required this.hide});
  final List<TagTotal> tags;
  final double total;
  final bool hide;

  @override
  State<AnalyticsTagPie> createState() => _AnalyticsTagPieState();
}

class _AnalyticsTagPieState extends State<AnalyticsTagPie> {
  int? selectedTag;
  bool selectedOther = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final top = widget.tags.take(3).toList();
    final otherAmount = widget.tags.skip(3).fold(0.0, (sum, tag) => sum + tag.total);
    BeeAnalyticsShare share(String label, double amount, {bool isOther = false}) {
      final fraction = amount / widget.total;
      return BeeAnalyticsShare(
          label: label,
          fraction: fraction,
          valueLabel: _percent(fraction, widget.hide),
          isOther: isOther);
    }

    final selected = selectedOther && otherAmount > 0
        ? top.length
        : top.indexWhere((tag) => tag.id == selectedTag);
    return BeeAnalyticsProportion(
        items: [
          for (final tag in top) share(tag.name, tag.total),
          if (otherAmount > 0)
            share(l.v4InsightsOtherTags, otherAmount, isOther: true),
        ],
        selected: selected < 0 ? 0 : selected,
        onSelected: (index) => setState(() {
              selectedOther = index == top.length;
              selectedTag = selectedOther ? null : top[index].id;
            }),
        hint: l.v4InsightsTagShareHint);
  }
}

class AnalyticsTagRanking extends StatefulWidget {
  const AnalyticsTagRanking({
    super.key,
    required this.tags,
    required this.total,
    required this.hide,
    required this.start,
    required this.end,
  });
  final List<TagTotal> tags;
  final double total;
  final bool hide;
  final DateTime start, end;

  @override
  State<AnalyticsTagRanking> createState() => _AnalyticsTagRankingState();
}

class _AnalyticsTagRankingState extends State<AnalyticsTagRanking> {
  bool showAll = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tags = {for (final tag in widget.tags) 'tag-${tag.id}': tag};
    const previewCount = 4;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BeeAnalyticsRankingList(
          items: [
            for (final entry in tags.entries.take(
                showAll ? tags.length : previewCount))
              BeeRankItem(
                  id: entry.key,
                  label: entry.value.name,
                  amount: widget.hide
                      ? '****'
                      : formatMoneyCompact(entry.value.total, signed: false),
                  fraction: entry.value.total / widget.total,
                  description: _percent(entry.value.total / widget.total, widget.hide),
                  icon: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                          color: BeeCardTheme.of(context).soft,
                          borderRadius: BorderRadius.circular(11)),
                      child: Center(
                          child: BeeLineIcon('Tag',
                              size: 18, color: theme.colorScheme.onSurface)))),
          ],
          expanded: const {},
          onExpand: (_) {},
          onDetail: (id) {
            final tag = tags[id]!;
            final end = widget.end;
            Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => SearchPage(
                        showAll: true,
                        statsOnly: true,
                        initialFilter: TransactionSearchFilter(
                            tagId: tag.id,
                            tagSyncId: tag.syncId,
                            kind: tag.type,
                            start: widget.start,
                            end: DateTime(end.year, end.month, end.day - 1)))));
          }),
      if (tags.length > previewCount)
        TextButton(
            onPressed: () => setState(() => showAll = !showAll),
            child: Text(
                showAll
                    ? l.v4InsightsCollapseTags
                    : l.v4InsightsAllTags(tags.length),
                style: TextStyle(fontSize: 11, color: theme.hintColor)))
    ]);
  }
}
