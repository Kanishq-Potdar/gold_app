import '../domain/check_schedule.dart';
import '../domain/metal.dart';
import '../domain/pricing.dart';

enum HistoryRange {
  week('1 Week', 7),
  month('1 Month', 30);

  const HistoryRange(this.label, this.days);

  final String label;
  final int days;
}

DateTime historyIstDay(DateTime instant) {
  final shifted = instant.toUtc().add(CheckSchedule.istOffset);
  return DateTime.utc(shifted.year, shifted.month, shifted.day);
}

String historyDateLabel(DateTime day) => '${day.day} ${const [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ][day.month - 1]}';

class HistoryWindow {
  HistoryWindow(this.range, DateTime now) : endDay = historyIstDay(now);

  final HistoryRange range;
  final DateTime endDay;

  DateTime get startDay => endDay.subtract(Duration(days: range.days - 1));
  DateTime get fromUtc => startDay.subtract(CheckSchedule.istOffset);
  DateTime get untilUtc =>
      endDay.add(const Duration(days: 1)).subtract(CheckSchedule.istOffset);
}

class HistoryObservation {
  const HistoryObservation(this.observedAt, this.quote);

  final DateTime observedAt;
  final MarketQuote quote;

  DateTime get day => historyIstDay(observedAt);

  double amount(GoldPurity purity) => quote
      .estimate(purity: quote.metal == Metal.gold ? purity : null)
      .referenceInrPerGram;
}

class PriceHistory {
  PriceHistory(this.window, Iterable<HistoryObservation> observations)
      : points = List.unmodifiable(_daily(window, observations));

  final HistoryWindow window;
  final List<HistoryObservation> points;

  String get coverage =>
      '${points.length} of ${window.range.days} calendar days recorded';

  static List<HistoryObservation> _daily(
    HistoryWindow window,
    Iterable<HistoryObservation> observations,
  ) {
    final latest = <DateTime, HistoryObservation>{};
    for (final point in observations) {
      if (point.observedAt.isBefore(window.fromUtc) ||
          !point.observedAt.isBefore(window.untilUtc)) continue;
      final previous = latest[point.day];
      if (previous == null || point.observedAt.isAfter(previous.observedAt)) {
        latest[point.day] = point;
      }
    }
    return latest.values.toList()
      ..sort((a, b) => a.observedAt.compareTo(b.observedAt));
  }
}

abstract interface class PriceHistoryRepository {
  Future<PriceHistory> history(Metal metal, HistoryRange range);
}
