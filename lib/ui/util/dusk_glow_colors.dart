import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';

/// The two strongest hues of a picture, brought down to a night sky's
/// darkness. [rgba] is the picture as raw bytes, four to a pixel. Empty for a
/// picture with no color to speak of.
List<Color> duskGlowColors(Uint8List rgba) {
  const bins = 12;
  final weight = List.filled(bins, 0.0);
  final hues = List.filled(bins, 0.0);
  final saturations = List.filled(bins, 0.0);
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    final r = rgba[i] / 255, g = rgba[i + 1] / 255, b = rgba[i + 2] / 255;
    final high = math.max(r, math.max(g, b));
    final low = math.min(r, math.min(g, b));
    final spread = high - low;
    // Whites, grays and blacks have no hue worth showing.
    if (spread < 0.08) continue;
    final double hue;
    if (high == r) {
      hue = 60 * (((g - b) / spread + 6) % 6);
    } else if (high == g) {
      hue = 60 * ((b - r) / spread + 2);
    } else {
      hue = 60 * ((r - g) / spread + 4);
    }
    final bin = (hue ~/ 30) % bins;
    weight[bin] += spread;
    hues[bin] += hue * spread;
    saturations[bin] += spread / (1 - (high + low - 1).abs()) * spread;
  }
  final ranked = [
    for (var i = 0; i < bins; i++)
      if (weight[i] > 0) i,
  ]..sort((a, b) => weight[b].compareTo(weight[a]));
  if (ranked.isEmpty) return const [];

  Color dark(int bin, {double turn = 0}) => HSLColor.fromAHSL(
    1,
    (hues[bin] / weight[bin] + turn) % 360,
    (saturations[bin] / weight[bin]).clamp(0.35, 0.6),
    0.185,
  ).toColor();

  final main = ranked.first;
  // Neighboring hues look like one, so the second has to be further off.
  final other = ranked.skip(1).where((bin) {
    final apart = (bin - main).abs();
    return math.min(apart, bins - apart) > 1 &&
        weight[bin] > weight[main] * 0.06;
  }).firstOrNull;
  return [dark(main), other == null ? dark(main, turn: 25) : dark(other)];
}
