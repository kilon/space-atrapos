// The ground, native: PlanetShape.height (planet_shape.gd), PlanetWater.carve / wet (planet_water.gd) and the mesh of a
// ground patch (cosmos_planet.gd's _build and _morph_targets). The scripts' own arithmetic, step by step, to the last bit -
// the towns, caves and saves stand on it: change a formula in both (tests/test_native_ground.gd compares them).
//
// Threads: the workers read a world while the main thread gives it its towns, its water. Each part (flats, water...) is
// built whole, then put in place with one atomic write; the old one is kept till the world goes.
#include "ground.h"
extern "C" { float atan2f(float, float); float sinf(float); float cosf(float); }

#define LOAD(p) __atomic_load_n(&(p), __ATOMIC_ACQUIRE)
#define STORE(p, v) __atomic_store_n(&(p), (v), __ATOMIC_RELEASE)

static constexpr double INF = __builtin_inf();
static constexpr int FGRID = 24;
static constexpr double PI_ = 3.14159265358979323846;

template <class T>
static T *made() {
	T *t = (T *)gd::mem_alloc(sizeof(T));
	return new (t) T();
}

// --- Water ---------------------------------------------------------------------------------

static constexpr double BANK_MAX = 30.0, LIP = 0.5, STEP = 8.0;   // (planet_water.gd's)

int Water::qkey(V3 d, int m) {
	double ax = absd(d.x), ay = absd(d.y), az = absd(d.z);
	int f;
	double a, b;
	if (ax >= ay && ax >= az) {
		f = d.x > 0.0f ? 0 : 1; a = d.y / ax; b = d.z / ax;
	} else if (ay >= az) {
		f = d.y > 0.0f ? 2 : 3; a = d.x / ay; b = d.z / ay;
	} else {
		f = d.z > 0.0f ? 4 : 5; a = d.x / az; b = d.y / az;
	}
	return (f * m + clampi((int64_t)((b + 1.0) * 0.5 * m), 0, m - 1)) * m + clampi((int64_t)((a + 1.0) * 0.5 * m), 0, m - 1);
}

void Cells::take(const GDExtensionConstVariantPtr *a) {   // ([keys, how many each, the items one after another])
	List<int32_t> key, num;
	key.take(a[0], T_I32);
	num.take(a[1], T_I32);
	items.take(a[2], T_I32);
	int size = 16;
	while (size < key.n * 2) size *= 2;
	mask = size - 1;
	slots.size(size);
	for (int i = 0; i < size; i++) slots[i] = { -1, 0, 0 };
	int at = 0;
	for (int i = 0; i < key.n; i++) {
		uint32_t h = (uint32_t)key[i] * 2654435761u;
		while (slots[(h >> 7) & mask].key != -1) h += 128;
		slots[(h >> 7) & mask] = { key[i], at, num[i] };
		at += num[i];
	}
	key.drop();
	num.drop();
}

const Cells::Slot *Cells::find(int key) const {
	if (!slots.n) return nullptr;
	uint32_t h = (uint32_t)key * 2654435761u;
	while (true) {
		const Slot &s = slots[(h >> 7) & mask];
		if (s.key == key) return &s;
		if (s.key == -1) return nullptr;
		h += 128;
	}
}

void Water::setup(const GDExtensionConstVariantPtr *a) {
	radius = gd::num(a[0]);
	hm = (int)gd::whole(a[1]);
	lhm = (int)gd::whole(a[2]);
	lc_size = gd::num(a[3]);
	shore = gd::object(a[4]);
	pts.take(a[5], T_V3);
	rid.take(a[6], T_I32);
	hw.take(a[7], T_F32);
	lvl.take(a[8], T_F32);
	reach.take(a[9], T_F32);
	lc_p.take(a[10], T_V3);
	lc_l.take(a[11], T_I32);
	lc_b.take(a[12], T_F32);
	lk_level.take(a[13], T_F32);
	lk_depth.take(a[14], T_F32);
	lk_bmax.take(a[15], T_F32);
	rivers.take(a + 16);
	lakes.take(a + 19);
	lake_cells = lakes.items.n;
}

void Water::set(Dep *&to, GDExtensionConstVariantPtr v) {
	Dep *d = made<Dep>();
	d->a.take(v, T_F32);
	d->old = to;
	STORE(to, d);
}

void Water::drop() {
	pts.drop(); rid.drop(); hw.drop(); lvl.drop(); reach.drop(); lc_p.drop(); lc_l.drop(); lc_b.drop();
	lk_level.drop(); lk_depth.drop(); lk_bmax.drop();
	rivers.drop(); lakes.drop();
	Dep **both[2] = { &dep, &spd };
	for (Dep **p : both) while (*p) {
		Dep *o = (*p)->old;
		(*p)->a.drop();
		gd::mem_free(*p);
		*p = o;
	}
}

