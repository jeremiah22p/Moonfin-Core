import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/ui/util/dusk_glow_colors.dart';
import 'package:moonfin/ui/util/dusk_glow_light.dart';

void main() {
  Uint8List picture(Map<Color, int> pixels) => Uint8List.fromList([
    for (final MapEntry(key: color, value: count) in pixels.entries)
      for (var i = 0; i < count; i++) ...[
        (color.r * 255).round(),
        (color.g * 255).round(),
        (color.b * 255).round(),
        255,
      ],
  ]);

  test('bright pictures still give dark colors, strongest first', () {
    final colors = duskGlowColors(
      picture({
        const Color(0xFFFFFFFF): 50,
        const Color(0xFF40A0FF): 30,
        const Color(0xFFFF6030): 10,
      }),
    );
    expect(colors, hasLength(2));
    final [main, other] = [for (final c in colors) HSLColor.fromColor(c)];
    expect(main.hue, closeTo(210, 5));
    expect(other.hue, closeTo(14, 5));
    expect(main.lightness, closeTo(0.185, 0.02));
    expect(other.lightness, closeTo(0.185, 0.02));
  });

  test('a gray picture leaves the background alone', () {
    expect(duskGlowColors(picture({const Color(0xFF808080): 20})), isEmpty);
  });

  test('the light is gone by the foot of the page', () {
    for (final halo in [true, false]) {
      final pixels = duskGlowPixels(
        const [Color(0xFF13263A), Color(0xFF3A1A13)],
        width: 32,
        height: 18,
        halo: halo,
      );
      int alpha(int x, int y) => pixels[(y * 32 + x) * 4 + 3];
      expect(alpha(16, 6), greaterThan(60));
      for (var x = 0; x < 32; x++) {
        expect(alpha(x, 17), lessThan(6));
        if (!halo) expect(alpha(x, 0), lessThan(10));
      }
    }
  });
}
