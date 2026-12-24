#include "ways.h"

static constexpr double INF = __builtin_inf();
#define ARR GDEXTENSION_VARIANT_TYPE_ARRAY

void Heap::push(double v, int32_t key) {
	f.add((float)v);
	k.add(key);
	int64_t i = f.n - 1;
	while (i > 0) {
		int64_t p = (i - 1) >> 1;
		if ((double)f[p] <= v) break;
		f[i] = f[p];
		k[i] = k[p];
		i = p;
	}
	f[i] = (float)v;
	k[i] = key;
}

void Heap::pop() {
	int64_t n = --f.n;
	k.n = n;
	if (!n) return;
	float lf = f.p[n];
	int32_t lk = k.p[n];
	int64_t i = 0;
	while (true) {
		int64_t c = i * 2 + 1;
		if (c >= n) break;
		if (c + 1 < n && f[c + 1] < f[c]) c++;
		if (f[c] >= lf) break;
		f[i] = f[c];
		k[i] = k[c];
		i = c;
	}
	f[i] = lf;
	k[i] = lk;
}

// --- The sea -------------------------------------------------------------------------------

void Sea::setup(const GDExtensionConstVariantPtr *a) {   // ([the ground's handle, radius, CELL, DEEP, FAIR_DEPTH])
	g = (const Ground *)gd::whole(a[0]);
	R = gd::num(a[1]);
	CELL = gd::num(a[2]);
	DEEP = gd::num(a[3]);
	FAIR = gd::num(a[4]);
}

static uint64_t place(int x, int y, int z) {
	uint64_t h = (uint64_t)(uint32_t)x * 0x9E3779B97F4A7C15ull ^ (uint64_t)(uint32_t)y * 0xC2B2AE3D27D4EB4Full ^ (uint64_t)(uint32_t)z * 0x165667B19E3779F9ull;
	return h ^ (h >> 29);
}

int32_t Sea::node(int x, int y, int z) {
	if ((N.n + 1) * 2 > slot.n) {
		int64_t m = slot.n ? slot.n * 2 : 4096;
		slot.fill(m, -1);
		for (int64_t i = 0; i < N.n; i++) {
			uint64_t s = place(N[i].x, N[i].y, N[i].z) & (uint64_t)(m - 1);
			while (slot[(int64_t)s] >= 0) s = (s + 1) & (uint64_t)(m - 1);
			slot[(int64_t)s] = (int32_t)i;
		}
	}
	uint64_t s = place(x, y, z) & (uint64_t)(slot.n - 1);
	for (; slot[(int64_t)s] >= 0; s = (s + 1) & (uint64_t)(slot.n - 1)) {
		const Node &o = N[slot[(int64_t)s]];
		if (o.x == x && o.y == y && o.z == z) return slot[(int64_t)s];
	}
	V3 v((float)x, (float)y, (float)z);
	bool shell = absd(v.len() * CELL - R) <= CELL * 0.62;
	int32_t i = (int32_t)N.n;
	N.add(Node{ x, y, z, 0, -1.0, INF, v.unit(), -1, shell, false });
	slot[(int64_t)s] = i;
	return i;
}

double Sea::cost(int32_t i) {
	if (N[i].cost >= 0.0) return N[i].cost;
	V3 d = N[i].u;
	double k = 0.0, depth = -g->raw(d);
	if (depth >= DEEP) {
		k = 1.0 + 2.0 * clampd((12.0 - depth) / 8.0, 0.0, 1.0);
		V3 a = d.cross(absd(d.y) < 0.9 ? V3(0.0, 1.0, 0.0) : V3(1.0, 0.0, 0.0)).unit();
		V3 b = d.cross(a);
		const V3 o[4] = { a, -a, b, -b };
		for (V3 e : o) {
			if (-g->raw((d * R + e * CELL * 0.5).unit()) < FAIR) {
				k = 0.0;
				break;
			}
		}
	}
	N[i].cost = k;
	return k;
}

void Sea::near(V3 d, GDExtensionVariantPtr r) {
	V3 q = per(d * R, CELL);
	auto round = [](float v) { double a = absd(v), t = floor(a); if (a - t >= 0.5) t += 1.0; return (int)(v < 0.0f ? -t : t); };   // (half away from zero)
	int c[3] = { round(q.x), round(q.y), round(q.z) };
	int32_t best = node(c[0], c[1], c[2]);
	if (!(cost(best) > 0.0)) {
		best = -1;
		double bd = INF;
		for (int x = -2; x <= 2; x++) for (int y = -2; y <= 2; y++) for (int z = -2; z <= 2; z++) {
			int32_t n = node(c[0] + x, c[1] + y, c[2] + z);
			if (!N[n].shell) continue;
			double dist = (N[n].u - d).len();
			if (dist < bd && cost(n) > 0.0) {
				bd = dist;
				best = n;
			}
		}
	}
	int32_t *o = (int32_t *)gd::make_packed(r, T_I32, best < 0 ? 0 : 3);
	if (best >= 0) { o[0] = N[best].x; o[1] = N[best].y; o[2] = N[best].z; }
}

