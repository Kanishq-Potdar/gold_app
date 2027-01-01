import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suvarna/app/suvarna_app.dart';
import 'package:suvarna/app/suvarna_layout.dart';
import 'package:suvarna/app/suvarna_theme.dart';
import 'package:suvarna/data/home_rates.dart';
import 'package:suvarna/data/markup_store.dart';
import 'package:suvarna/domain/metal.dart';

import 'package:suvarna/features/home/rates_home.dart';

import 'home_rates_test.dart' show PageRepository, publishedRows;
import 'price_history_test.dart' show HistoryFixture;

double contrast(Color a, Color b) {
  final luma = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (luma.last + 0.05) / (luma.first + 0.05);
}

void main() {
  test('metal roles and selected control labels meet 4.5:1 contrast', () {
    for (final metal in Metal.values) {
      final palette = SuvarnaTheme.colors(metal);
      final theme = SuvarnaTheme.forMetal(metal);
      expect(theme.colorScheme.primary, palette.foreground);
      expect(contrast(theme.colorScheme.onSecondaryContainer, palette.thumb),
          greaterThanOrEqualTo(4.5));
      expect(contrast(theme.colorScheme.onSurfaceVariant, palette.track),
          greaterThanOrEqualTo(4.5));
      for (final surface in [
        SuvarnaTheme.paper,
        theme.scaffoldBackgroundColor,
        palette.tint
      ]) {
        expect(
            contrast(palette.foreground, surface), greaterThanOrEqualTo(4.5));
        expect(
            contrast(SuvarnaTheme.muted, surface), greaterThanOrEqualTo(4.5));
      }
      expect(contrast(theme.colorScheme.onPrimary, palette.foreground),
          greaterThanOrEqualTo(4.5));
    }
    expect(contrast(SuvarnaTheme.noticeInk, SuvarnaTheme.noticeTint),
        greaterThanOrEqualTo(4.5));
  });

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(900, 1050), 1.6),
  ]) {
    testWidgets(
        'Home, markup, Tools, Calculator and History fit ${size.width} dp at ${scale}× text',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final rates = HomeRates.decode(jsonEncode(publishedRows()));
      final repo = PageRepository(rates)..result.complete(rates);
      await tester.pumpWidget(SuvarnaApp(
        repository: repo,
        historyRepository: HistoryFixture(),
        markupStore:
            MarkupStore((_) async => null, (_, __) async {}, (_) async {}),
      ));
      await tester.pumpAndSettle();

      Future<void> tapVisible(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      expect(find.textContaining('Checked '), findsOneWidget);
      final picker = tester.widget<SuvarnaSlider<GoldPurity>>(
          find.byType(SuvarnaSlider<GoldPurity>));
      expect(picker.value, GoldPurity.k22);
      final markup = find.text('Local jeweller markup');
      await tester.scrollUntilVisible(markup, 180,
          scrollable: find
              .descendant(
                of: find.byType(RatesHome),
                matching: find.byType(Scrollable),
              )
              .first);
      await tapVisible(markup);
      expect(find.text('Gold jeweller markup'), findsOneWidget);
      await tapVisible(find.byTooltip('Close markup'));

      await tapVisible(find.text('Tools').last);
      expect(find.widgetWithText(SuvarnaHeading, 'Tools'), findsOneWidget);
      await tapVisible(find.text('Price calculator'));
      expect(find.widgetWithText(SuvarnaHeading, 'Calculator'), findsOneWidget);
      await tapVisible(find.text('Tools').last);
      final platinum = find.text('Platinum rate history');
      await tester.scrollUntilVisible(platinum, 150,
          scrollable: find.byType(Scrollable).last);
      await tapVisible(platinum);
      expect(find.widgetWithText(SuvarnaHeading, 'Platinum rate history'),
          findsOneWidget);
      await tapVisible(find.text('1 month'));
      expect(find.text('2 of 30 calendar days recorded'), findsOneWidget);
      expect(
          find.bySemanticsLabel(RegExp('Price history plot')), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets(
      'server error retains the checked cached rate and exposes refresh',
      (tester) async {
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final repository = PageRepository(rates);
    await tester.pumpWidget(SuvarnaApp(repository: repository));
    await tester.pump();
    repository.result.completeError(RatesFailure.unavailable);
    await tester.pumpAndSettle();
    expect(find.text('Could not refresh prices.'), findsOneWidget);
    expect(
        find.textContaining('₹9,160.00', findRichText: true), findsOneWidget);
    expect(find.textContaining('Checked '), findsOneWidget);
    expect(find.textContaining('Stale'), findsOneWidget);
    expect(find.byTooltip('Refresh'), findsOneWidget);
  });
}
