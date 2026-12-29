import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../preference/user_preferences.dart';

/// One focus position for a row whose focused card grows. Every card's width
/// and the row's scroll come from it, so the two can't pull against each
/// other. It moves on a critically damped spring, so a press in the middle of
/// a move keeps its speed instead of starting over. Holding a direction folds
/// the row back to plain cards until the key comes up.
class RowGlide extends ChangeNotifier {
  RowGlide(this._prefs, {this.soft = false, this.framed = false});

  final UserPreferences _prefs;

  /// Eases into each move as well as out of it, and takes a little longer over
  /// it, for a TV seen from across the room.
  final bool soft;

  /// Holds a frame the size of a grown card at the row's leading edge for as
  /// long as the row has focus. A move changes the card in it and slides the
  /// others past behind it, so the row travels in a straight line. The frame
  /// opens and closes at its own quick pace when focus changes rows.
  final bool framed;

  /// Settles in about a quarter of a second, from a gentle start.
  static const _frameStiffness = 4.74 / 0.25;

  /// How much wider a fully grown card is than the others.
  double growth = 0;

  final _position = _Spring();
  final _open = _Spring();
  final _gap = _Spring();
  final _lit = _Spring();
  int _target = 0;

  /// What the position heads for: the target itself, or on a [soft] glide a
  /// point on its way there.
  double _aim = 0;
  bool _held = false;
  bool _active = false;

  /// How far the card at [index] has grown, from 0 to 1. Only the cards on
  /// either side of the focus position are ever above 0.
  double openness(int index) =>
      _open.value * math.max(0.0, 1 - (index - _position.value).abs());

  /// How many cards [index] is past the focus position. 0 is in the frame.
  double distanceTo(int index) => index - _position.value;

  /// How far the row's grown card or frame has opened, from 0 to 1.
  double get opened => _open.value;

  /// How much of the text under the card at [index] shows. One card's is gone
  /// before the next one's comes in, and a row without focus shows none.
  double textOpacity(int index) {
    final t = (openness(index) * 2 - 1).clamp(0.0, 1.0);
    return _lit.value * t * t * (3 - 2 * t);
  }

  bool get active => _active;

  /// Whether the row has focus. Its card only grows while it does.
  set active(bool value) => _active = value;

  /// Set while a direction key repeats, which folds the row.
  set held(bool value) => _held = value;

  void moveTo(int index) => _target = index;

  void jumpTo(int index) {
    _target = index;
    _aim = index.toDouble();
    _position
      ..value = index.toDouble()
      ..velocity = 0;
  }

  /// Starts over at [index] for a row that was just built. A row that goes
  /// away while it has focus never gets to fold its card.
  void reset(int index) {
    jumpTo(index);
    _active = false;
    _held = false;
    _open
      ..value = 0
      ..velocity = 0;
    _lit
      ..value = 0
      ..velocity = 0;
    _gap
      ..value = 0
      ..velocity = 0;
  }

  /// Takes over from a scroll the row got some other way, such as the mouse
  /// wheel, and eases it out rather than jumping. A frame stays put instead.
  void catchUp(double gap) {
    if (framed) return;
    _gap
      ..value = gap
      ..velocity = 0;
  }

  /// The scroll offset that keeps the focus position at the row's leading
  /// edge. Cards before the focused one are never grown, so they all sit one
  /// [stride] apart.
  double scrollOffset({required double leading, required double stride}) {
    if (framed) return leading + _position.value * stride;
    final index = _position.value.floor();
    final fraction = _position.value - index;
    return leading +
        index * stride +
        fraction * (stride + growth * openness(index)) +
        _gap.value;
  }

  /// Moves the springs on by [dt] seconds and returns whether anything is
  /// still moving.
  bool tick(double dt) {
    final cardSpeed =
        _prefs.get(UserPreferences.modernCardTransitionSpeed).duration;
    final navSpeed = _prefs.get(UserPreferences.navigationAnimationSpeed).duration;
    final settle =
        (cardSpeed > navSpeed ? cardSpeed : navSpeed) * (soft ? 1.8 : 1.5);
    // A critically damped spring is within 5% of its target after
    // 4.74 / stiffness seconds, and after 6.3 / stiffness when its aim eases
    // over at the same rate.
    final stiffness =
        (soft ? 6.3 : 4.74) *
        Duration.microsecondsPerSecond /
        settle.inMicroseconds;
    final openTarget = _active && (framed || !_held) ? 1.0 : 0.0;
    final litTarget = framed && _active ? 1.0 : 0.0;
    final aimLeft = soft ? (_target - _aim) * math.exp(-stiffness * dt) : 0.0;
    _aim = aimLeft.abs() < 1e-3 ? _target.toDouble() : _target - aimLeft;
    _position.step(_aim, stiffness, dt);
    _open.step(
      openTarget,
      cardSpeed == Duration.zero
          ? double.infinity
          : framed
          ? _frameStiffness
          : stiffness,
      dt,
    );
    _gap.step(0, stiffness, dt);
    _lit.step(litTarget, _frameStiffness, dt);
    notifyListeners();
    return !_position.isAt(_target.toDouble()) ||
        !_open.isAt(openTarget) ||
        !_lit.isAt(litTarget) ||
        !_gap.isAt(0);
  }
}

class _Spring {
  double value = 0;
  double velocity = 0;

  bool isAt(double target) => value == target && velocity == 0;

  /// Solves a critically damped spring exactly, so it never overshoots and
  /// keeps its velocity when the target moves.
  void step(double target, double stiffness, double dt) {
    if (stiffness.isInfinite) {
      value = target;
      velocity = 0;
      return;
    }
    final offset = value - target;
    final decay = math.exp(-stiffness * dt);
    final drift = (velocity + stiffness * offset) * dt;
    value = target + (offset + drift) * decay;
    velocity = (velocity - stiffness * drift) * decay;
    if ((value - target).abs() < 1e-4 && velocity.abs() < 1e-3) {
      value = target;
      velocity = 0;
    }
  }
}