// [from (3), want (its cells' x, y, z one after another), NEAREST, MAX_CELLS, MAX_ROUTE, stop] -> [want's number, m, its cells...] a way found
void Sea::spread(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<int32_t> from, want;
	from.take(a[0], T_I32);
	want.take(a[1], T_I32);
	int64_t nearest = gd::whole(a[2]), most = gd::whole(a[3]);
	double longest = gd::num(a[4]);
	Halt stop(a[5]);
	int wn = want.n / 3;
	List<int32_t> goal;
	goal.size(wn);
	for (int i = 0; i < wn; i++) goal[i] = node(want[i * 3], want[i * 3 + 1], want[i * 3 + 2]);
	epoch++;
	auto fresh = [&](int32_t i) {
		Node &o = N[i];
		if (o.epoch != epoch) { o.epoch = epoch; o.dist = INF; o.prev = -1; o.done = false; }
	};
	int32_t s = node(from[0], from[1], from[2]);
	fresh(s);
	N[s].dist = 0.0;
	Heap h;
	h.push(0.0, s);
	int64_t left = wn, out = 0, seen = 0;
	Grow<int32_t> cells, start, which;
	Grow<double> len;
	bool off = false;
	while (h.f.n && left > 0 && out < nearest && seen < most) {
		double f = h.f[0];
		int32_t c = h.k[0];
		h.pop();
		if (N[c].done) continue;
		N[c].done = true;
		seen++;
		if (seen % 512 == 0 && stop.on()) { off = true; break; }
		if (f > longest * 1.6) break;
		int hit = -1;
		for (int i = 0; i < wn; i++) if (goal[i] == c) hit = i;
		if (hit >= 0) {
			double L = 0.0;
			int64_t first = cells.n;
			for (int32_t at = c; at >= 0; at = N[at].prev) {
				cells.add(at);
				int32_t pv = N[at].prev;
				if (pv >= 0) L += (N[at].u - N[pv].u).len() * R;
			}
			for (int64_t i = first, j = cells.n - 1; i < j; i++, j--) { int32_t t = cells[i]; cells[i] = cells[j]; cells[j] = t; }
			if (L <= longest) {
				which.add(hit);
				len.add(L);
				start.add((int32_t)first);
				out++;
			} else cells.n = first;
			left--;
			continue;
		}
		V3 pc = N[c].u;
		int cx = N[c].x, cy = N[c].y, cz = N[c].z;
		for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
			if (!x && !y && !z) continue;
			int32_t n = node(cx + x, cy + y, cz + z);
			if (!N[n].shell) continue;
			fresh(n);
			if (N[n].done) continue;
			double k = cost(n);
			if (k <= 0.0) continue;
			double nd = f + (N[n].u - pc).len() * R * k;
			if (nd < N[n].dist) {
				N[n].dist = nd;
				N[n].prev = c;
				h.push((float)nd, n);
			}
		}
	}
	start.add((int32_t)cells.n);
	int64_t ways = off ? 0 : which.n;
	gd::make_array(r, ways * 3);
	const void *l = gd::inside(r, ARR);
	for (int64_t i = 0; i < ways; i++) {
		gd::ret_int(gd::item(l, i * 3), which[i]);
		gd::ret_num(gd::item(l, i * 3 + 1), len[i]);
		int64_t n = start[i + 1] - start[i];
		int32_t *o = (int32_t *)gd::make_packed(gd::item(l, i * 3 + 2), T_I32, n * 3);
		for (int64_t j = 0; j < n; j++) {
			const Node &q = N[cells[start[i] + j]];
			o[j * 3] = q.x; o[j * 3 + 1] = q.y; o[j * 3 + 2] = q.z;
		}
	}
	from.drop(); want.drop(); goal.drop();
	h.f.free(); h.k.free();
}

// --- The roads -----------------------------------------------------------------------------