V3 Water::lake_field(V3 d, int key) const {
	const V3 none(0.0, 0.0, -1.0);
	const Cells::Slot *l = lakes.find(key);
	if (!l) return none;
	V3 p = d * radius;
	double r2 = lc_size * 1.6;
	double sw = 0.0, sl = 0.0, sj = 0.0, bk = 0.0;
	int lake = -1;
	for (int q = 0; q < l->n; q++) {
		int i = lakes.items[l->at + q];
		double x = (lc_p[i] - p).len() / r2;
		if (x >= 1.0) continue;
		double k = 1.0 - x * x;
		k *= k;
		sw += k;
		if (lc_l[i] >= 0) {
			sl += k;
			sj += k * lc_b[i];
			if (k > bk) {
				bk = k;
				lake = lc_l[i];
			}
		}
	}
	if (lake < 0 || sw <= 0.0) return none;
	double m = sl / sw + gd::noise(shore, p) * 0.13;
	return V3(m, sj / maxd(sl, 1e-6), (double)lake);
}

double Water::lake_ground(int li, double m, double J, double h) const {
	double L = lk_level[li];
	double deep = lk_depth[li] * (0.3 + 0.7 * smooth(1.0, maxd(2.0, lk_bmax[li]), J));
	double T = L + LIP * smooth(0.5, 0.3, m) - deep * smooth(0.5, 0.85, m);
	double g = lerpd(maxd(h, T), T, smooth(0.42, 0.56, m));
	return lerpd(h, g, smooth(0.08, 0.3, m));
}

// Per river near `p` its nearest point: index, distance squared. How many.
int Water::near(V3 p, int key, int *idx, float *dd) const {
	const Cells::Slot *l = rivers.find(key);
	if (!l) return 0;
	int of[NEAR];
	int n = 0;
	for (int q = 0; q < l->n; q++) {
		int i = rivers.items[l->at + q];
		float d2 = (pts[i] - p).len2();
		int r = rid[i], k = 0;
		while (k < n && of[k] != r) k++;
		if (k < n) {
			if (d2 < dd[k]) {
				idx[k] = i;
				dd[k] = d2;
			}
		} else if (n < NEAR) {
			of[n] = r;
			idx[n] = i;
			dd[n++] = d2;
		}
	}
	return n;
}

// The closest point on the segments either side of point `i`: along it, its first point, how far.
V3 Water::seg(int i, V3 p) const {
	V3 best(0.0, (double)i, INF);
	int r = rid[i];
	for (int a = i - 1; a <= i; a++) {
		if (a < 0 || a + 1 >= pts.n || rid[a] != r || rid[a + 1] != r) continue;
		V3 pa = pts[a], ab = pts[a + 1] - pa;
		double t = clampd((p - pa).dot(ab) / maxd(ab.len2(), 1e-6), 0.0, 1.0);
		double dist = ((pa + ab * t) - p).len();
		if (dist < best.z) best = V3(t, (double)a, dist);
	}
	return best;
}

double Water::carve(V3 d, double h) const {
	if (!pts.n && !lake_cells) return h;
	int key = qkey(d, hm);
	double inside = 0.0;
	if (lake_cells) {
		V3 lf = lake_field(d, key);
		if (lf.z >= 0.0f && lf.x > 0.08) {
			h = lake_ground((int)lf.z, lf.x, lf.y, h);
			inside = smooth(0.46, 0.6, lf.x);
		}
	}
	if (inside >= 1.0 || !pts.n) return h;
	V3 p = d * radius;
	int idx[NEAR];
	float dd[NEAR];
	int n = near(p, key, idx, dd);
	if (!n) return h;
	const Dep *dp_ = LOAD(dep);
	double out = INF;
	bool touched = false;
	for (int q = 0; q < n; q++) {
		int i = idx[q];
		if (dd[q] > (double)reach[i] * reach[i]) continue;
		V3 sg = seg(i, p);
		int a = (int)sg.y;
		int b = a + 1 < pts.n - 1 ? a + 1 : pts.n - 1;
		double t = sg.x;
		double w = lerpd(hw[a], hw[b], t);
		double s = lerpd(lvl[a], lvl[b], t);
		double dp = lerpd(dp_->a[a], dp_->a[b], t);
		double bank = mind(4.5 + w * 0.8 + maxd(h - s, 0.0) * 0.9, BANK_MAX);
		double x = sg.z / w;
		if (x > 1.0 + bank / w) continue;
		touched = true;
		double v;
		if (x < 1.0) {
			v = mind(h, s + LIP - (dp + LIP) * smooth(1.0, 0.4, x));
		} else {
			double tb = lerpd(s + LIP, h, smooth(1.0, 1.0 + bank / w, x));
			v = h > tb ? tb : lerpd(tb, h, smooth(s - 0.2, s - 1.5, h));
		}
		out = mind(out, v);
	}
	return touched ? lerpd(out, h, inside) : h;
}

double Water::wet(V3 d) const {
	double best = 0.0;
	if (lake_cells) {
		V3 lf = lake_field(d, qkey(d, lhm));
		if (lf.z >= 0.0f) best = smooth(0.3, 0.48, lf.x);
	}
	if (!pts.n || best >= 1.0) return best;
	V3 p = d * radius;
	int idx[NEAR];
	float dd[NEAR];
	int n = near(p, qkey(d, hm), idx, dd);
	for (int q = 0; q < n; q++) {
		int i = idx[q];
		double r = hw[i] + STEP + 6.0;
		if (dd[q] > r * r) continue;
		V3 sg = seg(i, p);
		int a = (int)sg.y;
		int b = a + 1 < pts.n - 1 ? a + 1 : pts.n - 1;
		double w = lerpd(hw[a], hw[b], sg.x);
		best = maxd(best, 1.0 - smooth(w * 0.9, w + 4.5, sg.z));
	}
	return best;
}

