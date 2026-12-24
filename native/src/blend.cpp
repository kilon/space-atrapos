#include "blend.h"

static constexpr double FAR = __builtin_inf();
static const void *arr(GDExtensionConstVariantPtr v) { return gd::inside(v, GDEXTENSION_VARIANT_TYPE_ARRAY); }
static int64_t len(GDExtensionConstVariantPtr v) { return gd::count(arr(v), GDEXTENSION_VARIANT_TYPE_ARRAY); }
static GDExtensionVariantPtr at(GDExtensionConstVariantPtr v, int64_t i) { return gd::item(arr(v), i); }

struct Box {   // (an AABB, as Godot works it out)
	V3 p, s;
	void expand(V3 q) {
		V3 b = p, e = p + s;
		if (q.x < b.x) b.x = q.x;
		if (q.y < b.y) b.y = q.y;
		if (q.z < b.z) b.z = q.z;
		if (q.x > e.x) e.x = q.x;
		if (q.y > e.y) e.y = q.y;
		if (q.z > e.z) e.z = q.z;
		p = b;
		s = e - b;
	}
	Box grow(double by) const {
		float k = (float)by;
		Box o;
		o.p = V3(p.x - k, p.y - k, p.z - k);
		o.s = V3(s.x + 2.0f * k, s.y + 2.0f * k, s.z + 2.0f * k);
		return o;
	}
	bool has(V3 q) const { return !(q.x < p.x || q.y < p.y || q.z < p.z || q.x > p.x + s.x || q.y > p.y + s.y || q.z > p.z + s.z); }
	bool meets(const Box &o) const {
		return !(p.x >= o.p.x + o.s.x || p.x + s.x <= o.p.x || p.y >= o.p.y + o.s.y || p.y + s.y <= o.p.y || p.z >= o.p.z + o.s.z || p.z + s.z <= o.p.z);
	}
};
static Box round_(const List<V3> &v) {
	Box b;
	if (v.n) b.p = v[0];
	for (int i = 0; i < v.n; i++) b.expand(v[i]);
	return b;
}

struct Spot { int32_t x, y, z; };
// Places (three whole numbers) -> a number, in the order they came.
struct Places {
	Grow<Spot> key;
	Grow<int32_t> val, slot;
	int32_t find(Spot k) const {
		if (slot.n == 0) return -1;
		for (uint64_t s = hash(k) & (uint64_t)(slot.n - 1);; s = (s + 1) & (uint64_t)(slot.n - 1)) {
			int32_t e = slot[(int64_t)s];
			if (e < 0) return -1;
			if (key[e].x == k.x && key[e].y == k.y && key[e].z == k.z) return e;
		}
	}
	int32_t add(Spot k, int32_t v) {   // (not there yet)
		if ((key.n + 1) * 2 > slot.n) {
			int64_t m = slot.n ? slot.n * 2 : 64;
			slot.fill(m, -1);
			for (int64_t i = 0; i < key.n; i++) put(key[i], (int32_t)i);
		}
		key.add(k);
		val.add(v);
		put(k, (int32_t)key.n - 1);
		return (int32_t)key.n - 1;
	}
	void put(Spot k, int32_t e) {
		uint64_t s = hash(k) & (uint64_t)(slot.n - 1);
		while (slot[(int64_t)s] >= 0) s = (s + 1) & (uint64_t)(slot.n - 1);
		slot[(int64_t)s] = e;
	}
	static uint64_t hash(Spot k) {
		uint64_t h = (uint64_t)(uint32_t)k.x * 0x9E3779B97F4A7C15ull ^ (uint64_t)(uint32_t)k.y * 0xC2B2AE3D27D4EB4Full ^ (uint64_t)(uint32_t)k.z * 0x165667B19E3779F9ull;
		return h ^ (h >> 29);
	}
};
static Spot cell(V3 p, double size) {
	V3 q = per(p, size);
	return Spot{ (int32_t)floor((double)q.x), (int32_t)floor((double)q.y), (int32_t)floor((double)q.z) };
}
static int32_t nearest(float x) {   // (round: a half away from zero)
	double a = absd((double)x), t = floor(a);
	if (a - t >= 0.5) t += 1.0;
	return (int32_t)(x < 0.0f ? -t : t);
}
static Spot place(V3 p) {
	V3 q = p * 20000.0;
	return Spot{ nearest(q.x), nearest(q.y), nearest(q.z) };
}

