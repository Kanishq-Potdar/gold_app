import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suvarna/app/suvarna_app.dart';
import 'package:suvarna/data/home_rates.dart';
import 'package:suvarna/domain/metal.dart';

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
  const ageBoundary = '2026-12-24T06:45:00Z';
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
    expect(
        rate.isStale(boundary.subtract(const Duration(seconds: 1))), isFalse);
    expect(rate.isStale(boundary), isTrue);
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
    expect(find.text('Last checked 2026-12-23 · 12:15 IST'), findsOneWidget);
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
    await tester.ensureVisible(find.text('PLATINUM'));
    await tester.tap(find.text('PLATINUM'));
    await tester.pumpAndSettle();
    expect(find.text('Platinum'), findsOneWidget);
    expect(find.text('Spot'), findsOneWidget);
    expect(repo.refreshes, 1);
  });
}
