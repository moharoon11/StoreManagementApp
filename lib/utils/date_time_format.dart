import 'package:intl/intl.dart';

/// Formats API timestamps in the same compact 12-hour style used on phones.
String formatPhoneDateTime(dynamic value) {
  final raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) return '';

  final dateTime = DateTime.tryParse(raw);
  if (dateTime == null) return raw.replaceFirst('T', ' ');

  return DateFormat('dd MMM y, h:mm a').format(dateTime);
}