// The other's points about a join, by the cell each lies in.
struct Near {
	Grow<V3> v, n;
	Grow<V4> c;
	Grow<int32_t> next, last;
	Places cells;
	double size = 1.0, k = 0.0;
	Box box;
	void sort(double s) {
		size = s;
		next.fill(v.n, -1);
		for (int64_t j = 0; j < v.n; j++) {
			Spot q = cell(v[j], s);
			int32_t e = cells.find(q);
			if (e < 0) {
				cells.add(q, (int32_t)j);
				last.add((int32_t)j);
			} else {
				next[last[e]] = (int32_t)j;
				last[e] = (int32_t)j;
			}
		}
	}
	int around(V3 p, int32_t *first) const {   // (the cells about p with anything in them: each one's first point)
		Spot c = cell(p, size);
		int m = 0;
		for (int x = -1; x < 2; x++)
			for (int y = -1; y < 2; y++)
				for (int z = -1; z < 2; z++) {
					int32_t e = cells.find(Spot{ c.x + x, c.y + y, c.z + z });
					if (e >= 0) first[m++] = cells.val[e];
				}
		return m;
	}
};

struct Skin3 {
	List<V3> v, n;
	List<V4> c;
	Box box;
	double k = 0.0;
	void take(GDExtensionConstVariantPtr p) {
		v.take(at(p, 0), T_V3);
		n.take(at(p, 1), T_V3);
		k = gd::num(at(p, 2));
		box = round_(v);
	}
	void drop() { v.drop(); n.drop(); c.drop(); }
};

