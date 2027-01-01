import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../data/home_rates.dart';
import '../../data/price_history.dart';
import '../../domain/check_schedule.dart';
import '../../domain/pricing.dart';
import 'rates_view.dart';

class RatesHome extends StatefulWidget {
  const RatesHome({
    super.key,
    required this.repository,
    required this.metal,
    required this.purityFor,
    required this.onMetalChanged,
    required this.onPurityChanged,
    required this.schedule,
    required this.markup,
    required this.onEditMarkup,
    required this.onRatesChanged,
    this.onCalculator,
    this.historyRepository,
  });

  final HomeRatesRepository repository;
  final Metal metal;
  final MetalPurity Function(Metal) purityFor;
  final ValueChanged<Metal> onMetalChanged;
  final ValueChanged<MetalPurity> onPurityChanged;
  final CheckSchedule schedule;
  final JewellerMarkup? markup;
  final VoidCallback? onEditMarkup;
  final ValueChanged<HomeRates> onRatesChanged;
  final VoidCallback? onCalculator;
  final PriceHistoryRepository? historyRepository;

  @override
  State<RatesHome> createState() => _RatesHomeState();
}

class _RatesHomeState extends State<RatesHome> {
  final _quantities = <Metal, QuoteQuantity>{};
  HomeRates? _rates;
  RatesFailure? _failure;
  bool _refreshing = true;
  int _historyRefresh = 0;
  late final Timer _freshnessTimer;

  @override
  void initState() {
    super.initState();
    _freshnessTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_rates != null) setState(() {});
    });
    unawaited(_load());
  }

  Future<void> _load() async {
    final cached = await widget.repository.cached();
    if (!mounted) return;
    if (cached != null) {
      setState(() => _rates = cached);
      widget.onRatesChanged(cached);
    }
    await _fetch();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _failure = null;
      _historyRefresh++;
    });
    await _fetch();
  }

  Future<void> _fetch() async {
    HomeRates? result;
    RatesFailure? failure;
    try {
      result = await widget.repository.refresh();
    } on RatesFailure catch (error) {
      failure = error;
    }
    if (!mounted) return;
    setState(() {
      _rates = result ?? _rates;
      _failure = failure;
      _refreshing = false;
    });
    if (result != null) widget.onRatesChanged(result);
  }

  @override
  void dispose() {
    _freshnessTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rates = _rates;
    final message = switch (_failure) {
      RatesFailure.offline => rates == null
          ? "Offline or network unavailable. No saved prices."
          : "Offline or network unavailable. Showing last saved prices.",
      RatesFailure.configuration => 'Check the Supabase app configuration.',
      RatesFailure.empty => 'No prices have been published yet.',
      RatesFailure.unavailable => 'Could not refresh prices.',
      null => null,
    };
    if (rates == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_refreshing) const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(_refreshing ? 'Loading prices…' : message!,
                  textAlign: TextAlign.center),
              if (!_refreshing)
                TextButton(onPressed: _refresh, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    return RatesView(
      rates: rates,
      metal: widget.metal,
      purityFor: widget.purityFor,
      onMetalChanged: widget.onMetalChanged,
      onPurityChanged: widget.onPurityChanged,
      onRefresh: _refresh,
      refreshing: _refreshing,
      message: message,
      schedule: widget.schedule,
      markup: widget.markup,
      onEditMarkup: widget.onEditMarkup,
      historyRepository: widget.historyRepository,
      historyRefresh: _historyRefresh,
      onCalculator: widget.onCalculator,
      quantity: _quantities[widget.metal] ?? QuoteQuantity.gram,
      onQuantityChanged: (quantity) =>
          setState(() => _quantities[widget.metal] = quantity),
    );
  }
}
