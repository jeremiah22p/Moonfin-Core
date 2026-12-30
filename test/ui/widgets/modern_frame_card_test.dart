import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/ui/widgets/focus/hub_focus_memory.dart';
import 'package:moonfin/ui/widgets/focus/locked_focus_row.dart';
import 'package:moonfin/ui/widgets/focus/row_glide.dart';
import 'package:moonfin/ui/widgets/modern_row.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _poster = 40.0;
const _frame = 120.0;
const _gap = 10.0;

void main() {
  testWidgets('the frame holds still while the cards move behind it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    final glide = RowGlide(UserPreferences(store), soft: true, framed: true)
      ..growth = _frame - _poster;
    addTearDown(glide.dispose);
    final node = FocusNode();
    addTearDown(node.dispose);
    HubFocusMemory.set('frame', 0);
    tester.view.physicalSize = const Size(400, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: LockedFocusRow<int>(
            items: List.generate(12, (i) => i),
            hubKey: 'frame',
            itemExtent: _poster,
            itemSpacing: _gap,
            height: 60,
            focusNode: node,
            clipBehavior: Clip.none,
            glide: glide,
            itemBuilder: (context, item, index, _) => ModernFrameCard(
              glide: glide,
              index: index,
              posterWidth: _poster,
              frameWidth: _frame,
              imageHeight: 60,
              itemSpacing: _gap,
              poster: (_) => SizedBox(key: ValueKey('poster-$index')),
              framed: (_, _, _) => SizedBox(key: ValueKey('frame-$index')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Finder framed(int index) => find.byKey(ValueKey('frame-$index'));
    Rect rect(String key) => tester.getRect(find.byKey(ValueKey(key)));

    // Without focus the row is all posters.
    expect(framed(0), findsNothing);
    expect(rect('poster-1').left, _poster + _gap);
    node.requestFocus();
    // The wide card is uncovered at its full width rather than resized.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 60));
    expect(rect('frame-0').width, _frame);
    expect(rect('poster-1').left, lessThan(_frame + _gap));
    await tester.pumpAndSettle();
    expect(rect('frame-0'), const Rect.fromLTWH(0, 0, _frame, 60));
    expect(rect('poster-1').left, _frame + _gap);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    var last = rect('poster-2').left;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      for (final index in [0, 1]) {
        if (framed(index).evaluate().isEmpty) continue;
        expect(rect('frame-$index').left, moreOrLessEquals(0, epsilon: 0.01));
        expect(rect('frame-$index').width, _frame);
      }
      // The row only ever travels one way.
      expect(rect('poster-2').left, lessThanOrEqualTo(last));
      last = rect('poster-2').left;
    }
    await tester.pumpAndSettle();
    expect(framed(0), findsNothing);
    expect(rect('frame-1'), const Rect.fromLTWH(0, 0, _frame, 60));
    expect(rect('poster-2').left, _frame + _gap);
  });
}
