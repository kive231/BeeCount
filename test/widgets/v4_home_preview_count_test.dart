import 'dart:async';

import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/home_transaction_preview.dart';
import 'package:beecount/pages/main/home/widgets/home_journal.dart';
import 'package:beecount/pages/main/home/bindings/home_transaction_feed.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/services/system/logger_service.dart';
import 'package:beecount/pages/main/home/bindings/transaction_list.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CountFeedRepository extends LocalRepository {
  _CountFeedRepository(super.db);
  final fullGate = Completer<void>();

  @override
  Stream<List<TransactionRowData>> transactionsWithCategoryAll(
      {int? ledgerId}) async* {
    if (ledgerId == 1) await fullGate.future;
    yield* super.transactionsWithCategoryAll(ledgerId: ledgerId);
  }
}

void main() {
  late BeeDatabase db;
  late _CountFeedRepository repo;
  late ProviderContainer container;
  var countRequests = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    countRequests = 0;
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = _CountFeedRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'Synthetic pressure','CNY'),(2,'Empty','CNY')");
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo),
      countsForLedgerProvider.overrideWith((ref, ledger) async {
        countRequests++;
        return repo.getCountsForLedger(ledgerId: ledger);
      }),
    ]);
    final date = DateTime(2026, 10, 26, 12).millisecondsSinceEpoch ~/ 1000;
    await db.customStatement(
        "INSERT INTO tags(id,name) VALUES(1,'Complete synthetic label')");
    await db.batch((batch) {
      for (var i = 1; i <= 15000; i++) {
        batch.customStatement(
            "INSERT INTO transactions(id,ledger_id,type,amount,native_amount,currency_code,happened_at) VALUES(?,1,'expense',2,14,'USD',?)",
            [i, date - i]);
        batch.customStatement(
            'INSERT INTO transaction_tags(transaction_id,tag_id) VALUES(?,1)',
            [i]);
      }
    });
  });
  tearDown(() async {
    container.dispose();
    if (!repo.fullGate.isCompleted) repo.fullGate.complete();
    await db.close();
    logger.disposeForTesting();
  });

  testWidgets(
      'large ledger shows complete preview rows without requesting a header count',
      (tester) async {
    final listKey = GlobalKey<TransactionListState>();
    final controller = FlutterListViewController();
    addTearDown(controller.dispose);
    Future<void> flush([int count = 15]) async {
      for (var i = 0; i < count; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
              body: Consumer(
                  builder: (_, ref, __) => HomeJournalFrame(
                        onCalendar: () {},
                        onFilter: () {},
                        onBatch: () {},
                        child: HomeTransactionFeed(
                            ledgerId: ref.watch(currentLedgerIdProvider),
                            hideAmounts: false,
                            listKey: listKey,
                            controller: controller),
                      ))),
        )));
    await flush(30);
    expect(countRequests, 0);
    expect(listKey.currentState!.showingPreview, isTrue);
    expect(listKey.currentState!.loadedTransactionCount, 20);
    expect(
        tester
            .widget<BeeTransactionStreamHeader>(
              find.byType(BeeTransactionStreamHeader),
            )
            .count,
        isNull);
    final rows = find.byType(BeeTransactionRow, skipOffstage: false);
    expect(rows, findsWidgets);
    expect(
        tester.widgetList<BeeTransactionRow>(rows).every(
            (row) => row.tags.single.label == 'Complete synthetic label'),
        isTrue);

    container.read(currentLedgerIdProvider.notifier).state = 2;
    await flush();
    expect(countRequests, 0);
    expect(listKey.currentState!.loadedTransactionCount, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    repo.fullGate.complete();
    await flush();
    logger.disposeForTesting();
  });
}
