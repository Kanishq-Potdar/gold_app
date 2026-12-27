class CheckSchedule {
  const CheckSchedule({
    this.istMinutes = const [12 * 60 + 15, 17 * 60 + 15],
    this.holidays = ibjaHolidays,
    this.grace = const Duration(minutes: 15),
  });

  static const istOffset = Duration(hours: 5, minutes: 30);
  final List<int> istMinutes;
  final Set<String> holidays;
  final Duration grace;

  static CheckSchedule fromBuildConfig() {
    const extraDates = String.fromEnvironment('IBJA_HOLIDAYS');
    final minutes = [
      const String.fromEnvironment('PRICE_CHECK_AM_IST', defaultValue: '12:15'),
      const String.fromEnvironment('PRICE_CHECK_PM_IST', defaultValue: '17:15'),
    ].map((time) {
      if (!RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(time)) {
        throw FormatException('Expected an IST check time in HH:mm format');
      }
      return int.parse(time.substring(0, 2)) * 60 +
          int.parse(time.substring(3));
    }).toList();
    return CheckSchedule(
      istMinutes: minutes,
      holidays: {
        ...ibjaHolidays,
        ...extraDates.split(',').map((date) => date.trim())
      },
    );
  }

  bool missedCheck(DateTime lastChecked, DateTime now) {
    final cutoff = now.toUtc().subtract(grace).add(istOffset);
    final last = lastChecked.toUtc().add(istOffset);
    var day = DateTime.utc(cutoff.year, cutoff.month, cutoff.day);
    while (day.add(const Duration(days: 1)).isAfter(last)) {
      final calendarDate = day.toIso8601String().substring(0, 10);
      if (day.weekday <= DateTime.friday && !holidays.contains(calendarDate)) {
        for (final minute in istMinutes) {
          if (calendarDate == '2026-11-10' && minute >= 15 * 60) continue;
          final slot = day.add(Duration(minutes: minute));
          if (slot.isAfter(last) && !slot.isAfter(cutoff)) return true;
        }
      }
      day = day.subtract(const Duration(days: 1));
    }
    return false;
  }

  // IBJA's 2026 calendar and 2027 MCX morning-session closures.
  static const ibjaHolidays = {
    '2026-01-15',
    '2026-01-26',
    '2026-03-03',
    '2026-03-26',
    '2026-03-31',
    '2026-04-03',
    '2026-04-14',
    '2026-05-01',
    '2026-05-27',
    '2026-06-26',
    '2026-09-14',
    '2026-10-02',
    '2026-10-20',
    '2026-11-09',
    '2026-11-24',
    '2026-12-25',
    '2027-01-26',
    '2027-03-10',
    '2027-03-22',
    '2027-03-26',
    '2027-04-14',
    '2027-04-15',
    '2027-04-19',
    '2027-05-17',
    '2027-06-16',
    '2027-10-29',
  };
}
