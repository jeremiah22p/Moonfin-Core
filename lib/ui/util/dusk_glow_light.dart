import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Where the light sits on the page: over the banner, a little above center.
const duskGlowCenter = Offset(0.5, 0.36);

/// Mixed into every title's colors, so bright greens and oranges still belong
/// to an evening sky.
const _dusk = Color(0xFF1B1A3E);

double _smooth(double from, double to, double x) {
  final t = ((x - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// Paints the light [colors] throw on the page, as raw premultiplied pixels.
///
/// The [halo] is the wide part, which runs off the top and sides of the page.
/// The rest is the pool of light right around the banner. Both die away to
/// nothing before the foot of the page, so neither has an edge to see, and a
/// little noise keeps such dark fades from showing up as bands.
Uint8List duskGlowPixels(
  List<Color> colors, {
  required int width,
  required int height,
  required bool halo,
}) {
  final [main, other] = [
    for (final color in colors) Color.lerp(color, _dusk, 0.22)!,
  ];
  final random = math.Random(7);
  final pixels = Uint8List(width * height * 4);
  final aspect = width / height;
  double falloff(double x, double y, double cx, double cy, double radius) {
    final dx = (x - cx) * aspect, dy = y - cy;
    return 1 - _smooth(0, radius, math.sqrt(dx * dx + dy * dy));
  }

  var i = 0;
  for (var row = 0; row < height; row++) {
    final y = (row + 0.5) / height;
    final foot = 1 - _smooth(0.4, 1, y);
    for (var column = 0; column < width; column++) {
      final x = (column + 0.5) / width;
      double a, b;
      if (halo) {
        a = (0.3 + 0.7 * falloff(x, y, 0.8, 0.2, 1.3)) * foot;
        b = 0.8 * falloff(x, y, 0.1, 0.45, 1.1) * foot;
      } else {
        // Zero at every side of the page, so it can shrink as it dims.
        a =
            0.55 *
            falloff(x, y, duskGlowCenter.dx, duskGlowCenter.dy, 0.85) *
            _smooth(0, 0.12, x) *
            _smooth(0, 0.12, 1 - x) *
            _smooth(0, 0.12, y) *
            foot;
        b = a * 0.3;
      }
      final alpha = (a + b).clamp(0.0, 0.9);
      final scale = a + b == 0 ? 0.0 : alpha / (a + b);
      final noise = random.nextDouble();
      int level(double m, double o) => ((m * a + o * b) * scale * 255 + noise)
          .floor()
          .clamp(0, (alpha * 255).floor());
      pixels[i++] = level(main.r, other.r);
      pixels[i++] = level(main.g, other.g);
      pixels[i++] = level(main.b, other.b);
      pixels[i++] = (alpha * 255).floor();
    }
  }
  return pixels;
}