// (planet_water.gd's covered: under a lake or a river, their very edges too)
bool Water::covered(V3 d) const {
	if (lake_cells) {
		V3 lf = lake_field(d, qkey(d, lhm));
		if (lf.z >= 0.0f && lf.x > 0.38) return true;
	}
	if (!pts.n) return false;
	V3 p = d * radius;
	int idx[NEAR];
	float dd[NEAR];
	int n = near(p, qkey(d, hm), idx, dd);
	for (int q = 0; q < n; q++) {
		int i = idx[q];
		double r = hw[i] + STEP + 2.0;
		if (dd[q] > r * r) continue;
		V3 sg = seg(i, p);
		int a = (int)sg.y, b = a + 1 < pts.n - 1 ? a + 1 : pts.n - 1;
		if (sg.z < lerpd(hw[a], hw[b], sg.x) + 1.5) return true;
	}
	return false;
}

double Water::level(V3 d, double wet_x) const {
	double best = -INF;
	if (lake_cells) {
		V3 lf = lake_field(d, qkey(d, lhm));
		if (lf.z >= 0.0f && lf.x > 0.3) best = lk_level[(int)lf.z];
	}
	if (!pts.n) return best;
	V3 p = d * radius;
	int idx[NEAR];
	float dd[NEAR];
	int n = near(p, qkey(d, hm), idx, dd);
	for (int q = 0; q < n; q++) {
		int i = idx[q];
		double r = hw[i] + STEP;
		if (dd[q] > r * r) continue;
		V3 sg = seg(i, p);
		int a = (int)sg.y, b = a + 1 < pts.n - 1 ? a + 1 : pts.n - 1;
		if (sg.z < lerpd(hw[a], hw[b], sg.x) * wet_x) best = maxd(best, lerpd(lvl[a], lvl[b], sg.x));
	}
	return best;
}

bool Water::river(V3 d, double *o) const {
	if (!pts.n) return false;
	V3 p = d * radius;
	int idx[NEAR];
	float dd[NEAR];
	int n = near(p, qkey(d, hm), idx, dd);
	double bx = INF;
	for (int q = 0; q < n; q++) {
		int i = idx[q];
		double r = hw[i] + STEP;
		if (dd[q] > r * r) continue;
		V3 sg = seg(i, p);
		int a = (int)sg.y, b = a + 1 < pts.n - 1 ? a + 1 : pts.n - 1;
		double x = sg.z / lerpd(hw[a], hw[b], sg.x);
		if (x < 1.0 && x < bx) {
			bx = x;
			o[0] = a;
			o[1] = sg.x;
			o[2] = x;
		}
	}
	return bx < INF;
}

int Water::crossing(V3 d) const {
	if (lake_cells) {
		V3 lf = lake_field(d, qkey(d, lhm));
		if (lf.z >= 0.0f && lf.x > 0.5) return 2;
	}
	double o[3];
	if (!river(d, o)) return 0;
	int a = (int)o[0], b = a + 1 < pts.n - 1 ? a + 1 : pts.n - 1;
	const Dep *dp = LOAD(dep), *sp = LOAD(spd);
	return lerpd(dp->a[a], dp->a[b], o[1]) > 0.9 || lerpd(sp->a[a], sp->a[b], o[1]) > 2.2 ? 2 : 1;   // (FORD, RAPID_SPEED)
}

// --- The ground ------------------------------------------------------------------------------

static constexpr double CANYON_W = 0.045, VALLEY_W = 0.11, SHELF = 0.21;   // (planet_shape.gd's)
static constexpr double CRAG_RIB = 1.0 / 640.0, CRAG_TOR = 1.0 / 58.0, CRAG_BAND = 19.0, CRAG_BARE = 0.75;
static constexpr double BLUFF_X = 4.0, BLUFF_FACE = 9.0, BLUFF_W = 120.0, BLUFF_SIDE = 45.0, BLUFF_BACK = 340.0, LAB_RH = 58.0;

void Ground::setup(const GDExtensionConstVariantPtr *a) {   // ([the numbers, its eight noises, the abysses' four lists])
	List<double> n;
	n.take(a[0], T_F64);
	radius = n[0]; amp = n[1]; ridges = n[2]; craters = n[3]; shift = n[4]; mountains = n[5]; valleys = n[6]; canyons = n[7];
	sea = (int)n[8];
	n.drop();
	const void *l = gd::inside(a[1], GDEXTENSION_VARIANT_TYPE_ARRAY);
	GDExtensionObjectPtr *to[8] = { &cont, &ridge, &mid, &fine, &crater, &belt, &valley, &canyon };
	for (int i = 0; i < 8; i++) *to[i] = gd::object(gd::item(l, i));
	ab_dir.take(a[2], T_V3);
	ab_cos.take(a[3], T_F32);
	ab_r.take(a[4], T_F32);
	ab_floor.take(a[5], T_F32);
}

