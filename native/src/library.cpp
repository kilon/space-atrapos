// The library's door: what Godot calls to load it, and its classes - AtrGround, AtrWater, AtrSimplify, AtrEconomy, AtrMemory, AtrPlants, AtrMesher, AtrCage, AtrShape, AtrTopo, AtrFaces, AtrSkin, AtrBlend, AtrSea, AtrWays, AtrTown, AtrPictures - as scripts see them.
#include "ground.h"
#include "simplify.h"
#include "economy.h"
#include "plants.h"
#include "mesher.h"
#include "cage.h"
#include "shape.h"
#include "topo.h"
#include "faces.h"
#include "blend.h"
#include "ways.h"
#include "town.h"

namespace gd {
GDExtensionInterfaceMemAlloc mem_alloc;
GDExtensionInterfaceMemFree mem_free;
GDExtensionInterfaceObjectMethodBindPtrcall ptrcall;
GDExtensionMethodBindPtr noise3;
static GDExtensionInterfaceGetProcAddress proc;
static GDExtensionInterfaceStringNameNewWithLatin1Chars sname;
static GDExtensionInterfaceClassdbConstructObject2 construct;
static GDExtensionInterfaceObjectSetInstance set_instance;
static constexpr int TYPES = GDEXTENSION_VARIANT_TYPE_VARIANT_MAX;
static GDExtensionVariantGetInternalPtrFunc getter[TYPES];
static GDExtensionVariantFromTypeConstructorFunc maker[TYPES];
static GDExtensionTypeFromVariantConstructorFunc to_object;
static GDExtensionPtrBuiltInMethod sizes[TYPES], resizes[TYPES];
static GDExtensionPtrConstructor empty[TYPES];
static GDExtensionPtrDestructor gone[TYPES];
static GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst f32c;
static GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst f64c;
static GDExtensionInterfacePackedInt32ArrayOperatorIndexConst i32c;
static GDExtensionInterfacePackedByteArrayOperatorIndexConst u8c;
static GDExtensionInterfacePackedVector2ArrayOperatorIndexConst v2c;
static GDExtensionInterfacePackedVector3ArrayOperatorIndexConst v3c;
static GDExtensionInterfacePackedVector4ArrayOperatorIndexConst v4c;
static GDExtensionInterfacePackedColorArrayOperatorIndexConst colc;
static GDExtensionInterfacePackedByteArrayOperatorIndex u8;
static GDExtensionInterfaceVariantGetType kind_of;
static GDExtensionInterfacePackedFloat32ArrayOperatorIndex f32;
static GDExtensionInterfacePackedInt32ArrayOperatorIndex i32;
static GDExtensionInterfacePackedFloat64ArrayOperatorIndex f64;
static GDExtensionInterfacePackedVector2ArrayOperatorIndex v2;
static GDExtensionInterfacePackedVector3ArrayOperatorIndex v3;
static GDExtensionInterfaceArrayOperatorIndex at;
static GDExtensionInterfaceDictionaryOperatorIndex dict_at;
static GDExtensionInterfacePackedColorArrayOperatorIndex col;
static GDExtensionInterfaceVariantGetKeyed keyed;
static GDExtensionInterfaceVariantDestroy destroy_variant;
alignas(16) static uint8_t keys[KEYS][64];   // (Variants)

const void *inside(GDExtensionConstVariantPtr v, GDExtensionVariantType t) { return getter[t]((GDExtensionVariantPtr)v); }
int64_t count(const void *a, GDExtensionVariantType t) {
	int64_t n = 0;
	sizes[t]((GDExtensionTypePtr)a, nullptr, &n, 0);
	return n;
}
const void *first(const void *a, GDExtensionVariantType t) {
	switch (t) {
		case T_F32: return f32c(a, 0);
		case T_F64: return f64c(a, 0);
		case T_I32: return i32c(a, 0);
		case T_U8: return u8c(a, 0);
		case T_V2: return v2c(a, 0);
		case T_V3: return v3c(a, 0);
		case T_V4: return v4c(a, 0);
		case T_COL: return colc(a, 0);
		default: return nullptr;
	}
}
GDExtensionVariantPtr item(const void *array, int64_t i) { return at((GDExtensionTypePtr)array, i); }
GDExtensionObjectPtr object(GDExtensionConstVariantPtr v) {
	GDExtensionObjectPtr o = nullptr;
	to_object(&o, (GDExtensionVariantPtr)v);
	return o;
}
bool yes(GDExtensionConstVariantPtr v) { return kind_of(v) == GDEXTENSION_VARIANT_TYPE_BOOL && *(const GDExtensionBool *)inside(v, GDEXTENSION_VARIANT_TYPE_BOOL); }
GDExtensionVariantType type(GDExtensionConstVariantPtr v) { return kind_of(v); }
bool is_int(GDExtensionConstVariantPtr v) { return kind_of(v) == GDEXTENSION_VARIANT_TYPE_INT; }
int64_t field(GDExtensionConstVariantPtr d, Key k) {
	alignas(16) uint8_t v[64];
	GDExtensionBool ok = 0;
	keyed(d, keys[k], v, &ok);
	int64_t n = 0;
	if (ok && kind_of(v) == GDEXTENSION_VARIANT_TYPE_INT) n = whole(v);
	destroy_variant(v);
	return n;
}
void ret_num(GDExtensionVariantPtr r, double v) { maker[GDEXTENSION_VARIANT_TYPE_FLOAT](r, &v); }
void ret_int(GDExtensionVariantPtr r, int64_t v) { maker[GDEXTENSION_VARIANT_TYPE_INT](r, &v); }
void ret_vec(GDExtensionVariantPtr r, V3 v) { maker[GDEXTENSION_VARIANT_TYPE_VECTOR3](r, &v); }
static void make(GDExtensionVariantPtr r, GDExtensionVariantType t, int64_t n) {
	alignas(16) uint8_t a[16];   // (any array: 16 bytes at most)
	empty[t](a, nullptr);
	const void *arg[1] = { &n };
	int64_t err = 0;
	resizes[t](a, arg, &err, 1);
	maker[t](r, a);
	gone[t](a);
}
void make_array(GDExtensionVariantPtr r, int64_t n) { make(r, GDEXTENSION_VARIANT_TYPE_ARRAY, n); }
void *make_dict(GDExtensionVariantPtr r) {
	alignas(16) uint8_t d[16];
	empty[GDEXTENSION_VARIANT_TYPE_DICTIONARY](d, nullptr);
	maker[GDEXTENSION_VARIANT_TYPE_DICTIONARY](r, d);
	gone[GDEXTENSION_VARIANT_TYPE_DICTIONARY](d);
	return (void *)inside(r, GDEXTENSION_VARIANT_TYPE_DICTIONARY);
}
GDExtensionVariantPtr slot(void *dict, int x, int y) {
	alignas(16) uint8_t k[64];
	int32_t v[2] = { x, y };
	maker[GDEXTENSION_VARIANT_TYPE_VECTOR2I](k, v);
	return dict_at(dict, k);
}
GDExtensionVariantPtr slot(void *dict, int64_t n) {
	alignas(16) uint8_t k[64];
	maker[GDEXTENSION_VARIANT_TYPE_INT](k, &n);
	return dict_at(dict, k);
}
static void *writable(GDExtensionTypePtr a, GDExtensionVariantType t) {
	switch (t) {
		case T_F32: return f32(a, 0);
		case T_F64: return f64(a, 0);
		case T_I32: return i32(a, 0);
		case T_U8: return u8(a, 0);
		case T_V2: return v2(a, 0);
		case T_V3: return v3(a, 0);
		case T_COL: return col(a, 0);
		default: return nullptr;
	}
}

void *make_packed(GDExtensionVariantPtr r, GDExtensionVariantType t, int64_t n) {
	make(r, t, n);
	return writable((GDExtensionTypePtr)inside(r, t), t);
}
void *more(GDExtensionConstVariantPtr v, GDExtensionVariantType t, int64_t by, int64_t *was) {
	GDExtensionTypePtr a = (GDExtensionTypePtr)inside(v, t);
	*was = count(a, t);
	if (by > 0) {
		int64_t n = *was + by, err = 0;
		const void *arg[1] = { &n };
		resizes[t](a, arg, &err, 1);
	}
	if (*was + by == 0) return nullptr;
	static const size_t wide[] = { 4, 8, 4, 1, 8, 12, 16 };
	static const GDExtensionVariantType which[] = { T_F32, T_F64, T_I32, T_U8, T_V2, T_V3, T_COL };
	size_t w = 0;
	for (int i = 0; i < 7; i++) if (which[i] == t) w = wide[i];
	return (uint8_t *)writable(a, t) + w * (size_t)*was;
}

struct Name {   // (a StringName, for as long as the library's loaded)
	alignas(8) uint8_t b[8];
	Name() {}
	Name(const char *s) { sname(b, s, 0); }
};
}