// [the ground's handle, the water's (0 none), the way's middles (nu + 1), its side axis, wet, R, cs, su, nv, fields ([to its
// frame, its zone] each)] -> the cells' directions along the way found, goal last (none: empty)
void Ways::road(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	const Ground *g = (const Ground *)gd::whole(a[0]);
	const Water *wt = (const Water *)gd::whole(a[1]);
	List<V3> base;
	base.take(a[2], T_V3);
	V3 axis = gd::vec3(a[3]);
	double wet = gd::num(a[4]), R = gd::num(a[5]), cs = gd::num(a[6]), su = gd::num(a[7]);
	int nv = (int)gd::whole(a[8]), nu = base.n - 1, W = nv * 2 + 1;
	const void *fl = gd::inside(a[9], ARR);
	int64_t fields = gd::count(fl, ARR);
	int64_t N = (int64_t)(nu + 1) * W;
	List<V3> dirs;
	List<float> hs, gs;
	List<uint8_t> shut, near, closed;
	List<int32_t> from;
	dirs.size(N); hs.size(N); gs.size(N); shut.size(N); near.size(N); closed.size(N); from.size(N);
	for (int64_t i = 0; i < N; i++) { shut[i] = near[i] = closed[i] = 0; gs[i] = (float)INF; from[i] = -1; }
	bool open_sea = g->sea == 1 || g->sea == 3;
	for (int iu = 0; iu <= nu; iu++) for (int iv = 0; iv < W; iv++) {
		double va = (double)(iv - nv) * cs / R;
		V3 d = (base[iu] * cos(va) + axis * sin(va)).unit();
		int64_t k = (int64_t)iu * W + iv;
		dirs[k] = d;
		double h = g->height(d, 7);
		hs[k] = (float)h;
		if (open_sea && h < 1.2) shut[k] = 1;
		else if (g->sea == 2 && h < 0.5) shut[k] = 2;
		else if (wt && wt->by(d)) {
			near[k] = 1;
			int wc = wt->crossing(d);
			shut[k] = wc == 2 ? 1 : (wc == 1 ? 3 : 0);
		}
		if (fields) {
			V3 p = d * R;
			for (int64_t i = 0; i < fields; i++) {
				const void *e = gd::inside(gd::item(fl, i), ARR);
				const float *m = gd::placing(gd::item(e, 0));
				V3 z = gd::vec3(gd::item(e, 1));
				V3 l(V3(m[0], m[1], m[2]).dot(p) + m[9], V3(m[3], m[4], m[5]).dot(p) + m[10], V3(m[6], m[7], m[8]).dot(p) + m[11]);
				if (l.x > z.x - cs && l.x < z.y + cs && absd(l.z) < z.z + cs && absd(l.y) < 200.0) {
					shut[k] = 1;
					break;
				}
			}
		}
	}
	int64_t start = nv, goal = (int64_t)nu * W + nv;
	shut[start] = 0;
	shut[goal] = 0;
	gs[start] = 0.0f;
	Heap hp;
	hp.push(0.0, (int32_t)start);
	static const int DU[16] = { -1, -1, -1, 0, 0, 1, 1, 1, -2, -2, -1, -1, 1, 1, 2, 2 };
	static const int DV[16] = { -1, 0, 1, -1, 1, -1, 0, 1, -1, 1, -2, 2, -2, 2, -1, 1 };
	static const double T[4] = { 0.2, 0.4, 0.6, 0.8 };
	bool found = false;
	int64_t pops = 0;
	while (hp.k.n) {
		int64_t k = hp.k[0];
		hp.pop();
		if (closed[k]) continue;
		closed[k] = 1;
		pops++;
		if (k == goal) { found = true; break; }
		if (pops > N * 2) break;
		int iu = (int)(k / W), iv = (int)(k % W);
		for (int m = 0; m < 16; m++) {
			int ju = iu + DU[m], jv = iv + DV[m];
			if (ju < 0 || ju > nu || jv < 0 || jv >= W) continue;
			int64_t j = (int64_t)ju * W + jv;
			if (closed[j] || (shut[j] == 1 && wet <= 0.0)) continue;
			double du = (double)DU[m] * su, dv = (double)DV[m] * cs;
			double run = __builtin_sqrt(du * du + dv * dv);
			double grade = absd((double)hs[j] - (double)hs[k]) / run;
			double cost = run * (1.0 + 28.0 * grade * grade);
			if (grade > 0.28) cost += run * 40.0;
			if (near[k] || near[j]) {
				int wc = 0;
				for (double t : T) {
					int c = wt->crossing(mixed(dirs[k], dirs[j], t).unit());
					if (c > wc) wc = c;
				}
				if (wc == 2 && wet <= 0.0) continue;
				if (wc >= 1 || shut[j] == 3) cost *= 5.0;
			}
			if (shut[j] == 2) cost *= 2.5;
			else if (shut[j] == 1) cost = run * 14.0;
			double ng = (double)gs[k] + cost;
			if (ng < (double)gs[j]) {
				gs[j] = (float)ng;
				from[j] = (int32_t)k;
				double hu = (double)(nu - ju) * su, hv = (double)(jv - nv) * cs;
				hp.push((float)(ng + __builtin_sqrt(hu * hu + hv * hv)), (int32_t)j);
			}
		}
	}
	int64_t n = 0;
	if (found) for (int64_t k = goal; k != -1; k = from[k]) n++;
	V3 *o = (V3 *)gd::make_packed(r, T_V3, n);
	if (found) for (int64_t k = goal; k != -1; k = from[k]) o[--n] = dirs[k];
	base.drop(); dirs.drop(); hs.drop(); gs.drop(); shut.drop(); near.drop(); closed.drop(); from.drop();
	hp.f.free(); hp.k.free();
}

// --- The rivers ----------------------------------------------------------------------------

// [raw, nb (8 a cell), dirs, R, stop] -> [fill, order, recv, acc]
void Ways::flood(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<float> raw;
	List<int32_t> nb;
	List<V3> dirs;
	raw.take(a[0], T_F32);
	nb.take(a[1], T_I32);
	dirs.take(a[2], T_V3);
	double R = gd::num(a[3]);
	Halt stop(a[4]);
	int M = raw.n;
	gd::make_array(r, 4);
	const void *l = gd::inside(r, ARR);
	float *fill = (float *)gd::make_packed(gd::item(l, 0), T_F32, M);
	if (M) __builtin_memcpy(fill, raw.p, sizeof(float) * (size_t)M);
	List<uint8_t> seen;
	seen.size(M);
	Heap h;
	Grow<int32_t> order;
	for (int k = 0; k < M; k++) seen[k] = 0;
	for (int k = 0; k < M; k++) {
		if (!(raw[k] < 0.0f)) continue;
		seen[k] = 1;
		for (int q = 0; q < 8; q++) {
			int n = nb[k * 8 + q];
			if (n >= 0 && raw[n] >= 0.0f) { h.push(raw[k], k); break; }
		}
	}
	while (h.k.n) {
		if ((order.n & 511) == 0 && stop.on()) break;
		int c = h.k[0];
		h.pop();
		order.add(c);
		for (int q = 0; q < 8; q++) {
			int n = nb[c * 8 + q];
			if (n < 0 || seen[n]) continue;
			seen[n] = 1;
			fill[n] = (float)maxd(raw[n], (double)fill[c] + 0.01);
			h.push(fill[n], n);
		}
	}
	int32_t *od = (int32_t *)gd::make_packed(gd::item(l, 1), T_I32, order.n);
	if (order.n) __builtin_memcpy(od, order.p, sizeof(int32_t) * (size_t)order.n);
	int32_t *recv = (int32_t *)gd::make_packed(gd::item(l, 2), T_I32, M);
	for (int k = 0; k < M; k++) {
		recv[k] = -1;
		if (raw[k] < 0.0f) continue;
		int best = -1;
		double bs = 0.0;
		for (int q = 0; q < 8; q++) {
			int n = nb[k * 8 + q];
			if (n < 0) continue;
			double dd = (dirs[n] - dirs[k]).len() * R;
			double s = ((double)fill[k] - (double)fill[n]) / maxd(dd, 1.0);
			if (s > bs) { bs = s; best = n; }
		}
		recv[k] = best;
	}
	int32_t *acc = (int32_t *)gd::make_packed(gd::item(l, 3), T_I32, M);
	for (int k = 0; k < M; k++) acc[k] = 1;
	for (int64_t i = order.n - 1; i >= 0; i--) {
		int k = order[i];
		if (recv[k] >= 0) acc[recv[k]] += acc[k];
	}
	raw.drop(); nb.drop(); dirs.drop(); seen.drop();
	h.f.free(); h.k.free();
}

