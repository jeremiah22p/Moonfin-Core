import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/ui/widgets/clip_fade.dart';

void main() {
  const clip = SizedBox(key: ValueKey('clip'));
  final found = find.byKey(const ValueKey('clip'));

  Future<void> pump(WidgetTester tester, bool shown, {bool cut = false}) =>
      tester.pumpWidget(
        ClipFade(shown: shown, cut: cut, child: shown ? clip : null),
      );
  double opacity(WidgetTester tester) =>
      tester.widget<Opacity>(find.byType(Opacity)).opacity;

  testWidgets('a clip comes up, then holds while it gives way', (tester) async {
    await pump(tester, false);
    expect(found, findsNothing);

    await pump(tester, true);
    expect(opacity(tester), 0);
    await tester.pump(clipFadeIn ~/ 2);
    expect(opacity(tester), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);

    await pump(tester, false);
    await tester.pump(clipFadeOut ~/ 2);
    expect(found, findsOneWidget);
    expect(opacity(tester), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(found, findsNothing);
  });

  testWidgets('a clip whose player is gone goes at once', (tester) async {
    await pump(tester, true);
    await tester.pumpAndSettle();
    await pump(tester, false, cut: true);
    expect(found, findsNothing);
  });
}
