import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/metal.dart';
import '../domain/pricing.dart';
import 'price_history.dart';

enum RatesFailure implements Exception {
  configuration,
  offline,
  unavailable,
  empty
}

class HomeRate {
  const HomeRate(this.quote, this.lastChecked, this.previous);

  final MarketQuote quote;
  final DateTime lastChecked;
  final MarketQuote? previous;

  double amount(GoldPurity purity) => quote
      .estimate(purity: quote.metal == Metal.gold ? purity : null)
      .referenceInrPerGram;

  double? change(GoldPurity purity) {
    final prior = previous;
    if (prior == null ||
        (quote.metal != Metal.gold && quote.fineness != prior.fineness)) {
      return null;
    }
    return quote.changeSince(prior,
        purity: quote.metal == Metal.gold ? purity : null);
  }
}

class HomeRates {
  HomeRates._(this._rates);

  final Map<Metal, HomeRate> _rates;

  HomeRate operator [](Metal metal) => _rates[metal]!;

  static HomeRates decode(String json) {
    final rows = jsonDecode(json);
    if (rows is List && rows.isEmpty) throw RatesFailure.empty;
    if (rows is! List || rows.length != Metal.values.length) {
      throw const FormatException('Expected one row per metal');
    }

    final rates = <Metal, HomeRate>{};
    for (final row in rows) {
      if (row is! Map<String, dynamic>)
        throw const FormatException('Invalid row');
      final metal = Metal.values.byName(row['metal'] as String);
      final source = RateSource.values.byName(row['source'] as String);
      if (rates.containsKey(metal))
        throw const FormatException('Duplicate metal');

      MarketQuote quote(String priceKey, String finenessKey) {
        final quote = MarketQuote.fromInr(
          metal: metal,
          source: source,
          price: (row[priceKey] as num).toDouble(),
          unit: PriceUnit.gram,
          fineness: row[finenessKey] as int?,
        );
        // Reject values outside the display range before caching a batch.
        roundInrToPaise(quote
            .estimate(purity: metal == Metal.gold ? GoldPurity.k24 : null)
            .referenceInrPerGram);
        return quote;
      }

      rates[metal] = HomeRate(
        quote('price_inr_per_gram', 'fineness'),
        _timestamp(row['fetched_at']),
        row['previous_price_inr_per_gram'] == null
            ? null
            : quote('previous_price_inr_per_gram', 'previous_fineness'),
      );
    }
    return HomeRates._(rates);
  }

  static DateTime _timestamp(Object? value) {
    if (value is! String ||
        !RegExp(r'(?:Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
      throw const FormatException('Expected a timestamp with a timezone');
    }
    return DateTime.parse(value).toUtc();
  }
}

abstract interface class HomeRatesRepository {
  Future<HomeRates?> cached();
  Future<HomeRates> refresh();
}

class SupabaseHomeRates implements HomeRatesRepository, PriceHistoryRepository {
  SupabaseHomeRates({
    required String projectUrl,
    required String publishableKey,
    required http.Client client,
    required Future<String?> Function(String key) read,
    required Future<void> Function(String key, String value) write,
    DateTime Function()? now,
    bool enableSpotPreview = false,
  })  : _origin = Uri.tryParse(projectUrl),
        _publishableKey = publishableKey,
        _client = client,
        _read = read,
        _write = write,
        _now = now ?? DateTime.now,
        _enableSpotPreview = enableSpotPreview;

  factory SupabaseHomeRates.fromBuildConfig(http.Client client) {
    final preferences = SharedPreferencesAsync();
    return SupabaseHomeRates(
      projectUrl: const String.fromEnvironment('SUPABASE_URL'),
      publishableKey: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      client: client,
      read: preferences.getString,
      write: preferences.setString,
      enableSpotPreview:
          const bool.fromEnvironment('ENABLE_SPOT_HISTORY_PREVIEW'),
    );
  }

  final Uri? _origin;
  final String _publishableKey;
  final http.Client _client;
  final Future<String?> Function(String key) _read;
  final Future<void> Function(String key, String value) _write;
  final DateTime Function() _now;
  final bool _enableSpotPreview;

  Uri _endpoint(String table, Map<String, String> query) {
    final origin = _origin;
    if (origin == null ||
        origin.scheme != 'https' ||
        origin.hasPort ||
        !RegExp(r'^[a-z0-9]{20}\.supabase\.co$').hasMatch(origin.host) ||
        origin.userInfo.isNotEmpty ||
        (origin.path.isNotEmpty && origin.path != '/') ||
        origin.hasQuery ||
        origin.hasFragment ||
        !RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(_publishableKey)) {
      throw RatesFailure.configuration;
    }
    return origin.replace(path: '/rest/v1/$table', queryParameters: query);
  }

  String get _cacheKey => 'published-home-rates-v1:${_origin?.host}';

  @override
  Future<HomeRates?> cached() async {
    try {
      _endpoint('metal_prices_latest', const {});
      final body =
          await _read(_cacheKey).timeout(const Duration(milliseconds: 700));
      return body == null ? null : HomeRates.decode(body);
    } on Object {
      return null;
    }
  }