template <class T>
static void put(T *&slot, T *t) {   // (in place whole, the one before it kept)
	t->old = slot;
	STORE(slot, t);
}

void Ground::set_flats(const GDExtensionConstVariantPtr *a) {
	Flats *f = made<Flats>();
	f->dir.take(a[0], T_V3);
	f->in.take(a[1], T_F32);
	f->out.take(a[2], T_F32);
	f->h.take(a[3], T_F32);
	f->round.take(a[4], T_U8);
	f->cell.take(a[5], T_I32);
	f->list.take(a[6], T_I32);
	f->dug.take(a[7], T_F64);
	f->part.take(a[8], T_I32);
	f->rects.take(a[9], T_F32);
	f->clear.take(a[10], T_F32);
	put(flats, f);
}

void Ground::set_crags_off(GDExtensionConstVariantPtr v) {
	Off *o = made<Off>();
	o->a.take(v, T_V4);
	put(off, o);
}

void Ground::set_bluff(GDExtensionConstVariantPtr v) {
	Bluff *b = made<Bluff>();
	b->a.take(v, T_F64);
	put(bluff, b);
}

void Ground::drop() {
	ab_dir.drop(); ab_cos.drop(); ab_r.drop(); ab_floor.drop();
	while (flats) {
		Flats *f = flats;
		flats = f->old;
		f->dir.drop(); f->in.drop(); f->out.drop(); f->h.drop(); f->round.drop(); f->cell.drop(); f->list.drop(); f->dug.drop(); f->part.drop(); f->rects.drop(); f->clear.drop();
		gd::mem_free(f);
	}
	while (off) {
		Off *o = off;
		off = o->old;
		o->a.drop();
		gd::mem_free(o);
	}
	while (bluff) {
		Bluff *b = bluff;
		bluff = b->old;
		b->a.drop();
		gd::mem_free(b);
	}
}

double Ground::raw(V3 d) const {
	double e = gd::noise(cont, d) - shift;
	double m = gd::noise(ridge, d) * 0.5 + 0.5;
	double h = e * amp;
	double land = smooth(-0.02, 0.3, e);
	h += ridges * amp * 1.6 * m * m * m * land;
	V3 p = d * radius;
	double md = gd::noise(mid, p);
	double bn = gd::noise(belt, d);
	double be = smooth(0.5, 0.92, 1.0 - absd(bn) * 3.2) * smooth(0.12, 0.42, e);
	if (be > 0.0) h += mountains * amp * be * (0.5 + 2.6 * m * m + 0.35 * md);
	if (valleys > 0.0 && h > 0.0) {
		double v = absd(gd::noise(valley, p));
		if (v < VALLEY_W) {
			double u = smooth(VALLEY_W, VALLEY_W * 0.2, v);
			double cut = valleys * u * (amp * 0.05 + 0.72 * maxd(h - amp * 0.15, 0.0));
			h = sea > 0 ? maxd(h - cut, mind(h, 4.0)) : h - cut;
		}
	}
	double cm = canyons * land * smooth(0.3, 0.55, absd(bn)) * (1.0 - be);
	if (sea == 1 && e < 0.0) cm = maxd(cm, canyons * smooth(0.0, -0.12, e) * smooth(0.2, 0.45, absd(bn)) * 1.2);
	if (cm > 0.0) {
		double c = absd(gd::noise(canyon, p));
		if (c < CANYON_W) {
			double t = clampd((CANYON_W - c) / (CANYON_W * 0.75), 0.0, 1.0);
			double k = t * 3.0;
			double f = mind(floor(k), 2.0);
			double step = (f + smooth(0.35, 1.0, k - f)) / 3.0;
			double cut = cm * step * (amp * 0.7 + 0.5 * maxd(h, 0.0));
			h = sea > 0 && h > -amp * 0.06 ? maxd(h - cut, mind(h, -amp * 0.06)) : h - cut;
		}
	}
	if (craters > 0.0) {
		double c = gd::noise(crater, d) * 0.5 + 0.5;
		double bowl = smooth(0.05, 0.45, c) - 1.0;
		double rim = exp(-pow((c - 0.47) * 9.0, 2.0)) * 0.45;
		h += craters * amp * 0.9 * (bowl + rim);
	}
	h += md * (2.5 + amp * 0.035);
	h += gd::noise(fine, p) * 1.4;
	if (sea == 1 && h < 0.0) {
		double x = -h;
		double dd = 0.55 * x + SHELF * x * x;
		h = -dd / (1.0 + dd / (amp * 5.0));
	} else if (sea > 0 && h < 0.0) {
		h *= 0.55;
	} else if (sea > 0 && h < amp * 0.05) {
		h *= lerpd(0.4, 1.0, h / (amp * 0.05));
	}
	for (int i = 0; i < ab_dir.n; i++) {
		if (d.dot(ab_dir[i]) > ab_cos[i]) {
			double t = (d - ab_dir[i]).len() * radius / ab_r[i];
			double k = clampd((1.0 - t) / 0.35, 0.0, 1.0) * 4.0;
			double f = mind(floor(k), 3.0);
			double step = (f + smooth(0.4, 1.0, k - f)) / 4.0;
			double lip = exp(-pow((t - 1.06) * 7.0, 2.0)) * amp * 0.06;
			h = lerpd(h + lip, ab_floor[i] + md * amp * 0.03, step);
		}
	}
	return h;
}

