import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../util/dusk_glow_colors.dart';
import '../util/dusk_glow_light.dart';
import 'media_bar.dart';
import 'offline_aware_image.dart';

/// Dark light behind the page in the colors of the banner's current title. It
/// melts into the plain background around the banner, and once a row has focus
/// it goes out the way a lamp does: the far light first, then the pool around
/// the banner, drawing in as it dims.
class DuskGlow extends StatefulWidget {
  const DuskGlow({super.key, required this.focusedRow});

  /// The row with focus, or null while the banner or the menu has it.
  final ValueListenable<int?> focusedRow;

  @override
  State<DuskGlow> createState() => _DuskGlowState();
}

class _DuskGlowState extends State<DuskGlow> with TickerProviderStateMixin {
  /// Rides out the moment focus is nowhere on its way from row to row.
  static const _beforeLighting = Duration(milliseconds: 120);

  /// Long enough for the banner's own request for the picture to be the one
  /// that downloads it.
  static const _beforeReading = Duration(milliseconds: 350);
  static const _width = 160;
  static const _height = 90;
  static final _colorsByUrl = <String, List<Color>>{};

  /// How brightly it's lit, from out to full.
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    reverseDuration: const Duration(milliseconds: 1500),
  );

  /// From one title's light to the next one's.
  late final _swap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  )..addStatusListener(_onSwapStatus);

  Timer? _lightTimer;
  Timer? _readTimer;
  _Light? _last;
  _Light? _now;
  String? _nowUrl;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    MediaBar.featuredSlide.addListener(_update);
    widget.focusedRow.addListener(_update);
    _update();
  }

  @override
  void didUpdateWidget(covariant DuskGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.focusedRow, widget.focusedRow)) return;
    oldWidget.focusedRow.removeListener(_update);
    widget.focusedRow.addListener(_update);
    _update();
  }

  @override
  void dispose() {
    MediaBar.featuredSlide.removeListener(_update);
    widget.focusedRow.removeListener(_update);
    _lightTimer?.cancel();
    _readTimer?.cancel();
    _light.dispose();
    _swap.dispose();
    _last?.dispose();
    _now?.dispose();
    super.dispose();
  }

  void _update() {
    _lightTimer?.cancel();
    if (widget.focusedRow.value != null) {
      _light.reverse();
      return;
    }
    _lightTimer = Timer(_beforeLighting, _light.forward);

    final url = MediaBar.featuredSlide.value?.artUrl();
    if (url == null || url == _nowUrl) return;
    _nowUrl = url;
    final request = ++_request;
    _readTimer?.cancel();
    _readTimer = Timer(_beforeReading, () async {
      final colors = _colorsByUrl[url] ?? await _colorsOf(url);
      if (!mounted || request != _request) return;
      final next = colors.isEmpty ? null : await _Light.of(colors);
      if (!mounted || request != _request) {
        next?.dispose();
        return;
      }
      setState(() {
        _last?.dispose();
        _last = _now;
        _now = next;
      });
      _swap.forward(from: 0);
    });
  }

  void _onSwapStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _last == null) return;
    setState(() {
      _last?.dispose();
      _last = null;
    });
  }

  Future<List<Color>> _colorsOf(String url) async {
    final done = Completer<ui.Image?>();
    final stream = ResizeImage(
      offlineAwareImageProvider(url),
      width: 64,
    ).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        if (!done.isCompleted) done.complete(info.image.clone());
        info.dispose();
      },
      onError: (_, _) {
        if (!done.isCompleted) done.complete(null);
      },
    );
    stream.addListener(listener);
    final image = await done.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => null,
    );
    stream.removeListener(listener);
    if (image == null) return const [];
    try {
      final bytes = await image.toByteData();
      if (bytes == null) return const [];
      return _colorsByUrl[url] = duskGlowColors(bytes.buffer.asUint8List());
    } catch (_) {
      return const [];
    } finally {
      image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _GlowPainter(_last, _now, light: _light, swap: _swap),
      ),
    ),
  );
}

/// One title's light, drawn once and small. A TV's GPU stretches a picture
/// over the screen far faster than it works out gradients.
class _Light {
  _Light(this.halo, this.pool);

  final ui.Image halo;
  final ui.Image pool;

  static Future<_Light> of(List<Color> colors) async {
    Future<ui.Image> bake({required bool halo}) {
      final done = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        duskGlowPixels(
          colors,
          width: _DuskGlowState._width,
          height: _DuskGlowState._height,
          halo: halo,
        ),
        _DuskGlowState._width,
        _DuskGlowState._height,
        ui.PixelFormat.rgba8888,
        done.complete,
      );
      return done.future;
    }

    return _Light(await bake(halo: true), await bake(halo: false));
  }

  void dispose() {
    halo.dispose();
    pool.dispose();
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.last, this.now, {required this.light, required this.swap})
    : super(repaint: Listenable.merge([light, swap]));

  final _Light? last;
  final _Light? now;
  final Animation<double> light;
  final Animation<double> swap;

  @override
  void paint(Canvas canvas, Size size) {
    final level = light.value;
    if (level <= 0) return;
    final halo = const Interval(0.35, 1, curve: Curves.easeInOut)
        .transform(level);
    final pool = const Interval(0, 0.8, curve: Curves.easeInOut)
        .transform(level);
    final reach = 0.7 + 0.3 * Curves.easeOut.transform(level);
    final center = Offset(
      duskGlowCenter.dx * size.width,
      duskGlowCenter.dy * size.height,
    );
    final page = Offset.zero & size;
    final drawnIn = Rect.fromLTRB(
      center.dx * (1 - reach),
      center.dy * (1 - reach),
      center.dx + (size.width - center.dx) * reach,
      center.dy + (size.height - center.dy) * reach,
    );
    void draw(ui.Image image, Rect to, double opacity) {
      if (opacity <= 0) return;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        to,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, opacity)
          ..filterQuality = FilterQuality.medium,
      );
    }

    final t = Curves.easeInOut.transform(swap.value);
    for (final (title, share) in [(last, 1 - t), (now, t)]) {
      if (title == null) continue;
      draw(title.halo, page, halo * share);
      draw(title.pool, drawnIn, pool * share);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) =>
      oldDelegate.last != last || oldDelegate.now != now;
}