void Blend::run(GDExtensionConstVariantPtr a, GDExtensionVariantPtr r) {
	int m = (int)len(a);
	gd::make_array(r, m);
	Skin3 *parts = (Skin3 *)gd::mem_alloc(sizeof(Skin3) * (size_t)(m + 1));
	for (int i = 0; i < m; i++) {
		new (&parts[i]) Skin3();
		parts[i].take(at(a, i));
		parts[i].c.take(at(at(a, i), 3), T_COL);
	}
	for (int ai = 0; ai < m; ai++) {
		Skin3 &A = parts[ai];
		Grow<int32_t> near;
		for (int b = 0; b < m; b++) {
			double k = mind(A.k, parts[b].k);
			if (b != ai && k > 0.0 && parts[b].box.grow(k).meets(A.box)) near.add(b);
		}
		if (near.n == 0) continue;
		int n = A.v.n;
		bool dyed = A.c.n > 0;
		GDExtensionVariantPtr o = at(r, ai);
		gd::make_array(o, 5);
		V3 *v2 = (V3 *)gd::make_packed(at(o, 0), T_V3, n), *n2 = (V3 *)gd::make_packed(at(o, 1), T_V3, n);
		V4 *c2 = (V4 *)gd::make_packed(at(o, 2), T_COL, A.c.n);
		float *j2 = (float *)gd::make_packed(at(o, 3), T_F32, n);
		uint8_t *buried = (uint8_t *)gd::make_packed(at(o, 4), T_U8, n);
		Grow<float> out;
		out.fill(n, 0.0f);
		for (int i = 0; i < n; i++) {
			v2[i] = A.v[i];
			n2[i] = A.n[i];
			j2[i] = 0.0f;
			buried[i] = 0;
		}
		for (int i = 0; i < A.c.n; i++) c2[i] = A.c[i];
		for (int64_t e = 0; e < near.n; e++) {
			const Skin3 &B = parts[near[e]];
			double k = mind(A.k, B.k);
			Box box = B.box.grow(k), mine = A.box.grow(k * 1.5);
			Near o;
			bool oc = dyed && B.c.n > 0;
			for (int j = 0; j < B.v.n; j++) {
				if (!mine.has(B.v[j])) continue;
				o.v.add(B.v[j]);
				o.n.add(B.n[j]);
				if (oc) o.c.add(B.c[j]);
			}
			if (o.v.n < 3) continue;
			double eps = k * k * 0.02;
			o.sort(k * 1.4);
			for (int i = 0; i < n; i++) {
				V3 p = A.v[i];
				if (!box.has(p)) continue;
				int32_t first[27];
				int cells = o.around(p, first);
				if (!cells) continue;
				double sw = 0.0, sd = 0.0, best = FAR;
				V3 sn;
				V4 sc = { 0, 0, 0, 0 };
				for (int f = 0; f < cells; f++) {
					for (int32_t j = first[f]; j >= 0; j = o.next[j]) {
						V3 d = p - o.v[j];
						double q = (double)d.len2();
						if (q < best) best = q;
						if (q > best * 9.0 + eps) continue;
						double w = 1.0 / (q + eps);
						w *= w;
						sw += w;
						sd += w * (double)d.dot(o.n[j]);
						sn = sn + o.n[j] * w;
						if (oc) {
							float g = (float)w;
							V4 c = o.c[j];
							sc.x += c.x * g; sc.y += c.y * g; sc.z += c.z * g; sc.w += c.w * g;
						}
					}
				}
				double dist = sd / sw;
				if (dist < -k * 0.3 && best < dist * dist * 1.96) buried[i] = 1;
				if (absd(dist) >= k || (double)sn.len2() < 1e-12) continue;
				double by = 1.0 - smooth(k * 0.7, k * 1.4, __builtin_sqrt(best));
				if (by <= 0.0) continue;
				double h = (k - absd(dist)) / k * by, t = (0.5 - 0.5 * dist / k) * by;
				j2[i] = (float)maxd((double)j2[i], clampd(h * 1.6, 0.0, 1.0));
				if (oc && (double)sc.w / sw > 0.99 && (double)c2[i].w > 0.99) {
					float s = (float)sw, g = (float)clampd(t, 0.0, 0.5);
					V4 &c = c2[i];
					c.x += (sc.x / s - c.x) * g;
					c.y += (sc.y / s - c.y) * g;
					c.z += (sc.z / s - c.z) * g;
					c.w += (sc.w / s - c.w) * g;
				}
				V3 on = sn.unit(), dir = mixed(n2[i], on, t);
				if ((double)dir.len2() < 1e-4) continue;
				dir = dir.unit();
				double far = h * h * k * 0.25 * clampd((double)A.n[i].dot(on) + 1.0, 0.0, 1.0);
				if (far > (double)out[i]) {
					v2[i] = v2[i] + dir * (far - (double)out[i]);
					out[i] = (float)far;
				}
				n2[i] = dir;
			}
		}
	}
	for (int i = 0; i < m; i++) parts[i].drop();
	gd::mem_free(parts);
}

static double off(V3 p, const Near &o, double eps) {
	int32_t first[27];
	int cells = o.around(p, first);
	if (!cells) return FAR;
	double sw = 0.0, sd = 0.0, best = FAR;
	for (int f = 0; f < cells; f++) {
		for (int32_t j = first[f]; j >= 0; j = o.next[j]) {
			V3 d = p - o.v[j];
			double q = (double)d.len2();
			if (q < best) best = q;
			if (q > best * 9.0 + eps) continue;
			double w = 1.0 / (q + eps);
			w *= w;
			sw += w;
			sd += w * (double)d.dot(o.n[j]);
		}
	}
	return maxd(absd(sd / sw), __builtin_sqrt(best) * 0.5);
}

struct Finer {
	Grow<V3> v;
	Grow<int32_t> born;
	Near *others = nullptr;
	int no = 0;
	double fine = 0.0;
	Places offs, mids;
	Grow<double> deep;
	double reach(V3 p) {   // (how deep a point lies in a join: its reach there, 0 in none)
		Spot key = place(p);
		int32_t e = offs.find(key);
		if (e >= 0) return deep[e];
		double most = 0.0;
		for (int i = 0; i < no; i++) {
			const Near &o = others[i];
			if (o.box.has(p) && absd(off(p, o, o.k * o.k * 0.02)) < o.k) most = most == 0.0 ? maxd(most, o.k) : mind(most, o.k);
		}
		offs.add(key, 0);
		deep.add(most);
		return most;
	}
	int32_t mid(int32_t i, int32_t j) {
		Spot e = { i < j ? i : j, i < j ? j : i, 0 };
		int32_t f = mids.find(e);
		if (f >= 0) return mids.val[f];
		int32_t at = -1;
		V3 p = v[i], q = v[j];
		double ln = (double)(q - p).len();
		double a = reach(p), b = reach(q), r = maxd(a, b);
		if (r == 0.0 && ln > 0.0) r = reach((p + q) * 0.5);
		if (r > 0.0 && ln > r * fine) {
			at = (int32_t)v.n;
			v.add((p + q) * 0.5);
			born.add(i);
			born.add(j);
		}
		mids.add(e, at);
		return at;
	}
};

