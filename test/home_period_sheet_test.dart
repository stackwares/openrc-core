import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openrc/features/transactions/home_range.dart';
import 'package:openrc/features/transactions/widgets/home_period_sheet.dart';

void main() {
  final today = DateUtils.dateOnly(DateTime.now());

  Future<Future<HomePeriodPick?>> open(
    WidgetTester tester, {
    HomeRange? range,
  }) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    final result = showHomePeriodSheet(
      context,
      selectedDay: today,
      range: range,
    );
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('opens on Day; a quick pick opens that day', (tester) async {
    final result = await open(tester);

    expect(find.text('Yesterday'), findsOneWidget);
    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();

    final pick = await result;
    expect(pick, isA<HomeDayPick>());
    expect((pick! as HomeDayPick).day, DateUtils.addDaysToDate(today, -1));
  });

  testWidgets('a preset applies in one tap', (tester) async {
    final result = await open(tester);

    await tester.tap(find.text('Range'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last 30 days'));
    await tester.pumpAndSettle();

    final pick = await result;
    expect(pick, isA<HomeRangePick>());
    expect((pick! as HomeRangePick).range.preset, HomeRangePreset.last30Days);
  });

  testWidgets('two taps on the calendar and Apply show that range', (
    tester,
  ) async {
    // Inside the current month, both before today, so both are pickable.
    if (today.day < 3) return;
    final result = await open(tester);
    await tester.tap(find.text('Range'));
    await tester.pumpAndSettle();

    final apply = find.widgetWithText(FilledButton, 'Show range');
    expect(tester.widget<FilledButton>(apply).onPressed, isNull);

    await tester.tap(find.text('1').last);
    await tester.pump();
    expect(find.text('Now tap the last day (up to 92 days).'), findsOneWidget);
    await tester.tap(find.text('3').last);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Show 3 days'));
    await tester.pumpAndSettle();

    final pick = await result;
    final range = (pick! as HomeRangePick).range;
    expect(range.start, DateTime(today.year, today.month, 1));
    expect(range.end, DateTime(today.year, today.month, 3));
  });

  testWidgets('a one-day range opens that day', (tester) async {
    if (today.day < 2) return;
    final result = await open(tester);
    await tester.tap(find.text('Range'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1').last);
    await tester.pump();
    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Show this day'));
    await tester.pumpAndSettle();

    final pick = await result;
    expect((pick! as HomeDayPick).day, DateTime(today.year, today.month, 1));
  });

  testWidgets('opens on Range with the current range picked', (tester) async {
    await open(tester, range: HomeRange.preset(HomeRangePreset.last7Days));
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Last 7 days'),
    );
    expect(chip.selected, isTrue);
    expect(find.text('7 days'), findsOneWidget);
  });
}
