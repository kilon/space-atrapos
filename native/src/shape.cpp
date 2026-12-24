#include "shape.h"

namespace {
struct Cam {   // [a camera's transform: its rows, its origin; its projection's columns; the screen's size; near] - 31 numbers
	V3 r[3], o;
	float m[4][4];
	float w, h, near_;
	V3 dir;
	Cam(GDExtensionConstVariantPtr v) {
		const float *f = (const float *)gd::first(gd::inside(v, T_F32), T_F32);
		for (int i = 0; i < 3; i++) r[i] = V3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2]);
		o = V3(f[9], f[10], f[11]);
		for (int c = 0; c < 4; c++) for (int k = 0; k < 4; k++) m[c][k] = f[12 + c * 4 + k];
		w = f[28];
		h = f[29];
		near_ = f[30];
		dir = (-V3(r[0].z, r[1].z, r[2].z)).unit();
	}
	bool behind(V3 p) const { return dir.dot(p - o) < near_; }
	V2 at(V3 p) const {
		V3 v = p - o;
		float x = r[0].x * v.x + r[1].x * v.y + r[2].x * v.z;
		float y = r[0].y * v.x + r[1].y * v.y + r[2].y * v.z;
		float z = r[0].z * v.x + r[1].z * v.y + r[2].z * v.z;
		float X = m[0][0] * x + m[1][0] * y + m[2][0] * z + m[3][0];
		float Y = m[0][1] * x + m[1][1] * y + m[2][1] * z + m[3][1];
		float D = m[0][3] * x + m[1][3] * y + m[2][3] * z + m[3][3];
		X /= D;
		Y /= D;
		return { (float)((X * 0.5 + 0.5) * w), (float)((-Y * 0.5 + 0.5) * h) };
	}
};
inline V2 sub(V2 a, V2 b) { return { a.x - b.x, a.y - b.y }; }
inline float cross(V2 a, V2 b) { return a.x * b.y - a.y * b.x; }
inline double away(V2 a, V2 b) { V2 d = sub(a, b); return (double)__builtin_sqrtf(d.x * d.x + d.y * d.y); }
bool in_tri(V2 s, V2 a, V2 b, V2 c) {
	V2 an = sub(a, s), bn = sub(b, s), cn = sub(c, s);
	bool way = cross(an, bn) > 0;
	if ((cross(bn, cn) > 0) != way) return false;
	return (cross(cn, an) > 0) == way;
}
V2 nearest(V2 q, V2 a, V2 b) {
	V2 p = sub(q, a), n = sub(b, a);
	float l2 = n.x * n.x + n.y * n.y;
	if (l2 < 1e-20f) return a;
	float d = (n.x * p.x + n.y * p.y) / l2;
	if (d <= 0.0f) return a;
	if (d >= 1.0f) return b;
	return { a.x + n.x * d, a.y + n.y * d };
}
V3 newell(V3 a, V3 b) {
	return V3(((double)a.y - b.y) * ((double)a.z + b.z), ((double)a.z - b.z) * ((double)a.x + b.x), ((double)a.x - b.x) * ((double)a.y + b.y));
}
struct Hit { double d; int32_t id, part; V3 w; };
void sort(Hit *h, int64_t n) {   // (few of them: by distance, the first found first)
	for (int64_t i = 1; i < n; i++) {
		Hit x = h[i];
		int64_t j = i;
		for (; j > 0 && h[j - 1].d > x.d; j--) h[j] = h[j - 1];
		h[j] = x;
	}
}
}

void Shape::drop() {
	P.drop(); C.drop(); F.drop(); ring_at.drop(); ring.drop(); kd.drop(); at.drop();
	Grow<int32_t> *is[] = { &E, &E_rec, &side, &poly_at, &grid_at };
	Grow<V3> *vs[] = { &W, &poly, &grid };
	for (auto g : is) g->free();
	for (auto g : vs) g->free();
}