namespace {
struct Lists {   // (numbers listed by key, the keys in the order they came)
	struct One { int32_t key, n, first, last; };
	Grow<One> of;
	Grow<int32_t> slot, item, next;
	void add(int32_t key, int32_t v) {
		if ((of.n + 1) * 2 > slot.n) {
			int64_t m = slot.n ? slot.n * 2 : 1024;
			slot.fill(m, -1);
			for (int64_t i = 0; i < of.n; i++) *at(of[i].key) = (int32_t)i;
		}
		int32_t *s = at(key);
		if (*s < 0) {
			*s = (int32_t)of.n;
			of.add(One{ key, 0, -1, -1 });
		}
		One &o = of[*s];
		int32_t e = (int32_t)item.n;
		item.add(v);
		next.add(-1);
		if (o.n) next[o.last] = e; else o.first = e;
		o.last = e;
		o.n++;
	}
	int32_t *at(int32_t key) {
		uint64_t h = ((uint32_t)key * 2654435761u) >> 4;
		for (;; h++) {
			int32_t *s = &slot[(int64_t)(h & (uint64_t)(slot.n - 1))];
			if (*s < 0 || of[*s].key == key) return s;
		}
	}
};
}

// [points (planet-local), each one's reach (m), cells a face side, R, stop] -> [the cells' keys, how many each, their points' numbers]
void Ways::hash(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<V3> pts;
	List<double> reach;
	pts.take(a[0], T_V3);
	reach.take(a[1], T_F64);
	int m = (int)gd::whole(a[2]);
	double R = gd::num(a[3]);
	Halt stop(a[4]);
	Lists L;
	Grow<int32_t> seen;
	bool off = false;
	for (int i = 0; i < pts.n; i++) {
		if ((i & 127) == 0 && stop.on()) { off = true; break; }
		V3 p = pts[i], d = per(p, R);
		double ax = absd(d.x), ay = absd(d.y), az = absd(d.z);
		V3 c;
		if (ax >= ay && ax >= az) c = V3(d.x > 0.0f ? 0.0 : 1.0, d.y / ax, d.z / ax);
		else if (ay >= az) c = V3(d.y > 0.0f ? 2.0 : 3.0, d.x / ay, d.z / ay);
		else c = V3(d.z > 0.0f ? 4.0 : 5.0, d.x / az, d.y / az);
		double u = c.y, v = c.z, da = reach[i] / R * (1.0 + u * u + v * v) * 1.1;
		if (absd(u) + da < 1.0 && absd(v) + da < 1.0) {
			int f = (int)c.x;
			int i0 = clampi((int64_t)((u - da + 1.0) * 0.5 * m), 0, m - 1), i1 = clampi((int64_t)((u + da + 1.0) * 0.5 * m), 0, m - 1);
			int j0 = clampi((int64_t)((v - da + 1.0) * 0.5 * m), 0, m - 1), j1 = clampi((int64_t)((v + da + 1.0) * 0.5 * m), 0, m - 1);
			for (int jj = j0; jj <= j1; jj++) for (int ii = i0; ii <= i1; ii++) L.add((f * m + jj) * m + ii, i);
			continue;
		}
		V3 t1 = d.cross(ay < 0.9 ? V3(0.0, 1.0, 0.0) : V3(1.0, 0.0, 0.0)).unit(), t2 = d.cross(t1);
		double cell = 2.0 * R / m;
		int k = (int)-floor(-((reach[i] + cell) / (cell * 0.45)));
		double sp = (reach[i] + cell) / k;
		seen.n = 0;
		for (int x = -k; x <= k; x++) for (int y = -k; y <= k; y++) {
			if (x * x + y * y > k * k) continue;
			int key = Water::qkey((p + (t1 * (double)x + t2 * (double)y) * sp).unit(), m);
			bool had = false;
			for (int64_t q = seen.n - 1; q >= 0 && !had; q--) had = seen[q] == key;
			if (had) continue;
			seen.add(key);
			L.add(key, i);
		}
	}
	int64_t n = off ? 0 : L.of.n;
	gd::make_array(r, 3);
	const void *l = gd::inside(r, ARR);
	int32_t *key = (int32_t *)gd::make_packed(gd::item(l, 0), T_I32, n);
	int32_t *num = (int32_t *)gd::make_packed(gd::item(l, 1), T_I32, n);
	int32_t *all = (int32_t *)gd::make_packed(gd::item(l, 2), T_I32, off ? 0 : L.item.n);
	int64_t w = 0;
	for (int64_t i = 0; i < n; i++) {
		key[i] = L.of[i].key;
		num[i] = L.of[i].n;
		for (int32_t e = L.of[i].first; e >= 0; e = L.next[e]) all[w++] = L.item[e];
	}
	pts.drop(); reach.drop();
}