double Ground::crag(V3 d, double h) const {
	bool wild = sea == 0 || sea == 3;
	double k = wild ? smooth(amp * 0.04, amp * 0.35, h) : smooth(amp * 0.34, amp * 0.85, h);
	bool pits = craters > 0.0 && sea == 0;
	if (k <= 0.0 && !pits) return 0.0;
	double clear = 1.0;
	if (const Off *o_ = LOAD(off)) {
		for (int i = 0; i < o_->a.n; i++) {
			const V4 &o = o_->a[i];
			double c = (double)d.x * o.x + (double)d.y * o.y + (double)d.z * o.z;
			if (c > o.w) clear = mind(clear, smooth(CRAG_BARE * CRAG_BARE, 1.0, (1.0 - c) / (1.0 - o.w)));
		}
		if (clear <= 0.0) return 0.0;
	}
	V3 p = d * radius;
	double out = 0.0;
	if (k > 0.0) {
		double bold = clampd(mountains, 0.4, 1.3);
		double g = clampd(gd::noise(ridge, p * CRAG_RIB) * 0.5 + 0.5, 0.0, 1.0);
		out = g * g * amp * 0.30 * bold * k;
		double where = gd::noise(mid, p * 0.19 + V3(31.0, 7.0, 13.0));
		double bands = smooth(-0.08, 0.14, where) * k;
		if (bands > 0.0) {
			double q = (h + out) / CRAG_BAND + where * 2.0;
			double f = q - floor(q);
			out += maxd(smooth(0.0, 0.42, f) - f, 0.0) * CRAG_BAND * bands;
		}
		double tw = smooth(0.02, 0.24, -where) * k;
		if (tw > 0.0) {
			double t = clampd(gd::noise(ridge, p * CRAG_TOR) * 0.5 + 0.5, 0.0, 1.0);
			out += smooth(0.62, 0.95, t) * 6.5 * tw;
		}
	}
	if (pits) {
		const double ms[2] = { 2.3, 5.1 };
		for (double m : ms) {
			double c = gd::noise(crater, d * m + V3(m, 0.0, 0.0)) * 0.5 + 0.5;
			out += craters * amp * 0.55 / m * (smooth(0.05, 0.34, c) - 1.0 + exp(-pow((c - 0.36) * 11.0, 2.0)) * 0.5) * smooth(0.62, 0.3, c);
		}
	}
	return out * clear;
}

double Ground::bluff_of(V3 d, const List<double> &B) const {
	double c = d.dot(V3(B[0], B[1], B[2]));
	if (c < B[11]) return -INF;
	double x = radius * d.dot(V3(B[3], B[4], B[5])) / c;
	double s = radius * d.dot(V3(B[6], B[7], B[8])) / c;
	if (x < 0.0) return -INF;
	double ph = B[12];
	double xf = BLUFF_X + 3.5 * sin(s * 0.083 + ph) * smooth(LAB_RH * 0.6, LAB_RH + 10.0, absd(s)) + 1.5 * sin(s * 0.21 + ph * 2.3);
	double k = smooth(xf - 1.0, xf + BLUFF_FACE, x);
	k *= 1.0 - smooth(BLUFF_W + 10.0 * sin(x * 0.05 + ph), BLUFF_W + BLUFF_SIDE, absd(s));
	k *= 1.0 - smooth(BLUFF_BACK, BLUFF_BACK + 120.0, x);
	if (k <= 0.0) return -INF;
	double top = B[10] + 4.0 * sin(s * 0.05 + x * 0.04 + ph) + 2.0 * sin(s * 0.13 - x * 0.09);
	return B[9] + (top - B[9]) * k;
}