int64_t Shape::setup(const GDExtensionConstVariantPtr *a) {
	drop();
	List<int32_t> ng, ngc, ek;
	P.take(a[0], T_V3);
	F.take(a[1], T_I32);
	ng.take(a[2], T_I32);
	ngc.take(a[3], T_I32);
	ek.take(a[4], T_I32);
	kd.take(a[5], T_I32);
	at.take(a[6], T_I32);
	C.take(a[7], T_V3);
	const int nq = F.n / 4;
	int64_t sum = 0;
	bool ok = F.n % 4 == 0 && ek.n == kd.n * 2 && at.n == kd.n + 1;
	for (int i = 0; i < ngc.n; i++) { ok = ok && ngc[i] > 0; sum += ngc[i]; }
	ok = ok && sum == ng.n;
	for (int i = 0; i < F.n && ok; i++) ok = F[i] >= 0 && F[i] < P.n;
	for (int i = 0; i < ng.n && ok; i++) ok = ng[i] >= 0 && ng[i] < P.n;
	for (int i = 0; i < ek.n && ok; i++) ok = ek[i] >= 0 && ek[i] < P.n;
	for (int i = 0; i < kd.n && ok; i++) ok = at[i] >= 0 && at[i] <= at[i + 1] && at[i + 1] <= C.n;
	if (ok) {
		ring_at.size(nq + ngc.n + 1);
		ring.size(F.n + ng.n);
		for (int i = 0; i <= nq; i++) ring_at[i] = i * 4;
		for (int i = 0; i < ngc.n; i++) ring_at[nq + i + 1] = ring_at[nq + i] + ngc[i];
		if (F.n) __builtin_memcpy(ring.p, F.p, sizeof(int32_t) * (size_t)F.n);
		if (ng.n) __builtin_memcpy(ring.p + F.n, ng.p, sizeof(int32_t) * (size_t)ng.n);
		// (every edge's number: a table by its two points)
		int64_t cap = 64;
		while (cap < ((int64_t)ring.n + kd.n) * 2) cap *= 2;
		Grow<int32_t> tab, keys, recs;
		tab.fill(cap, -1);
		auto find = [&](int x, int y) {
			if (x > y) { int s = x; x = y; y = s; }
			uint32_t h = ((uint32_t)x * 2654435761u) ^ ((uint32_t)y * 2246822519u);
			h ^= h >> 15;
			while (true) {
				int64_t s = h & (cap - 1);
				int i = tab[s];
				if (i < 0) {
					tab[s] = (int32_t)recs.n;
					keys.add(x);
					keys.add(y);
					recs.add(-1);
					return (int)recs.n - 1;
				}
				if (keys[i * 2] == x && keys[i * 2 + 1] == y) return i;
				h++;
			}
		};
		for (int i = 0; i < kd.n; i++) recs[find(ek[i * 2], ek[i * 2 + 1])] = i;
		Grow<uint8_t> seen;
		side.fill(ring.n, -1);
		for (int f = 0; f < faces(); f++) {
			const int n = ring_at[f + 1] - ring_at[f];
			for (int s = 0; s < n; s++) {
				int i = find(ring[ring_at[f] + s], ring[ring_at[f] + (s + 1) % n]);
				while (seen.n <= i) seen.add(0);
				side[ring_at[f] + s] = recs[i];
				if (seen[i]) continue;
				seen[i] = 1;
				E.add(keys[i * 2]);
				E.add(keys[i * 2 + 1]);
				E_rec.add(recs[i]);
			}
		}
	}
	ng.drop(); ngc.drop(); ek.drop();
	placed = false;
	return ok ? 1 : 0;
}

void Shape::place(const float *t) {
	rows[0] = V3(t[0], t[1], t[2]);
	rows[1] = V3(t[3], t[4], t[5]);
	rows[2] = V3(t[6], t[7], t[8]);
	org = V3(t[9], t[10], t[11]);
	W.fill(P.n, V3());
	for (int i = 0; i < P.n; i++) W[i] = world(P[i]);
	placed = true;
	lined = gridded = false;
}

void Shape::stand() {
	const float still[12] = { 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0 };
	if (!placed) place(still);
}

Curve Shape::curve(int rec, int a, int b) const {
	return Curve(rec < 0 ? Curve::LINE : kd[rec], P[a], P[b], rec < 0 ? nullptr : C.p + at[rec], rec < 0 ? 0 : at[rec + 1] - at[rec], a > b);
}

// Each edge's line in the world: a straight one's two ends, a curved one's 9 points.
void Shape::line_up() {
	if (lined) return;
	poly.n = poly_at.n = 0;
	for (int64_t e = 0; e < E_rec.n; e++) {
		poly_at.add((int32_t)poly.n);
		int x = E[e * 2], y = E[e * 2 + 1], rec = E_rec[e];
		if (rec < 0 || kd[rec] == Curve::LINE) {
			poly.add(W[x]);
			poly.add(W[y]);
			continue;
		}
		Curve c = curve(rec, x, y);
		for (int i = 0; i <= 8; i++) poly.add(world(c.point((double)i / 8)));
	}
	poly_at.add((int32_t)poly.n);
	lined = true;
}

