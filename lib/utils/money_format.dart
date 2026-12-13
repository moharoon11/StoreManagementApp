/// Formats displayed money with two decimal places only when cents are needed.
String formatMoney(num value) {
  final fixed = value.toDouble().toStringAsFixed(2);
  return fixed.endsWith('.00') ? fixed.substring(0, fixed.length - 3) : fixed;
}
