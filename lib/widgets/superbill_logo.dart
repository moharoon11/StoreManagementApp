import 'package:flutter/material.dart';

/// Custom vector brand mark for SuperBill: a rounded squircle badge containing
/// a crisp receipt silhouette accented by an energetic upward growth/bolt line.
class SuperBillLogo extends StatelessWidget {
  const SuperBillLogo({
    super.key,
    this.size = 40,
    this.primaryColor,
    this.secondaryColor,
    this.showShadow = false,
  });

  final double size;
  final Color? primaryColor;
  final Color? secondaryColor;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final primary = primaryColor ?? scheme.primary;
    final secondary = secondaryColor ?? scheme.secondary;
    final deeper = Color.lerp(primary, Colors.black, 0.18) ?? primary;
    final radius = size * 0.27;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, deeper],
        ),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: primary.withValues(alpha: 0.28),
                  blurRadius: size * 0.34,
                  offset: Offset(0, size * 0.14),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        painter: _SuperBillMarkPainter(accentColor: secondary),
      ),
    );
  }
}

class _SuperBillMarkPainter extends CustomPainter {
  const _SuperBillMarkPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Receipt body with a subtle zig-zag bottom edge.
    final receipt = Path()
      ..moveTo(w * 0.28, h * 0.22)
      ..lineTo(w * 0.72, h * 0.22)
      ..quadraticBezierTo(w * 0.76, h * 0.22, w * 0.76, h * 0.27)
      ..lineTo(w * 0.76, h * 0.76)
      ..lineTo(w * 0.66, h * 0.69)
      ..lineTo(w * 0.56, h * 0.76)
      ..lineTo(w * 0.44, h * 0.69)
      ..lineTo(w * 0.34, h * 0.76)
      ..lineTo(w * 0.24, h * 0.69)
      ..lineTo(w * 0.24, h * 0.27)
      ..quadraticBezierTo(w * 0.24, h * 0.22, w * 0.28, h * 0.22)
      ..close();

    canvas.drawPath(
      receipt,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );

    // Top receipt line.
    final linePaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.35, h * 0.36),
      Offset(w * 0.65, h * 0.36),
      linePaint,
    );

    // Energetic upward lightning/growth accent across the receipt.
    final sparkPaint = Paint()
      ..color = accentColor
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final spark = Path()
      ..moveTo(w * 0.34, h * 0.56)
      ..lineTo(w * 0.47, h * 0.46)
      ..lineTo(w * 0.54, h * 0.54)
      ..lineTo(w * 0.66, h * 0.42);
    canvas.drawPath(spark, sparkPaint);
  }

  @override
  bool shouldRepaint(covariant _SuperBillMarkPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