void Shape::grid_of(int f, int n, V3 *out) const {
	V3 c[4], e[4][17];
	for (int j = 0; j < 4; j++) {
		int a = F[f * 4 + j], b = F[f * 4 + (j + 1) % 4];
		c[j] = P[a];
		Curve k = curve(side[f * 4 + j], a, b);
		for (int i = 0; i <= n; i++) e[j][i] = k.point(j < 2 ? (double)i / n : 1.0 - (double)i / n);
	}
	for (int vi = 0; vi <= n; vi++) {
		double v = (double)vi / n;
		for (int ui = 0; ui <= n; ui++) {
			double u = (double)ui / n;
			V3 q = e[0][ui] * (1.0 - v) + e[2][ui] * v + e[3][vi] * (1.0 - u) + e[1][vi] * u
				- (c[0] * ((1.0 - u) * (1.0 - v)) + c[1] * (u * (1.0 - v)) + c[2] * (u * v) + c[3] * ((1.0 - u) * v));
			*out++ = world(q);
		}
	}
}

void Shape::grids_of(int f, int n, V3 *out) const {
	if (f < F.n / 4) return grid_of(f, n, out);
	const int32_t *c = ring.p + ring_at[f];
	const int k = ring_at[f + 1] - ring_at[f];
	const int first = F.n + (ring_at[f] - F.n);   // (its sides' records)
	Grow<V3> on, turned, m;   // (each side's points from its start, and from its end; its middle)
	on.fill((int64_t)k * (n + 1), V3());
	turned.fill((int64_t)k * (n + 1), V3());
	Grow<double> tb;
	V3 avg, bulge;
	for (int i = 0; i < k; i++) {
		const int a = c[i], b = c[(i + 1) % k], rec = side[first + i];
		for (int way = 0; way < 2; way++) {
			Curve e = way ? curve(rec, b, a) : curve(rec, a, b);
			if (e.kind == Curve::BEZIER) e.table(tb);
			if (!way) m.add(e.at_share(0.5, tb));
			V3 *o = (way ? turned.p : on.p) + (int64_t)i * (n + 1);
			for (int s = 0; s <= n; s++) o[s] = e.at_share((double)(float)((double)s / n) * 0.5, tb);
		}
		avg = avg + P[a];
		bulge = bulge + (m[i] - (P[a] + P[b]) * 0.5);
	}
	const V3 ctr = per(avg + bulge, k);
	for (int i = 0; i < k; i++) {
		const int j = (i - 1 + k) % k;
		const V3 P0 = P[c[i]], P1 = m[i], P3 = m[j];
		for (int vi = 0; vi <= n; vi++) {
			double v = (float)((double)vi / n);
			for (int ui = 0; ui <= n; ui++) {
				double u = (float)((double)ui / n);
				V3 q = on[(int64_t)i * (n + 1) + ui] * (1.0 - v) + mixed(P3, ctr, u) * v + turned[(int64_t)j * (n + 1) + vi] * (1.0 - u) + mixed(P1, ctr, v) * u
					- (P0 * ((1.0 - u) * (1.0 - v)) + P1 * (u * (1.0 - v)) + P3 * ((1.0 - u) * v) + ctr * (u * v));
				*out++ = world(q);
			}
		}
	}
}

void Shape::edges(GDExtensionVariantPtr r) {
	int32_t *o = (int32_t *)gd::make_packed(r, T_I32, E.n);
	if (E.n) __builtin_memcpy(o, E.p, sizeof(int32_t) * (size_t)E.n);
}

void Shape::facing_of(V3 eye, bool flat, V3 axis, uint8_t *out) const {
	for (int f = 0; f < faces(); f++) {
		const int32_t *c = ring.p + ring_at[f];
		const int n = ring_at[f + 1] - ring_at[f];
		V3 nn, mid;
		for (int j = 0; j < n; j++) {
			nn = nn + newell(W[c[j]], W[c[(j + 1) % n]]);
			mid = mid + W[c[j]];
		}
		mid = per(mid, n);
		out[f] = nn.dot(flat ? axis : eye - mid) > 0.0f;
	}
}

