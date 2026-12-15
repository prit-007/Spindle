/// Monthly listening summary row for CSV export.
final class MonthlyListeningRow {
  const MonthlyListeningRow({
    required this.month,
    required this.playCount,
    required this.listeningMinutes,
  });

  final String month;
  final int playCount;
  final int listeningMinutes;
}

/// Exports monthly listening play counts and listening time as RFC-4180 CSV.
final class ListeningStatsCsvExporter {
  static String export(List<MonthlyListeningRow> rows) {
    final buf = StringBuffer()..writeln('month,play_count,listening_minutes');
    for (final row in rows) {
      buf.writeln(
        '${_escape(row.month)},${row.playCount},${row.listeningMinutes}',
      );
    }
    return buf.toString();
  }

  static String _escape(String value) {
    final needsQuote =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuote) return value;
    final doubled = value.replaceAll('"', '""');
    return '"$doubled"';
  }
}
