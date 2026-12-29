import 'package:flutter/material.dart';

/// How long a clip takes to come up over the picture it stands in for, and to
/// give way to it again.
const clipFadeIn = Duration(milliseconds: 900);
const clipFadeOut = Duration(milliseconds: 500);

/// The player has nothing to show for its first frames, so a clip starts
/// coming up just after it does.
const Curve clipFadeInCurve = Interval(0.15, 1, curve: Curves.easeInOut);

/// Fades [child] in while [shown], and back out holding the last one it was
/// given. [cut] takes it away at once, for a player that's already gone.
class ClipFade extends StatefulWidget {
  const ClipFade({
    super.key,
    required this.shown,
    required this.child,
    this.cut = false,
  });

  final bool shown;
  final bool cut;
  final Widget? child;

  @override
  State<ClipFade> createState() => _ClipFadeState();
}

class _ClipFadeState extends State<ClipFade>
    with SingleTickerProviderStateMixin {
  // Only the cards that play a clip ever need one.
  AnimationController? _fade;
  Widget? _clip;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(covariant ClipFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  void _follow() {
    if (widget.shown && widget.child != null) {
      _clip = widget.child;
      final fade = _fade ??= AnimationController(
        vsync: this,
        duration: clipFadeIn,
        reverseDuration: clipFadeOut,
      )..addStatusListener(_onStatus);
      if (!fade.isForwardOrCompleted) fade.forward();
      return;
    }
    final fade = _fade;
    if (fade == null || fade.isDismissed) return;
    if (widget.cut) {
      fade.value = 0;
      _clip = null;
    } else if (fade.isForwardOrCompleted) {
      fade.reverse();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || _clip == null) return;
    _clip = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _fade?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = _fade;
    final clip = _clip;
    if (fade == null || clip == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: fade,
      builder: (context, child) => Opacity(
        opacity: fade.status == AnimationStatus.reverse
            ? Curves.easeInOut.transform(fade.value)
            : clipFadeInCurve.transform(fade.value),
        child: child,
      ),
      child: clip,
    );
  }
}