// [the camera's place, a flat (orthogonal) view, its axis, everything seen] -> the faces turned to it
void Shape::facing(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	stand();
	Grow<uint8_t> f;
	f.fill(faces(), 1);
	if (!gd::yes(a[3])) facing_of(gd::vec3(a[0]), gd::yes(a[1]), gd::vec3(a[2]), f.p);
	int64_t n = 0;
	for (int i = 0; i < f.n; i++) n += f[i];
	int32_t *o = (int32_t *)gd::make_packed(r, T_I32, n);
	for (int i = 0; i < f.n; i++) if (f[i]) *o++ = i;
}

// [camera, the camera's place, flat, axis, everything seen, the mouse (x, y), kind (0 points, 1 edges, 2 faces), how near]
// -> [ids, which piece of the edge's line, how far, where] - the nearest first
void Shape::hit(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	stand();
	const Cam cam(a[0]);
	const V3 eye = gd::vec3(a[1]);
	const V2 m = { (float)gd::num(a[5]), (float)gd::num(a[6]) };
	const int kind = (int)gd::whole(a[7]);
	const double lim = gd::num(a[8]);
	const int nf = faces();
	Grow<uint8_t> front, seen;
	Grow<Hit> hs;
	front.fill(nf, 1);
	if (!gd::yes(a[4])) facing_of(eye, gd::yes(a[2]), gd::vec3(a[3]), front.p);
	bool any = false;
	for (int f = 0; f < nf; f++) any = any || front[f];
	if (kind < 2) {
		seen.fill(P.n, any ? 0 : 1);
		if (any) for (int f = 0; f < nf; f++) if (front[f]) for (int i = ring_at[f]; i < ring_at[f + 1]; i++) seen[ring[i]] = 1;
	}
	if (kind == 0) {
		for (int i = 0; i < P.n; i++) {
			if (!seen[i] || cam.behind(W[i])) continue;
			double d = away(cam.at(W[i]), m);
			if (d < lim) hs.add({ d, i, 0, W[i] });
		}
	} else if (kind == 1) {
		line_up();
		for (int64_t e = 0; e < E_rec.n; e++) {
			if (!seen[E[e * 2]] || !seen[E[e * 2 + 1]]) continue;
			for (int s = poly_at[e]; s < poly_at[e + 1] - 1; s++) {
				if (cam.behind(poly[s]) || cam.behind(poly[s + 1])) continue;
				V2 p = cam.at(poly[s]), q = cam.at(poly[s + 1]), n = nearest(m, p, q);
				double d = away(n, m);
				if (d >= lim) continue;
				double t = clampd(away(p, n) / maxd(away(p, q), 1e-6), 0.0, 1.0);
				hs.add({ d, (int32_t)e, s - poly_at[e], mixed(poly[s], poly[s + 1], t) });
			}
		}
	} else {
		if (!gridded) {
			grid_at.n = 0;
			int64_t n = 0;
			for (int f = 0; f < nf; f++) { grid_at.add((int32_t)n); n += subs(f); }
			grid.fill(n * 25, V3());
			for (int f = 0; f < nf; f++) grids_of(f, 4, grid.p + (int64_t)grid_at[f] * 25);
			gridded = true;
		}
		for (int f = 0; f < nf; f++) {
			if (any && !front[f]) continue;
			bool ok = true, in = false;
			const int n = subs(f);
			const V3 *g = grid.p + (int64_t)grid_at[f] * 25, mid = g[n == 1 ? 12 : 24];
			for (int k = 0; k < n && ok && !in; k++, g += 25) {
				V2 s[25];
				for (int i = 0; i < 25 && ok; i++) {
					if (cam.behind(g[i])) ok = false;
					else s[i] = cam.at(g[i]);
				}
				if (!ok) break;
				for (int v = 0; v < 4 && !in; v++) for (int u = 0; u < 4 && !in; u++) {
					const V2 *q = s + v * 5 + u;
					in = in_tri(m, q[0], q[1], q[6]) || in_tri(m, q[0], q[6], q[5]);
				}
			}
			if (ok && in) hs.add({ (double)(mid - eye).len(), f, 0, mid });
		}
	}
	sort(hs.p, hs.n);
	gd::make_array(r, 4);
	const void *o = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	int32_t *id = (int32_t *)gd::make_packed(gd::item(o, 0), T_I32, hs.n), *pt = (int32_t *)gd::make_packed(gd::item(o, 1), T_I32, hs.n);
	double *d = (double *)gd::make_packed(gd::item(o, 2), T_F64, hs.n);
	V3 *w = (V3 *)gd::make_packed(gd::item(o, 3), T_V3, hs.n);
	for (int64_t i = 0; i < hs.n; i++) { id[i] = hs[i].id; pt[i] = hs[i].part; d[i] = hs[i].d; w[i] = hs[i].w; }
}

