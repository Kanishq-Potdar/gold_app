import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suvarna/app/suvarna_app.dart';
import 'package:suvarna/app/suvarna_layout.dart';
import 'package:suvarna/app/suvarna_theme.dart';
import 'package:suvarna/data/home_rates.dart';
import 'package:suvarna/domain/metal.dart';
import 'package:suvarna/features/history/history_plot.dart';

import 'package:suvarna/features/home/rates_home.dart';

import 'home_rates_test.dart' show PageRepository, publishedRows;
import 'price_history_test.dart' show HistoryFixture;

void main() {
  testWidgets('gold quantities change the quote and tabs swipe both ways',
      (tester) async {
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final repository = PageRepository(rates)..result.complete(rates);
    await tester.pumpWidget(SuvarnaApp(repository: repository));
    await tester.pumpAndSettle();

    final quantities = find.byKey(const ValueKey('gold-quote-quantity'));
    await tester.tap(quantities);
    await tester.pumpAndSettle();
    await tester.tap(find.text('10 g').last);
    await tester.pumpAndSettle();
    expect(
        find.textContaining('91,600.00', findRichText: true), findsOneWidget);
    await tester.tap(quantities);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 tola').last);
    await tester.pumpAndSettle();
    expect(find.text('1 tola = 11.6638 g'), findsOneWidget);
    expect(
        find.textContaining('1,06,840.41', findRichText: true), findsOneWidget);

    final tabs = find.byType(PageView);
    await tester.drag(tabs, const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SuvarnaHeading, 'Calculator'), findsOneWidget);
    final weight = find.widgetWithText(TextField, 'Net metal weight');
    await tester.enterText(weight, '2');
    await tester.pumpAndSettle();
    await tester.drag(tabs, const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SuvarnaHeading, 'Tools'), findsOneWidget);
    await tester.drag(tabs, const Offset(650, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(weight).controller!.text, '2');
    await tester.drag(tabs, const Offset(650, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 tola = 11.6638 g'), findsOneWidget);
    expect(repository.refreshes, 1);
  });

  for (final (previous, icon, color) in [
    (9890, Icons.arrow_upward_rounded, SuvarnaTheme.rateUp),
    (10090, Icons.arrow_downward_rounded, SuvarnaTheme.rateDown),
  ]) {
    testWidgets('The change arrow ($previous) and seven dates appear on Home',
        (tester) async {
      final rows = publishedRows();
      rows.first['previous_price_inr_per_gram'] = previous;
      final rates = HomeRates.decode(jsonEncode(rows));
      final repo = PageRepository(rates)..result.complete(rates);
      await tester.pumpWidget(
          SuvarnaApp(repository: repo, historyRepository: HistoryFixture()));
      await tester.pumpAndSettle();
      final movement = find.text('₹91.69/g since previous rate');
      expect(tester.widget<Text>(movement).style?.color, color);
      expect(tester.widget<Icon>(find.byIcon(icon)).color, color);
      expect(find.textContaining('Up ₹'), findsNothing);
      expect(find.textContaining('Down ₹'), findsNothing);
      final plot = find.byType(HistoryPlot);
      expect(tester.getBottomRight(movement).dy,
          lessThan(tester.getTopLeft(plot).dy));
      final dates = find.descendant(of: plot, matching: find.byType(Tooltip));
      expect(dates, findsNWidgets(7));
      expect(
        tester
            .widgetList<Text>(
                find.descendant(of: dates, matching: find.byType(Text)))
            .map((label) => label.data),
        everyElement(matches(RegExp(r'^\d{1,2}$'))),
      );
      expect(find.descendant(of: plot, matching: find.text('₹9,160.00/g')),
          findsOneWidget);
      expect(tester.getCenter(find.byTooltip('Refresh')).dx,
          greaterThan(tester.getCenter(find.textContaining('Checked ')).dx));

      final slider = find.byType(SuvarnaSlider<GoldPurity>);
      await tester.tap(find.descendant(of: slider, matching: find.text('24K')));
      await tester.pumpAndSettle();
      expect(tester.widget<SuvarnaSlider<GoldPurity>>(slider).value,
          GoldPurity.k24);
      expect(find.text('₹9,990.00', findRichText: true), findsOneWidget);
    });
  }

  testWidgets('Home and Tools open previews without estimates or defaults',
      (tester) async {
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final repo = PageRepository(rates)..result.complete(rates);
    await tester.pumpWidget(SuvarnaApp(repository: repo));
    await tester.pumpAndSettle();

    final loan = find.text('Gold loan EMI');
    await tester.scrollUntilVisible(loan, 160,
        scrollable: find.descendant(
            of: find.byType(RatesHome), matching: find.byType(Scrollable)));
    await tester.ensureVisible(loan);
    await tester.pumpAndSettle();
    await tester.tap(loan);
    await tester.pumpAndSettle();
    expect(find.text('Layout preview. No estimate is calculated.'),
        findsOneWidget);
    expect(find.text('Estimated monthly EMI'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    await tester.tap(find.text('Gold weight').first);
    await tester.pumpAndSettle();
    expect(find.text('Gold purity'), findsOneWidget);
    expect(find.text('Loan-to-value'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Old gold exchange'));
    await tester.pumpAndSettle();
    expect(find.text('Deduction'), findsOneWidget);
    expect(find.text('Estimated exchange value'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
  });
}
