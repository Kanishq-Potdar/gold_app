import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'app/suvarna_app.dart';
import 'data/home_rates.dart';
import 'data/markup_store.dart';
import 'domain/check_schedule.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = SupabaseHomeRates.fromBuildConfig(http.Client());
  runApp(SuvarnaApp(
    repository: repository,
    historyRepository: repository,
    markupStore: MarkupStore.device(),
    schedule: CheckSchedule.fromBuildConfig(),
  ));
}