// [camera, its place, flat, axis, everything seen, a rectangle: x, y, its far side's x, y] -> the points in it turned to the camera
void Shape::box(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	stand();
	const Cam cam(a[0]);
	const int nf = faces();
	Grow<uint8_t> front, seen;
	front.fill(nf, 1);
	if (!gd::yes(a[4])) facing_of(gd::vec3(a[1]), gd::yes(a[2]), gd::vec3(a[3]), front.p);
	bool any = false;
	for (int f = 0; f < nf; f++) any = any || front[f];
	seen.fill(P.n, any ? 0 : 1);
	if (any) for (int f = 0; f < nf; f++) if (front[f]) for (int i = ring_at[f]; i < ring_at[f + 1]; i++) seen[ring[i]] = 1;
	const float x0 = (float)gd::num(a[5]), y0 = (float)gd::num(a[6]), x1 = (float)gd::num(a[7]), y1 = (float)gd::num(a[8]);
	Grow<int32_t> in;
	for (int i = 0; i < P.n; i++) {
		if (!seen[i] || cam.behind(W[i])) continue;
		V2 p = cam.at(W[i]);
		if (p.x >= x0 && p.y >= y0 && p.x < x1 && p.y < y1) in.add(i);
	}
	int32_t *o = (int32_t *)gd::make_packed(r, T_I32, in.n);
	if (in.n) __builtin_memcpy(o, in.p, sizeof(int32_t) * (size_t)in.n);
}

// [camera, faces, n] -> their n x n grids on the screen as triangles (those partly behind the camera left out)
void Shape::fill(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	stand();
	const Cam cam(a[0]);
	List<int32_t> fs;
	fs.take(a[1], T_I32);
	int n = (int)gd::whole(a[2]);
	if (n > 16) n = 16;
	Grow<V2> out;
	Grow<V3> g;
	V2 s[17 * 17];
	const int each = (n + 1) * (n + 1);
	for (int i = 0; i < fs.n; i++) {
		if (fs[i] < 0 || fs[i] >= faces()) continue;
		const int subn = subs(fs[i]);
		g.fill((int64_t)subn * each, V3());
		grids_of(fs[i], n, g.p);
		for (int p = 0; p < subn; p++) {
			const V3 *w = g.p + (int64_t)p * each;
			bool ok = true;
			for (int k = 0; k < each && ok; k++) {
				if (cam.behind(w[k])) ok = false;
				else s[k] = cam.at(w[k]);
			}
			if (!ok) continue;
			for (int v = 0; v < n; v++) for (int u = 0; u < n; u++) {
				const V2 *q = s + v * (n + 1) + u;
				out.add(q[0]); out.add(q[1]); out.add(q[n + 2]);
				out.add(q[0]); out.add(q[n + 2]); out.add(q[n + 1]);
			}
		}
	}
	V2 *o = (V2 *)gd::make_packed(r, T_V2, out.n);
	if (out.n) __builtin_memcpy(o, out.p, sizeof(V2) * (size_t)out.n);
	fs.drop();
}

