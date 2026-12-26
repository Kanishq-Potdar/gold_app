import 'package:flutter/material.dart';

import '../features/home/rates_preview.dart';
import 'metal.dart';

class SuvarnaApp extends StatefulWidget {
  const SuvarnaApp({super.key});

  @override
  State<SuvarnaApp> createState() => _SuvarnaAppState();
}

class _SuvarnaAppState extends State<SuvarnaApp> {
  Metal _metal = Metal.gold;
  GoldPurity _purity = GoldPurity.k22;
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: _metal.accent).copyWith(
      primary: _metal.accent,
      secondaryContainer: _metal.tint,
      onSecondaryContainer: const Color(0xFF1F1B16),
    );

    return MaterialApp(
      title: 'Suvarna',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFFAF7F0),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFAF7F0),
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Color(0xFF1F1B16),
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
      ),
      home: Scaffold(
        appBar: AppBar(
          title: Text(const ["TODAY’S RATE", 'CALCULATOR', 'TOOLS'][_tab]),
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: switch (_tab) {
                0 => RatesPreview(
                  metal: _metal,
                  purity: _purity,
                  onMetalChanged: (metal) => setState(() => _metal = metal),
                  onPurityChanged: (purity) => setState(() => _purity = purity),
                ),
                1 => const Center(child: Text('Price Calculator · coming later')),
                _ => const Center(child: Text('Tools · coming later')),
              },
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          backgroundColor: Colors.white,
          indicatorColor: _metal.tint,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
            NavigationDestination(
              icon: Icon(Icons.calculate_outlined),
              label: 'Calculator',
            ),
            NavigationDestination(icon: Icon(Icons.grid_view), label: 'Tools'),
          ],
        ),
      ),
    );
  }
}
