import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openrc/core/theme/store_brand_icon_colors.dart';
import 'package:openrc/features/revenue/widgets/revenue_insights_list.dart';
import 'package:openrc/models/rc_transaction.dart';
import 'package:openrc/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Apple builds never draw the Android robot for Google sales', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(googleStoreIcon, Icons.storefront_rounded, reason: '$platform');
    }
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(googleStoreIcon, Icons.android);
  });

  Future<void> pumpBreakdown(
    WidgetTester tester,
    List<RcTransaction> transactions,
  ) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(
            FlexScheme.indigoM3,
          ).copyWith(splashFactory: InkRipple.splashFactory),
          home: Scaffold(
            body: RealtimeRevenueInsightsList(
              asModalEntry: true,
              transactions: transactions,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an App Store-only account shows no Google store', (
    tester,
  ) async {
    await pumpBreakdown(tester, const [
      RcTransaction(store: 'App Store', revenue: 12.34),
      RcTransaction(store: 'Stripe', revenue: 9.99),
    ]);

    expect(tester.takeException(), isNull);
    expect(find.text('Apple'), findsWidgets);
    expect(find.text('Google'), findsNothing);
  });

  testWidgets('Google shows once it has sales', (tester) async {
    await pumpBreakdown(tester, const [
      RcTransaction(store: 'App Store', revenue: 12.34),
      RcTransaction(store: 'Play Store', revenue: 5),
    ]);

    expect(tester.takeException(), isNull);
    expect(find.text('Google'), findsWidgets);
  });
}
