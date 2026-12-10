import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openrc/features/transactions/home_range.dart';
import 'package:openrc/features/transactions/transactions_common.dart';
import 'package:openrc/features/transactions/transactions_screen.dart';
import 'package:openrc/models/rc_transaction.dart';
import 'package:openrc/services/exchange_rate_provider.dart';
import 'package:openrc/services/rc_account_projects_provider.dart';
import 'package:openrc/services/rc_api_service.dart';
import 'package:openrc/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

int _ms(RcTransaction t) =>
    DateTime.parse(t.purchaseDate!).millisecondsSinceEpoch;

RcTransaction _tx(String id, DateTime at, {double revenue = 1}) =>
    RcTransaction(
      storeTransactionIdentifier: id,
      purchaseDate: at.toUtc().toIso8601String(),
      revenue: revenue,
      store: 'App Store',
    );

/// `/me/transactions` over a fixed history (newest first): the first page
/// is the last 12 hours, later pages page back by `start_from`.
class _FakeApi extends RcApiService {
  _FakeApi(this.history);

  final List<RcTransaction> history;
  final requests = <RcTransactionsRequest>[];

  @override
  Future<RcTransactionsResponse> transactions(
    RcTransactionsRequest request, {
    String? requestContext,
  }) async {
    requests.add(request);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    if (request.startFrom == null) {
      final cutoff = DateTime.now()
          .subtract(const Duration(hours: 12))
          .millisecondsSinceEpoch;
      return RcTransactionsResponse(
        transactions: history.where((t) => _ms(t) > cutoff).toList(),
      );
    }
    return RcTransactionsResponse(
      transactions: history
          .where((t) => _ms(t) <= request.startFrom!)
          .take(request.limit)
          .toList(),
    );
  }
}

class _Fixed extends TransactionsNotifier {
  _Fixed(super.ref, TransactionsState initial) {
    state = initial;
  }

  @override
  Future<void> fetchInitial({String source = 'manual'}) async {}
}

