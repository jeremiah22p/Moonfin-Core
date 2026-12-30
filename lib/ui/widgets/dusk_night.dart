import 'package:flutter/material.dart';

import 'dusk_star.dart';

/// The colors Dusk's own screens are painted in on a TV.
abstract final class DuskNight {
  /// Quieter than the opening's sky, since text sits on this one.
  static const sky = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF05070F),
      Color(0xFF0A0E26),
      Color(0xFF171638),
      Color(0xFF2B2145),
    ],
    stops: [0, 0.45, 0.8, 1],
  );

  /// Lists and boxes laid over the sky.
  static const panel = Color(0xFF0E1229);

  /// Whatever opens over a panel.
  static const raised = Color(0xFF171B3A);
  static const line = Color(0x1FFFFFFF);

  /// The star's warm white.
  static const warm = Color(0xFFFFE6C6);
}

/// The evening sky with a few faint stars and, at [star], the warm one.
class DuskNightSky extends StatelessWidget {
  const DuskNightSky({super.key, this.child, this.star, this.starSize = 150});

  final Widget? child;

  /// Where the warm star hangs, as a share of the width and height.
  final Offset? star;

  /// How wide its glow is.
  final double starSize;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: DuskNight.sky),
    child: CustomPaint(painter: _SkyPainter(star, starSize), child: child),
  );
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter(this.star, this.starSize);

  final Offset? star;
  final double starSize;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..isAntiAlias = true;
    for (final (i, at) in duskFieldStars.indexed) {
      final y = at.dy / 720;
      // They thin out toward the lighter foot of the sky.
      dot.color = Colors.white.withValues(
        alpha: (i.isEven ? 0.34 : 0.2) * (1 - 0.8 * y),
      );
      canvas.drawCircle(
        Offset(at.dx / 1280 * size.width, y * size.height),
        i % 3 == 0 ? 0.9 : 0.6,
        dot,
      );
    }
    final star = this.star;
    if (star == null) return;
    DuskStarBrush().paint(
      canvas,
      center: Offset(star.dx * size.width, star.dy * size.height),
      scale: starSize / (2 * DuskStarBrush.glowRadius),
    );
  }

  @override
  bool shouldRepaint(_SkyPainter oldDelegate) =>
      oldDelegate.star != star || oldDelegate.starSize != starSize;
}

/// The warm star at the size of a letter, to go beside a heading.
class DuskHeadingStar extends StatelessWidget {
  const DuskHeadingStar({super.key, this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: const _HeadingStarPainter(),
  );
}

class _HeadingStarPainter extends CustomPainter {
  const _HeadingStarPainter();

  @override
  void paint(Canvas canvas, Size size) => DuskStarBrush().paint(
    canvas,
    center: size.center(Offset.zero),
    // Its glow spills well past the box, which only holds the star.
    scale: size.shortestSide / (3 * DuskStarBrush.coreRadius),
    glow: 0.8,
  );

  @override
  bool shouldRepaint(_HeadingStarPainter oldDelegate) => false;
}