double Ground::height(V3 d, int how) const {
	double h = raw(d);
	if (how & CRAGS) h += crag(d, h);
	const Water *wt = how & WATER ? LOAD(water) : nullptr;
	if (wt) h = wt->carve(d, h);
	if (how & CLIFF) {
		const Bluff *b = LOAD(bluff);
		if (b && b->a.n) h = maxd(h, bluff_of(d, b->a));
	}
	const Flats *F = LOAD(flats);
	if (!F || !F->cell.n) return h;
	int x = clampi((int64_t)((d.x + 1.0) * 0.5 * FGRID), 0, FGRID - 1);
	int y = clampi((int64_t)((d.y + 1.0) * 0.5 * FGRID), 0, FGRID - 1);
	int z = clampi((int64_t)((d.z + 1.0) * 0.5 * FGRID), 0, FGRID - 1);
	int cell = (x * FGRID + y) * FGRID + z;
	for (int q = F->cell[cell]; q < F->cell[cell + 1]; q++) {
		int i = F->list[q];
		double c = d.dot(F->dir[i]);
		if (!(c > F->out[i])) continue;
		double fh = F->h[i], fin = F->in[i];
		h = lerpd(h, (F->round[i] == 1 ? fh : fh / c) - radius, smooth(F->out[i], fin, c));
		const double *g = &F->dug[i * 8];   // ([dug at all, x axis, z axis, depth])
		if (g[0] == 0.0) continue;
		const int32_t *pt = &F->part[i * 6];   // ([from, how many floats] of its canals, their outlet, the river's cut)
		double k = fh / c;
		double lx = d.dot(V3(g[1], g[2], g[3])) * k;
		double lz = d.dot(V3(g[4], g[5], g[6])) * k;
		auto in = [&](const float *r) { return lx > r[0] && lz > r[1] && lx < r[2] && lz < r[3]; };
		if (c > fin) {
			for (int j = 0; j < pt[1]; j += 4) {
				if (in(&F->rects[pt[0] + j])) {
					h -= g[7];
					break;
				}
			}
		}
		if (sea == 1) {
			if (c > fin) {
				for (int j = 0; j < pt[3]; j += 4) {
					if (in(&F->rects[pt[2] + j])) {
						h = mind(h, fh / c - radius - g[7]);
						break;
					}
				}
			}
			if (pt[5] == 5) {
				const float *r = &F->rects[pt[4]];
				if (in(r)) {
					h = mind(h, r[4]);
					if (wt) h = wt->carve(d, h);
				}
			}
		}
	}
	return h;
}

// (planet_shape.gd's cleared: a town's ground, a lake's, a river's - nothing grows there)
bool Ground::cleared(V3 d) const {
	const Flats *F = LOAD(flats);
	if (F && F->cell.n) {
		int x = clampi((int64_t)((d.x + 1.0) * 0.5 * FGRID), 0, FGRID - 1);
		int y = clampi((int64_t)((d.y + 1.0) * 0.5 * FGRID), 0, FGRID - 1);
		int z = clampi((int64_t)((d.z + 1.0) * 0.5 * FGRID), 0, FGRID - 1);
		int cell = (x * FGRID + y) * FGRID + z;
		for (int q = F->cell[cell]; q < F->cell[cell + 1]; q++) {
			int i = F->list[q];
			if (i < F->clear.n && d.dot(F->dir[i]) > F->clear[i]) return true;
		}
	}
	const Water *wt = LOAD(water);
	return wt && wt->covered(d);
}

// --- A patch of it ------------------------------------------------------------------------

static inline V3 across(const V3 *p, int k, int row) {   // (the ground's normal at point k of a grid)
	V3 n = (p[k + 1] - p[k - 1]).cross(p[k + row] - p[k - row]).unit();
	return n.dot(p[k]) < 0.0f ? -n : n;
}

