import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'app/suvarna_app.dart';
import 'data/home_rates.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
      SuvarnaApp(repository: SupabaseHomeRates.fromBuildConfig(http.Client())));
}
