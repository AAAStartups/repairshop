import 'package:flutter/material.dart';

class RepairBanner extends StatelessWidget {
  const RepairBanner(
      {super.key, required this.title, required this.subtitle, this.brand});
  final String title, subtitle;
  final Widget? brand;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > 600;
        final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
        final art =
            largeText && !wide ? 0.0 : box.maxWidth * (wide ? 0.36 : .31);
        return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                    colors: [Color(0xff121318), Color(0xff24262d)])),
            child: Stack(alignment: Alignment.centerRight, children: [
              if (art > 0)
                Positioned(
                    right: 0,
                    width: art,
                    top: 0,
                    bottom: 0,
                    child: const CustomPaint(painter: _Assembly())),
              Padding(
                  padding: EdgeInsets.fromLTRB(wide ? 36 : 20, wide ? 34 : 24,
                      art == 0 ? 20 : art, wide ? 34 : 24),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (brand != null) ...[
                          brand!,
                          const SizedBox(height: 18)
                        ],
                        Semantics(
                            header: true,
                            child: Text(title,
                                style: TextStyle(
                                    fontFamily: 'SpaceGrotesk',
                                    fontSize: wide ? 42 : 27,
                                    height: 1.08,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -.9,
                                    color: Colors.white))),
                        const SizedBox(height: 12),
                        Text(subtitle,
                            style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: wide ? 16 : 14,
                                height: 1.45,
                                color: const Color(0xffd4d6dd)))
                      ]))
            ]));
      });
}

class _Assembly extends CustomPainter {
  const _Assembly();
  @override
  void paint(Canvas c, Size s) {
    c.translate(s.width / 2, s.height / 2);
    final scale = (s.width / 170).clamp(0.0, s.height / 215);
    c.scale(scale);
    final p = Paint();
    const orange = Color(0xffff591b);
    for (int i = -12; i <= 12; i++) {
      for (int j = -10; j <= 10; j++) {
        c.drawCircle(Offset(i * 14.0, j * 14.0), 1, p..color = Colors.white24);
      }
    }
    c.rotate(.27);
    void panel(double x, double y, double w, double h, double r, Color color) {
      final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h), Radius.circular(r));
      c.drawRRect(
          rect,
          p
            ..style = PaintingStyle.fill
            ..color = color);
      c.drawRRect(
          rect,
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white54);
    }

    panel(-22, -95, 87, 165, 15, const Color(0xff474851));
    panel(-25, -98, 87, 165, 15, const Color(0xff101116));
    for (final y in [-80.0, -55.0]) {
      c.drawCircle(Offset(43, y), 10, p..color = Colors.white70);
      c.drawCircle(Offset(43, y), 6, p..color = orange);
    }
    panel(-16, -36, 68, 80, 6, const Color(0xff35373c));
    for (int i = 0; i < 4; i++) {
      c.drawLine(Offset(33, 10.0 + i * 6), Offset(46, 10.0 + i * 6),
          p..color = orange);
    }
    panel(-59, -63, 87, 165, 15, orange);
    panel(-63, -67, 87, 165, 15, const Color(0xff18191f));
    final clip = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-59, -63, 79, 157), const Radius.circular(12));
    c.clipRRect(clip);
    for (int i = 0; i < 18; i++) {
      c.drawCircle(
          Offset(22, 80 - i * 3.0),
          42 + i * 2.7,
          p
            ..strokeWidth = 2
            ..color = Color.lerp(orange, const Color(0xffffc498), i / 18)!);
    }
    panel(-34, -57, 28, 6, 3, Colors.black);
  }

  @override
  bool shouldRepaint(_Assembly oldDelegate) => false;
}