// (river_traffic.gd's _sea_way) [ground, water (0 none), c, ex, ez, R, pa, pb, SEA_CELL, SEA_DEPTH, SEA_ENDS, SEA_MARGIN] -> the
// way's points on the plane, pulled straight (none: empty)
void Ways::sea_way(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	const Ground *g = (const Ground *)gd::whole(a[0]);
	const Water *wt = (const Water *)gd::whole(a[1]);
	V3 c = gd::vec3(a[2]), ex = gd::vec3(a[3]), ez = gd::vec3(a[4]);
	double R = gd::num(a[5]);
	V2 pa = gd::vec2(a[6]), pb = gd::vec2(a[7]);
	double DEEP = gd::num(a[9]), ENDS = gd::num(a[10]), MARGIN = gd::num(a[11]);
	float mg = (float)MARGIN;
	V2 lo = { (pa.x < pb.x ? pa.x : pb.x) - mg, (pa.y < pb.y ? pa.y : pb.y) - mg }, hi = { (pa.x > pb.x ? pa.x : pb.x) + mg, (pa.y > pb.y ? pa.y : pb.y) + mg };
	double lx = lo.x, ly = lo.y, wx = (double)hi.x - lx, wy = (double)hi.y - ly;
	double cs = maxd(gd::num(a[8]), maxd(wx, wy) / 280.0);
	int64_t nx = (int64_t)(wx / cs) + 1, nz = (int64_t)(wy / cs) + 1, total = nx * nz;
	if (total > 120000) { gd::make_packed(r, T_V2, 0); return; }
	auto mid = [&](int64_t i) {
		float k = (float)cs, x = (float)((double)(i % nx) + 0.5) * k, y = (float)((double)(i / nx) + 0.5) * k;
		return V2{ lo.x + x, lo.y + y };
	};
	auto cell = [&](V2 v) { return (int64_t)clampi((int64_t)(((double)v.x - lx) / cs), 0, (int)nx - 1) + (int64_t)clampi((int64_t)(((double)v.y - ly) / cs), 0, (int)nz - 1) * nx; };
	auto far = [](V2 p, V2 q) { float x = p.x - q.x, y = p.y - q.y; return (double)__builtin_sqrtf(x * x + y * y); };
	List<float> depth, dist;
	List<int32_t> prev;
	depth.size(total); dist.size(total); prev.size(total);
	for (int64_t i = 0; i < total; i++) {
		V2 m = mid(i);
		V3 q = (c * R + ex * (double)m.x + ez * (double)m.y).unit();
		depth[i] = (float)-g->raw(q);
		if ((double)depth[i] < DEEP + 0.1 && wt && wt->level(q, 2.0) > -1e8) depth[i] = (float)(DEEP + 0.1);
		dist[i] = (float)INF;
		prev[i] = -1;
	}
	int64_t s = cell(pa), e = cell(pb);
	double near_s = far(mid(s), pa);
	auto wet = [&](int64_t i) { return (double)depth[i] > DEEP || i == s || i == e; };
	auto open = [&](int64_t i, V2 at) { return wet(i) || ((double)depth[i] > 0.02 && (far(at, pa) < ENDS + near_s || far(at, pb) < ENDS)); };
	Heap h;
	dist[s] = 0.0f;
	h.push(0.0, (int32_t)s);
	bool found = false;
	while (h.k.n) {
		int64_t ci = h.k[0];
		double dc = h.f[0];
		h.pop();
		if (dc > (double)dist[ci]) continue;
		if (ci == e) { found = true; break; }
		int64_t cx = ci % nx, cz = ci / nx;
		for (int dz = -1; dz <= 1; dz++) for (int dx = -1; dx <= 1; dx++) {
			if (!dx && !dz) continue;
			int64_t x = cx + dx, z = cz + dz;
			if (x < 0 || z < 0 || x >= nx || z >= nz) continue;
			int64_t ni = x + z * nx;
			if (!open(ni, mid(ni))) continue;
			double nd = dc + cs * (dx && dz ? 1.4142 : 1.0) * (1.0 + 2.0 / maxd(depth[ni], 0.5));
			if (nd < (double)dist[ni]) {
				dist[ni] = (float)nd;
				prev[ni] = (int32_t)ci;
				h.push(nd, (int32_t)ni);
			}
		}
	}
	Grow<int32_t> way;
	Grow<V2> out;
	if (found) {
		for (int64_t k = e; k >= 0; k = prev[k]) way.add((int32_t)k);
		for (int64_t i = 0, j = way.n - 1; i < j; i++, j--) { int32_t t = way[i]; way[i] = way[j]; way[j] = t; }
		out.add(pa);
		int64_t at = 0;
		while (at < way.n - 1) {
			int64_t nxt = at + 1;
			for (int64_t j = way.n - 1; j > at + 1; j--) {
				V2 p0 = mid(way[at]), p1 = mid(way[j]);
				bool clear = true;
				int64_t n = (int64_t)(far(p0, p1) / (cs * 0.5)) + 1;
				for (int64_t q = 1; q < n && clear; q++) {
					float t = (float)((double)q / (double)n);
					V2 p = { p0.x + (p1.x - p0.x) * t, p0.y + (p1.y - p0.y) * t };
					clear = open(cell(p), p);
				}
				if (clear) { nxt = j; break; }
			}
			at = nxt;
			if (at < way.n - 1) out.add(mid(way[at]));
		}
		out.add(pb);
	}
	V2 *o = (V2 *)gd::make_packed(r, T_V2, out.n);
	for (int64_t i = 0; i < out.n; i++) o[i] = out[i];
	depth.drop(); dist.drop(); prev.drop();
	h.f.free(); h.k.free();
}