Future<void> _settleUntil(bool Function() done) async {
  for (var i = 0; i < 3000 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// Background pages (month backfill, day and range loads) have stopped, so
/// the container can be disposed.
bool _idle(TransactionsState s) =>
    !s.isLoading &&
    !s.isLoadingMore &&
    !s.isLoadingDay &&
    !s.isLoadingRange &&
    s.realtimeLoadComplete;

/// [perDay] sales at noon on each of the last [days] days (newest first).
List<RcTransaction> _history(int days, {int perDay = 1}) {
  final now = DateTime.now();
  final today = DateUtils.dateOnly(now);
  return [
    // The first page is the last 12 hours: something has to be in it.
    for (var m = 1; m <= 3; m++)
      _tx('recent-$m', now.subtract(Duration(minutes: m))),
    for (var d = 1; d <= days; d++)
      for (var i = 0; i < perDay; i++)
        _tx(
          'd$d-$i',
          DateUtils.addDaysToDate(
            today,
            -d,
          ).add(Duration(hours: 12, seconds: -i)),
        ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ProviderContainer containerFor(_FakeApi api) {
    final c = ProviderContainer(
      overrides: [
        rcApiServiceProvider.overrideWithValue(api),
        usdExchangeRatesProvider.overrideWith((ref) async => const {}),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('a range loads every one of its days', () async {
    final api = _FakeApi(_history(400));
    final container = containerFor(api);
    final notifier = container.read(transactionsProvider.notifier);
    TransactionsState state() => container.read(transactionsProvider);

    await notifier.fetchInitial();
    final range = HomeRange.preset(HomeRangePreset.last30Days);
    notifier.setRange(range);
    await _settleUntil(() => state().isRangeFullyLoaded(range));

    expect(state().selectedRange, range);
    expect(state().isRangeFullyLoaded(range), isTrue);
    await _settleUntil(() => !state().isLoadingRange);
    expect(state().isLoadingRange, isFalse);
    expect(state().rangePaused, isFalse);
    await _settleUntil(() => _idle(state()));
  });

  test('a range far back loads from its own end', () async {
    // Dense enough that the Revenue tab's backfill stops well short of it.
    final api = _FakeApi(_history(400, perDay: 5));
    final container = containerFor(api);
    final notifier = container.read(transactionsProvider.notifier);
    TransactionsState state() => container.read(transactionsProvider);

    await notifier.fetchInitial();
    // Let the Revenue tab's month backfill finish first.
    await _settleUntil(() => state().realtimeLoadComplete);
    final today = DateUtils.dateOnly(DateTime.now());
    final range = HomeRange.custom(
      DateUtils.addDaysToDate(today, -380),
      DateUtils.addDaysToDate(today, -370),
    );
    final before = api.requests.length;
    notifier.setRange(range);
    await _settleUntil(() => state().isRangeFullyLoaded(range));

    expect(state().isRangeFullyLoaded(range), isTrue);
    // A run of a page or two, not every page back from today.
    expect(api.requests.length - before, lessThanOrEqualTo(3));
    expect(state().dayRuns, isNotEmpty);
    await _settleUntil(() => _idle(state()));
  });

  test('a big range pauses, then loads the rest on request', () async {
    // 150 sales a day for 92 days: more than the Revenue tab's backfill
    // plus one range load's page budget.
    final api = _FakeApi(_history(95, perDay: 150));
    final container = containerFor(api);
    final notifier = container.read(transactionsProvider.notifier);
    TransactionsState state() => container.read(transactionsProvider);

    await notifier.fetchInitial();
    await _settleUntil(() => state().realtimeLoadComplete);
    final today = DateUtils.dateOnly(DateTime.now());
    final range = HomeRange.custom(DateUtils.addDaysToDate(today, -91), today);
    notifier.setRange(range);
    await _settleUntil(() => state().rangePaused);

    expect(state().rangePaused, isTrue);
    expect(state().isRangeFullyLoaded(range), isFalse);
    expect(state().loadedDaysIn(range), greaterThan(0));

    notifier.continueRangeLoad();
    await _settleUntil(() => state().isRangeFullyLoaded(range));
    expect(state().isRangeFullyLoaded(range), isTrue);
    await _settleUntil(() => !state().isLoadingRange);
    expect(state().rangePaused, isFalse);
    await _settleUntil(() => _idle(state()));
  });

  test('picking a day leaves the range', () async {
    final api = _FakeApi(_history(40));
    final container = containerFor(api);
    final notifier = container.read(transactionsProvider.notifier);
    TransactionsState state() => container.read(transactionsProvider);

    await notifier.fetchInitial();
    final range = HomeRange.preset(HomeRangePreset.last7Days);
    notifier.setRange(range);
    expect(state().selectedDayKey, range.endKey);

    notifier.setSelectedDayKey(range.endKey);
    expect(state().selectedRange, isNull);
    expect(state().selectedDayKey, range.endKey);
    await _settleUntil(() => _idle(state()));
  });

  testWidgets('the range view totals its days and lists them by day', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final today = DateUtils.dateOnly(DateTime.now());
    final range = HomeRange.preset(HomeRangePreset.last7Days);
    DateTime noon(int daysBack) => DateUtils.addDaysToDate(
      today,
      -daysBack,
    ).add(const Duration(hours: 12));
    final grouped = <String, List<RcTransaction>>{
      for (var d = 1; d <= 13; d++)
        isoLocalDayKey(noon(d)): [_tx('d$d', noon(d), revenue: 10)],
      // Older than both periods; mustn't count.
      isoLocalDayKey(noon(20)): [_tx('old', noon(20), revenue: 999)],
    };
    final state = TransactionsState(
      selectedDayKey: range.endKey,
      selectedRange: range,
      hasMore: false,
      realtimeLoadComplete: true,
      grouped: grouped,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transactionsProvider.overrideWith((ref) => _Fixed(ref, state)),
          rcAccountProjectsProvider.overrideWith((ref) async => const []),
          usdExchangeRatesProvider.overrideWith((ref) async => const {}),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(
            FlexScheme.indigoM3,
          ).copyWith(splashFactory: InkRipple.splashFactory),
          home: const TransactionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Header title, and the selected pick in the phone period bar.
    expect(find.text('7 days'), findsNWidgets(2));
    expect(find.byTooltip('Previous period'), findsOneWidget);
    // Days 1–6 are in the range (today has none): six sales of $10.
    expect(find.text('\$60.00'), findsWidgets);
    expect(find.text('\$999.00'), findsNothing);
    expect(find.text('vs previous 7 days  '), findsOneWidget);
    // Yesterday's header in the list (the period bar has a chip too).
    expect(find.text('Yesterday'), findsNWidgets(2));
    // The 7-day strip keeps a bar per day.
    for (final k in range.dayKeysNewestFirst) {
      expect(find.byKey(ValueKey('day_strip_$k')), findsOneWidget);
    }
  });
}
