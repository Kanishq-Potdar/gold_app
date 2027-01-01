import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suvarna/app/suvarna_app.dart';
import 'package:suvarna/data/home_rates.dart';
import 'package:suvarna/data/price_history.dart';
import 'package:suvarna/domain/metal.dart';
import 'package:suvarna/domain/pricing.dart';
import 'package:suvarna/features/history/history_plot.dart';
import 'package:suvarna/features/history/history_screen.dart';

import 'home_rates_test.dart' show PageRepository, publishedRows;

final clock = DateTime.utc(2026, 12, 28, 6);

Map<String, Object?> row(String stamp, double price) => {
      'metal': 'gold',
      'source': 'ibja',
      'fineness': 999,
      'observed_at': stamp,
      'price_inr_per_gram': price,
    };

HistoryObservation point(String stamp, double price,
        {Metal metal = Metal.gold}) =>
    HistoryObservation(
      DateTime.parse(stamp),
      MarketQuote.fromInr(
        metal: metal,
        source: RateSource.forMetal(metal),
        price: price,
        unit: PriceUnit.gram,
        fineness: metal == Metal.platinum ? null : 999,
      ),
    );

SupabaseHomeRates api(MockClient client, {bool preview = false}) =>
    SupabaseHomeRates(
      projectUrl: 'https://pkxluqzhxtrjekyzvvir.supabase.co',
      publishableKey: 'sb_publishable_fixture',
      client: client,
      read: (_) async => null,
      write: (_, __) async {},
      now: () => clock,
      enableSpotPreview: preview,
    );

class HistoryFixture implements PriceHistoryRepository {
  final calls = <(Metal, HistoryRange)>[];

  @override
  Future<PriceHistory> history(Metal metal, HistoryRange range) async {
    calls.add((metal, range));
    final price = switch (metal) {
      Metal.gold => 9990.0,
      Metal.silver => 999.0,
      Metal.platinum => 4000.0,
    };
    return PriceHistory(HistoryWindow(range, clock), [
      point('2026-12-24T11:45:00Z', price, metal: metal),
      if (range == HistoryRange.month)
        point('2026-12-20T11:45:00Z', price - 100, metal: metal),
    ]);
  }
}