// (waters_look.gd's _lake) [water, ground (0 none), li, c, R, t1, t2, reach, n, lv, shore, flat, OVER_LO] -> [points, normals, UVs, indices]
void Ways::lake(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	const Water *w = (const Water *)gd::whole(a[0]);
	const Ground *g = (const Ground *)gd::whole(a[1]);
	int li = (int)gd::whole(a[2]);
	V3 c = gd::vec3(a[3]), t1 = gd::vec3(a[5]), t2 = gd::vec3(a[6]);
	double R = gd::num(a[4]), reach = gd::num(a[7]), lv = gd::num(a[9]), shore = gd::num(a[10]), flat = gd::num(a[11]), OVER = gd::num(a[12]);
	int64_t n = gd::whole(a[8]), G = n + 1;
	double sp = reach * 2.0 / (double)n;
	List<float> m;
	List<V3> dirs;
	List<int32_t> at;
	m.size(G * G); dirs.size(G * G); at.size(G * G);
	for (int64_t j = 0; j < G; j++) for (int64_t i = 0; i < G; i++) {
		V3 d = (c * R + t1 * (-reach + (double)i * sp) + t2 * (-reach + (double)j * sp)).unit();
		V3 f = w->lake(d);
		double mk = (int)f.z == li ? (double)f.x : 0.0;
		if (g && mk > OVER && mk < shore && g->height(d, 7) < lv - 0.03) mk = maxd(mk, shore + (mk - OVER) - 0.06);
		dirs[j * G + i] = d;
		m[j * G + i] = (float)mk;
		at[j * G + i] = -1;
	}
	static const int TWO[6] = { 0, 1, 2, 1, 3, 2 };
	Grow<V3> v, nn;
	Grow<V2> uv;
	Grow<int32_t> ix;
	for (int64_t j = 0; j < n; j++) for (int64_t i = 0; i < n; i++) {
		int64_t k = j * G + i;
		if (maxd(maxd(m[k], m[k + 1]), maxd(m[k + G], m[k + G + 1])) < shore) continue;
		const int64_t K[4] = { k, k + 1, k + G, k + G + 1 };
		int32_t q[4];
		for (int e = 0; e < 4; e++) {
			int64_t kk = K[e];
			if (at[kk] < 0) {
				at[kk] = (int32_t)v.n;
				V3 p = dirs[kk] * (R + lv + 0.02);
				if (flat > 0.0) p = mixed(p, p - c * ((double)p.dot(c) - (R + lv + 0.02)), flat);
				v.add(p);
				nn.add(dirs[kk]);
				uv.add(V2{ (float)((double)m[kk] - shore), 1.0f });
			}
			q[e] = at[kk];
		}
		for (int e : TWO) ix.add(q[e]);
	}
	if (ix.n >= 3) {   // (_wind: facing up)
		V3 p = v[ix[0]];
		if ((v[ix[1]] - p).cross(v[ix[2]] - p).dot(p) > 0.0f) for (int64_t t = 0; t < ix.n; t += 3) { int32_t x = ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = x; }
	}
	gd::make_array(r, 4);
	const void *l = gd::inside(r, ARR);
	V3 *ov = (V3 *)gd::make_packed(gd::item(l, 0), T_V3, v.n), *on = (V3 *)gd::make_packed(gd::item(l, 1), T_V3, v.n);
	V2 *ou = (V2 *)gd::make_packed(gd::item(l, 2), T_V2, v.n);
	int32_t *oi = (int32_t *)gd::make_packed(gd::item(l, 3), T_I32, ix.n);
	for (int64_t i = 0; i < v.n; i++) { ov[i] = v[i]; on[i] = nn[i]; ou[i] = uv[i]; }
	for (int64_t i = 0; i < ix.n; i++) oi[i] = ix[i];
	m.drop(); dirs.drop(); at.drop();
}

