import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../preview/preview_mode.dart';
import '../navigation/app_router.dart';
import '../navigation/destinations.dart';
import 'dusk_star.dart';

/// What the opening shows at one moment. Everything is a plain function of
/// time, so it can be checked without drawing it.
@visibleForTesting
class DuskOpeningTimeline {
  const DuskOpeningTimeline._();

  /// Seconds until the name is up and the opening may move on.
  static const intro = 2.4;

  /// Seconds the flight into the star takes.
  static const zoom = 1.4;

  /// Seconds the light takes to clear once the flight is over.
  static const reveal = 0.7;

  static double ramp(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  static double ease(double u) => u * u * (3 - 2 * u);
}

/// Plays once when the app starts: the evening star comes out, the others
/// follow, "dusk" appears, and the view flies into the star and comes out on
/// whatever the app has loaded behind it.
///
/// It covers the startup page and Home while they load, so it waits on the
/// name for as long as they need and never shows a spinner.
class DuskOpening extends StatefulWidget {
  const DuskOpening({super.key});

  static bool _finished = false;
  static final ValueNotifier<bool> _homeReady = ValueNotifier(false);
  static final ValueNotifier<bool> _dismissed = ValueNotifier(false);

  /// Whether the opening hides the app right now. Home's trailers wait for it,
  /// so nothing is heard before it can be seen. False as soon as the light
  /// starts to clear.
  static final ValueNotifier<bool> covering = ValueNotifier(false);

  /// Whether this launch still has its opening to show.
  static bool get isShowing => !_finished && !kIsWeb && !PreviewMode.active;

  /// Home has something to show, so the opening can fly into it.
  static void homeReady() => _homeReady.value = true;

  /// Something needs an answer right now, such as a PIN, so get out of the way.
  static void dismiss() => _dismissed.value = true;

  @override
  State<DuskOpening> createState() => _DuskOpeningState();
}

class _DuskOpeningState extends State<DuskOpening>
    with SingleTickerProviderStateMixin {
  /// Longest wait for Home's rows once Home is open. After that its own
  /// loading state is more honest than a sky that never ends.
  static const _homeWait = 6.0;

  /// Longest the opening may ever cover the app.
  static const _longest = 30.0;

  late final Ticker _ticker;
  final ValueNotifier<_Moment> _moment = ValueNotifier(const _Moment(0, null));
  Duration _last = Duration.zero;
  double _time = 0;
  double? _homeSince;
  double? _zoomAt;
  bool _hurry = false;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (DuskOpening._dismissed.value) DuskOpening._finished = true;
    if (DuskOpening.isShowing) {
      DuskOpening._dismissed.addListener(_finish);
      FocusManager.instance.addEarlyKeyEventHandler(_onKey);
      DuskOpening.covering.value = true;
      _ticker.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void dispose() {
    DuskOpening._dismissed.removeListener(_finish);
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    _ticker.dispose();
    _moment.dispose();
    DuskOpening.covering.value = false;
    super.dispose();
  }

  /// Presses would reach a Home nobody can see yet, so they stay here and
  /// skip the rest of the intro instead.
  KeyEventResult _onKey(KeyEvent event) {
    if (!DuskOpening.isShowing) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.audioVolumeUp ||
        key == LogicalKeyboardKey.audioVolumeDown ||
        key == LogicalKeyboardKey.audioVolumeMute ||
        key == LogicalKeyboardKey.power) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) _hurry = true;
    return KeyEventResult.handled;
  }

  void _onTick(Duration elapsed) {
    // The first frames of a launch are slow ones. Counting at most a twentieth
    // of a second for each keeps them from skipping part of the opening.
    final step = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _time += math.min(step, 0.05);

    if (_zoomAt == null) {
      final introOver =
          _time >= DuskOpeningTimeline.intro || (_hurry && _time >= 0.4);
      if (introOver && _appIsReady()) {
        if (_still) {
          _finish();
          return;
        }
        _zoomAt = _time;
      }
    } else {
      final flown = _time - _zoomAt!;
      if (flown >= DuskOpeningTimeline.zoom) DuskOpening.covering.value = false;
      if (flown >= DuskOpeningTimeline.zoom + DuskOpeningTimeline.reveal) {
        _finish();
        return;
      }
    }
    _moment.value = _Moment(
      _still ? DuskOpeningTimeline.intro : _time,
      _zoomAt,
    );
  }