  Future<String> _readTable(String table, Map<String, String> query) async {
    final endpoint = _endpoint(table, query);
    final http.Response response;
    try {
      final request = http.Request('GET', endpoint)..followRedirects = false;
      request.headers.addAll({
        'apikey': _publishableKey,
        'Accept': 'application/json',
      });
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 6));
    } on http.ClientException {
      throw RatesFailure.offline;
    } on TimeoutException {
      throw RatesFailure.offline;
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw RatesFailure.configuration;
    }
    if (response.statusCode != 200) throw RatesFailure.unavailable;
    return response.body;
  }

  @override
  Future<HomeRates> refresh() async {
    final body = await _readTable('metal_prices_latest', const {
      'select': 'metal,source,price_inr_per_gram,fineness,fetched_at,'
          'previous_price_inr_per_gram,previous_fineness',
    });
    final HomeRates rates;
    try {
      rates = HomeRates.decode(body);
    } on RatesFailure {
      rethrow;
    } on Object {
      throw RatesFailure.unavailable;
    }
    try {
      await _write(_cacheKey, body).timeout(const Duration(milliseconds: 700));
    } on Object {
      // A storage failure doesn't hide a valid network response.
    }
    return rates;
  }

  @override
  Future<PriceHistory> history(Metal metal, HistoryRange range) async {
    final window = HistoryWindow(range, _now());
    if (!_enableSpotPreview) return _publishedHistory(metal, window);
    PriceHistory? published;
    RatesFailure? publishedFailure;
    try {
      published = await _publishedHistory(metal, window);
    } on RatesFailure catch (failure) {
      publishedFailure = failure;
    }
    try {
      final preview = await _spotPreview(metal, window);
      if (preview.points.length > (published?.points.length ?? 0)) {
        return preview;
      }
    } on RatesFailure {
      // An unavailable preview cannot hide the published series.
    } on FormatException {
      // Keep published history when the optional dataset is malformed.
    } on ArgumentError {
      // Ignore an out-of-range preview amount.
    }
    return published ?? (throw (publishedFailure ?? RatesFailure.unavailable));
  }

  Future<PriceHistory> _spotPreview(Metal metal, HistoryWindow window) async {
    final from = window.startDay.toIso8601String().substring(0, 10);
    final through = window.endDay.toIso8601String().substring(0, 10);
    final body = await _readTable('spot_history_preview', {
      'select': 'observed_on,price_inr_per_gram',
      'metal': 'eq.${metal.name}',
      'and': '(observed_on.gte.$from,observed_on.lte.$through)',
      'order': 'observed_on.asc',
    });
    final rows = jsonDecode(body);
    if (rows is! List) throw const FormatException('Expected a spot array');
    final observations = <SpotPreviewObservation>[];
    for (final row in rows) {
      if (row is! Map ||
          row['observed_on'] is! String ||
          row['price_inr_per_gram'] is! num) {
        throw const FormatException('Expected a dated spot rate');
      }
      final day = DateTime.parse("${row['observed_on']}T00:00:00Z");
      if (day.isBefore(window.startDay) || day.isAfter(window.endDay)) {
        throw const FormatException(
            'Spot preview date outside requested range');
      }
      final price = (row['price_inr_per_gram'] as num).toDouble();
      if (price <= 0)
        throw const FormatException('Expected a positive spot rate');
      roundInrToPaise(price);
      observations.add(SpotPreviewObservation(day, price));
    }
    return PriceHistory.spotPreview(window, observations);
  }

  Future<PriceHistory> _publishedHistory(
      Metal metal, HistoryWindow window) async {
    final observations = <HistoryObservation>[];
    var before = window.untilUtc.toIso8601String();
    const pageSize = 500;
    while (true) {
      final body = await _readTable('metal_price_history', {
        'select': 'metal,source,observed_at,price_inr_per_gram,fineness',
        'metal': 'eq.${metal.name}',
        'and':
            '(observed_at.gte.${window.fromUtc.toIso8601String()},observed_at.lt.$before)',
        'order': 'observed_at.desc',
        'limit': '$pageSize',
      });
      try {
        final rows = jsonDecode(body) as List;
        for (final row in rows.cast<Map<String, dynamic>>()) {
          if (row['metal'] != metal.name)
            throw const FormatException('Unexpected metal');
          final quote = MarketQuote.fromInr(
            metal: metal,
            source: RateSource.values.byName(row['source'] as String),
            price: (row['price_inr_per_gram'] as num).toDouble(),
            unit: PriceUnit.gram,
            fineness: row['fineness'] as int?,
          );
          final observation = HistoryObservation(
              HomeRates._timestamp(row['observed_at']), quote);
          roundInrToPaise(observation.amount(GoldPurity.k24));
          observations.add(observation);
        }
        if (rows.length < pageSize) return PriceHistory(window, observations);
        final cursor = (rows.last as Map)['observed_at'] as String;
        if (cursor == before)
          throw const FormatException('Repeated history page');
        before = cursor;
      } on Object {
        throw RatesFailure.unavailable;
      }
    }
  }
}
