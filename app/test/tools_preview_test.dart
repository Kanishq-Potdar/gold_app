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
    final page = tester.getRect(tabs);
    await tester.dragFrom(
        Offset(page.center.dx, page.top + 12), const Offset(650, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(weight).controller!.text, '2');
    await tester.drag(tabs, const Offset(650, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 tola = 11.6638 g'), findsOneWidget);
    expect(repository.refreshes, 1);
  });

  testWidgets('silver and platinum quantities scale the active quote only',
      (tester) async {
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final repository = PageRepository(rates)..result.complete(rates);
    await tester.pumpWidget(SuvarnaApp(repository: repository));
    await tester.pumpAndSettle();

    Future<void> checkQuote(Metal metal, String amount) async {
      await tester.tap(find.text(metal.label.toUpperCase()));
      await tester.pumpAndSettle();
      expect(find.text(amount, findRichText: true), findsOneWidget);
    }

    Future<void> selectQuantity(Metal metal, String quantity) async {
      await tester.tap(find.byKey(ValueKey('${metal.name}-quote-quantity')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(quantity).last);
      await tester.pumpAndSettle();
    }

    await checkQuote(Metal.silver, '₹150.00');
    await selectQuantity(Metal.silver, '1 kg');
    expect(find.text('₹1,50,000.00', findRichText: true), findsOneWidget);

    await checkQuote(Metal.platinum, '₹3,996.00');
    await selectQuantity(Metal.platinum, '100 g');
    expect(find.text('₹3,99,600.00', findRichText: true), findsOneWidget);

    await checkQuote(Metal.silver, '₹1,50,000.00');
    await checkQuote(Metal.gold, '₹9,160.00');
    await checkQuote(Metal.platinum, '₹3,99,600.00');
    expect(repository.refreshes, 1);
  });

  for (final (
        metal,
        grade,
        lowerGrade,
        homePrice,
        cost,
        historyPrice,
        newHomePrice
      ) in [
    (Metal.silver, '925', '800', '₹138.89', '₹277.78', '₹925.00', '₹120.12'),
    (
      Metal.platinum,
      'Pt950',
      'Pt850',
      '₹3,800.00',
      '₹7,600.00',
      '₹3,800.00',
      '₹3,400.00'
    ),
  ]) {
    testWidgets(
        '${metal.label} purity is shared by Home, Calculator and History',
        (tester) async {
      final rates = HomeRates.decode(jsonEncode(publishedRows()));
      final repository = PageRepository(rates)..result.complete(rates);
      await tester.pumpWidget(SuvarnaApp(
          repository: repository, historyRepository: HistoryFixture()));
      await tester.pumpAndSettle();

      await tester.tap(find.text(metal.label.toUpperCase()));
      await tester.pumpAndSettle();
      await tester.tap(find.text(grade));
      await tester.pumpAndSettle();
      expect(find.text(homePrice, findRichText: true), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Calculator'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Net metal weight'), '2');
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('calculator-result')))
              .data,
          cost);

      await tester.tap(find.widgetWithText(TextButton, 'Home'));
      await tester.pumpAndSettle();
      final graph = find.byKey(const ValueKey('home-history-graph'));
      await tester.ensureVisible(graph);
      await tester.tap(graph);
      await tester.pumpAndSettle();
      expect(find.text(historyPrice), findsWidgets);
      await tester.tap(find.text(lowerGrade));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(newHomePrice, findRichText: true), findsOneWidget);
    });
  }

  for (final (previous, sign, color) in [
    (9890, '+', SuvarnaTheme.rateUp),
    (10090, '−', SuvarnaTheme.rateDown),
  ]) {
    testWidgets('The change sign ($previous) and seven dates appear on Home',
        (tester) async {
      final rows = publishedRows();
      rows.first['previous_price_inr_per_gram'] = previous;
      final rates = HomeRates.decode(jsonEncode(rows));
      final repo = PageRepository(rates)..result.complete(rates);
      await tester.pumpWidget(
          SuvarnaApp(repository: repo, historyRepository: HistoryFixture()));
      await tester.pumpAndSettle();
      final movement = find.text('${sign}₹91.69/g since previous rate');
      expect(tester.widget<Text>(movement).style?.color, color);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsNothing);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsNothing);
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
