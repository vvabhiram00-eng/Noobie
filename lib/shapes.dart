import 'dart:math' as math;
import 'dart:typed_data';

const int kCount = 9000;
const List<String> kNames = ['Bouquet', 'Sunflower', 'Spider Lily', 'Hydrangea', 'Rose'];
const double kBaseY = -2.2;
const int kR = 6, kG = 5, kB = 4; // colour levels per channel
const int kBuckets = kR * kG * kB;

final math.Random _rng = math.Random(7);
const double _tau = math.pi * 2;
double _u() => _rng.nextDouble();
double _r(double a, double b) => a + _u() * (b - a);
double _lerp(double a, double b, double t) => a + (b - a) * t;

class Shape {
  final Float32List p; // x,y,z per particle
  final Uint8List c; // colour bucket per particle
  Shape(this.p, this.c);
}

class _W {
  final Float32List p = Float32List(kCount * 3);
  final Uint8List c = Uint8List(kCount);
  int i = 0;
  void add(double x, double y, double z, double r, double g, double b) {
    if (i >= kCount) return;
    final j = i * 3;
    p[j] = x; p[j + 1] = y; p[j + 2] = z;
    final qr = (r.clamp(0.0, 1.0) * (kR - .001)).floor();
    final qg = (g.clamp(0.0, 1.0) * (kG - .001)).floor();
    final qb = (b.clamp(0.0, 1.0) * (kB - .001)).floor();
    c[i] = (qr * kG + qg) * kB + qb;
    i++;
  }
}

class _T {
  final double cx, cy, cz, s, _cx, _sx, _cy, _sy;
  _T(this.cx, this.cy, this.cz, this.s, double rx, double ry)
      : _cx = math.cos(rx), _sx = math.sin(rx), _cy = math.cos(ry), _sy = math.sin(ry);
  void put(_W w, double x, double y, double z, double r, double g, double b) {
    final y1 = y * _cx - z * _sx, z1 = y * _sx + z * _cx;
    final x2 = x * _cy + z1 * _sy, z2 = -x * _sy + z1 * _cy;
    w.add(cx + x2 * s, cy + y1 * s, cz + z2 * s, r, g, b);
  }
}

void _stem(_W w, int n, List<double> a, List<double> b) {
  for (var i = 0; i < n; i++) {
    final t = _u(), bend = math.sin(t * math.pi) * .1, an = _u() * _tau;
    w.add(_lerp(a[0], b[0], t) + bend + math.cos(an) * .014, _lerp(a[1], b[1], t),
        _lerp(a[2], b[2], t) + math.sin(an) * .014, _r(.05, .12), _r(.4, .65), _r(.1, .2));
  }
}

void _leaf(_W w, int n, List<double> o, double ang, double len) {
  final dx = math.cos(ang), dy = math.sin(ang);
  for (var i = 0; i < n; i++) {
    final u = _u(), v = _r(-1, 1);
    final wd = .2 * len * math.sin(math.pi * math.pow(u, .8));
    final lx = v * wd, ly = u * len, vein = v.abs() < .07 ? 1.5 : 1.0;
    w.add(o[0] + dx * ly - dy * lx, o[1] + dy * ly + dx * lx - u * u * .2 * len,
        o[2] + v.abs() * wd * .5 + u * .1, .05 * vein, _r(.35, .6) * vein, .1 * vein);
  }
}

void _sunflower(_W w, int n, _T t) {
  final nd = (n * .3).floor();
  for (var i = 0; i < nd; i++) {
    final r = math.sqrt(i / nd) * .36, a = i * 2.39996, k = r / .36, sp = i % 7 == 0 ? 1.6 : 1.0;
    t.put(w, r * math.cos(a), r * math.sin(a), .05 * (1 - k * k) + .02,
        _lerp(.2, .5, k) * sp, _lerp(.09, .28, k) * sp, .03);
  }
  const petals = 21;
  for (var i = 0; i < n - nd; i++) {
    final layer = _u() < .45 ? 0 : 1, p = _rng.nextInt(petals), a = p / petals * _tau + layer * .15;
    final u = math.pow(_u(), .9).toDouble(), v = _r(-1, 1);
    final r = .34 + u * (.74 - layer * .12);
    final wd = .105 * math.pow(math.sin(math.pi * math.min(1.0, u * .95 + .04)), .7);
    final ang = a + v * wd / r, z = -(u * u) * .22 + v * v * .04 - layer * .04 + .02;
    var sh = 1 - .2 * v.abs();
    if (v.abs() < .05) sh *= .7;
    sh *= .92 + .08 * math.sin(v * 30);
    t.put(w, r * math.cos(ang), r * math.sin(ang), z, sh, sh * _lerp(.5, .82, u), .06 * sh);
  }
}

void _lily(_W w, int n, _T t) {
  const f = 60;
  final per = n ~/ f;
  for (var s = 0; s < f; s++) {
    final ph = _u() * _tau, e = _r(.25, 1.35), len = _r(.6, 1.05), dr = _r(.8, 1);
    for (var k = 0; k < per; k++) {
      final q = _u(), tip = q > .93, rr = math.sin(e) * q * len;
      final a2 = _u() * _tau, j = tip ? .025 : .004;
      t.put(w, math.cos(ph) * rr + math.cos(a2) * j, math.sin(ph) * rr - q * q * .18 + math.sin(a2) * j,
          math.cos(e) * q * len * .9 + q * q * .3,
          tip ? 1.0 : _lerp(.7, 1, q) * dr, tip ? .45 : _r(.02, .1), tip ? .15 : .05);
    }
  }
}

