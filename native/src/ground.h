#pragma once
#include "gd.h"


// Lists by cell, looked up by the cell's number (planet_water.gd's dictionaries).
struct Cells {
	struct Slot { int32_t key, at, n; };
	List<Slot> slots;
	List<int32_t> items;
	int mask = 0;
	void take(const GDExtensionConstVariantPtr *a);
	const Slot *find(int key) const;
	void drop() { slots.drop(); items.drop(); }
};

// A world's lakes and rivers (PlanetWater's lists, as it made them).
struct Water {
	static constexpr int NEAR = 48;   // (rivers by one point at most)
	struct Dep { List<float> a; Dep *old = nullptr; };
	double radius = 1.0, lc_size = 40.0;
	int hm = 1, lhm = 1, lake_cells = 0;
	GDExtensionObjectPtr shore = nullptr;
	List<V3> pts, lc_p;
	List<int32_t> rid, lc_l;
	List<float> hw, lvl, reach, lc_b, lk_level, lk_depth, lk_bmax;
	Cells rivers, lakes;
	Dep *dep = nullptr, *spd = nullptr;   // (its depths, its speeds: changed where the roads ford it)

	void setup(const GDExtensionConstVariantPtr *a);
	static void set(Dep *&to, GDExtensionConstVariantPtr v);
	void drop();
	double carve(V3 d, double h) const;
	double wet(V3 d) const;
	bool covered(V3 d) const;
	bool by(V3 d) const { int key = qkey(d, hm); return rivers.find(key) || lakes.find(key); }   // (near_water)
	double level(V3 d, double wet_x) const;
	int crossing(V3 d) const;
	bool river(V3 d, double *o) const;   // (river_at: its first point, how far along, how far across)
	V3 lake(V3 d) const { return lake_field(d, qkey(d, lhm)); }
	static int qkey(V3 d, int m);

private:
	V3 lake_field(V3 d, int key) const;
	double lake_ground(int li, double m, double J, double h) const;
	int near(V3 p, int key, int *idx, float *dd) const;
	V3 seg(int i, V3 p) const;
};

// A world's ground (PlanetShape's numbers and noises).
struct Ground {
	enum { CLIFF = 1, WATER = 2, CRAGS = 4 };
	struct Flats {
		List<V3> dir;
		List<float> in, out, h, rects, clear;
		List<uint8_t> round;
		List<int32_t> cell, list, part;
		List<double> dug;
		Flats *old = nullptr;
	};
	struct Off { List<V4> a; Off *old = nullptr; };
	struct Bluff { List<double> a; Bluff *old = nullptr; };
	double radius = 1.0, amp = 0.0, ridges = 0.0, craters = 0.0, shift = 0.0, mountains = 0.0, valleys = 0.0, canyons = 0.0;
	int sea = 0;
	GDExtensionObjectPtr cont = nullptr, ridge = nullptr, mid = nullptr, fine = nullptr, crater = nullptr, belt = nullptr, valley = nullptr, canyon = nullptr;
	List<V3> ab_dir;
	List<float> ab_cos, ab_r, ab_floor;
	Flats *flats = nullptr;
	Off *off = nullptr;
	Bluff *bluff = nullptr;
	const Water *water = nullptr;

	void setup(const GDExtensionConstVariantPtr *a);
	void set_flats(const GDExtensionConstVariantPtr *a);
	void set_crags_off(GDExtensionConstVariantPtr v);
	void set_bluff(GDExtensionConstVariantPtr v);
	void drop();
	double raw(V3 d) const;
	double crag(V3 d, double h) const;
	double height(V3 d, int how) const;
	bool cleared(V3 d) const;
	void nine(V3 d, V3 t1, double r, double *o) const;   // (cosmos_town.gd: the ground round a site - lowest, highest, summed)
	double wet_along(V3 a, V3 b, double L, int64_t n, double stop) const;   // (its water_between)
	void patch(const GDExtensionConstVariantPtr *in, GDExtensionVariantPtr ret) const;

private:
	double bluff_of(V3 d, const List<double> &B) const;
};
