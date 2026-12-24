// ECurve edges, step for step as scripts/world/ecurve/ec_curve.gd has them (change a formula in both -
// tests/test_native_cage.gd): lines, Bezier paths, arcs - and a list that grows.
#pragma once
#include "gd.h"
extern "C" double atan2(double, double);

template <class T>
struct Grow {   // (a list that grows)
	T *p = nullptr;
	int64_t n = 0, cap = 0;
	~Grow() { free(); }
	void free() { if (p) gd::mem_free(p); p = nullptr; n = cap = 0; }
	void room(int64_t m) {
		if (m <= cap) return;
		int64_t c = cap ? cap * 2 : 64;
		while (c < m) c *= 2;
		T *q = (T *)gd::mem_alloc(sizeof(T) * (size_t)c);
		if (n) __builtin_memcpy(q, p, sizeof(T) * (size_t)n);
		if (p) gd::mem_free(p);
		p = q;
		cap = c;
	}
	void add(T v) { room(n + 1); p[n++] = v; }
	void fill(int64_t m, T v) { room(m); n = m; for (int64_t i = 0; i < m; i++) p[i] = v; }
	T &operator[](int64_t i) { return p[i]; }
	const T &operator[](int64_t i) const { return p[i]; }
};

inline V3 per(V3 p, double k) { float f = (float)k; return V3(p.x / f, p.y / f, p.z / f); }
inline V3 mixed(V3 a, V3 b, double t) { float w = (float)t; return V3(a.x + (b.x - a.x) * w, a.y + (b.y - a.y) * w, a.z + (b.z - a.z) * w); }