// (cosmos_planet.gd's _build and _morph_targets: what each part is, there.) In: n, u, v, a0, b0, span, centre, PATCH, its
// level, wet (its lakes and rivers told to its shader), its parent's heights, the parent's a0, b0, span (-1: a root), the
// carves near. Out: [heights, steepest step, middle and reach (x, y, z, r), vertices, normals, uvs, custom0, custom1, indices].
void Ground::patch(const GDExtensionConstVariantPtr *in, GDExtensionVariantPtr ret) const {
	const V3 n = gd::vec3(in[0]), u = gd::vec3(in[1]), v = gd::vec3(in[2]), centre = gd::vec3(in[6]);
	const double a0 = gd::num(in[3]), b0 = gd::num(in[4]), span = gd::num(in[5]);
	const int P = (int)gd::whole(in[7]);
	const double lv = (double)gd::whole(in[8]);
	const Water *wt = gd::whole(in[9]) ? LOAD(water) : nullptr;
	const int G = P + 3, V = P + 1, W = P / 2 + 3, RIM = P * 4, ALL = V * V + RIM;
	const double step = span / P;
	gd::make_array(ret, 9);
	const void *out = gd::inside(ret, GDEXTENSION_VARIANT_TYPE_ARRAY);
	float *hs = (float *)gd::make_packed(gd::item(out, 0), T_F32, G * G);
	V3 *verts = (V3 *)gd::make_packed(gd::item(out, 3), T_V3, ALL);
	V3 *norms = (V3 *)gd::make_packed(gd::item(out, 4), T_V3, ALL);
	V2 *uvs = (V2 *)gd::make_packed(gd::item(out, 5), T_V2, ALL);
	float *c0 = (float *)gd::make_packed(gd::item(out, 6), T_F32, ALL * 4);
	float *c1 = (float *)gd::make_packed(gd::item(out, 7), T_F32, ALL * 4);
	int32_t *idx = (int32_t *)gd::make_packed(gd::item(out, 8), T_I32, P * P * 6 + RIM * 12);
	V3 *pts = (V3 *)gd::mem_alloc(sizeof(V3) * (size_t)(G * G + W * W * 2 + G * 2));
	V3 *pp = pts + G * G, *pn = pp + W * W, *us = pn + W * W, *vs = us + G;
	auto tans = [&](double from0, double from1, double st, int c) {   // (a row's and a column's tangents: once each)
		for (int i = 0; i < c; i++) {
			us[i] = n + u * tan((from0 + (i - 1) * st) * PI_ * 0.25);
			vs[i] = v * tan((from1 + (i - 1) * st) * PI_ * 0.25);
		}
	};
	tans(a0, b0, step, G);
	for (int j = 0; j < G; j++) {
		for (int i = 0; i < G; i++) {
			V3 d = (us[i] + vs[j]).unit();
			double h = height(d, CLIFF | WATER | CRAGS);
			hs[j * G + i] = (float)h;
			pts[j * G + i] = d * (radius + h);
		}
	}
	double top = 0.0;
	for (int i = 0; i < G * (G - 1); i++) {
		top = maxd(top, absd((double)hs[i + G] - hs[i]));
		if (i % G < G - 1) top = maxd(top, absd((double)hs[i + 1] - hs[i]));
	}
	gd::ret_num(gd::item(out, 1), top);
	for (int j = 0; j < V; j++) {
		for (int i = 0; i < V; i++) {
			int k = (j + 1) * G + i + 1, o = j * V + i;
			verts[o] = pts[k] - centre;
			norms[o] = across(pts, k, G);
			uvs[o] = { hs[k], (float)(wt ? -wt->wet(pts[k].unit()) : 0.0) };
		}
	}
	int32_t *ix = idx;
	for (int j = 0; j < P; j++) {
		for (int i = 0; i < P; i++) {
			int a = j * V + i;
			*ix++ = a; *ix++ = a + V + 1; *ix++ = a + 1; *ix++ = a; *ix++ = a + V; *ix++ = a + V + 1;
		}
	}
	V3 lo = verts[0], size;   // (AABB.expand, as Godot does it)
	for (int k = 0; k < V * V; k++) {
		V3 end = lo + size, q = verts[k];
		if (q.x < lo.x) lo.x = q.x;
		if (q.y < lo.y) lo.y = q.y;
		if (q.z < lo.z) lo.z = q.z;
		if (q.x > end.x) end.x = q.x;
		if (q.y > end.y) end.y = q.y;
		if (q.z > end.z) end.z = q.z;
		size = end - lo;
	}
	V3 md = lo + size * 0.5;
	double reach = 0.0;
	for (int k = 0; k < V * V; k++) reach = maxd(reach, (md - verts[k]).len());
	float *rad = (float *)gd::make_packed(gd::item(out, 2), T_F32, 4);
	rad[0] = md.x + centre.x;
	rad[1] = md.y + centre.y;
	rad[2] = md.z + centre.z;
	rad[3] = (float)reach;

	// Its parent's ground at each point: what it's morphed from.
	const double pspan = gd::num(in[13]);
	if (pspan < 0.0) {
		for (int k = 0; k < V * V; k++) {
			c0[k * 4] = c0[k * 4 + 1] = c0[k * 4 + 2] = c0[k * 4 + 3] = 0.0f;
			c1[k * 4] = norms[k].x; c1[k * 4 + 1] = norms[k].y; c1[k * 4 + 2] = norms[k].z; c1[k * 4 + 3] = (float)lv;
		}
	} else {
		const void *pa = gd::inside(in[10], T_F32);
		const float *ph = gd::count(pa, T_F32) == G * G ? (const float *)gd::first(pa, T_F32) : nullptr;
		const double pa0 = gd::num(in[11]), pb0 = gd::num(in[12]), pstep = pspan / P;
		auto rounded = [](double x) { return (int)(x < 0.0 ? -floor(-x + 0.5) : floor(x + 0.5)); };
		const int I0 = rounded((a0 - pa0) / pstep), J0 = rounded((b0 - pb0) / pstep);
		const void *dg = gd::inside(in[14], T_F64);
		const int digs = (int)gd::count(dg, T_F64);
		const double *dig = digs ? (const double *)gd::first(dg, T_F64) : nullptr;
		float *phh = (float *)gd::mem_alloc(sizeof(float) * (size_t)(W * W));
		for (int i = 0; i < W; i++) {
			us[i] = n + u * tan((pa0 + (I0 - 1 + i) * pstep) * PI_ * 0.25);
			vs[i] = v * tan((pb0 + (J0 - 1 + i) * pstep) * PI_ * 0.25);
		}
		for (int jj = 0; jj < W; jj++) {
			for (int ii = 0; ii < W; ii++) {
				V3 d = (us[ii] + vs[jj]).unit();
				double h = ph ? (double)ph[(J0 + jj) * G + I0 + ii] : height(d, CLIFF | WATER | CRAGS);
				phh[jj * W + ii] = (float)h;
				pp[jj * W + ii] = d * (radius + h);
			}
		}
		for (int jj = 1; jj < W - 1; jj++)
			for (int ii = 1; ii < W - 1; ii++) pn[jj * W + ii] = across(pp, jj * W + ii, W);
		for (int j = 0; j < V; j++) {
			for (int i = 0; i < V; i++) {
				int k = j * V + i, kk = ((j >> 1) + 1) * W + (i >> 1) + 1, oi = i & 1, oj = j & 1;
				V3 tp = pp[kk], tn = pn[kk];
				double th = phh[kk];
				if (oi + oj > 0) {
					int k2 = kk + oi + oj * W;
					tp = (tp + pp[k2]) * 0.5;
					tn = (tn + pn[k2]).unit();
					th = (th + phh[k2]) * 0.5;
				}
				int g = (j + 1) * G + i + 1;
				V3 dl = tp - pts[g];
				for (int e = 0; e < digs; e += 6) {
					V3 c = V3(dig[e], dig[e + 1], dig[e + 2]) * (radius + dig[e + 4]);
					if ((c - pts[g]).len() < dig[e + 3] + 0.35 + 6.0) {   // (PlanetShape.CRUMBLE)
						dl = V3();
						tn = norms[k];
						th = hs[g];
						break;
					}
				}
				c0[k * 4] = dl.x; c0[k * 4 + 1] = dl.y; c0[k * 4 + 2] = dl.z; c0[k * 4 + 3] = (float)(th - hs[g]);
				c1[k * 4] = tn.x; c1[k * 4 + 1] = tn.y; c1[k * 4 + 2] = tn.z; c1[k * 4 + 3] = (float)lv;
			}
		}
		gd::mem_free(phh);
	}

	// Skirts: its rim again, dropped.
	const double drop = 1.0 - (span * radius * 0.02 + 2.0) / radius;
	auto rim = [&](int q) {
		if (q < V) return q;
		if (q < V + P) return (q - V + 1) * V + P;
		if (q < V + P * 2) return P * V + (V + P * 2 - 1 - q);
		return (RIM - q) * V;
	};
	const int base = V * V;
	const float uvd = (float)(span * radius * 0.02);
	for (int q = 0; q < RIM; q++) {
		int r = rim(q), w = base + q;
		verts[w] = (verts[r] + centre) * drop - centre;
		norms[w] = norms[r];
		uvs[w] = { uvs[r].x - uvd, uvs[r].y - 0.0f };
		for (int b = 0; b < 3; b++) c0[w * 4 + b] = (float)(c0[r * 4 + b] * drop);
		c0[w * 4 + 3] = c0[r * 4 + 3];
		for (int b = 0; b < 4; b++) c1[w * 4 + b] = c1[r * 4 + b];
	}
	for (int q = 0; q < RIM; q++) {
		int a = rim(q), b = rim((q + 1) % RIM), sa = base + q, sb = base + (q + 1) % RIM;
		const int32_t t[12] = { a, sa, b, b, sa, sb, a, b, sa, b, sb, sa };
		for (int32_t x : t) *ix++ = x;
	}
	gd::mem_free(pts);
}