  bool _appIsReady() {
    if (_time >= _longest) return true;
    final path = appRouter.routerDelegate.currentConfiguration.uri.path;
    if (path.isEmpty || path == Destinations.startup) return false;
    if (path != Destinations.home) return true;
    final since = _homeSince ??= _time;
    return DuskOpening._homeReady.value || _time - since >= _homeWait;
  }

  void _finish() {
    if (DuskOpening._finished) return;
    DuskOpening._finished = true;
    DuskOpening.covering.value = false;
    _ticker.stop();
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!DuskOpening.isShowing) return const SizedBox.shrink();
    return Semantics(
      label: 'Dusk',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _hurry = true,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _OpeningPainter(_moment),
          ),
        ),
      ),
    );
  }
}

@immutable
class _Moment {
  const _Moment(this.time, this.zoomAt);

  final double time;
  final double? zoomAt;

  @override
  bool operator ==(Object other) =>
      other is _Moment && other.time == time && other.zoomAt == zoomAt;

  @override
  int get hashCode => Object.hash(time, zoomAt);
}

/// One of the stars that follow the first, placed as the Pleiades are.
typedef _Sister = ({Offset at, double size});

class _OpeningPainter extends CustomPainter {
  _OpeningPainter(this.moment) : super(repaint: moment);

  final ValueNotifier<_Moment> moment;

  static const _stage = Size(1280, 720);
  static const _center = Offset(640, 360);
  static const _star = Offset(512, 290);
  static const _nameBaseline = 565.0;
  static const _nameSize = 0.15;

  static const _groupZoom = 4.2;
  static const _fieldZoom = 1.45;
  static const _starZoom = 9.0;

  static const List<_Sister> _sisters = [
    (at: Offset(761, 287), size: 1),
    (at: Offset(670, 179), size: 0.95),
    (at: Offset(622, 356), size: 0.85),
    (at: Offset(729, 138), size: 0.8),
    (at: Offset(769, 212), size: 0.6),
    (at: Offset(664, 101), size: 0.55),
  ];

  /// The point that stays put while the view flies, chosen so that the star
  /// arrives in the middle of the screen.
  static final Offset _pivot =
      (_center - _star * _groupZoom) / (1 - _groupZoom);

