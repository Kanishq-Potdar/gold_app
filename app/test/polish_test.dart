import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suvarna/app/metal_purity_bar.dart';
import 'package:suvarna/app/suvarna_app.dart';
import 'package:suvarna/app/suvarna_layout.dart';
import 'package:suvarna/app/suvarna_theme.dart';
import 'package:suvarna/data/home_rates.dart';
import 'package:suvarna/data/markup_store.dart';
import 'package:suvarna/domain/metal.dart';
import 'package:suvarna/features/calculator/price_calculator.dart';
import 'package:suvarna/features/history/history_screen.dart';
import 'package:suvarna/features/markup/markup_editor.dart';

import 'package:suvarna/features/home/rates_home.dart';

import 'home_rates_test.dart' show PageRepository, publishedRows;
import 'price_history_test.dart' show HistoryFixture;

double contrast(Color a, Color b) {
  final luma = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (luma.last + 0.05) / (luma.first + 0.05);
}

void main() {
  testWidgets('Tools Appearance overrides the phone theme for this session',
      (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final repository = PageRepository(rates)..result.complete(rates);
    await tester.pumpWidget(SuvarnaApp(repository: repository));
    await tester.pumpAndSettle();

    final mode = find.byType(SuvarnaSlider<ThemeMode>);
    await tester.tap(find.widgetWithText(TextButton, 'Tools'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<SuvarnaSlider<ThemeMode>>(mode).value, ThemeMode.system);

    Future<void> choose(String label, Brightness brightness) async {
      final choice = find.descendant(of: mode, matching: find.text(label));
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(mode)).brightness, brightness);
    }

    await choose('Dark', Brightness.dark);
    await tester.tap(find.widgetWithText(TextButton, 'Home'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(RatesHome))).brightness,
        Brightness.dark);
    await tester.tap(find.widgetWithText(TextButton, 'Tools'));
    await tester.pumpAndSettle();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await choose('Light', Brightness.light);
    await choose('System', Brightness.dark);
  });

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

  test('dark palette matches the approved accents and keeps text readable', () {
    for (final (metal, accent) in [
      (Metal.gold, const Color(0xFFF0C675)),
      (Metal.silver, const Color(0xFFCCD8E6)),
      (Metal.platinum, const Color(0xFFABC4FF)),
    ]) {
      final theme = SuvarnaTheme.forMetal(metal, brightness: Brightness.dark);
      final palette = SuvarnaTheme.colors(metal, brightness: Brightness.dark);
      final colors = theme.colorScheme;
      expect(colors.primary, accent);
      expect(theme.appBarTheme.systemOverlayStyle, SystemUiOverlayStyle.light);
      for (final (foreground, background) in [
        (colors.onSurface, palette.canvas),
        (colors.onSurfaceVariant, palette.surface),
        (colors.onSurfaceVariant, palette.track),
        (colors.primary, palette.surface),
        (colors.onSecondaryContainer, palette.thumb),
      ]) {
        expect(contrast(foreground, background), greaterThanOrEqualTo(4.5));
      }
      expect(
          contrast(colors.outline, palette.surface), greaterThanOrEqualTo(3));
    }
  });

  testWidgets('system dark mode follows the metal through each route',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final repo = PageRepository(rates)..result.complete(rates);
    await tester.pumpWidget(SuvarnaApp(
      repository: repo,
      historyRepository: HistoryFixture(),
      markupStore:
          MarkupStore((_) async => null, (_, __) async {}, (_) async {}),
    ));
    await tester.pumpAndSettle();

    ThemeData themeOf(Finder target) => Theme.of(tester.element(target));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    expect(themeOf(find.byType(RatesHome)).brightness, Brightness.dark);
    for (final (metal, grade) in [
      (Metal.silver, '925'),
      (Metal.platinum, 'Pt950')
    ]) {
      await tap(find.text(metal.label.toUpperCase()));
      final palette = SuvarnaTheme.colors(metal, brightness: Brightness.dark);
      final home = find.byType(RatesHome);
      expect(themeOf(home).colorScheme.primary, palette.foreground);
      final bar =
          find.descendant(of: home, matching: find.byType(MetalPurityBar));
      final title = find.descendant(of: home, matching: find.text(metal.label));
      expect(
          tester.getTopLeft(bar).dx, greaterThan(tester.getTopRight(title).dx));
      await tap(find.descendant(of: bar, matching: find.text(grade)));
      expect(tester.getCenter(find.byTooltip('Refresh')).dx,
          greaterThan(tester.getCenter(find.textContaining('Checked ')).dx));
    }

    await tap(find.byKey(const ValueKey('home-history-graph')));
    final historyTheme = themeOf(find.byType(HistoryScreen));
    expect(historyTheme.colorScheme.primary, const Color(0xFFABC4FF));
    expect(historyTheme.brightness, Brightness.dark);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final markup = find.text('Local jeweller markup');
    await tester.scrollUntilVisible(markup, 170,
        scrollable: find
            .descendant(
                of: find.byType(RatesHome), matching: find.byType(Scrollable))
            .first);
    await tap(markup);
    expect(themeOf(find.byType(MarkupEditor)).colorScheme.surface,
        const Color(0xFF1B2232));
    await tap(find.byTooltip('Close markup'));
    await tap(find.widgetWithText(TextButton, 'Calculator'));
    expect(themeOf(find.byType(PriceCalculator)).brightness, Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(themeOf(find.byType(PriceCalculator)).brightness, Brightness.light);
  });

  testWidgets('silver and platinum bars fit a narrow layout at 2× text',
      (tester) async {
    for (final metal in [Metal.silver, Metal.platinum]) {
      var selection = metal.defaultPurity;
      await tester.pumpWidget(MaterialApp(
        theme: SuvarnaTheme.forMetal(metal),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 238,
                child: StatefulBuilder(
                  builder: (context, setState) => MetalPurityBar(
                    value: selection,
                    onChanged: (grade) => setState(() => selection = grade),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final MetalPurity lower =
          metal == Metal.silver ? SilverPurity.s800 : PlatinumPurity.pt850;
      expect(find.text(selection.label).hitTestable(), findsOneWidget);
      await tester.tap(find.text(lower.label).hitTestable());
      await tester.pumpAndSettle();
      expect(selection, lower);
      expect(tester.takeException(), isNull);
    }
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
