import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Dusk look: an evening sky with one warm star over it.
abstract final class DuskSky {
  static const colors = [
    Color(0xFF04060F),
    Color(0xFF0A1030),
    Color(0xFF1E1C48),
    Color(0xFF45305C),
    Color(0xFF5E3D62),
  ];
  static const stops = [0.0, 0.45, 0.74, 0.92, 1.0];

  static const gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: colors,
    stops: stops,
  );

  /// The native launch screen's color, which the sky fades up from.
  static const launch = Color(0xFF070A1C);
}

/// Paints the warm star in a space where its glow is [glowRadius] wide.
class DuskStarBrush {
  static const glowRadius = 150.0;
  static const coreRadius = 10.0;
  static const _coreColor = Color(0xFFFFE6C6);

  final Paint _glow = Paint()
    ..shader = const RadialGradient(
      colors: [
        Color(0xD9FFE2BA),
        Color(0x6BFFC98F),
        Color(0x21F09A7A),
        Color(0x00D9788A),
      ],
      stops: [0, 0.12, 0.42, 1],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: glowRadius));
  final Paint _core = Paint()..isAntiAlias = true;

  void paint(
    Canvas canvas, {
    required Offset center,
    double scale = 1,
    double glow = 1,
    double core = 1,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    if (glow > 0) {
      _glow.color = Colors.white.withValues(alpha: glow.clamp(0.0, 1.0));
      canvas.drawCircle(Offset.zero, glowRadius, _glow);
    }
    if (core > 0) {
      _core.color = _coreColor.withValues(alpha: core.clamp(0.0, 1.0));
      canvas.drawCircle(Offset.zero, coreRadius, _core);
    }
    canvas.restore();
  }
}

/// The star on its own, slowly breathing. Used wherever the app is waiting.
class DuskStarPulse extends StatefulWidget {
  const DuskStarPulse({
    super.key,
    required this.size,
    this.spread = 1,
    this.period = const Duration(milliseconds: 2400),
  });

  final double size;

  /// How far the glow reaches past [size], which is all the layout sees.
  final double spread;
  final Duration period;

  @override
  State<DuskStarPulse> createState() => _DuskStarPulseState();
}

class _DuskStarPulseState extends State<DuskStarPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant DuskStarPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _controller.duration = widget.period;
      _controller.stop();
      _sync();
    }
  }

  void _sync() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _PulsePainter(_controller, widget.spread),
    ),
  );
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.animation, this.spread) : super(repaint: animation);

  final Animation<double> animation;
  final double spread;
  final DuskStarBrush _brush = DuskStarBrush();

  @override
  void paint(Canvas canvas, Size size) {
    // 0 at rest, 1 at its brightest, with no jump where the loop restarts.
    final breath = 0.5 - 0.5 * math.cos(animation.value * 2 * math.pi);
    _brush.paint(
      canvas,
      center: size.center(Offset.zero),
      scale:
          size.shortestSide *
          spread /
          (2 * DuskStarBrush.glowRadius) *
          (0.86 + 0.14 * breath),
      glow: 0.45 + 0.55 * breath,
      core: 0.75 + 0.25 * breath,
    );
  }

  @override
  bool shouldRepaint(_PulsePainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.spread != spread;
}

/// Width of [duskWordPath], whose baseline is y = 0 and whose em is 1000.
const double duskWordWidth = 2008;

