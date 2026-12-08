import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// Logo de DR Music Free: la nota musical del escritorio sobre el degradado azul.
/// Mismo dibujo que el ícono de Android (tool/make_icons.py).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: AppColors.logoGradient,
          borderRadius: BorderRadius.circular(size * .22),
        ),
        child: const CustomPaint(painter: LogoNotePainter()),
      );
}

/// La nota del logo, centrada y al 68 % del cuadro (también se usa como carátula por defecto).
class LogoNotePainter extends CustomPainter {
  const LogoNotePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Rejilla de 24: la nota ocupa el 68 % y su centro está en (13, 11.5).
    final k = size.width * .68 / 24;
    final o = Offset(size.width / 2 - 13 * k, size.height / 2 - 11.5 * k);
    Offset p(double x, double y) => o + Offset(x * k, y * k);
    final white = Paint()..color = Colors.white;
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final a = p(9, 18), b = p(9, 6), c = p(20, 4), d = p(20, 16);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..lineTo(d.dx, d.dy),
      stroke,
    );
    canvas.drawCircle(p(6, 18), 3.2 * k, white);
    canvas.drawCircle(p(17, 16), 3.2 * k, white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