void Blend::refine(GDExtensionConstVariantPtr a, int times, double fine, GDExtensionVariantPtr r) {
	int m = (int)len(a);
	gd::make_array(r, m);
	Skin3 *parts = (Skin3 *)gd::mem_alloc(sizeof(Skin3) * (size_t)(m + 1));
	for (int i = 0; i < m; i++) {
		new (&parts[i]) Skin3();
		parts[i].take(at(a, i));
	}
	for (int ai = 0; ai < m; ai++) {
		const Skin3 &A = parts[ai];
		Finer F;
		F.fine = fine;
		F.others = (Near *)gd::mem_alloc(sizeof(Near) * (size_t)(m + 1));
		for (int i = 0; i < A.v.n; i++) F.v.add(A.v[i]);
		List<int32_t> start;
		start.take(at(at(a, ai), 3), T_I32);
		Grow<int32_t> idx, next;
		for (int i = 0; i < start.n; i++) idx.add(start[i]);
		start.drop();
		for (int b = 0; b < m; b++) {
			const Skin3 &B = parts[b];
			double k = mind(A.k, B.k);
			if (b == ai || k <= 0.0 || !B.box.grow(k).meets(A.box)) continue;
			Box mine = A.box.grow(k * 1.5);
			Near *o = new (&F.others[F.no]) Near();
			for (int j = 0; j < B.v.n; j++) {
				if (!mine.has(B.v[j])) continue;
				o->v.add(B.v[j]);
				o->n.add(B.n[j]);
			}
			if (o->v.n < 3) {
				o->~Near();
				continue;
			}
			o->box = B.box.grow(k);
			o->k = k;
			o->sort(k * 2.0);
			F.no++;
		}
		for (int turn = 0; turn < (F.no ? times : 0); turn++) {
			F.mids.key.n = F.mids.val.n = F.mids.slot.n = 0;
			next.n = 0;
			for (int64_t t = 0; t + 2 < idx.n; t += 3) {
				int32_t c[3] = { idx[t], idx[t + 1], idx[t + 2] }, h[3];
				h[0] = F.mid(c[0], c[1]);
				h[1] = F.mid(c[1], c[2]);
				h[2] = F.mid(c[2], c[0]);
				int cut = (h[0] >= 0) + (h[1] >= 0) + (h[2] >= 0);
				if (cut == 0) {
					for (int q : c) next.add(q);
				} else if (cut == 3) {
					{ const int32_t w[] = { c[0], h[0], h[2], h[0], c[1], h[1], h[2], h[1], c[2], h[0], h[1], h[2] }; for (int32_t q : w) next.add(q); }
				} else if (cut == 1) {
					int s = h[0] >= 0 ? 0 : (h[1] >= 0 ? 1 : 2);
					{ const int32_t w[] = { c[s], h[s], c[(s + 2) % 3], h[s], c[(s + 1) % 3], c[(s + 2) % 3] }; for (int32_t q : w) next.add(q); }
				} else {
					int s = h[0] < 0 ? 0 : (h[1] < 0 ? 1 : 2);
					int32_t x = c[s], y = c[(s + 1) % 3], z = c[(s + 2) % 3], yz = h[(s + 1) % 3], zx = h[(s + 2) % 3];
					{ const int32_t w[] = { z, zx, yz, x, y, yz, x, yz, zx }; for (int32_t q : w) next.add(q); }
				}
			}
			if (next.n == idx.n) break;
			idx.n = 0;
			for (int64_t i = 0; i < next.n; i++) idx.add(next[i]);
		}
		GDExtensionVariantPtr o = at(r, ai);
		gd::make_array(o, 2);
		int32_t *b = (int32_t *)gd::make_packed(at(o, 0), T_I32, F.born.n), *t = (int32_t *)gd::make_packed(at(o, 1), T_I32, idx.n);
		for (int64_t i = 0; i < F.born.n; i++) b[i] = F.born[i];
		for (int64_t i = 0; i < idx.n; i++) t[i] = idx[i];
		for (int i = 0; i < F.no; i++) F.others[i].~Near();
		gd::mem_free(F.others);
	}
	for (int i = 0; i < m; i++) parts[i].drop();
	gd::mem_free(parts);
}

