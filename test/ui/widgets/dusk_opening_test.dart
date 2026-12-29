import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/ui/widgets/dusk_opening.dart';
import 'package:moonfin/ui/widgets/dusk_star.dart';

void main() {
  test('ramps hold still outside their span', () {
    expect(DuskOpeningTimeline.ramp(0, 1, 2), 0);
    expect(DuskOpeningTimeline.ramp(1.5, 1, 2), 0.5);
    expect(DuskOpeningTimeline.ramp(9, 1, 2), 1);
    expect(DuskOpeningTimeline.ease(0), 0);
    expect(DuskOpeningTimeline.ease(1), 1);
  });

  test('the word stands on its baseline within its width', () {
    final bounds = duskWordPath.getBounds();
    expect(bounds.left, greaterThanOrEqualTo(0));
    expect(bounds.right, lessThanOrEqualTo(duskWordWidth));
    expect(bounds.bottom, closeTo(0, 20));
  });

  testWidgets('the star takes only the room it is given', (tester) async {
    await tester.pumpWidget(
      const Center(child: DuskStarPulse(size: 64, spread: 1.5)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getSize(find.byType(DuskStarPulse)), const Size.square(64));
  });
}
