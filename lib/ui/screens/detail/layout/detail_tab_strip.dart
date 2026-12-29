import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../util/focus/dpad_keys.dart';

/// The sections of a details page on a TV, side by side: Episodes, More Like
/// This and so on. The whole strip is one stop for the remote. Left and right
/// change the section as they pass over it, and it's shown right below.
///
/// The open tab only has a line under it. The filled pill is the remote's, so
/// it's gone as soon as focus moves on.
class DetailTabStrip extends StatefulWidget {
  const DetailTabStrip({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    required this.focusNode,
    required this.onUp,
    required this.onDown,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final FocusNode focusNode;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  State<DetailTabStrip> createState() => _DetailTabStripState();
}

class _DetailTabStripState extends State<DetailTabStrip> {
  static const _fade = Duration(milliseconds: 180);

  bool _focused = false;
  List<GlobalKey> _keys = const [];

  @override
  void initState() {
    super.initState();
    _makeKeys();
  }

  @override
  void didUpdateWidget(covariant DetailTabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.labels.length != widget.labels.length) _makeKeys();
    if (oldWidget.selectedIndex != widget.selectedIndex) _revealSelected();
  }

  void _makeKeys() =>
      _keys = [for (var i = 0; i < widget.labels.length; i++) GlobalKey()];

  /// Slides the strip, and only the strip, to a tab past its edge.
  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final i = widget.selectedIndex;
      if (!mounted || i < 0 || i >= _keys.length) return;
      final tab = _keys[i].currentContext;
      final box = tab?.findRenderObject();
      if (tab == null || box == null) return;
      Scrollable.maybeOf(tab, axis: Axis.horizontal)?.position.ensureVisible(
        box,
        alignment: 0.5,
        duration: _fade,
        curve: Curves.easeOut,
      );
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!event.isActionable) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key.isLeftKey || key.isRightKey) {
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final next = widget.selectedIndex + (key.isRightKey != rtl ? 1 : -1);
      if (next >= 0 && next < widget.labels.length) widget.onChanged(next);
      return KeyEventResult.handled;
    }
    if (key.isUpKey) {
      widget.onUp();
      return KeyEventResult.handled;
    }
    if (key.isDownKey || isActivateKey(event)) {
      widget.onDown();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: widget.focusNode,
    onKeyEvent: _onKey,
    onFocusChange: (has) => setState(() => _focused = has),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < widget.labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            KeyedSubtree(key: _keys[i], child: _tab(i)),
          ],
        ],
      ),
    ),
  );

  Widget _tab(int i) {
    final open = i == widget.selectedIndex;
    final held = open && _focused;
    final text = AppColorScheme.onBackground;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onChanged(i),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: _fade,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: held
                  ? AppColorScheme.buttonFocused
                  : AppColorScheme.buttonFocused.withValues(alpha: 0),
              borderRadius: AppRadius.circular(999),
            ),
            child: Text(
              widget.labels[i],
              maxLines: 1,
              style: TextStyle(
                fontSize: 16,
                // One weight throughout, so no tab shifts as the open one
                // changes.
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: held
                    ? AppColorScheme.onButtonFocused
                    : text.withValues(alpha: open ? 1 : 0.55),
              ),
            ),
          ),
          const SizedBox(height: 4),
          AnimatedContainer(
            duration: _fade,
            width: 24,
            height: 3,
            decoration: BoxDecoration(
              color: AppColorScheme.accent.withValues(
                alpha: open && !held ? 1 : 0,
              ),
              borderRadius: AppRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}
