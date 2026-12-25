import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Vector-sharp Fixilex brand monogram mark matching the Industrial Hardware Studio palette.
typedef FixilexLogoMark = KaptonLogoMark;
typedef FixilexWordmark = KaptonWordmark;

class KaptonLogoMark extends StatelessWidget {
  final double size;
  final String? badge; // e.g. 'PRO' or 'OPS'
  final bool showBorder;

  const KaptonLogoMark({
    super.key,
    this.size = 44,
    this.badge,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.22;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              gradient: const RadialGradient(
                center: Alignment(0, -0.25),
                radius: 0.9,
                colors: [Color(0xFF1A1A20), AppColors.darkBackground],
              ),
              borderRadius: BorderRadius.circular(radius),
              border: showBorder
                  ? Border.all(color: const Color(0xFF282832), width: size >= 80 ? 1.6 : 1.0)
                  : null,
            ),
            child: CustomPaint(
              painter: _KaptonMarkPainter(hasBadge: badge != null),
            ),
          ),
          if (badge != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: size * 0.11,
                  vertical: size * 0.04,
                ),
                decoration: BoxDecoration(
                  color: badge == 'OPS' ? AppColors.white : AppColors.accent,
                  borderRadius: BorderRadius.circular(size * 0.12),
                  border: Border.all(color: AppColors.darkBackground, width: size >= 80 ? 2.5 : 1.5),
                ),
                child: Text(
                  badge!,
                  style: TextStyle(
                    fontFamily: 'SpaceMono',
                    fontSize: (size * 0.17).clamp(8.0, 18.0),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    height: 1.0,
                    color: badge == 'OPS' ? AppColors.darkBackground : AppColors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _KaptonMarkPainter extends CustomPainter {
  final bool hasBadge;

  const _KaptonMarkPainter({required this.hasBadge});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final scale = hasBadge ? 0.56 : 0.60;
    final markW = w * scale;
    final markH = h * scale;
    final dx = (w - markW) / 2 - (hasBadge ? w * 0.02 : 0);
    final dy = (h - markH) / 2 - (hasBadge ? h * 0.03 : 0);

    canvas.save();
    canvas.translate(dx, dy);

    final sx = markW / 564.0;
    final sy = markH / 600.0;
    canvas.scale(sx, sy);

    // Left Carbon-Ceramic White Pillar with 45-degree top chamfer ("F" spine)
    final pillar = Path()
      ..moveTo(84, 0)
      ..lineTo(182, 0)
      ..quadraticBezierTo(206, 0, 206, 24)
      ..lineTo(206, 576)
      ..quadraticBezierTo(206, 600, 182, 600)
      ..lineTo(60, 600)
      ..quadraticBezierTo(36, 600, 36, 576)
      ..lineTo(36, 48)
      ..close();
    canvas.drawPath(pillar, Paint()..color = AppColors.white);

    // Hardware indicator dot
    canvas.drawCircle(const Offset(121, 96), 19, Paint()..color = AppColors.darkBackground);
    canvas.drawCircle(const Offset(121, 96), 7.5, Paint()..color = AppColors.accent);

    // Upper Fixilex Safety Orange crossbar blade
    final upper = Path()
      ..moveTo(244, 0)
      ..lineTo(520, 0)
      ..quadraticBezierTo(544, 0, 532, 22)
      ..lineTo(474, 122)
      ..quadraticBezierTo(464, 140, 442, 140)
      ..lineTo(244, 140)
      ..quadraticBezierTo(224, 140, 224, 120)
      ..lineTo(224, 20)
      ..quadraticBezierTo(224, 0, 244, 0)
      ..close();
    canvas.drawPath(upper, Paint()..color = const Color(0xFFFF5E1A));

    // Middle Fixilex Safety Orange crossbar blade
    final middle = Path()
      ..moveTo(244, 230)
      ..lineTo(444, 230)
      ..quadraticBezierTo(466, 230, 456, 250)
      ..lineTo(402, 346)
      ..quadraticBezierTo(392, 366, 370, 366)
      ..lineTo(244, 366)
      ..quadraticBezierTo(224, 366, 224, 346)
      ..lineTo(224, 250)
      ..quadraticBezierTo(224, 230, 244, 230)
      ..close();
    canvas.drawPath(middle, Paint()..color = AppColors.accent);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _KaptonMarkPainter oldDelegate) =>
      oldDelegate.hasBadge != hasBadge;
}

class KaptonWordmark extends StatelessWidget {
  final String? suffix; // e.g. '.pro' or '.ops'
  final double fontSize;
  final bool dark;

  const KaptonWordmark({
    super.key,
    this.suffix,
    this.fontSize = 20,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: dark ? AppColors.white : AppColors.primary,
        ),
        children: [
          const TextSpan(text: 'Fixi'),
          const TextSpan(
            text: 'lex',
            style: TextStyle(color: AppColors.accent),
          ),
          if (suffix != null)
            TextSpan(
              text: suffix,
              style: TextStyle(
                fontFamily: 'SpaceMono',
                fontSize: fontSize * 0.62,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: dark ? const Color(0xFFA1A1AA) : AppColors.muted,
              ),
            ),
        ],
      ),
    );
  }
}