// --- Where the towns go (cosmos_town.gd) ------------------------------------------------------

static V3 turned(V3 v, V3 a, float ang) {   // (Vector3.rotated)
	V3 sq(a.x * a.x, a.y * a.y, a.z * a.z);
	float c = cosf(ang), s = sinf(ang), t = 1 - c;
	V3 r0, r1, r2;
	r0.x = sq.x + c * (1.0f - sq.x);
	r1.y = sq.y + c * (1.0f - sq.y);
	r2.z = sq.z + c * (1.0f - sq.z);
	float m = a.x * a.y * t, z = a.z * s;
	r0.y = m - z;
	r1.x = m + z;
	m = a.x * a.z * t;
	z = a.y * s;
	r0.z = m + z;
	r2.x = m - z;
	m = a.y * a.z * t;
	z = a.x * s;
	r1.z = m - z;
	r2.y = m + z;
	return V3(r0.dot(v), r1.dot(v), r2.dot(v));
}

void Ground::nine(V3 d, V3 t1, double r, double *o) const {
	double h = raw(d);
	o[0] = o[1] = o[2] = h;
	for (int k = 0; k < 8; k++) {
		V3 e = turned(t1, d, (float)((double)k * (PI_ * 2.0) / 8.0)) * r * (k % 2 ? 0.6 : 1.0);
		double hh = raw((d * radius + e).unit());
		o[0] = mind(o[0], hh);
		o[1] = maxd(o[1], hh);
		o[2] += hh;
	}
}

static V3 slerp(V3 a, V3 b, float w) {   // (Vector3.slerp)
	float la = a.len2(), lb = b.len2();
	V3 ax = a.cross(b);
	float l = ax.len2();
	if (la == 0.0f || lb == 0.0f || l == 0.0f) return V3(a.x + (b.x - a.x) * w, a.y + (b.y - a.y) * w, a.z + (b.z - a.z) * w);
	float s = __builtin_sqrtf(l), sa = __builtin_sqrtf(la), sb = __builtin_sqrtf(lb);
	ax = V3(ax.x / s, ax.y / s, ax.z / s);
	float len = sa + (sb - sa) * w, ang = atan2f(a.cross(b).len(), a.dot(b));
	V3 o = turned(a, ax, ang * w);
	float k = len / sa;
	return V3(o.x * k, o.y * k, o.z * k);
}

double Ground::wet_along(V3 a, V3 b, double L, int64_t n, double stop) const {
	double wet = 0.0;
	for (int64_t i = 0; i <= n; i++) {
		if (raw(slerp(a, b, (float)((double)i / (double)n)).unit()) < 1.2) {
			wet += L / (double)n;
			if (wet > stop) return wet;
		}
	}
	return wet;
}
