import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'shapes.dart';

/// Particle state. Each particle is a spring chasing its target point, so a new
/// target can be set at any instant and motion continues from the current
/// position and velocity (nothing is ever locked out or restarted).
class Field extends ChangeNotifier {
  static const double _camZ = 6;
  static final List<Paint> _paints = _mkPaints();

  final Float32List _x = Float32List(kCount * 3), _v = Float32List(kCount * 3);
  final Float32List _k = Float32List(kCount), _c = Float32List(kCount);
  final Float32List _sx = Float32List(kCount), _sy = Float32List(kCount), _out = Float32List(kCount * 2);
  final Uint16List _idx = Uint16List(kCount);
  final Int32List _cnt = Int32List(kBuckets * 2), _pos = Int32List(kBuckets * 2), _start = Int32List(kBuckets * 2 + 1);
  final math.Random _rng = math.Random(3);

  late Shape target;
  double yaw = 0, yawVel = .18, autoVel = .18, tilt = -.12, blow = 0, blowTarget = 0;
  bool dragging = false;
  Offset? ptr;

  Field(Shape first) {
    target = first;
    for (var i = 0; i < kCount * 3; i++) { _x[i] = (_rng.nextDouble() - .5) * 8; }
    for (var i = 0; i < kCount; i++) {
      _k[i] = 30 + _rng.nextDouble() * 50;
      _c[i] = 2 * math.sqrt(_k[i]) * .7; // slightly under-damped: soft settle
    }
  }

  void setTarget(Shape s, {bool kick = true}) {
    target = s;
    if (kick) {
      for (var i = 0; i < kCount * 3; i++) { _v[i] += (_rng.nextDouble() - .5) * 3; }
    }
  }

  void update(double dt) {
    dt = dt.clamp(0.0, .033).toDouble();
    final tp = target.p;
    for (var i = 0; i < kCount; i++) {
      final k = _k[i], c = _c[i], j = i * 3;
      for (var d = 0; d < 3; d++) {
        _v[j + d] += ((tp[j + d] - _x[j + d]) * k - _v[j + d] * c) * dt;
        _x[j + d] += _v[j + d] * dt;
      }
    }
    yaw += yawVel * dt;
    if (!dragging) yawVel += (autoVel - yawVel) * (1 - math.exp(-dt * 1.2)); // momentum eases back
    blow += (blowTarget - blow) * (1 - math.exp(-dt * 8));
    notifyListeners();
  }

  void render(Canvas canvas, Size size) {
    final unit = math.min(size.height * .7 / 4.4, size.width * .9 / 3.2);
    final cx = size.width / 2, cy = size.height * .46;
    final cyaw = math.cos(yaw), syaw = math.sin(yaw), ct = math.cos(tilt), st = math.sin(tilt);
    final p = ptr;
    final rad = unit * (.8 + blow * 1.5), push = unit * .12 * (1 + blow * 3);
    final codes = target.c;
    _cnt.fillRange(0, _cnt.length, 0);
    for (var i = 0; i < kCount; i++) {
      final j = i * 3, px = _x[j], py = _x[j + 1], pz = _x[j + 2];
      final xr = px * cyaw + pz * syaw, zr = -px * syaw + pz * cyaw;
      final y2 = py * ct - zr * st, z2 = py * st + zr * ct;
      final s = _camZ / (_camZ - z2) * unit;
      var sx = cx + xr * s, sy = cy - (y2 + .2) * s;
      if (p != null) {
        final dx = sx - p.dx, dy = sy - p.dy, d2 = dx * dx + dy * dy;
        if (d2 < rad * rad * 9) {
          final f = math.exp(-d2 / (rad * rad)) * push, d = math.sqrt(d2) + 1;
          sx += dx / d * f; sy += dy / d * f;
        }
      }
      final b = codes[i] * 2 + (z2 > 0 ? 1 : 0);
      _sx[i] = sx; _sy[i] = sy; _idx[i] = b; _cnt[b]++;
    }
    var run = 0;
    for (var b = 0; b < _cnt.length; b++) { _start[b] = run; _pos[b] = run; run += _cnt[b]; }
    _start[_cnt.length] = run;
    for (var i = 0; i < kCount; i++) {
      final o = _pos[_idx[i]]++ * 2;
      _out[o] = _sx[i]; _out[o + 1] = _sy[i];
    }
    for (var b = 0; b < _cnt.length; b++) {
      if (_cnt[b] == 0) continue;
      canvas.drawRawPoints(PointMode.points, Float32List.sublistView(_out, _start[b] * 2, (_start[b] + _cnt[b]) * 2), _paints[b]);
    }
  }

  static List<Paint> _mkPaints() => List.generate(kBuckets * 2, (b) {
        final code = b ~/ 2, near = b.isOdd;
        final qb = code % kB, qg = (code ~/ kB) % kG, qr = code ~/ (kB * kG);
        return Paint()
          ..color = Color.fromRGBO(((qr + .5) / kR * 255).round(), ((qg + .5) / kG * 255).round(),
              ((qb + .5) / kB * 255).round(), near ? .95 : .6)
          ..strokeWidth = near ? 3.2 : 2.0
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.plus;
      });
}

class FieldPainter extends CustomPainter {
  final Field f;
  FieldPainter(this.f) : super(repaint: f);
  @override
  void paint(Canvas canvas, Size size) => f.render(canvas, size);
  @override
  bool shouldRepaint(FieldPainter old) => false;
}