#ifndef _WIN32
extern "C" __attribute__((weak)) int malloc_trim(size_t);   // (glibc's: not everywhere)
#endif
// Memory freed but still kept by the C library's allocator, given back to the system (Windows does it by itself).
struct Memory {
	void drop() {}
	int64_t trim() {
#ifndef _WIN32
		if (malloc_trim) return malloc_trim(0);
#endif
		return 0;
	}
};

typedef void (*Do)(void *me, const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
struct Method { const char *name; Do run; int args; GDExtensionVariantType arg[12]; GDExtensionVariantType ret; };
static GDExtensionClassLibraryPtr library;
#define NONE GDEXTENSION_VARIANT_TYPE_NIL
#define T_NUM GDEXTENSION_VARIANT_TYPE_FLOAT
#define T_INT GDEXTENSION_VARIANT_TYPE_INT
#define T_VEC GDEXTENSION_VARIANT_TYPE_VECTOR3
#define T_ARR GDEXTENSION_VARIANT_TYPE_ARRAY
#define T_BOOL GDEXTENSION_VARIANT_TYPE_BOOL
#define T_PT GDEXTENSION_VARIANT_TYPE_VECTOR2
#define T_CLR GDEXTENSION_VARIANT_TYPE_COLOR
#define T_XF GDEXTENSION_VARIANT_TYPE_TRANSFORM3D

// (a list of arguments given as one Array: pointers to its Variants)
struct Args {
	GDExtensionConstVariantPtr p[24];
	Args(GDExtensionConstVariantPtr v) {
		const void *a = gd::inside(v, T_ARR);
		int64_t n = gd::count(a, T_ARR);
		for (int64_t i = 0; i < 24; i++) p[i] = i < n ? gd::item(a, i) : nullptr;
	}
};
#define G_ ((Ground *)me)
#define W_ ((Water *)me)
#define DO [](void *me, const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r)
static const Method GROUND[] = {
	{ "setup", DO { (void)r; G_->setup(Args(a[0]).p); }, 1, { T_ARR }, NONE },
	{ "set_flats", DO { (void)r; G_->set_flats(Args(a[0]).p); }, 1, { T_ARR }, NONE },
	{ "set_crags_off", DO { (void)r; G_->set_crags_off(a[0]); }, 1, { T_V4 }, NONE },
	{ "set_bluff", DO { (void)r; G_->set_bluff(a[0]); }, 1, { T_F64 }, NONE },
	{ "set_water", DO { (void)r; __atomic_store_n(&G_->water, (const Water *)gd::whole(a[0]), __ATOMIC_RELEASE); }, 1, { T_INT }, NONE },
	{ "raw", DO { gd::ret_num(r, G_->raw(gd::vec3(a[0]))); }, 1, { T_VEC }, T_NUM },
	{ "crag", DO { gd::ret_num(r, G_->crag(gd::vec3(a[0]), gd::num(a[1]))); }, 2, { T_VEC, T_NUM }, T_NUM },
	{ "height", DO { gd::ret_num(r, G_->height(gd::vec3(a[0]), (int)gd::whole(a[1]))); }, 2, { T_VEC, T_INT }, T_NUM },
	{ "handle", DO { (void)a; gd::ret_int(r, (int64_t)me); }, 0, {}, T_INT },
	{ "cleared", DO { gd::ret_int(r, G_->cleared(gd::vec3(a[0]))); }, 1, { T_VEC }, T_INT },
	{ "nine", DO { double o[3]; G_->nine(gd::vec3(a[0]), gd::vec3(a[1]), gd::num(a[2]), o); double *w = (double *)gd::make_packed(r, T_F64, 3); for (int i = 0; i < 3; i++) w[i] = o[i]; }, 3, { T_VEC, T_VEC, T_NUM }, T_F64 },
	{ "wet_along", DO { gd::ret_num(r, G_->wet_along(gd::vec3(a[0]), gd::vec3(a[1]), gd::num(a[2]), gd::whole(a[3]), gd::num(a[4]))); }, 5, { T_VEC, T_VEC, T_NUM, T_INT, T_NUM }, T_NUM },
	{ "patch", DO { G_->patch(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};
static const Method WATER[] = {
	{ "setup", DO { (void)r; W_->setup(Args(a[0]).p); }, 1, { T_ARR }, NONE },
	{ "set_dep", DO { (void)r; Water::set(W_->dep, a[0]); }, 1, { T_F32 }, NONE },
	{ "set_spd", DO { (void)r; Water::set(W_->spd, a[0]); }, 1, { T_F32 }, NONE },
	{ "lake", DO { gd::ret_vec(r, W_->lake(gd::vec3(a[0]))); }, 1, { T_VEC }, T_VEC },
	{ "level", DO { gd::ret_num(r, W_->level(gd::vec3(a[0]), gd::num(a[1]))); }, 2, { T_VEC, T_NUM }, T_NUM },
	{ "covered", DO { gd::ret_int(r, W_->covered(gd::vec3(a[0]))); }, 1, { T_VEC }, T_INT },
	{ "by", DO { gd::ret_int(r, W_->by(gd::vec3(a[0]))); }, 1, { T_VEC }, T_INT },
	{ "crossing", DO { gd::ret_int(r, W_->crossing(gd::vec3(a[0]))); }, 1, { T_VEC }, T_INT },
	{ "river", DO { double o[3]; bool ok = W_->river(gd::vec3(a[0]), o); double *w = (double *)gd::make_packed(r, T_F64, ok ? 3 : 0); if (ok) for (int i = 0; i < 3; i++) w[i] = o[i]; }, 1, { T_VEC }, T_F64 },
	{ "handle", DO { (void)a; gd::ret_int(r, (int64_t)me); }, 0, {}, T_INT },
	{ "carve", DO { gd::ret_num(r, W_->carve(gd::vec3(a[0]), gd::num(a[1]))); }, 2, { T_VEC, T_NUM }, T_NUM },
	{ "wet", DO { gd::ret_num(r, W_->wet(gd::vec3(a[0]))); }, 1, { T_VEC }, T_NUM },
};
static const Method SIMPLIFY[] = {
	{ "chain", DO { ((Simplify *)me)->chain(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};

static const Method ECONOMY[] = {
	{ "run", DO { ((Economy *)me)->run(Args(a[0]).p, r); }, 1, { T_ARR }, T_F64 },
};

static const Method PLANTS[] = {
	{ "own", DO { ((Plants *)me)->own(Args(a[0]).p, r); }, 1, { T_ARR }, T_F32 },
	{ "inherit", DO { ((Plants *)me)->inherit(Args(a[0]).p, r); }, 1, { T_ARR }, T_F32 },
	{ "build", DO { ((Plants *)me)->build(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "near", DO { ((Plants *)me)->near(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};
static const Method MESHER[] = {
	{ "prepare", DO { ((Mesher *)me)->prepare(Args(a[0]).p, r); }, 1, { T_ARR }, T_I32 },
	{ "mesh", DO { ((Mesher *)me)->mesh(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};
static const Method CAGE[] = {
	{ "economise", DO { ((Cage *)me)->economise(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "samples", DO { ((Cage *)me)->samples(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};
#define S_ ((Shape *)me)
static const Method SHAPE[] = {
	{ "setup", DO { gd::ret_int(r, S_->setup(Args(a[0]).p)); }, 1, { T_ARR }, T_INT },
	{ "place", DO { (void)r; if (gd::count(gd::inside(a[0], T_F32), T_F32) == 12) S_->place((const float *)gd::first(gd::inside(a[0], T_F32), T_F32)); }, 1, { T_F32 }, NONE },
	{ "edges", DO { (void)a; S_->edges(r); }, 0, {}, T_I32 },
	{ "facing", DO { S_->facing(Args(a[0]).p, r); }, 1, { T_ARR }, T_I32 },
	{ "hit", DO { S_->hit(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "box", DO { S_->box(Args(a[0]).p, r); }, 1, { T_ARR }, T_I32 },
	{ "fill", DO { S_->fill(Args(a[0]).p, r); }, 1, { T_ARR }, T_V2 },
	{ "lines", DO { S_->lines(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};
#define P_ ((Topo *)me)
static const Method TOPO[] = {
	{ "adj", DO { P_->adj(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "sound", DO { gd::ret_int(r, P_->sound(Args(a[0]).p)); }, 1, { T_ARR }, T_INT },
	{ "derive", DO { P_->derive(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};
// (a face's colour: its zone, how much it glows, its tone - EmpireKit.Mesher._c)
static V4 hue(GDExtensionConstVariantPtr zone, GDExtensionConstVariantPtr tone) { return V4{ (float)((double)gd::whole(zone) / 16.0), 0.0f, (float)gd::num(tone), 1.0f }; }
static V4 hue(GDExtensionConstVariantPtr zone, GDExtensionConstVariantPtr g, GDExtensionConstVariantPtr tone) {
	return V4{ (float)((double)gd::whole(zone) / 16.0), (float)gd::num(g), (float)gd::num(tone), 1.0f };
}
#define F_ ((Faces *)me)
#define V_(i) gd::vec3(a[i])
#define U_(i) gd::vec2(a[i])
#define N_(i) gd::num(a[i])
static const Method FACES[] = {
	{ "tri", DO { gd::ret_int(r, F_->tri(V_(0), V_(1), V_(2), hue(a[3], a[8], a[9]), V_(4), U_(5), U_(6), U_(7))); }, 10, { T_VEC, T_VEC, T_VEC, T_INT, T_VEC, T_PT, T_PT, T_PT, T_NUM, T_NUM }, T_INT },
	{ "tri_n", DO { gd::ret_int(r, F_->tri_n(V_(0), V_(1), V_(2), V_(3), V_(4), V_(5), hue(a[6], a[10], a[11]), U_(7), U_(8), U_(9))); }, 12,
		{ T_VEC, T_VEC, T_VEC, T_VEC, T_VEC, T_VEC, T_INT, T_PT, T_PT, T_PT, T_NUM, T_NUM }, T_INT },
	{ "quad", DO { gd::ret_int(r, F_->quad(V_(0), V_(1), V_(2), V_(3), hue(a[4], a[6], a[7]), V_(5))); }, 8, { T_VEC, T_VEC, T_VEC, T_VEC, T_INT, T_VEC, T_NUM, T_NUM }, T_INT },
	{ "quad_n", DO { gd::ret_int(r, F_->quad_n(V_(0), V_(1), V_(2), V_(3), V_(4), V_(5), V_(6), V_(7), hue(a[8], a[9], a[10]))); }, 11,
		{ T_VEC, T_VEC, T_VEC, T_VEC, T_VEC, T_VEC, T_VEC, T_VEC, T_INT, T_NUM, T_NUM }, T_INT },
	{ "plate", DO { gd::ret_int(r, F_->plate(V_(0), V_(1), V_(2), V_(3), N_(4), hue(a[5], a[7]), V_(6))); }, 8, { T_VEC, T_VEC, T_VEC, T_VEC, T_NUM, T_INT, T_VEC, T_NUM }, T_INT },
	{ "box", DO { gd::ret_int(r, F_->box(V_(0), gd::placing(a[1]), hue(a[2], a[3]))); }, 4, { T_VEC, T_XF, T_INT, T_NUM }, T_INT },
	{ "panel", DO { gd::ret_int(r, F_->panel(V_(0), V_(1), V_(2), hue(a[3], a[5], a[6]), V_(4))); }, 7, { T_VEC, T_VEC, T_VEC, T_INT, T_VEC, T_NUM, T_NUM }, T_INT },
	{ "disc", DO { gd::ret_int(r, F_->disc(V_(0), V_(1), V_(2), N_(3), hue(a[4], a[6]), gd::whole(a[5]))); }, 7, { T_VEC, T_VEC, T_VEC, T_NUM, T_INT, T_INT, T_NUM }, T_INT },
	{ "cyl", DO { gd::ret_int(r, F_->cyl(V_(0), V_(1), N_(2), N_(3), hue(a[4], a[8]), gd::whole(a[5]), gd::yes(a[6]), N_(7))); }, 9,
		{ T_VEC, T_VEC, T_NUM, T_NUM, T_INT, T_INT, T_BOOL, T_NUM, T_NUM }, T_INT },
	{ "loft", DO { gd::ret_int(r, F_->loft(a)); }, 7, { T_ARR, T_I32, T_BOOL, T_BOOL, T_INT, T_NUM, T_NUM }, T_INT },
	{ "shell", DO { gd::ret_int(r, F_->shell(a)); }, 11, { T_V3, T_INT, T_I32, T_I32, T_BOOL, T_BOOL, T_INT, T_NUM, T_NUM, T_NUM, T_INT }, T_INT },
	{ "copy", DO { gd::ret_int(r, F_->copy(a)); }, 7, { T_V3, T_V3, T_COL, T_V2, T_XF, T_XF, T_BOOL }, T_INT },
	{ "set_color", DO { (void)r; F_->now.c = *(const V4 *)gd::inside(a[0], T_CLR); }, 1, { T_CLR }, NONE },
	{ "set_normal", DO { (void)r; F_->now.n = V_(0); }, 1, { T_VEC }, NONE },
	{ "set_uv", DO { (void)r; F_->now.u = U_(0); }, 1, { T_PT }, NONE },
	{ "add_vertex", DO { (void)r; F_->add(V_(0)); }, 1, { T_VEC }, NONE },
	{ "index", DO { (void)a; (void)r; F_->index(); }, 0, {}, NONE },
	{ "commit_to_arrays", DO { (void)a; F_->arrays(r); }, 0, {}, T_ARR },
};
#define K_ ((Skin *)me)
static const Method SKIN[] = {
	{ "setup", DO { (void)r; K_->setup(a[0]); }, 1, { T_F64 }, NONE },
	{ "pt", DO { gd::ret_vec(r, K_->pt(N_(0), N_(1))); }, 2, { T_NUM, T_NUM }, T_VEC },
	{ "nrm", DO { gd::ret_vec(r, K_->nrm(N_(0), N_(1))); }, 2, { T_NUM, T_NUM }, T_VEC },
	{ "hw_at", DO { gd::ret_num(r, K_->hw_at(N_(0), N_(1))); }, 2, { T_NUM, T_NUM }, T_NUM },
	{ "t_at", DO { gd::ret_num(r, K_->t_at(N_(0), N_(1))); }, 2, { T_NUM, T_NUM }, T_NUM },
};
static const Method BLEND[] = {
	{ "run", DO { ((Blend *)me)->run(a[0], r); }, 1, { T_ARR }, T_ARR },
	{ "refine", DO { ((Blend *)me)->refine(a[0], (int)gd::whole(a[1]), N_(2), r); }, 3, { T_ARR, T_INT, T_NUM }, T_ARR },
	{ "facing", DO { ((Blend *)me)->facing(a[0], N_(1), r); }, 2, { T_ARR, T_NUM }, T_ARR },
	{ "split", DO { ((Blend *)me)->split(a, r); }, 4, { T_ARR, T_I32, T_INT, T_BOOL }, T_ARR },
};
static const Method SEA[] = {
	{ "setup", DO { (void)r; ((Sea *)me)->setup(Args(a[0]).p); }, 1, { T_ARR }, NONE },
	{ "near", DO { ((Sea *)me)->near(V_(0), r); }, 1, { T_VEC }, T_I32 },
	{ "spread", DO { ((Sea *)me)->spread(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
};
static const Method WAYS[] = {
	{ "road", DO { ((Ways *)me)->road(Args(a[0]).p, r); }, 1, { T_ARR }, T_V3 },
	{ "flood", DO { ((Ways *)me)->flood(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "hash", DO { ((Ways *)me)->hash(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "hull", DO { ((Ways *)me)->hull(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "sea_way", DO { ((Ways *)me)->sea_way(Args(a[0]).p, r); }, 1, { T_ARR }, T_V2 },
	{ "lake", DO { ((Ways *)me)->lake(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "weld", DO { ((Ways *)me)->weld(a, r); }, 3, { T_V3, T_I32, T_NUM }, T_ARR },
	{ "facing", DO { ((Ways *)me)->facing(a, r); }, 5, { T_I32, T_V3, T_I32, T_I32, T_V3 }, T_I32 },
	{ "bounds", DO { ((Ways *)me)->bounds(a[0], r); }, 1, { T_V3 }, T_V3 },
};
#define C_(i) *(const V4 *)gd::inside(a[i], T_CLR)
#define LISTS T_V3, T_V3, T_COL, T_I32
static const Method TOWN[] = {
	{ "quad", DO { (void)r; ((Town *)me)->quad(a, V_(4), V_(5), V_(6), V_(7), V_(8), C_(9)); }, 10, { LISTS, T_VEC, T_VEC, T_VEC, T_VEC, T_VEC, T_CLR }, NONE },
	{ "quad_n", DO { (void)r; const V3 *p = (const V3 *)gd::first(gd::inside(a[4], T_V3), T_V3); if (gd::count(gd::inside(a[4], T_V3), T_V3) == 8) ((Town *)me)->quad_n(a, p, p + 4, C_(5)); }, 6,
		{ LISTS, T_V3, T_CLR }, NONE },
	{ "box", DO { (void)r; ((Town *)me)->box(a, V_(4), V_(5), C_(6), gd::whole(a[7])); }, 8, { LISTS, T_VEC, T_VEC, T_CLR, T_INT }, NONE },
	{ "ring", DO { (void)r; ((Town *)me)->ring(a, V_(4), U_(5), U_(6), U_(7), U_(8), gd::whole(a[9]), C_(10)); }, 11, { LISTS, T_VEC, T_PT, T_PT, T_PT, T_PT, T_INT, T_CLR }, NONE },
	{ "slits", DO { ((Town *)me)->slits(a[0], V_(1), V_(2), V_(3), r); }, 4, { T_ARR, T_VEC, T_VEC, T_VEC }, T_I32 },
	{ "repaint", DO { (void)r; ((Town *)me)->repaint(a); }, 9, { T_COL, T_INT, T_NUM, T_INT, T_BOOL, T_INT, T_INT, T_INT, T_INT }, NONE },
};
static const Method PICTURES[] = {
	{ "row", DO { ((Pictures *)me)->row(Args(a[0]).p, r); }, 1, { T_ARR }, T_ARR },
	{ "compact", DO { ((Pictures *)me)->compact(a, r); }, 3, { T_ARR, T_F32, T_I32 }, T_ARR },
};
static const Method MEMORY[] = {
	{ "trim", DO { (void)a; gd::ret_int(r, ((Memory *)me)->trim()); }, 0, {}, T_INT },
};

static GDExtensionInterfaceVariantGetType type_of;

static void call(void *ud, GDExtensionClassInstancePtr me, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	const Method *m = (const Method *)ud;
	if (n != m->args) {
		e->error = n < m->args ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		e->expected = m->args;
		return;
	}
	for (int i = 0; i < m->args; i++) {
		if (type_of(a[i]) != m->arg[i]) {   // (exactly these: an int given for a float is refused, never misread)
			e->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
			e->argument = i;
			e->expected = m->arg[i];
			return;
		}
	}
	e->error = GDEXTENSION_CALL_OK;
	m->run(me, a, r);
}
static void ptr_call(void *, GDExtensionClassInstancePtr, const GDExtensionConstTypePtr *, GDExtensionTypePtr) {}   // (scripts call by name: `call`)

template <class T> struct Kind { static gd::Name name; };
template <class T> gd::Name Kind<T>::name;

template <class T>
static GDExtensionObjectPtr create(void *, GDExtensionBool) {
	gd::Name parent("RefCounted");
	GDExtensionObjectPtr o = gd::construct(parent.b);
	T *t = new (gd::mem_alloc(sizeof(T))) T();
	gd::set_instance(o, Kind<T>::name.b, t);
	return o;
}
template <class T>
static void destroy(void *, GDExtensionClassInstancePtr p) {
	((T *)p)->drop();
	gd::mem_free(p);
}

template <class T, int N>
static void add_class(const char *name, const Method (&ms)[N]) {
	auto reg = (GDExtensionInterfaceClassdbRegisterExtensionClass4)gd::proc("classdb_register_extension_class4");
	auto reg_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)gd::proc("classdb_register_extension_class_method");
	gd::sname(Kind<T>::name.b, name, 0);
	gd::Name parent("RefCounted");
	GDExtensionClassCreationInfo4 ci;
	__builtin_memset(&ci, 0, sizeof(ci));
	ci.is_exposed = 1;
	ci.create_instance_func = create<T>;
	ci.free_instance_func = destroy<T>;
	reg(library, Kind<T>::name.b, parent.b, &ci);
	gd::Name none("");
	alignas(8) uint8_t text[8];
	gd::empty[GDEXTENSION_VARIANT_TYPE_STRING](text, nullptr);
	for (const Method &m : ms) {
		gd::Name mn(m.name);
		GDExtensionPropertyInfo ret = { m.ret, none.b, none.b, 0, text, 6 };
		GDExtensionPropertyInfo args[12];
		GDExtensionClassMethodArgumentMetadata meta[12];
		for (int i = 0; i < 12; i++) {
			args[i] = { i < m.args ? m.arg[i] : NONE, none.b, none.b, 0, text, 6 };
			meta[i] = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
		}
		GDExtensionClassMethodInfo mi;
		__builtin_memset(&mi, 0, sizeof(mi));
		mi.name = mn.b;
		mi.method_userdata = (void *)&m;
		mi.call_func = call;
		mi.ptrcall_func = ptr_call;
		mi.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
		mi.has_return_value = m.ret != NONE;
		mi.return_value_info = &ret;
		mi.argument_count = (uint32_t)m.args;
		mi.arguments_info = args;
		mi.arguments_metadata = meta;
		reg_method(library, Kind<T>::name.b, &mi);
	}
}

static void start(void *, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	using namespace gd;
	auto get_inside = (GDExtensionInterfaceGetVariantGetInternalPtrFunc)proc("variant_get_ptr_internal_getter");
	auto get_maker = (GDExtensionInterfaceGetVariantFromTypeConstructor)proc("get_variant_from_type_constructor");
	auto get_method = (GDExtensionInterfaceVariantGetPtrBuiltinMethod)proc("variant_get_ptr_builtin_method");
	auto get_new = (GDExtensionInterfaceVariantGetPtrConstructor)proc("variant_get_ptr_constructor");
	auto get_del = (GDExtensionInterfaceVariantGetPtrDestructor)proc("variant_get_ptr_destructor");
	to_object = ((GDExtensionInterfaceGetVariantToTypeConstructor)proc("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_OBJECT);
	Name size("size"), resize("resize");
	const GDExtensionVariantType plain[] = { T_NUM, T_INT, T_VEC, GDEXTENSION_VARIANT_TYPE_BOOL, GDEXTENSION_VARIANT_TYPE_VECTOR2I, T_PT, T_CLR, T_XF, GDEXTENSION_VARIANT_TYPE_AABB }, lists[] = { T_ARR, T_COL, T_F32, T_F64, T_I32, T_U8, T_V2, T_V3, T_V4 };
	for (GDExtensionVariantType t : plain) {
		getter[t] = get_inside(t);
		maker[t] = get_maker(t);
	}
	for (GDExtensionVariantType t : lists) {
		getter[t] = get_inside(t);
		maker[t] = get_maker(t);
		sizes[t] = get_method(t, size.b, 3173160232);
		resizes[t] = get_method(t, resize.b, 848867239);
		empty[t] = get_new(t, 0);
		gone[t] = get_del(t);
	}
	getter[GDEXTENSION_VARIANT_TYPE_DICTIONARY] = get_inside(GDEXTENSION_VARIANT_TYPE_DICTIONARY);
	maker[GDEXTENSION_VARIANT_TYPE_DICTIONARY] = get_maker(GDEXTENSION_VARIANT_TYPE_DICTIONARY);
	empty[GDEXTENSION_VARIANT_TYPE_DICTIONARY] = get_new(GDEXTENSION_VARIANT_TYPE_DICTIONARY, 0);
	gone[GDEXTENSION_VARIANT_TYPE_DICTIONARY] = get_del(GDEXTENSION_VARIANT_TYPE_DICTIONARY);
	empty[GDEXTENSION_VARIANT_TYPE_STRING] = get_new(GDEXTENSION_VARIANT_TYPE_STRING, 0);
	auto make_text = (GDExtensionInterfaceStringNewWithLatin1Chars)proc("string_new_with_latin1_chars");
	auto drop_text = get_del(GDEXTENSION_VARIANT_TYPE_STRING);
	auto text_variant = get_maker(GDEXTENSION_VARIANT_TYPE_STRING);
	const char *key_names[KEYS] = { "k", "s" };
	for (int i = 0; i < KEYS; i++) {
		alignas(8) uint8_t text[8];
		make_text(text, key_names[i]);
		text_variant(keys[i], text);
		drop_text(text);
	}
	Name nc("Noise"), nm("get_noise_3dv");
	noise3 = ((GDExtensionInterfaceClassdbGetMethodBind)proc("classdb_get_method_bind"))(nc.b, nm.b, 1109078154);
	add_class<Ground>("AtrGround", GROUND);
	add_class<Water>("AtrWater", WATER);
	add_class<Simplify>("AtrSimplify", SIMPLIFY);
	add_class<Economy>("AtrEconomy", ECONOMY);
	add_class<Memory>("AtrMemory", MEMORY);
	add_class<Plants>("AtrPlants", PLANTS);
	add_class<Mesher>("AtrMesher", MESHER);
	add_class<Cage>("AtrCage", CAGE);
	add_class<Shape>("AtrShape", SHAPE);
	add_class<Topo>("AtrTopo", TOPO);
	add_class<Faces>("AtrFaces", FACES);
	add_class<Skin>("AtrSkin", SKIN);
	add_class<Blend>("AtrBlend", BLEND);
	add_class<Sea>("AtrSea", SEA);
	add_class<Ways>("AtrWays", WAYS);
	add_class<Town>("AtrTown", TOWN);
	add_class<Pictures>("AtrPictures", PICTURES);
}

static void stop(void *, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	auto unreg = (GDExtensionInterfaceClassdbUnregisterExtensionClass)gd::proc("classdb_unregister_extension_class");
	unreg(library, Kind<Ground>::name.b);
	unreg(library, Kind<Water>::name.b);
	unreg(library, Kind<Simplify>::name.b);
	unreg(library, Kind<Economy>::name.b);
	unreg(library, Kind<Memory>::name.b);
	unreg(library, Kind<Plants>::name.b);
	unreg(library, Kind<Mesher>::name.b);
	unreg(library, Kind<Cage>::name.b);
	unreg(library, Kind<Shape>::name.b);
	unreg(library, Kind<Topo>::name.b);
	unreg(library, Kind<Faces>::name.b);
	unreg(library, Kind<Skin>::name.b);
	unreg(library, Kind<Blend>::name.b);
	unreg(library, Kind<Sea>::name.b);
	unreg(library, Kind<Ways>::name.b);
	unreg(library, Kind<Town>::name.b);
	unreg(library, Kind<Pictures>::name.b);
	for (auto &k : gd::keys) gd::destroy_variant(k);
}

extern "C" __attribute__((visibility("default")))
#ifdef _WIN32
__declspec(dllexport)
#endif
GDExtensionBool atrapos_native(GDExtensionInterfaceGetProcAddress p, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *r) {
	using namespace gd;
	proc = p;
	library = lib;
	mem_alloc = (GDExtensionInterfaceMemAlloc)p("mem_alloc");
	mem_free = (GDExtensionInterfaceMemFree)p("mem_free");
	ptrcall = (GDExtensionInterfaceObjectMethodBindPtrcall)p("object_method_bind_ptrcall");
	sname = (GDExtensionInterfaceStringNameNewWithLatin1Chars)p("string_name_new_with_latin1_chars");
	construct = (GDExtensionInterfaceClassdbConstructObject2)p("classdb_construct_object2");
	set_instance = (GDExtensionInterfaceObjectSetInstance)p("object_set_instance");
	type_of = kind_of = (GDExtensionInterfaceVariantGetType)p("variant_get_type");
	colc = (GDExtensionInterfacePackedColorArrayOperatorIndexConst)p("packed_color_array_operator_index_const");
	u8 = (GDExtensionInterfacePackedByteArrayOperatorIndex)p("packed_byte_array_operator_index");
	f32c = (GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst)p("packed_float32_array_operator_index_const");
	f64c = (GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst)p("packed_float64_array_operator_index_const");
	i32c = (GDExtensionInterfacePackedInt32ArrayOperatorIndexConst)p("packed_int32_array_operator_index_const");
	u8c = (GDExtensionInterfacePackedByteArrayOperatorIndexConst)p("packed_byte_array_operator_index_const");
	v2c = (GDExtensionInterfacePackedVector2ArrayOperatorIndexConst)p("packed_vector2_array_operator_index_const");
	v3c = (GDExtensionInterfacePackedVector3ArrayOperatorIndexConst)p("packed_vector3_array_operator_index_const");
	v4c = (GDExtensionInterfacePackedVector4ArrayOperatorIndexConst)p("packed_vector4_array_operator_index_const");
	f32 = (GDExtensionInterfacePackedFloat32ArrayOperatorIndex)p("packed_float32_array_operator_index");
	f64 = (GDExtensionInterfacePackedFloat64ArrayOperatorIndex)p("packed_float64_array_operator_index");
	i32 = (GDExtensionInterfacePackedInt32ArrayOperatorIndex)p("packed_int32_array_operator_index");
	v2 = (GDExtensionInterfacePackedVector2ArrayOperatorIndex)p("packed_vector2_array_operator_index");
	v3 = (GDExtensionInterfacePackedVector3ArrayOperatorIndex)p("packed_vector3_array_operator_index");
	col = (GDExtensionInterfacePackedColorArrayOperatorIndex)p("packed_color_array_operator_index");
	keyed = (GDExtensionInterfaceVariantGetKeyed)p("variant_get_keyed");
	destroy_variant = (GDExtensionInterfaceVariantDestroy)p("variant_destroy");
	at = (GDExtensionInterfaceArrayOperatorIndex)p("array_operator_index");
	dict_at = (GDExtensionInterfaceDictionaryOperatorIndex)p("dictionary_operator_index");
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r->initialize = start;
	r->deinitialize = stop;
	return 1;
}

#ifdef _WIN32
// (no C runtime linked: what the compiler itself calls for)
extern "C" {
int _fltused = 0;
int DllMainCRTStartup(void *, unsigned, void *) { return 1; }
}
#endif