struct Curve {
	enum { LINE = 0, BEZIER = 1, ARC = 2 };
	int kind = LINE;   // (what it's drawn as: a path or an arc without its controls is a line)
	V3 a, b;
	const V3 *c = nullptr;
	int nc = 0, spans = 0;
	bool back = false;
	V3 ctr, u, v;      // (an arc's circle)
	double r = 0.0, ang = 0.0;
	Curve() {}
	// From a to b; `c` its controls as kept (from the smaller point to the larger); back: a is the larger.
	Curve(int k, V3 from, V3 to, const V3 *controls, int n, bool turned) : a(from), b(to), c(controls), nc(n), back(turned) {
		if (k == BEZIER) {
			spans = (n + 1) / 3;
			if (spans >= 1 && n == 3 * spans - 1) kind = BEZIER;
		} else if (k == ARC && n == 1 && circle(controls[0])) kind = ARC;
	}
	bool circle(V3 m) {
		V3 ab = m - a, ac = b - a, n = ab.cross(ac);
		double d = 2.0 * (double)n.len2();
		if (d < 1e-12) return false;
		ctr = a + per(n.cross(ab) * (double)ac.len2() + ac.cross(n) * (double)ab.len2(), d);
		V3 nn = (m - a).cross(b - a).unit();
		u = (a - ctr).unit();
		v = nn.cross(u);
		ang = atan2((double)(b - ctr).dot(v), (double)(b - ctr).dot(u));
		if (ang < 0.0) ang += 6.2831853071795864769252867666;
		r = (double)(ctr - a).len();
		return true;
	}
	V3 ctl(int i) const { return c[back ? nc - 1 - i : i]; }
	void span(int j, V3 *s) const {
		s[0] = j == 0 ? a : ctl(3 * j - 1);
		s[1] = ctl(3 * j);
		s[2] = ctl(3 * j + 1);
		s[3] = j == spans - 1 ? b : ctl(3 * j + 2);
	}
	static V3 cubic(const V3 *s, double t) {
		double w = 1.0 - t;
		return s[0] * (w * w * w) + s[1] * (3.0 * w * w * t) + s[2] * (3.0 * w * t * t) + s[3] * (t * t * t);
	}
	static V3 cubic_d(const V3 *s, double t) {
		double w = 1.0 - t;
		return (s[1] - s[0]) * (3.0 * w * w) + (s[2] - s[1]) * (6.0 * w * t) + (s[3] - s[2]) * (3.0 * t * t);
	}
	V3 on_arc(double t) const {
		double x = ang * t;
		return ctr + (u * cos(x) + v * sin(x)) * r;
	}
	V3 point(double t) const {
		if (kind == BEZIER) {
			double x = clampd(t, 0.0, 1.0) * spans;
			int j = (int)x < spans - 1 ? (int)x : spans - 1;
			V3 s[4];
			span(j, s);
			return cubic(s, x - j);
		}
		if (kind == ARC) return t >= 1.0 ? b : (t <= 0.0 ? a : on_arc(t));
		return mixed(a, b, t);
	}
	static double seg_len(const V3 *s, double u0, double u1) {
		static const double X[5] = { -0.9061798459386640, -0.5384693101056831, 0.0, 0.5384693101056831, 0.9061798459386640 };
		static const double W[5] = { 0.2369268850561891, 0.4786286704993665, 0.5688888888888889, 0.4786286704993665, 0.2369268850561891 };
		double h = (u1 - u0) * 0.5, m = (u1 + u0) * 0.5, l = 0.0;
		for (int k = 0; k < 5; k++) l += W[k] * (double)cubic_d(s, m + h * X[k]).len();
		return l * h;
	}
	// A path's lengths along it (ec_curve.gd's table): the parameters, then the length to each. -> how many
	int table(Grow<double> &tb) const {
		static constexpr int STEPS = 8;
		const int m = spans * STEPS + 1;
		tb.fill((int64_t)m * 2, 0.0);
		double *ts = tb.p, *ss = tb.p + m, total = 0.0;
		V3 s[4];
		for (int j = 0, q = 1; j < spans; j++) {
			span(j, s);
			for (int i = 1; i <= STEPS; i++, q++) {
				total += seg_len(s, (double)(i - 1) / STEPS, (double)i / STEPS);
				ts[q] = (j + (double)i / STEPS) / spans;
				ss[q] = total;
			}
		}
		return m;
	}
	// The point at arc-length share x (ec_ngon.gd's edge_at; tb: a path's table).
	V3 at_share(double x, const Grow<double> &tb) const {
		if (kind == LINE) return mixed(a, b, x);
		if (kind == ARC) return point(clampd(x, 0.0, 1.0));
		const int m = spans * 8 + 1;
		return point(at_length(tb.p, tb.p + m, m, x));
	}
	// n + 1 points by arc length, their tangents; -> the length. (ec_mesher.gd's edge_samples)
	double samples(int n, V3 *pos, V3 *tan, Grow<double> &tb) const {
		double total;
		if (kind == LINE) {
			total = (double)(b - a).len();
			for (int k = 0; k <= n; k++) { pos[k] = mixed(a, b, (double)k / n); tan[k] = b - a; }
		} else if (kind == ARC) {
			total = r * ang;
			for (int k = 0; k <= n; k++) {
				double x = ang * (double)k / n;
				pos[k] = ctr + (u * cos(x) + v * sin(x)) * r;
				tan[k] = (v * cos(x) - u * sin(x)) * total;
			}
		} else {
			const int m = table(tb);
			double *ts = tb.p, *ss = tb.p + m;
			total = ss[m - 1];
			V3 s[4];
			for (int k = 0; k <= n; k++) {
				double t = at_length(ts, ss, m, (double)k / n);
				double x = clampd(t, 0.0, 1.0) * spans;
				int j = (int)x < spans - 1 ? (int)x : spans - 1;
				span(j, s);
				pos[k] = cubic(s, x - j);
				V3 d = cubic_d(s, x - j) * (double)spans;
				tan[k] = (double)d.len2() > 1e-24 ? d.unit() * total : b - a;
			}
		}
		pos[0] = a;
		pos[n] = b;
		return total;
	}
	double at_length(const double *ts, const double *ss, int m, double x) const {
		const int n = spans;
		double want = clampd(x, 0.0, 1.0) * ss[m - 1];
		int lo = 0, hi = m - 1;
		while (hi - lo > 1) {
			int mid = (lo + hi) / 2;
			if (ss[mid] < want) lo = mid;
			else hi = mid;
		}
		double seg = ss[hi] - ss[lo];
		double t = lerpd(ts[lo], ts[hi], seg > 1e-12 ? (want - ss[lo]) / seg : 0.0);
		int j = (int)floor(ts[lo] * n + 1e-9);
		if (j > n - 1) j = n - 1;
		double u0 = ts[lo] * n - j;
		V3 s[4];
		span(j, s);
		for (int it = 0; it < 4; it++) {
			double w = t * n - j;
			double f = ss[lo] + seg_len(s, u0, w) - want;
			double speed = (double)cubic_d(s, w).len() * n;
			if (speed < 1e-12) break;
			t = clampd(t - f / speed, ts[lo], ts[hi]);
		}
		return t;
	}
};
