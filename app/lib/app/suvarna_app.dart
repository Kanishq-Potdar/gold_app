import 'package:flutter/material.dart';

import '../data/home_rates.dart';
import '../features/home/rates_home.dart';
import 'metal.dart';
import 'suvarna_theme.dart';

class SuvarnaApp extends StatefulWidget {
  const SuvarnaApp({super.key, required this.repository});

  final HomeRatesRepository repository;

  @override
  State<SuvarnaApp> createState() => _SuvarnaAppState();
}

class _SuvarnaAppState extends State<SuvarnaApp> {
  Metal _metal = Metal.gold;
  GoldPurity _purity = GoldPurity.k22;
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Suvarna',
      debugShowCheckedModeBanner: false,
      theme: SuvarnaTheme.forMetal(_metal),
      home: Scaffold(
        appBar: AppBar(
          title: Text(const ["TODAY’S RATE", 'CALCULATOR', 'TOOLS'][_tab]),
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: SuvarnaTheme.maxWidth),
              child: IndexedStack(
                index: _tab,
                children: [
                  RatesHome(
                    repository: widget.repository,
                    metal: _metal,
                    purity: _purity,
                    onMetalChanged: (metal) => setState(() => _metal = metal),
                    onPurityChanged: (purity) =>
                        setState(() => _purity = purity),
                  ),
                  const Center(child: Text('Price Calculator · coming later')),
                  const Center(child: Text('Tools · coming later')),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: SuvarnaTheme.maxWidth - 32),
              child: Container(
                decoration: SuvarnaTheme.panel(radius: SuvarnaTheme.dockRadius),
                clipBehavior: Clip.antiAlias,
                child: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (index) =>
                      setState(() => _tab = index),
                  destinations: const [
                    NavigationDestination(
                        icon: Icon(Icons.home_outlined), label: 'Home'),
                    NavigationDestination(
                      icon: Icon(Icons.calculate_outlined),
                      label: 'Calculator',
                    ),
                    NavigationDestination(
                        icon: Icon(Icons.grid_view), label: 'Tools'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