// (lod_kit.gd's _Targeted) [points, indices, how near is one place] -> [places, the indices in them, per place where its points begin (one more: the end), its points]
void Ways::weld(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<V3> vs;
	List<int32_t> ix;
	vs.take(a[0], T_V3);
	ix.take(a[1], T_I32);
	float q = (float)gd::num(a[2]);
	Grow<int32_t> slot, first, weld;
	int64_t size = 64;
	while (size < (int64_t)vs.n * 2) size *= 2;
	slot.fill(size, -1);
	weld.room(vs.n);
	auto key = [&](V3 p, int64_t *k) {
		k[0] = (int64_t)floor((double)(p.x / q) + 0.5);
		k[1] = (int64_t)floor((double)(p.y / q) + 0.5);
		k[2] = (int64_t)floor((double)(p.z / q) + 0.5);
	};
	for (int i = 0; i < vs.n; i++) {
		int64_t k[3], o[3];
		key(vs[i], k);
		uint64_t s = place((int)k[0], (int)k[1], (int)k[2]) & (uint64_t)(size - 1);
		for (; slot[(int64_t)s] >= 0; s = (s + 1) & (uint64_t)(size - 1)) {
			key(vs[first[slot[(int64_t)s]]], o);
			if (o[0] == k[0] && o[1] == k[1] && o[2] == k[2]) break;
		}
		if (slot[(int64_t)s] < 0) {
			slot[(int64_t)s] = (int32_t)first.n;
			first.add(i);
		}
		weld.add(slot[(int64_t)s]);
	}
	gd::make_array(r, 4);
	const void *l = gd::inside(r, ARR);
	V3 *wv = (V3 *)gd::make_packed(gd::item(l, 0), T_V3, first.n);
	for (int64_t i = 0; i < first.n; i++) wv[i] = vs[first[i]];
	int32_t *wi = (int32_t *)gd::make_packed(gd::item(l, 1), T_I32, ix.n);
	for (int i = 0; i < ix.n; i++) wi[i] = weld[ix[i]];
	int32_t *from = (int32_t *)gd::make_packed(gd::item(l, 2), T_I32, first.n + 1);
	int32_t *of = (int32_t *)gd::make_packed(gd::item(l, 3), T_I32, vs.n);
	for (int64_t i = 0; i <= first.n; i++) from[i] = 0;
	for (int i = 0; i < vs.n; i++) from[weld[i] + 1]++;
	for (int64_t i = 0; i < first.n; i++) from[i + 1] += from[i];
	for (int64_t i = 0; i < first.n; i++) first[i] = from[i];
	for (int i = 0; i < vs.n; i++) of[first[weld[i]]++] = i;
	vs.drop(); ix.drop();
}

// (its indices()) [a level's triangles over the places, the places, where each one's points begin, its points, normals] -> the
// triangles over the points: at each corner the one whose normal faces it best
void Ways::facing(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<int32_t> li, from, of;
	List<V3> wv, ns;
	li.take(a[0], T_I32);
	wv.take(a[1], T_V3);
	from.take(a[2], T_I32);
	of.take(a[3], T_I32);
	ns.take(a[4], T_V3);
	int32_t *o = (int32_t *)gd::make_packed(r, T_I32, li.n);
	for (int t = 0; t + 2 < li.n; t += 3) {
		V3 p = wv[li[t]], fn = (wv[li[t + 2]] - p).cross(wv[li[t + 1]] - p);
		for (int c = 0; c < 3; c++) {
			int32_t w = li[t + c], best = of[from[w]];
			if (from[w + 1] - from[w] > 1 && ns.n) {
				float bd = -__builtin_inff();
				for (int32_t e = from[w]; e < from[w + 1]; e++) {
					float d = ns[of[e]].dot(fn);
					if (d > bd) { bd = d; best = of[e]; }
				}
			}
			o[t + c] = best;
		}
	}
	li.drop(); wv.drop(); from.drop(); of.drop(); ns.drop();
}

// --- A hull's grid -------------------------------------------------------------------------

void Ways::bounds(GDExtensionConstVariantPtr v, GDExtensionVariantPtr r) {   // (points' box as AABB.expand grows it: [where, size])
	List<V3> p;
	p.take(v, T_V3);
	V3 b, s;
	if (p.n) b = p[0];
	for (int i = 0; i < p.n; i++) {
		V3 q = p[i], e = b + s;
		if (q.x < b.x) b.x = q.x;
		if (q.y < b.y) b.y = q.y;
		if (q.z < b.z) b.z = q.z;
		if (q.x > e.x) e.x = q.x;
		if (q.y > e.y) e.y = q.y;
		if (q.z > e.z) e.z = q.z;
		s = e - b;
	}
	V3 *o = (V3 *)gd::make_packed(r, T_V3, 2);
	o[0] = b;
	o[1] = s;
	p.drop();
}

static constexpr double FAR = 1e9;   // (cosmos_hull_grid.gd's)

static bool edt(float *f, const int64_t *dims, const Halt &stop) {
	const int64_t strides[3] = { 1, dims[0], dims[0] * dims[1] };
	for (int ax = 0; ax < 3; ax++) {
		int n = (int)dims[ax];
		int64_t st = strides[ax];
		List<float> line, zz;
		List<int32_t> v;
		line.size(n);
		zz.size(n + 1);
		v.size(n);
		int64_t oa = dims[(ax + 1) % 3], ob = dims[(ax + 2) % 3], sa = strides[(ax + 1) % 3], sb = strides[(ax + 2) % 3];
		for (int64_t b = 0; b < ob; b++) {
			if (stop.on()) { line.drop(); zz.drop(); v.drop(); return false; }
			for (int64_t a = 0; a < oa; a++) {
				float *at = f + a * sa + b * sb;
				bool src = false, left = false;
				for (int q = 0; q < n; q++) {
					float x = at[q * st];
					line[q] = x;
					src |= x < (float)FAR;
					left |= x > 0.0f;
				}
				if (!src || !left) continue;
				int k = 0;
				v[0] = 0;
				zz[0] = (float)-FAR;
				zz[1] = (float)FAR;
				for (int q = 1; q < n; q++) {
					double fq = line[q];
					if (fq >= FAR) continue;
					if (line[v[0]] >= FAR) { v[0] = q; continue; }
					double s = ((fq + (double)((int64_t)q * q)) - ((double)line[v[k]] + (double)((int64_t)v[k] * v[k]))) / (2.0 * (q - v[k]));
					while (s <= (double)zz[k]) {
						k--;
						s = ((fq + (double)((int64_t)q * q)) - ((double)line[v[k]] + (double)((int64_t)v[k] * v[k]))) / (2.0 * (q - v[k]));
					}
					k++;
					v[k] = q;
					zz[k] = (float)s;
					zz[k + 1] = (float)FAR;
				}
				k = 0;
				for (int q = 0; q < n; q++) {
					while (zz[k + 1] < (double)q) k++;
					int64_t dq = q - v[k];
					at[q * st] = (float)((double)(dq * dq) + (double)line[v[k]]);
				}
			}
		}
		line.drop(); zz.drop(); v.drop();
	}
	return true;
}