void main() {
  test('tester spot history estimates silver and platinum grades separately',
      () {
    final point = SpotPreviewObservation(DateTime.utc(2026, 12, 24), 4000);
    expect(point.amount(SilverPurity.sterling), closeTo(3700, 1e-9));
    expect(point.amount(PlatinumPurity.pt950), closeTo(3800, 1e-9));
    expect(point.amount(GoldPurity.k22), 4000);
  });

  testWidgets('holding and sliding inspects a date while tapping opens history',
      (tester) async {
    final rates = HomeRates.decode(jsonEncode(publishedRows()));
    final home = PageRepository(rates)..result.complete(rates);
    await tester.pumpWidget(
        SuvarnaApp(repository: home, historyRepository: HistoryFixture()));
    await tester.pumpAndSettle();

    final trace = find.byKey(const ValueKey('home-history-trace'));
    await tester.ensureVisible(trace);
    await tester.pumpAndSettle();
    final bounds = tester.getRect(trace);
    final hold = await tester.startGesture(
        Offset(bounds.left + bounds.width * 2.5 / 7, bounds.center.dy));
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.text('24 Dec  ₹9,160.00/g'), findsOneWidget);
    expect(find.text('Gold rate history'), findsNothing);
    await hold
        .moveTo(Offset(bounds.left + bounds.width * 4.5 / 7, bounds.center.dy));
    await tester.pump();
    expect(find.text('26 Dec  No recorded rate'), findsOneWidget);
    await hold.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('held-chart-rate')), findsNothing);
    await tester.tap(trace);
    await tester.pumpAndSettle();
    expect(find.text('Gold rate history'), findsOneWidget);
  });

  test('tester spot history can load when the published endpoint fails',
      () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/metal_price_history')) {
        return http.Response('[]', 503);
      }
      return http.Response(
          jsonEncode([
            {'observed_on': '2026-12-24', 'price_inr_per_gram': 10120},
          ]),
          200);
    });
    final history =
        await api(client, preview: true).history(Metal.gold, HistoryRange.week);
    expect(history.isSpotPreview, isTrue);
    expect(history.points.single.amount(GoldPurity.k22), 10120);
  });

  test('tester history uses one labelled spot series when it has more dates',
      () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/metal_price_history')) {
        return http.Response(
            jsonEncode([row('2026-12-24T11:45:00Z', 9990)]), 200);
      }
      expect(request.url.path, '/rest/v1/spot_history_preview');
      expect(request.url.queryParameters['and'],
          '(observed_on.gte.2026-12-22,observed_on.lte.2026-12-28)');
      return http.Response(
          jsonEncode([
            {'observed_on': '2026-12-23', 'price_inr_per_gram': 10100},
            {'observed_on': '2026-12-24', 'price_inr_per_gram': 10120},
          ]),
          200);
    });
    final history =
        await api(client, preview: true).history(Metal.gold, HistoryRange.week);
    expect(history.isSpotPreview, isTrue);
    expect(history.points.map((point) => point.day.day), [23, 24]);
    expect(history.points.map((point) => point.amount(GoldPurity.k22)),
        [10100, 10120]);
  });

  test('a failed tester preview leaves the published history available',
      () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/spot_history_preview')) {
        return http.Response('[]', 404);
      }
      return http.Response(
          jsonEncode([row('2026-12-24T11:45:00Z', 9990)]), 200);
    });
    final history =
        await api(client, preview: true).history(Metal.gold, HistoryRange.week);
    expect(history.isSpotPreview, isFalse);
    expect(history.points.single.amount(GoldPurity.k22), closeTo(9160, 1e-9));
  });

  test('uses IST date bounds and keeps only the latest recorded point per day',
      () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/rest/v1/metal_price_history');
      expect(request.method, 'GET');
      expect(request.headers['apikey'], 'sb_publishable_fixture');
      expect(request.headers.containsKey('authorization'), isFalse);
      expect(request.url.queryParameters['metal'], 'eq.gold');
      expect(request.url.queryParameters['order'], 'observed_at.desc');
      expect(request.url.queryParameters['and'],
          '(observed_at.gte.2026-12-21T18:30:00.000Z,observed_at.lt.2026-12-28T18:30:00.000Z)');
      return http.Response(
          jsonEncode([
            row('2026-12-24T18:30:00Z', 9990),
            row('2026-12-24T18:29:59Z', 9900),
            row('2026-12-24T06:45:00Z', 9800),
          ]),
          200);
    });
    final history = await api(client).history(Metal.gold, HistoryRange.week);
    expect(history.coverage, '2 of 7 calendar days recorded');
    expect(history.points.map((p) => p.day.day), [24, 25]);
    expect(history.points.map((p) => p.amount(GoldPurity.k24)), [9900, 9990]);
    expect(history.points.last.amount(GoldPurity.k22), closeTo(9160, 1e-9));
  });

  test('loads a later page and keeps older recorded days in a month', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      expect(request.url.queryParameters['and'],
          contains('2026-11-28T18:30:00.000Z'));
      final rows = calls == 1
          ? [
              for (var i = 0; i < 500; i++)
                row(
                    DateTime.utc(2026, 12, 28, 5)
                        .subtract(Duration(seconds: i))
                        .toIso8601String(),
                    9990),
            ]
          : [row('2026-12-20T05:00:00Z', 9890)];
      if (calls == 2) {
        expect(request.url.queryParameters['and'],
            contains('observed_at.lt.2026-12-28T04:51:41.000Z'));
      }
      return http.Response(jsonEncode(rows), 200);
    });
    final history = await api(client).history(Metal.gold, HistoryRange.month);
    expect(calls, 2);
    expect(history.coverage, '2 of 30 calendar days recorded');
    expect(history.points.map((p) => p.day.day), [20, 28]);
  });

  test('distinguishes an empty response from invalid source or network failure',
      () async {
    final empty = await api(MockClient((_) async => http.Response('[]', 200)))
        .history(Metal.gold, HistoryRange.week);
    expect(empty.points, isEmpty);
    final wrongSource = row('2026-12-24T05:00:00Z', 9990)..['source'] = 'spot';
    await expectLater(
        api(MockClient(
                (_) async => http.Response(jsonEncode([wrongSource]), 200)))
            .history(Metal.gold, HistoryRange.week),
        throwsA(RatesFailure.unavailable));
    await expectLater(
        api(MockClient((_) async => throw http.ClientException('offline')))
            .history(Metal.gold, HistoryRange.week),
        throwsA(RatesFailure.offline));
  });

  testWidgets('empty history has coverage and no plot or price statistic',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: HistoryScreen(
      repository: HistoryFixture(),
      metal: Metal.gold,
      initialPurity: GoldPurity.k22,
      initialWeek: Future.value(
          PriceHistory(HistoryWindow(HistoryRange.week, clock), [])),
    )));
    await tester.pumpAndSettle();
    expect(find.text('0 of 7 calendar days recorded'), findsOneWidget);
    expect(find.text('No recorded prices in this range.'), findsOneWidget);
    expect(find.byType(HistoryPlot), findsNothing);
    expect(find.textContaining('High on'), findsNothing);
  });

  testWidgets('gold spot preview labels the series and omits karat controls',
      (tester) async {
    final history = PriceHistory.spotPreview(
      HistoryWindow(HistoryRange.week, clock),
      [SpotPreviewObservation(DateTime.utc(2026, 12, 24), 10120)],
    );
    await tester.pumpWidget(MaterialApp(
      home: HistoryScreen(
        repository: HistoryFixture(),
        metal: Metal.gold,
        initialPurity: GoldPurity.k22,
        initialWeek: Future.value(history),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Spot history preview from Metals.dev in rupees per gram'),
        findsOneWidget);
    expect(find.text('22K'), findsNothing);
    expect(find.text('₹10,120.00'), findsWidgets);
  });

  testWidgets('a falling history series shows a signed change', (tester) async {
    final history = PriceHistory(HistoryWindow(HistoryRange.week, clock), [
      point('2026-12-24T11:45:00Z', 9990),
      point('2026-12-26T11:45:00Z', 9890),
    ]);
    await tester.pumpWidget(MaterialApp(
      home: HistoryScreen(
        repository: HistoryFixture(),
        metal: Metal.gold,
        initialPurity: GoldPurity.k24,
        initialWeek: Future.value(history),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('−₹100.00'), findsOneWidget);
  });

  testWidgets(
      'Home opens the shared week plot and changing range loads real month data',
      (tester) async {
    final latest = HomeRates.decode(jsonEncode(publishedRows()));
    final home = PageRepository(latest);
    final history = HistoryFixture();
    await tester
        .pumpWidget(SuvarnaApp(repository: home, historyRepository: history));
    await tester.pump();
    home.result.complete(latest);
    await tester.pumpAndSettle();
    expect(find.byType(HistoryPlot), findsOneWidget);
    expect(history.calls, [(Metal.gold, HistoryRange.week)]);
    await tester
        .ensureVisible(find.byKey(const ValueKey('home-history-graph')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-history-graph')));
    await tester.pumpAndSettle();
    expect(find.text('One recorded day. A trend needs at least two.'),
        findsOneWidget);
    expect(find.text('₹9,160.00'), findsWidgets);
    expect(find.textContaining('High on'), findsNothing);
    expect(history.calls, [(Metal.gold, HistoryRange.week)]);
    await tester.tap(find.text('24K'));
    await tester.pumpAndSettle();
    expect(find.text('₹9,990.00'), findsWidgets);
    await tester.tap(find.text('1 month'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 30 calendar days recorded'), findsOneWidget);
    expect(
        tester.widget<HistoryPlot>(find.byType(HistoryPlot)).showScale, isTrue);
    expect(find.text('Recorded prices'), findsOneWidget);
    expect(find.text('Today'), findsNothing);
    expect(history.calls,
        [(Metal.gold, HistoryRange.week), (Metal.gold, HistoryRange.month)]);
  });
}
