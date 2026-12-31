import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suvarna/app/suvarna_app.dart';
import 'package:suvarna/app/suvarna_layout.dart';
import 'package:suvarna/data/home_rates.dart';
import 'package:suvarna/data/markup_store.dart';
import 'package:suvarna/domain/check_schedule.dart';
import 'package:suvarna/domain/metal.dart';
import 'package:suvarna/domain/pricing.dart';
import 'package:suvarna/features/calculator/price_calculator.dart';
import 'package:suvarna/features/home/rates_home.dart';

const project = 'https://pkxluqzhxtrjekyzvvir.supabase.co';
const key = 'sb_publishable_test_fixture';

List<Map<String, Object?>> publishedRows() => [
      {
        'metal': 'gold',
        'source': 'ibja',
        'fineness': 999,
        'price_inr_per_gram': 9990,
        'previous_price_inr_per_gram': 9890,
        'previous_fineness': 999,
        'fetched_at': '2026-12-23T06:45:00+00:00',
      },
      {
        'metal': 'silver',
        'source': 'ibja',
        'fineness': 999,
        'price_inr_per_gram': 150,
        'fetched_at': '2026-12-23T06:45:00+00:00',
      },
      {
        'metal': 'platinum',
        'source': 'spot',
        'fineness': null,
        'price_inr_per_gram': 4000,
        'fetched_at': '2026-12-23T06:45:00+00:00',
      },
    ];

class PageRepository implements HomeRatesRepository {
  PageRepository(this.saved);
  final HomeRates? saved;
  var result = Completer<HomeRates>();
  int refreshes = 0;

  @override
  Future<HomeRates?> cached() async => saved;

  @override
  Future<HomeRates> refresh() {
    refreshes++;
    return result.future;
  }
}

