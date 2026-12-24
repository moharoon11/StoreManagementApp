import 'package:intl/intl.dart';

/// Fixed Indian Standard Time offset (`Asia/Kolkata`, UTC+5:30).
const Duration istOffset = Duration(hours: 5, minutes: 30);

/// Holds the detected timezone offset of MySQL `NOW()` on the API server
/// relative to UTC (e.g. `+1h` on MonsterASP.NET CET/UTC+1 hosts).
/// Calibrated using the server's HTTP `Date` header so a wrong phone clock
/// cannot corrupt timestamps.
abstract final class ApiTimeConfig {
  static Duration serverNowOffset = Duration.zero;
  static DateTime? lastServerUtc;

  static void captureHttpDateHeader(String? dateHeader) {
    final raw = dateHeader?.trim() ?? '';
    if (raw.isEmpty) return;
    try {
      lastServerUtc =
          DateFormat("EEE, dd MMM yyyy HH:mm:ss 'GMT'", 'en_US').parseUtc(raw);
    } catch (_) {}
  }

  static void calibrateFromServerNow(dynamic serverNowRaw) {
    final raw = serverNowRaw?.toString().trim() ?? '';
    if (raw.isEmpty) return;
    final hasZone =
        raw.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
    if (hasZone) {
      serverNowOffset = Duration.zero;
      return;
    }
    final parsedAsUtc = DateTime.tryParse('${raw}Z');
    if (parsedAsUtc == null) return;
    final referenceUtc = lastServerUtc ?? DateTime.now().toUtc();
    final diffMinutes = parsedAsUtc.difference(referenceUtc).inMinutes;
    // Round to nearest 15 minutes to absorb request latency.
    final roundedMinutes = ((diffMinutes / 15).round() * 15).clamp(-720, 840);
    serverNowOffset = Duration(minutes: roundedMinutes);
  }
}

/// Returns the current date/time in fixed IST (`UTC+5:30`).
DateTime istNow() {
  final utc = ApiTimeConfig.lastServerUtc ?? DateTime.now().toUtc();
  final wall = utc.add(istOffset);
  return DateTime(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
    wall.millisecond,
  );
}

/// Converts any `DateTime` into fixed IST (`UTC+5:30`) wall-clock components.
DateTime toIstWall(DateTime value) {
  final wall = value.toUtc().add(istOffset);
  return DateTime(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
    wall.millisecond,
  );
}

/// Parses API timestamps into fixed IST (`Asia/Kolkata`, UTC+5:30):
/// - Date-only strings (`yyyy-MM-dd`) are treated as calendar dates.
/// - Timestamps with an explicit timezone (`Z` or `±HH:MM`) are converted
///   from UTC to IST.
/// - Naive timestamps (MySQL `NOW()`) are shifted by `ApiTimeConfig.serverNowOffset`
///   to true UTC and then converted to IST.
DateTime? parseApiDateTime(dynamic value) {
  final raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) return null;

  final isDateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw);
  if (isDateOnly) {
    return DateTime.tryParse(raw);
  }

  final hasZone =
      raw.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
  if (hasZone) {
    final parsed = DateTime.tryParse(raw);
    return parsed == null ? null : toIstWall(parsed);
  }

  final parsedAsUtc = DateTime.tryParse('${raw}Z');
  if (parsedAsUtc == null) return null;
  final trueUtc = parsedAsUtc.subtract(ApiTimeConfig.serverNowOffset);
  return toIstWall(trueUtc);
}

/// Converts an IST calendar start-of-day (`00:00:00 IST`) into true UTC
/// (`...Z`) so `CreatedAt >= @FromDate` matches `UTC_TIMESTAMP()` accurately.
String apiUtcQueryStart(DateTime istDate) =>
    DateTime.utc(istDate.year, istDate.month, istDate.day)
        .subtract(istOffset)
        .toIso8601String();

/// Converts an IST calendar end-of-day (`23:59:59.999 IST`) into true UTC
/// (`...Z`) so `CreatedAt <= @ToDate` matches `UTC_TIMESTAMP()` accurately.
String apiUtcQueryEnd(DateTime istDate) =>
    DateTime.utc(istDate.year, istDate.month, istDate.day, 23, 59, 59, 999)
        .subtract(istOffset)
        .toIso8601String();

/// Formats API timestamps in fixed IST (`dd MMM y, h:mm a`).
String formatPhoneDateTime(dynamic value) {
  if (value is DateTime) {
    return DateFormat('dd MMM y, h:mm a').format(toIstWall(value));
  }

  final raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) return '';

  final dateTime = parseApiDateTime(raw);
  if (dateTime == null) return raw.replaceFirst('T', ' ');

  return DateFormat('dd MMM y, h:mm a').format(dateTime);
}
