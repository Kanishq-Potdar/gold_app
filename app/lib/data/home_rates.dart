import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/metal.dart';
import '../domain/pricing.dart';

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

  bool isStale(DateTime now) =>
      now.difference(lastChecked) >= const Duration(hours: 24);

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

class SupabaseHomeRates implements HomeRatesRepository {
  SupabaseHomeRates({
    required String projectUrl,
    required String publishableKey,
    required http.Client client,
    required Future<String?> Function(String key) read,
    required Future<void> Function(String key, String value) write,
  })  : _origin = Uri.tryParse(projectUrl),
        _publishableKey = publishableKey,
        _client = client,
        _read = read,
        _write = write;

  factory SupabaseHomeRates.fromBuildConfig(http.Client client) {
    final preferences = SharedPreferencesAsync();
    return SupabaseHomeRates(
      projectUrl: const String.fromEnvironment('SUPABASE_URL'),
      publishableKey: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      client: client,
      read: preferences.getString,
      write: preferences.setString,
    );
  }

  final Uri? _origin;
  final String _publishableKey;
  final http.Client _client;
  final Future<String?> Function(String key) _read;
  final Future<void> Function(String key, String value) _write;

  Uri _endpoint() {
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
    return origin
        .replace(path: '/rest/v1/metal_prices_latest', queryParameters: {
      'select': 'metal,source,price_inr_per_gram,fineness,fetched_at,'
          'previous_price_inr_per_gram,previous_fineness',
    });
  }

  String get _cacheKey => 'published-home-rates-v1:${_origin?.host}';

  @override
  Future<HomeRates?> cached() async {
    try {
      _endpoint();
      final body =
          await _read(_cacheKey).timeout(const Duration(milliseconds: 700));
      return body == null ? null : HomeRates.decode(body);
    } on Object {
      return null;
    }
  }

  @override
  Future<HomeRates> refresh() async {
    final endpoint = _endpoint();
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

    final HomeRates rates;
    try {
      rates = HomeRates.decode(response.body);
    } on RatesFailure {
      rethrow;
    } on Object {
      throw RatesFailure.unavailable;
    }
    try {
      await _write(_cacheKey, response.body)
          .timeout(const Duration(milliseconds: 700));
    } on Object {
      // A storage failure doesn't hide a valid network response.
    }
    return rates;
  }
}