  final DuskStarBrush _brush = DuskStarBrush();
  final Paint _dot = Paint()..isAntiAlias = true;
  final Paint _field = Paint()..isAntiAlias = true;
  final Paint _bloom = Paint()
    ..shader = const RadialGradient(
      colors: [Color(0xFFD39A78), Color(0xFF8E5A69), Color(0xFF3B2748)],
      stops: [0, 0.45, 1],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1));

  static double _ramp(double t, double from, double to) =>
      DuskOpeningTimeline.ramp(t, from, to);

  void _paintBloom(Canvas canvas, Size size, double alpha) {
    if (alpha <= 0) return;
    _bloom.color = Colors.white.withValues(alpha: alpha);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width * 0.7, size.height * 0.86);
    canvas.drawRect(const Rect.fromLTRB(-1, -1, 1, 1), _bloom);
    canvas.restore();
  }

  void _scaleAboutPivot(Canvas canvas, double scale) {
    canvas.translate(_pivot.dx, _pivot.dy);
    canvas.scale(scale);
    canvas.translate(-_pivot.dx, -_pivot.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = moment.value.time;
    final zoomAt = moment.value.zoomAt;
    // 0 to 1 is the flight, and past 1 the light clears.
    final z = zoomAt == null ? 0.0 : (t - zoomAt) / DuskOpeningTimeline.zoom;

    if (z >= 1) {
      // The light fills the screen by now, so it is all that has to fade.
      final cleared = _ramp(
        z,
        1,
        1 + DuskOpeningTimeline.reveal / DuskOpeningTimeline.zoom,
      );
      _paintBloom(canvas, size, 1 - DuskOpeningTimeline.ease(cleared));
      return;
    }

    final full = Offset.zero & size;
    final e = DuskOpeningTimeline.ease(z);

    canvas.drawRect(full, Paint()..color = DuskSky.launch);
    final dawn = _ramp(t, 0, 0.5);
    canvas.drawRect(
      full,
      Paint()
        ..shader = DuskSky.gradient.createShader(full)
        ..color = Colors.white.withValues(alpha: dawn),
    );

    canvas.save();
    // A phone held upright sees the middle of the stage, where the name is.
    final scale = size.width < size.height
        ? size.width / 520
        : math.max(size.width / _stage.width, size.height / _stage.height);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-_center.dx, -_center.dy);

    final fieldAlpha =
        0.6 * _ramp(t, 0.9, 2.1) * (1 - _ramp(z, 0.4, 1));
    if (fieldAlpha > 0) {
      canvas.save();
      _scaleAboutPivot(canvas, math.pow(_fieldZoom, e).toDouble());
      _field.color = const Color(0xFFAEBBEA).withValues(alpha: fieldAlpha);
      for (final star in duskFieldStars) {
        canvas.drawCircle(star, 1.2, _field);
      }
      canvas.restore();
    }

    final groupScale = math.pow(_groupZoom, e).toDouble();
    canvas.save();
    _scaleAboutPivot(canvas, groupScale);
    final passing = 1 - _ramp(z, 0.45, 0.95);
    for (var i = 0; i < _sisters.length; i++) {
      final sister = _sisters[i];
      final from = 1.0 + i * 0.14;
      final alpha =
          (0.8 * sister.size + 0.1) * _ramp(t, from, from + 0.6) * passing;
      if (alpha <= 0) continue;
      _dot.color = const Color(0xFFD5DEFF).withValues(alpha: alpha);
      canvas.drawCircle(sister.at, 5.2 * sister.size, _dot);
    }
    final nameAlpha = _ramp(t, 1.05, 1.95) * (1 - _ramp(z, 0.05, 0.45));
    if (nameAlpha > 0) {
      canvas.save();
      canvas.translate(
        _center.dx - duskWordWidth * _nameSize / 2,
        _nameBaseline,
      );
      canvas.scale(_nameSize);
      _dot.color = const Color(0xFFFBF1EA).withValues(alpha: nameAlpha);
      canvas.drawPath(duskWordPath, _dot);
      canvas.restore();
    }
    canvas.restore();

    final bloom = _ramp(z, 0.5, 1);
    canvas.restore();
    _paintBloom(canvas, size, bloom);

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-_center.dx, -_center.dy);
    final appear = DuskOpeningTimeline.ease(_ramp(t, 0.25, 1.15));
    // While the app is still loading, the star breathes instead of a spinner.
    final waited = zoomAt == null ? t - DuskOpeningTimeline.intro : 0.0;
    final breath = waited <= 0
        ? 0.0
        : 0.5 - 0.5 * math.cos(waited * 2 * math.pi / 2.4);
    _brush.paint(
      canvas,
      center: _pivot + (_star - _pivot) * groupScale,
      scale: math.pow(_starZoom, e).toDouble() * (1 + 0.10 * breath),
      // The bloom has the same warm middle, so the glow is gone by the end
      // of the flight without the light changing.
      glow: appear * (1 - _ramp(z, 0.72, 1)),
      core: appear * (1 - DuskOpeningTimeline.ease(_ramp(z, 0.3, 0.86))),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OpeningPainter oldDelegate) =>
      oldDelegate.moment != moment;
}
