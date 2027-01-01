import 'package:flutter/material.dart';

import '../data/home_rates.dart';
import '../data/markup_store.dart';
import '../data/price_history.dart';
import '../domain/check_schedule.dart';
import '../domain/pricing.dart';
import '../features/calculator/price_calculator.dart';
import '../features/home/rates_home.dart';
import '../features/history/history_screen.dart';
import '../features/markup/markup_editor.dart';
import '../features/tools/tools_screen.dart';
import 'metal.dart';
import 'suvarna_theme.dart';

class SuvarnaApp extends StatefulWidget {
  const SuvarnaApp({
    super.key,
    required this.repository,
    this.markupStore,
    this.historyRepository,
    this.schedule = const CheckSchedule(),
  });

  final HomeRatesRepository repository;
  final MarkupStore? markupStore;
  final PriceHistoryRepository? historyRepository;
  final CheckSchedule schedule;

  @override
  State<SuvarnaApp> createState() => _SuvarnaAppState();
}

class _SuvarnaAppState extends State<SuvarnaApp> {
  Metal _metal = Metal.gold;
  GoldPurity _purity = GoldPurity.k22;
  int _tab = 0;
  final _pages = PageController();
  HomeRates? _rates;
  final _markups = <Metal, JewellerMarkup?>{};
  bool _markupsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadMarkups();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (_tab == index) return;
    _pages.jumpToPage(index);
  }

  Future<void> _loadMarkups() async {
    final store = widget.markupStore;
    if (store == null) return;
    final saved = await Future.wait(Metal.values.map(store.load));
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < Metal.values.length; i++) {
        _markups[Metal.values[i]] = saved[i];
      }
      _markupsLoaded = true;
    });
  }

  void _editMarkup(BuildContext context) {
    final metal = _metal;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Theme(
        data: SuvarnaTheme.forMetal(metal),
        child: MarkupEditor(
          metal: metal,
          initial: _markups[metal],
          quote: _rates?[metal].quote,
          purity: _purity,
          onSave: (markup) async {
            await widget.markupStore!.save(metal, markup);
            if (mounted) setState(() => _markups[metal] = markup);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isHome = _tab == 0;
    return MaterialApp(
      title: 'Suvarna',
      debugShowCheckedModeBanner: false,
      theme: SuvarnaTheme.forMetal(_metal, homeLayout: isHome),
      home: Builder(
        builder: (context) => Scaffold(
          appBar: isHome
              ? AppBar(title: const Text('TODAY’S RATE'))
              : AppBar(
                  centerTitle: false,
                  titleSpacing: 24,
                  flexibleSpace: SafeArea(
                    child: Center(
                      child: SizedBox(
                        width: SuvarnaTheme.maxWidth,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              'Suvarna',
                              style: TextStyle(
                                fontFamily: SuvarnaTheme.serif,
                                fontSize: 25,
                                fontWeight: FontWeight.w600,
                                color: SuvarnaTheme.colors(_metal).foreground,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          body: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: SuvarnaTheme.maxWidth),
                child: PageView(
                  controller: _pages,
                  onPageChanged: (index) {
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() => _tab = index);
                  },
                  children: [
                    _KeptTab(
                        child: Builder(
                            builder: (context) => RatesHome(
                                  repository: widget.repository,
                                  metal: _metal,
                                  purity: _purity,
                                  onMetalChanged: (metal) =>
                                      setState(() => _metal = metal),
                                  onPurityChanged: (purity) =>
                                      setState(() => _purity = purity),
                                  onRatesChanged: (rates) =>
                                      setState(() => _rates = rates),
                                  schedule: widget.schedule,
                                  markup: _markups[_metal],
                                  historyRepository: widget.historyRepository,
                                  onCalculator: () => _goTo(1),
                                  onEditMarkup: _markupsLoaded
                                      ? () => _editMarkup(context)
                                      : null,
                                ))),
                    _KeptTab(
                        child: PriceCalculator(
                      rates: _rates,
                      metal: _metal,
                      purity: _purity,
                      markup: _markups[_metal],
                      schedule: widget.schedule,
                      keyboardVisible:
                          MediaQuery.viewInsetsOf(context).bottom > 0,
                      onMetalChanged: (metal) => setState(() => _metal = metal),
                      onPurityChanged: (purity) =>
                          setState(() => _purity = purity),
                    )),
                    _KeptTab(
                        child: Builder(
                            builder: (context) => ToolsScreen(
                                  onCalculator: () => _goTo(1),
                                  onHistory: widget.historyRepository == null
                                      ? null
                                      : (metal) => HistoryScreen.open(context,
                                          repository: widget.historyRepository!,
                                          metal: metal,
                                          purity: _purity),
                                ))),
                  ],
                ),
              ),
            ),
          ),
          bottomNavigationBar: Builder(
            builder: (context) {
              if (MediaQuery.viewInsetsOf(context).bottom > 0) {
                return const SizedBox.shrink();
              }
              return SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: SuvarnaTheme.maxWidth),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        border:
                            Border(top: BorderSide(color: SuvarnaTheme.border)),
                      ),
                      child: Row(
                        children: [
                          for (final (index, label)
                              in const ['Home', 'Calculator', 'Tools'].indexed)
                            Expanded(
                              child: Semantics(
                                selected: _tab == index,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 52),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10, horizontal: 2),
                                    foregroundColor: _tab == index
                                        ? Theme.of(context).colorScheme.primary
                                        : SuvarnaTheme.muted,
                                  ),
                                  onPressed: () => _goTo(index),
                                  child: Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: _tab == index
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      decoration: _tab == index
                                          ? TextDecoration.underline
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _KeptTab extends StatefulWidget {
  const _KeptTab({required this.child});

  final Widget child;

  @override
  State<_KeptTab> createState() => _KeptTabState();
}

class _KeptTabState extends State<_KeptTab>
    with AutomaticKeepAliveClientMixin<_KeptTab> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