void main() {
  const ageBoundary = '2026-12-23T12:00:00Z';
  late Map<String, String> cache;

  setUp(() => cache = {});

  SupabaseHomeRates repository(MockClient client, {String apiKey = key}) =>
      SupabaseHomeRates(
        projectUrl: project,
        publishableKey: apiKey,
        client: client,
        read: (key) async => cache[key],
        write: (key, body) async {
          cache[key] = body;
        },
      );

  test(
      'reads one view with only a publishable key and restores its batch after restart',
      () async {
    var calls = 0;
    final first = repository(MockClient((request) async {
      calls++;
      expect(request.method, 'GET');
      expect(request.url.path, '/rest/v1/metal_prices_latest');
      expect(request.headers['apikey'], key);
      expect(request.headers.containsKey('authorization'), isFalse);
      return http.Response(jsonEncode(publishedRows()), 200);
    }));
    final rates = await first.refresh();
    expect(calls, 1);
    expect(rates[Metal.gold].amount(GoldPurity.k22), closeTo(9160, 1e-8));
    expect(rates[Metal.gold].change(GoldPurity.k22),
        closeTo(100 * 916 / 999, 1e-8));
    expect(rates[Metal.silver].change(GoldPurity.k22), isNull);
    expect(rates[Metal.platinum].quote.source.label, 'Spot');
    final restarted = repository(
        MockClient((_) async => throw http.ClientException('offline')));
    final restored = (await restarted.cached())!;
    expect(restored[Metal.gold].lastChecked, rates[Metal.gold].lastChecked);
    expect(restored[Metal.gold].amount(GoldPurity.k22), closeTo(9160, 1e-8));
    await expectLater(restarted.refresh(), throwsA(RatesFailure.offline));
  });

  test('a failed or wrong-source read never replaces cached IBJA prices',
      () async {
    final rows = publishedRows();
    final good = jsonEncode(rows);
    await repository(MockClient((_) async => http.Response(good, 200)))
        .refresh();
    rows.first['source'] = 'spot';
    for (final response in [
      http.Response(jsonEncode(rows), 200),
      http.Response('[]', 200),
      http.Response('backend error', 503),
    ]) {
      final repo = repository(MockClient((_) async => response));
      await expectLater(repo.refresh(), throwsA(isA<RatesFailure>()));
      expect(cache.values.single, good);
    }
  });

  test('staleness uses the backend check time, not the device cache time', () {
    final rate = HomeRates.decode(jsonEncode(publishedRows()))[Metal.gold];
    final boundary = DateTime.parse(ageBoundary);
    const schedule = CheckSchedule();
    expect(
        schedule.missedCheck(
            rate.lastChecked, boundary.subtract(const Duration(seconds: 1))),
        isFalse);
    expect(schedule.missedCheck(rate.lastChecked, boundary), isTrue);
  });

  test('weekends and publication holidays add no expected checks', () {
    const schedule = CheckSchedule();
    final checked = DateTime.parse('2026-12-24T11:45:01Z');
    expect(
        schedule.missedCheck(checked, DateTime.parse('2026-12-25T18:00:00Z')),
        isFalse);
    expect(
        schedule.missedCheck(checked, DateTime.parse('2026-12-27T18:00:00Z')),
        isFalse);
    expect(
        schedule.missedCheck(checked, DateTime.parse('2026-12-28T06:59:59Z')),
        isFalse);
    expect(
        schedule.missedCheck(checked, DateTime.parse('2026-12-28T07:00:00Z')),
        isTrue);
    final friday = DateTime.parse('2027-01-08T11:45:01Z');
    final custom = CheckSchedule(holidays: {'2027-01-11'});
    expect(custom.missedCheck(friday, DateTime.parse('2027-01-11T18:00:00Z')),
        isFalse);
    expect(custom.missedCheck(friday, DateTime.parse('2027-01-12T07:00:00Z')),
        isTrue);
  });

  testWidgets('zero change displays No change without a zero price delta',
      (tester) async {
    final rows = publishedRows();
    rows.first['previous_price_inr_per_gram'] =
        rows.first['price_inr_per_gram'];
    final repo = PageRepository(HomeRates.decode(jsonEncode(rows)));
    await tester.pumpWidget(SuvarnaApp(repository: repo));
    await tester.pump();
    expect(find.text('No change'), findsOneWidget);
    expect(find.textContaining('₹0.00/g'), findsNothing);
    repo.result.completeError(RatesFailure.offline);
    await tester.pumpAndSettle();
  });

  test('rejects non-publishable credentials before HTTP or cache reads',
      () async {
    for (final invalid in ['sb_secret_test_fixture', 'legacy-jwt', '']) {
      final repo = repository(
        MockClient((_) async => fail('No request expected')),
        apiKey: invalid,
      );
      expect(await repo.cached(), isNull);
      await expectLater(repo.refresh(), throwsA(RatesFailure.configuration));
    }
  });

  testWidgets('cold start shows loading, then no prices offline, then retries',
      (tester) async {
    final repo = PageRepository(null);
    await tester.pumpWidget(SuvarnaApp(repository: repo));
    await tester.pump();
    expect(find.text('Loading prices…'), findsOneWidget);
    repo.result.completeError(RatesFailure.offline);
    await tester.pumpAndSettle();
    expect(find.text('Offline or network unavailable. No saved prices.'),
        findsOneWidget);
    expect(find.textContaining('₹', findRichText: true), findsNothing);
    repo.result = Completer<HomeRates>();
    await tester.tap(find.text('Retry'));
    expect(repo.refreshes, 2);
    repo.result.complete(HomeRates.decode(jsonEncode(publishedRows())));
    await tester.pumpAndSettle();
    expect(find.textContaining('9,160.00', findRichText: true), findsOneWidget);
    expect(find.text('TODAY’S RATE'), findsOneWidget);
    expect(find.byTooltip('2026-12-23 · 12:15 IST'), findsOneWidget);
    expect(find.text('excl. GST and making charges'), findsOneWidget);
  });

  testWidgets(
      'shows saved stale prices while offline and switches to platinum without another request',
      (tester) async {
    final repo = PageRepository(HomeRates.decode(jsonEncode(publishedRows())));
    await tester.pumpWidget(SuvarnaApp(repository: repo));
    await tester.pump();
    expect(find.textContaining('9,160.00', findRichText: true), findsOneWidget);
    repo.result.completeError(RatesFailure.offline);
    await tester.pumpAndSettle();
    expect(
        find.text('Offline or network unavailable. Showing last saved prices.'),
        findsOneWidget);
    expect(find.textContaining('Stale'), findsOneWidget);
    final platinum = find.text('PLATINUM');
    await tester.scrollUntilVisible(platinum, 150,
        scrollable: find.descendant(
            of: find.byType(RatesHome), matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PLATINUM'));
    await tester.pumpAndSettle();
    expect(find.text('Platinum'), findsOneWidget);
    expect(find.text('Spot'), findsOneWidget);
    expect(repo.refreshes, 1);
  });

  test(
      'markup storage preserves units, resets one metal and reloads independently',
      () async {
    MarkupStore open() => MarkupStore(
          (key) async => cache[key],
          (key, value) async {
            cache[key] = value;
          },
          (key) async {
            cache.remove(key);
          },
        );
    await open().save(Metal.gold, JewellerMarkup.perGram(40));
    await open().save(Metal.silver, JewellerMarkup.percent(2.5));
    expect((await open().load(Metal.gold))?.value, 40);
    expect((await open().load(Metal.silver))?.type, MarkupType.percent);
    expect((await open().load(Metal.silver))?.value, 2.5);
    expect(await open().load(Metal.platinum), isNull);
    await open().save(Metal.gold, null);
    expect(await open().load(Metal.gold), isNull);
    expect((await open().load(Metal.silver))?.value, 2.5);
  });

  testWidgets('Tools calculator applies markup, making charges and GST',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = MarkupStore(
      (key) async => cache[key],
      (key, value) async {
        cache[key] = value;
      },
      (key) async {
        cache.remove(key);
      },
    );
    final repo = PageRepository(HomeRates.decode(jsonEncode(publishedRows())));
    await tester.pumpWidget(SuvarnaApp(repository: repo, markupStore: store));
    await tester.pump();
    repo.result.complete(HomeRates.decode(jsonEncode(publishedRows())));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Local jeweller markup'), 150,
        scrollable: find.descendant(
            of: find.byType(RatesHome), matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Local jeweller markup'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).hitTestable(), '-40');
    await tester.tap(find.text('Save markup'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a non-negative amount.'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byType(SuvarnaSlider<MarkupType>), matching: find.text('%')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextField>(find.byType(TextField).hitTestable())
            .controller!
            .text,
        isEmpty);
    await tester.tap(find.descendant(
        of: find.byType(SuvarnaSlider<MarkupType>),
        matching: find.text('₹/g')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).hitTestable(), '40');
    await tester.tap(find.text('Save markup'));
    await tester.pumpAndSettle();
    expect(find.text('Local estimate · ₹9,200.00/g'), findsOneWidget);

    await tester.tap(find.text('Tools').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Price calculator'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SuvarnaHeading, 'Calculator'), findsOneWidget);

    final calculatorScroll = find
        .descendant(
            of: find.byType(PriceCalculator), matching: find.byType(Scrollable))
        .first;
    Future<void> show(Finder target) async {
      await tester.scrollUntilVisible(target, 150,
          scrollable: calculatorScroll);
      await tester.pumpAndSettle();
    }

    Future<void> enter(Finder field, String value) async {
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      await tester.pumpAndSettle();
    }

    Future<void> tapVisible(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final summary = find.text('Estimated cost');
    await enter(find.widgetWithText(TextField, 'Net metal weight'), '2');
    await show(summary);
    expect(find.text('₹18,400.00'), findsWidgets);
    expect(
        find.text('Uses saved markup. Excludes GST. Excludes making charges'),
        findsOneWidget);

    await tapVisible(find.widgetWithText(ExpansionTile, 'Making charges'));
    final making = find.widgetWithText(TextField, 'Making charge');
    await enter(making, '-1');
    expect(find.text('Enter a non-negative amount.'), findsOneWidget);
    expect(find.text('₹18,400.00'), findsNothing);

    await tapVisible(find.descendant(
        of: find.byType(SuvarnaSlider<MarkupType>), matching: find.text('%')));
    await enter(making, '10');
    await tapVisible(find.widgetWithText(ExpansionTile, 'Markup and tax'));
    final gst = find.text('Include GST (3%)');
    await tapVisible(gst);
    await show(summary);
    expect(find.text('₹20,847.20'), findsOneWidget);
    await tapVisible(find.text('View itemized bill'));
    expect(find.text('₹80.00'), findsOneWidget);
    expect(find.text('₹1,840.00'), findsOneWidget);
    expect(find.text('₹20,240.00'), findsOneWidget);
    expect(find.text('₹607.20'), findsOneWidget);
    expect(find.text('₹20,847.20'), findsWidgets);

    await tapVisible(find.text('Find weight'));
    await enter(find.widgetWithText(TextField, 'Budget'), '₹20,847.20');
    await show(find.text('Estimated weight'));
    await tapVisible(find.text('View itemized bill'));
    expect(find.text('2.0000 g'), findsWidgets);
    expect(find.text('₹607.20'), findsOneWidget);
    expect(repo.refreshes, 1);
  });

  testWidgets('calculator estimate stays above an open keyboard',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final repo = PageRepository(rates)..result.complete(rates);
    await tester.pumpWidget(SuvarnaApp(repository: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calculator'));
    await tester.pumpAndSettle();
    final weight = find.widgetWithText(TextField, 'Net metal weight');
    await tester.ensureVisible(weight);
    await tester.enterText(weight, '10.5');
    tester.view.viewInsets = const FakeViewPadding(bottom: 310);
    await tester.pumpAndSettle();
    final estimate = find.byKey(const ValueKey('calculator-result'));
    expect(tester.getBottomRight(estimate).dy, lessThan(430));
    expect(find.text('₹96,180.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