void Blend::facing(GDExtensionConstVariantPtr a, double reach, GDExtensionVariantPtr r) {
	struct Side { V3 way, where; int32_t n, side, next; };
	int m = (int)len(a);
	gd::make_array(r, m);
	double size = maxd(reach * 0.6, 1e-4);
	Places bins;
	Grow<Side> all;
	Grow<int32_t> last;
	for (int p = 0; p < m; p++) {
		GDExtensionConstVariantPtr e = at(a, p);
		const void *av = gd::inside(at(e, 0), T_V3), *an = gd::inside(at(e, 1), T_V3), *ah = gd::inside(at(e, 2), T_U8);
		int64_t n = gd::count(av, T_V3);
		if (n == 0) continue;
		const V3 *v = (const V3 *)gd::first(av, T_V3), *w = (const V3 *)gd::first(an, T_V3);
		const uint8_t *hid = gd::count(ah, T_U8) ? (const uint8_t *)gd::first(ah, T_U8) : nullptr;
		for (int64_t i = 0; i < n; i++) {
			if (hid && hid[i] == 1) continue;
			Spot q = cell(v[i], size);
			float x = __builtin_fabsf(w[i].x), y = __builtin_fabsf(w[i].y), z = __builtin_fabsf(w[i].z);
			int ax = x < y ? (y < z ? 2 : 1) : (x < z ? 2 : 0);
			int side = ax * 2 + ((ax == 0 ? w[i].x : (ax == 1 ? w[i].y : w[i].z)) < 0.0f ? 1 : 0);
			int32_t b = bins.find(q);
			if (b < 0) {
				bins.add(q, (int32_t)all.n);
				last.add((int32_t)all.n);
				all.add(Side{ w[i], v[i], 1, side, -1 });
				continue;
			}
			int32_t s = bins.val[b];
			while (s >= 0 && all[s].side != side) s = all[s].next;
			if (s >= 0) {
				all[s].way = all[s].way + w[i];
				all[s].where = all[s].where + v[i];
				all[s].n++;
			} else {
				all[last[b]].next = (int32_t)all.n;
				last[b] = (int32_t)all.n;
				all.add(Side{ w[i], v[i], 1, side, -1 });
			}
		}
	}
	for (int64_t i = 0; i < all.n; i++) {
		all[i].way = all[i].way.unit();
		all[i].where = per(all[i].where, (double)all[i].n);
	}
	double soft = 1.0 / (reach * reach * 0.5);
	Places near;   // (each place's own and its neighbours': where its list starts)
	Grow<int32_t> list;
	for (int p = 0; p < m; p++) {
		GDExtensionConstVariantPtr e = at(a, p);
		const void *av = gd::inside(at(e, 0), T_V3), *an = gd::inside(at(e, 1), T_V3);
		int64_t n = gd::count(av, T_V3);
		V3 *s = (V3 *)gd::make_packed(at(r, p), T_V3, n);
		if (n == 0) continue;
		const V3 *v = (const V3 *)gd::first(av, T_V3), *w = (const V3 *)gd::first(an, T_V3);
		for (int64_t i = 0; i < n; i++) {
			Spot c = cell(v[i], size);
			int32_t b = near.find(c);
			if (b < 0) {
				b = near.add(c, (int32_t)list.n);
				for (int x = -2; x < 3; x++)
					for (int y = -2; y < 3; y++)
						for (int z = -2; z < 3; z++) {
							int32_t q = bins.find(Spot{ c.x + x, c.y + y, c.z + z });
							if (q >= 0) for (int32_t t = bins.val[q]; t >= 0; t = all[t].next) list.add(t);
						}
				list.add(-1);
			}
			V3 sum = w[i] * 0.05;
			for (int64_t t = near.val[b]; list[t] >= 0; t++) {
				const Side &d = all[list[t]];
				double f = (double)w[i].dot(d.way) + 0.2;
				if (f > 0.0) sum = sum + d.way * (f * exp(-(double)(d.where - v[i]).len2() * soft));
			}
			s[i] = sum.unit();
		}
	}
}