void _hydrangea(_W w, int n, _T t) {
  const f = 100;
  final per = n ~/ f;
  for (var s = 0; s < f; s++) {
    var nx = _r(-1, 1), ny = _r(-.6, 1), nz = _r(-1, 1);
    final l = math.sqrt(nx * nx + ny * ny + nz * nz);
    if (l < .01) continue;
    nx /= l; ny /= l; nz /= l;
    final fx = nx * .62, fy = ny * .62, fz = nz * .62;
    var t1x = nz, t1z = -nx;
    final tl = math.sqrt(t1x * t1x + t1z * t1z) + 1e-6;
    t1x /= tl; t1z /= tl;
    final t2x = ny * t1z, t2y = nz * t1x - nx * t1z, t2z = -ny * t1x;
    final h = _u(), rot = _u() * _tau;
    final cr = h < .7 ? .25 + h * .3 : .9, cg = h < .7 ? .4 + h * .1 : .5, cb = h < .7 ? 1.0 : .92;
    for (var k = 0; k < per; k++) {
      final pa = _rng.nextInt(4) * _tau / 4 + rot + _r(-.4, .4);
      final rr = .015 + math.pow(_u(), .6) * .11, e = rr / .125;
      final c = math.cos(pa) * rr, sn = math.sin(pa) * rr, lift = .035 * (1 - e), b = .6 + .5 * e;
      final ctr = rr < .02;
      t.put(w, fx + t1x * c + t2x * sn + nx * lift, fy + t2y * sn + ny * lift, fz + t1z * c + t2z * sn + nz * lift,
          ctr ? .9 : cr * b, ctr ? .9 : cg * b, ctr ? .4 : cb * b);
    }
  }
}

void _rose(_W w, int n, _T t) {
  for (var i = 0; i < n; i++) {
    final layer = math.min(5, (math.pow(_u(), .7) * 6).floor()), np = 3 + 2 * layer, p = _rng.nextInt(np);
    final a0 = p / np * _tau + layer * .8, u = _u(), v = _r(-1, 1), half = _tau / np * .62;
    final r = .06 + layer * .085 + u * (.05 + layer * .03) + u * u * .1, ang = a0 + v * half * (.6 + .4 * u);
    final z = .36 - layer * .055 + u * .12 - u * u * .05 * layer;
    final rim = u > .9 ? 1.0 : 0.0, sh = _lerp(.35, 1, u);
    t.put(w, r * math.cos(ang), r * math.sin(ang) * .95, z,
        sh + rim * .1, _lerp(0, .12, u) + rim * .3, _lerp(.03, .22, u) + rim * .3);
  }
}

void _filler(_W w, int n) {
  const b = 8;
  final per = n ~/ b;
  for (var s = 0; s < b; s++) {
    final ex = _r(-1.3, 1.3), ey = _r(.2, 1.6), ez = _r(-.4, .5);
    for (var k = 0; k < per; k++) {
      if (_u() < .4) {
        final u = _u();
        w.add(ex * u, _lerp(kBaseY, ey, u), ez * u, .1, _r(.4, .55), .15);
      } else {
        final a = _u() * _tau, r = .14 * math.sqrt(_u()), q = _u();
        w.add(ex * .8 + math.cos(a) * r + ex * .2 * q, ey - .1 + math.sin(a) * r + .1 * q,
            ez + _r(-.1, .1), .95, .92, .98);
      }
    }
  }
}

Shape buildShape(int kind) {
  final w = _W();
  int f(double x) => (kCount * x).floor();
  const base = [0.0, kBaseY, 0.0];
  if (kind == 0) {
    final cs = [[-.15, .55, .25], [.8, 1.0, -.1], [.85, .15, .3], [-.75, -.1, .4]];
    for (final c in cs) { _stem(w, f(.02), c, base); }
    _leaf(w, f(.03), [0.0, -1.5, 0.0], 2.3, 1.1);
    _leaf(w, f(.03), [0.0, -1.3, 0.0], .85, 1.1);
    _leaf(w, f(.02), [0.0, -1.9, 0.0], 1.6, .9);
    _filler(w, f(.06));
    _sunflower(w, f(.19), _T(cs[0][0], cs[0][1], cs[0][2], .85, -.15, -.2));
    _lily(w, f(.2), _T(cs[1][0], cs[1][1], cs[1][2], .62, 0, .3));
    _hydrangea(w, f(.19), _T(cs[2][0], cs[2][1], cs[2][2], .62, 0, .3));
    _rose(w, f(.2), _T(cs[3][0], cs[3][1], cs[3][2], .7, -.2, -.35));
  } else {
    final c = [0.0, .5, 0.0];
    final t = _T(c[0], c[1], c[2], 1.7, -.22, 0);
    _stem(w, f(.07), c, base);
    _leaf(w, f(.05), [0.0, -1.4, 0.0], 2.4, 1.3);
    _leaf(w, f(.05), [0.0, -1.1, 0.0], .75, 1.3);
    final gens = [_sunflower, _lily, _hydrangea, _rose];
    gens[kind - 1](w, f(.78), t);
  }
  final have = w.i; // top up any remainder by duplicating existing points
  while (w.i < kCount) {
    final src = _rng.nextInt(have), j = w.i * 3, s3 = src * 3;
    w.p[j] = w.p[s3] + _r(-.012, .012);
    w.p[j + 1] = w.p[s3 + 1] + _r(-.012, .012);
    w.p[j + 2] = w.p[s3 + 2] + _r(-.012, .012);
    w.c[w.i] = w.c[src];
    w.i++;
  }
  return Shape(w.p, w.c);
}