/// The word "dusk" as an outline, so the logo needs no font of its own.
final Path duskWordPath = Path()
  ..moveTo(271, 10)
  ..quadraticBezierTo(206, 10, 154, -22)
  ..quadraticBezierTo(102, -54, 71.5, -109.5)
  ..quadraticBezierTo(41, -165, 41, -234)
  ..quadraticBezierTo(41, -304, 71.5, -359.5)
  ..quadraticBezierTo(102, -415, 154, -447.5)
  ..quadraticBezierTo(206, -480, 271, -480)
  ..quadraticBezierTo(324, -480, 367, -459)
  ..quadraticBezierTo(410, -438, 438.5, -399.5)
  ..quadraticBezierTo(467, -361, 472, -309)
  ..lineTo(472, -162)
  ..quadraticBezierTo(466, -111, 438.5, -72.5)
  ..quadraticBezierTo(411, -34, 368, -12)
  ..quadraticBezierTo(325, 10, 271, 10)
  ..close()
  ..moveTo(283, -57)
  ..quadraticBezierTo(332, -57, 369, -79.5)
  ..quadraticBezierTo(406, -102, 427, -142.5)
  ..quadraticBezierTo(448, -183, 448, -235)
  ..quadraticBezierTo(448, -288, 426.5, -328)
  ..quadraticBezierTo(405, -368, 368, -391)
  ..quadraticBezierTo(331, -414, 282, -414)
  ..quadraticBezierTo(233, -414, 195, -391)
  ..quadraticBezierTo(157, -368, 135.5, -327.5)
  ..quadraticBezierTo(114, -287, 114, -235)
  ..quadraticBezierTo(114, -183, 135.5, -142.5)
  ..quadraticBezierTo(157, -102, 195.5, -79.5)
  ..quadraticBezierTo(234, -57, 283, -57)
  ..close()
  ..moveTo(514, 0)
  ..lineTo(444, 0)
  ..lineTo(444, -126)
  ..lineTo(458, -242)
  ..lineTo(444, -355)
  ..lineTo(444, -708)
  ..lineTo(514, -708)
  ..close()
  ..moveTo(842, 10)
  ..quadraticBezierTo(785, 10, 740, -16.5)
  ..quadraticBezierTo(695, -43, 669.5, -89)
  ..quadraticBezierTo(644, -135, 644, -197)
  ..lineTo(644, -470)
  ..lineTo(715, -470)
  ..lineTo(715, -200)
  ..quadraticBezierTo(715, -157, 730.5, -125)
  ..quadraticBezierTo(746, -93, 775, -75)
  ..quadraticBezierTo(804, -57, 842, -57)
  ..quadraticBezierTo(901, -57, 935.5, -96)
  ..quadraticBezierTo(970, -135, 970, -200)
  ..lineTo(970, -470)
  ..lineTo(1040, -470)
  ..lineTo(1040, -197)
  ..quadraticBezierTo(1040, -136, 1015, -89)
  ..quadraticBezierTo(990, -42, 945, -16)
  ..quadraticBezierTo(900, 10, 842, 10)
  ..close()
  ..moveTo(1315, 10)
  ..quadraticBezierTo(1277, 10, 1242, -0.5)
  ..quadraticBezierTo(1207, -11, 1178.5, -30)
  ..quadraticBezierTo(1150, -49, 1129, -75)
  ..lineTo(1174, -121)
  ..quadraticBezierTo(1202, -87, 1237.5, -70.5)
  ..quadraticBezierTo(1273, -54, 1317, -54)
  ..quadraticBezierTo(1364, -54, 1390.5, -72)
  ..quadraticBezierTo(1417, -90, 1417, -122)
  ..quadraticBezierTo(1417, -152, 1398, -169)
  ..quadraticBezierTo(1379, -186, 1349.5, -196)
  ..quadraticBezierTo(1320, -206, 1287, -215.5)
  ..quadraticBezierTo(1254, -225, 1224, -239.5)
  ..quadraticBezierTo(1194, -254, 1175.5, -280)
  ..quadraticBezierTo(1157, -306, 1157, -348)
  ..quadraticBezierTo(1157, -388, 1176.5, -417.5)
  ..quadraticBezierTo(1196, -447, 1232.5, -463.5)
  ..quadraticBezierTo(1269, -480, 1319, -480)
  ..quadraticBezierTo(1372, -480, 1415, -461)
  ..quadraticBezierTo(1458, -442, 1484, -405)
  ..lineTo(1439, -360)
  ..quadraticBezierTo(1418, -387, 1386.5, -401.5)
  ..quadraticBezierTo(1355, -416, 1316, -416)
  ..quadraticBezierTo(1271, -416, 1247.5, -398.5)
  ..quadraticBezierTo(1224, -381, 1224, -353)
  ..quadraticBezierTo(1224, -326, 1243, -310.5)
  ..quadraticBezierTo(1262, -295, 1291.5, -285.5)
  ..quadraticBezierTo(1321, -276, 1354, -266.5)
  ..quadraticBezierTo(1387, -257, 1417, -241.5)
  ..quadraticBezierTo(1447, -226, 1465.5, -199.5)
  ..quadraticBezierTo(1484, -173, 1484, -128)
  ..quadraticBezierTo(1484, -65, 1438.5, -27.5)
  ..quadraticBezierTo(1393, 10, 1315, 10)
  ..close()
  ..moveTo(1898, 0)
  ..lineTo(1658, -241)
  ..lineTo(1894, -470)
  ..lineTo(1981, -470)
  ..lineTo(1724, -223)
  ..lineTo(1727, -263)
  ..lineTo(1991, 0)
  ..close()
  ..moveTo(1595, 0)
  ..lineTo(1595, -708)
  ..lineTo(1665, -708)
  ..lineTo(1665, 0)
  ..close();

/// Faint stars behind everything, on the opening's 1280 by 720 stage.
const List<Offset> duskFieldStars = [
  Offset(1099, 41),
  Offset(967, 267),
  Offset(120, 172),
  Offset(245, 392),
  Offset(222, 599),
  Offset(524, 25),
  Offset(925, 141),
  Offset(284, 13),
  Offset(24, 226),
  Offset(354, 308),
  Offset(1118, 221),
  Offset(386, 213),
  Offset(58, 381),
  Offset(863, 181),
  Offset(147, 351),
  Offset(631, 629),
  Offset(1214, 15),
  Offset(1234, 358),
  Offset(998, 335),
  Offset(392, 504),
  Offset(981, 192),
  Offset(130, 274),
  Offset(841, 30),
  Offset(1138, 440),
  Offset(941, 59),
  Offset(257, 263),
  Offset(1063, 375),
  Offset(619, 49),
  Offset(440, 360),
  Offset(1064, 637),
  Offset(344, 61),
  Offset(128, 45),
  Offset(438, 145),
  Offset(1169, 147),
  Offset(134, 442),
  Offset(1159, 299),
  Offset(379, 606),
  Offset(37, 497),
  Offset(935, 385),
  Offset(304, 554),
];