static int wide(GDExtensionVariantType t) {
	switch (t) {
		case T_V3: return 12;
		case T_V2: return 8;
		case T_COL: return 16;
		case T_F32: case T_I32: return 4;
		case T_F64: return 8;
		case T_U8: return 1;
		default: return 0;
	}
}

void Blend::split(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	const void *ao = gd::inside(a[1], T_I32);
	int64_t nv = gd::count(ao, T_I32), slots = len(a[0]), n = gd::whole(a[2]);
	const int32_t *own = nv ? (const int32_t *)gd::first(ao, T_I32) : nullptr;
	bool whole = gd::yes(a[3]);
	gd::make_array(r, n);
	if (slots < 13) return;
	List<int32_t> to, start, keep;
	Grow<int32_t> count;
	count.fill(n, 0);
	to.size(nv);
	keep.size(nv);
	start.size(n + 1);
	for (int64_t i = 0; i < nv; i++) {
		int32_t k = own[i];
		to[i] = k >= 0 && k < n ? count[k]++ : 0;
	}
	int32_t sum = 0;
	for (int64_t k = 0; k < n; k++) { start[k] = sum; sum += count[k]; }
	start[n] = sum;
	for (int64_t i = 0; i < nv; i++) if (own[i] >= 0 && own[i] < n) keep[start[own[i]] + to[i]] = (int32_t)i;
	GDExtensionConstVariantPtr vi = at(a[0], 12);
	bool indexed = gd::type(vi) == T_I32;
	const void *ai = indexed ? gd::inside(vi, T_I32) : nullptr;
	int64_t ni = indexed ? gd::count(ai, T_I32) : 0;
	const int32_t *ix = ni ? (const int32_t *)gd::first(ai, T_I32) : nullptr;
	Grow<int32_t> tris;
	tris.fill(n, 0);
	for (int64_t t = 0; t + 2 < ni; t += 3) {
		int32_t k = own[ix[t]];
		if (k >= 0 && k < n) tris[k] += 3;
	}
	Grow<int32_t *> put;
	put.fill(n, nullptr);
	for (int64_t k = 0; k < n; k++) {
		GDExtensionVariantPtr o = at(r, k);
		if (count[k] == 0 && !whole) {
			gd::make_array(o, 0);
			continue;
		}
		gd::make_array(o, slots);
		for (int64_t s = 0; s < slots; s++) {
			if (s == 12) continue;
			GDExtensionConstVariantPtr src = at(a[0], s);
			GDExtensionVariantType ty = gd::type(src);
			int w = wide(ty);
			if (!w || !nv) continue;
			const void *as = gd::inside(src, ty);
			int64_t per = gd::count(as, ty) / nv, bytes = per * w;
			uint8_t *d = (uint8_t *)gd::make_packed(at(o, s), ty, count[k] * per);
			if (!count[k] || !per) continue;
			const uint8_t *f = (const uint8_t *)gd::first(as, ty);
			for (int32_t j = 0; j < count[k]; j++) __builtin_memcpy(d + j * bytes, f + keep[start[k] + j] * bytes, (size_t)bytes);
		}
		if (indexed) put[k] = (int32_t *)gd::make_packed(at(o, 12), T_I32, tris[k]);
	}
	for (int64_t t = 0; t + 2 < ni; t += 3) {
		int32_t k = own[ix[t]];
		if (k < 0 || k >= n || !put[k]) continue;
		for (int q = 0; q < 3; q++) *put[k]++ = to[ix[t + q]];
	}
	to.drop();
	start.drop();
	keep.drop();
}