// The cage as lines and points in the world, lifted a hair off the surface (ct_view.gd's _occ_build).
// [the camera's place, everything seen, picked edges (x, y ...), picked points (a byte each), strips, their width, a pixel in the
// world at 1 m, the points too] -> [lines, their normals, points, their normals]
void Shape::lines(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	stand();
	const V3 cam = gd::vec3(a[0]);
	const bool xr = gd::yes(a[1]), strip = gd::yes(a[4]), dots = gd::yes(a[7]);
	List<int32_t> picked;
	List<uint8_t> sp;
	picked.take(a[2], T_I32);
	sp.take(a[3], T_U8);
	const double ew = gd::num(a[5]), px = gd::num(a[6]);
	line_up();
	Grow<V3> nrm, ls, ln, ps, pn;
	Grow<uint8_t> pf;
	Grow<int32_t> first, next, other;   // (a point's edges on a face turned to the camera, the picked ones: small lists)
	nrm.fill(P.n, V3());
	pf.fill(P.n, 0);
	first.fill(P.n, -1);
	auto put = [&](int x, int y, int tag) {
		if (x > y) { int s = x; x = y; y = s; }
		if (x < 0 || y >= P.n) return;
		next.add(first[x]);
		other.add(y * 2 + tag);
		first[x] = (int32_t)next.n - 1;
	};
	auto has = [&](int x, int y, int tag) {
		for (int i = first[x]; i >= 0; i = next[i]) if (other[i] == y * 2 + tag) return true;
		return false;
	};
	for (int i = 0; i + 1 < picked.n; i += 2) put(picked[i], picked[i + 1], 1);
	for (int f = 0; f < faces(); f++) {
		const int32_t *c = ring.p + ring_at[f];
		const int n = ring_at[f + 1] - ring_at[f];
		V3 fn, mid;
		for (int j = 0; j < n; j++) {
			fn = fn + newell(W[c[j]], W[c[(j + 1) % n]]);
			mid = mid + W[c[j]];
		}
		mid = per(mid, maxd(1.0, n));
		bool me = (double)fn.dot(cam - mid) >= -0.02 * (double)fn.len() * (double)(cam - mid).len();
		for (int j = 0; j < n; j++) {
			nrm[c[j]] = nrm[c[j]] + fn;
			if (me) { pf[c[j]] = 1; put(c[j], c[(j + 1) % n], 0); }
		}
	}
	V3 lo = P.n ? W[0] : V3(), sz;   // (as an AABB grows: its size worked out again each time)
	for (int i = 0; i < P.n; i++) {
		nrm[i] = nrm[i].unit();
		V3 w = W[i], hi = lo + sz;
		if (w.x < lo.x) lo.x = w.x;
		if (w.y < lo.y) lo.y = w.y;
		if (w.z < lo.z) lo.z = w.z;
		if (w.x > hi.x) hi.x = w.x;
		if (w.y > hi.y) hi.y = w.y;
		if (w.z > hi.z) hi.z = w.z;
		sz = hi - lo;
	}
	const double lift = clampd(maxd(maxd(sz.x, sz.y), sz.z) * 0.0003, 0.0003, 0.003);
	auto lit = [&](int i) { return i < sp.n && sp[i]; };
	for (int64_t e = 0; e < E_rec.n; e++) {
		int x = E[e * 2], y = E[e * 2 + 1];
		if ((lit(x) && lit(y)) || has(x, y, 1)) continue;
		V3 na = nrm[x], nb = nrm[y], mid = (W[x] + W[y]) * 0.5;
		if (!xr && !has(x, y, 0) && (double)(na + nb).unit().dot((cam - mid).unit()) < -0.02) continue;
		const V3 *pts = poly.p + poly_at[e];
		const int last = poly_at[e + 1] - poly_at[e] - 1;
		for (int i = 0; i < last; i++) {
			V3 n0 = mixed(na, nb, (double)i / last).unit(), n1 = mixed(na, nb, (double)(i + 1) / last).unit();
			V3 p0 = pts[i] + n0 * lift, p1 = pts[i + 1] + n1 * lift;
			if (!strip) {
				ls.add(p0); ls.add(p1);
				ln.add(n0); ln.add(n1);
				continue;
			}
			V3 d = p1 - p0;
			V3 s0 = d.cross(cam - p0).unit() * (ew * 0.5 * px * (double)(p0 - cam).len());
			V3 s1 = d.cross(cam - p1).unit() * (ew * 0.5 * px * (double)(p1 - cam).len());
			ls.add(p0 - s0); ls.add(p0 + s0); ls.add(p1 + s1);
			ls.add(p0 - s0); ls.add(p1 + s1); ls.add(p1 - s1);
			for (int q = 0; q < 6; q++) ln.add(n0);
		}
	}
	if (dots) for (int i = 0; i < P.n; i++) {
		if (lit(i) || !(xr || pf[i] || (double)nrm[i].dot((cam - W[i]).unit()) >= -0.02)) continue;
		ps.add(W[i] + nrm[i] * lift);
		pn.add(nrm[i]);
	}
	gd::make_array(r, 4);
	const void *o = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	Grow<V3> *all[4] = { &ls, &ln, &ps, &pn };
	for (int i = 0; i < 4; i++) {
		void *w = gd::make_packed(gd::item(o, i), T_V3, all[i]->n);
		if (all[i]->n) __builtin_memcpy(w, all[i]->p, sizeof(V3) * (size_t)all[i]->n);
	}
	picked.drop();
	sp.drop();
}