// [triangles' points, org, 1 / cell, nx, ny, nz, Q, stop] -> [the distances (bytes), cells solid, the solid ones' lowest, their highest] ([]: given up)
void Ways::hull(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<V3> all;
	all.take(a[0], T_V3);
	V3 org = gd::vec3(a[1]);
	double inv = gd::num(a[2]), Q = gd::num(a[6]);
	int64_t dims[3] = { gd::whole(a[3]), gd::whole(a[4]), gd::whole(a[5]) };
	Halt stop(a[7]);
	int64_t nx = dims[0], ny = dims[1], nz = dims[2], nxy = nx * ny, total = nxy * nz;
	List<uint8_t> occ;
	occ.size(total);
	__builtin_memset(occ.p, 0, (size_t)total);
	bool off = false;
	for (int64_t k = 0; k + 2 < all.n && !off; k += 3) {
		if ((k & 1023) == 0 && stop.on()) off = true;
		V3 p0 = (all[k] - org) * inv, p1 = (all[k + 1] - org) * inv, p2 = (all[k + 2] - org) * inv;
		double far = maxd((p1 - p0).len(), maxd((p2 - p1).len(), (p0 - p2).len()));
		int n = (int)-floor(-(far * 2.0));
		if (n <= 0) {
			occ[(int64_t)p0.x + nx * ((int64_t)p0.y + ny * (int64_t)p0.z)] = 1;
			continue;
		}
		V3 ab = per(p1 - p0, n), ac = per(p2 - p0, n);
		for (int i = 0; i <= n; i++) {
			V3 p = p0 + ab * (double)i;
			for (int j = 0; j <= n - i; j++) {
				occ[(int64_t)p.x + nx * ((int64_t)p.y + ny * (int64_t)p.z)] = 1;
				p = p + ac;
			}
		}
	}
	Grow<int32_t> stack;
	for (int64_t z = 0, i = 0; z < nz; z++) for (int64_t y = 0; y < ny; y++) for (int64_t x = 0; x < nx; x++, i++) {
		if (x == 0 || y == 0 || z == 0 || x == nx - 1 || y == ny - 1 || z == nz - 1) occ[i] = 2;
		else if ((x == 1 || y == 1 || z == 1 || x == nx - 2 || y == ny - 2 || z == nz - 2) && occ[i] == 0) {
			occ[i] = 2;
			stack.add((int32_t)i);
		}
	}
	const int64_t to[6] = { -1, 1, -nx, nx, -nxy, nxy };
	while (stack.n && !off) {
		int64_t i = stack[--stack.n];
		for (int64_t t : to) if (occ[i + t] == 0) {
			occ[i + t] = 2;
			stack.add((int32_t)(i + t));
		}
	}
	List<float> out, in;
	out.size(total);
	in.size(total);
	int64_t solid = 0, lo[3] = { nx, ny, nz }, hi[3] = { -1, -1, -1 };
	for (int64_t z = 0, i = 0; z < nz; z++) for (int64_t y = 0; y < ny; y++) for (int64_t x = 0; x < nx; x++, i++) {
		if (occ[i] == 2) { out[i] = (float)FAR; in[i] = 0.0f; continue; }
		out[i] = 0.0f;
		in[i] = (float)FAR;
		solid++;
		const int64_t c[3] = { x, y, z };
		for (int q = 0; q < 3; q++) {
			if (c[q] < lo[q]) lo[q] = c[q];
			if (c[q] > hi[q]) hi[q] = c[q];
		}
	}
	off = off || !edt(out.p, dims, stop) || !edt(in.p, dims, stop);
	gd::make_array(r, off ? 0 : 4);
	if (!off) {
		const void *l = gd::inside(r, ARR);
		uint8_t *sdf = (uint8_t *)gd::make_packed(gd::item(l, 0), T_U8, total);
		for (int64_t i = 0; i < total; i++) {
			double s = occ[i] == 2 ? __builtin_sqrt((double)out[i]) : 1.0 - __builtin_sqrt((double)in[i]);
			s *= Q;
			double t = s < 0.0 ? -floor(-s) : floor(s);   // (rounded half away from zero)
			if (absd(s - t) >= 0.5) t += s < 0.0 ? -1.0 : 1.0;
			sdf[i] = (uint8_t)(clampd(t, -127.0, 127.0) < 0.0 ? 256 + (int)clampd(t, -127.0, 127.0) : (int)clampd(t, -127.0, 127.0));
		}
		gd::ret_int(gd::item(l, 1), solid);
		gd::ret_vec(gd::item(l, 2), V3((double)lo[0], (double)lo[1], (double)lo[2]));
		gd::ret_vec(gd::item(l, 3), V3((double)hi[0], (double)hi[1], (double)hi[2]));
	}
	all.drop(); occ.drop(); out.drop(); in.drop();
}
