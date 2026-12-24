// The little of Godot's C interface the native code needs (no godot-cpp, no C++ runtime: so it builds for Linux and for
// Windows with nothing but clang and lld - build.py). Everything's found by name when the library's loaded.
#pragma once
#include <stddef.h>
#include <stdint.h>
#include "gdextension_interface.h"

extern "C" {   // (the C library's, on both platforms)
double floor(double);
double exp(double);
double pow(double, double);
double sin(double);
double cos(double);
double tan(double);
}

inline void *operator new(size_t, void *p) noexcept { return p; }   // (placement: no C++ library)

struct V2 { float x, y; };
struct V3 {
	float x, y, z;
	V3() : x(0), y(0), z(0) {}
	V3(double a, double b, double c) : x((float)a), y((float)b), z((float)c) {}
	V3(float a, float b, float c) : x(a), y(b), z(c) {}
	V3 operator+(V3 o) const { return V3(x + o.x, y + o.y, z + o.z); }
	V3 operator-(V3 o) const { return V3(x - o.x, y - o.y, z - o.z); }
	V3 operator-() const { return V3(-x, -y, -z); }
	V3 operator*(double k) const { float f = (float)k; return V3(x * f, y * f, z * f); }   // (as Godot: the scalar made a float first)
	float dot(V3 o) const { return x * o.x + y * o.y + z * o.z; }
	V3 cross(V3 o) const { return V3((y * o.z) - (z * o.y), (z * o.x) - (x * o.z), (x * o.y) - (y * o.x)); }
	float len2() const { return x * x + y * y + z * z; }
	float len() const { return __builtin_sqrtf(len2()); }
	V3 unit() const {
		float l2 = len2();
		if (l2 == 0.0f) return V3();
		float l = __builtin_sqrtf(l2);
		return V3(x / l, y / l, z / l);
	}
};
struct V4 { float x, y, z, w; };

// GDScript's own arithmetic: doubles, its functions as Godot has them.
static inline double absd(double a) { return __builtin_fabs(a); }
static inline double maxd(double a, double b) { return a > b ? a : b; }
static inline double mind(double a, double b) { return a < b ? a : b; }
static inline double clampd(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
static inline double lerpd(double a, double b, double t) { return a + (b - a) * t; }
static inline double smooth(double from, double to, double s) {
	double tol = 0.00001 * absd(from);
	if (tol < 0.00001) tol = 0.00001;
	if (from == to || absd(from - to) < tol) {
		if (from <= to) return s <= from ? 0.0 : 1.0;
		return s <= to ? 1.0 : 0.0;
	}
	s = clampd((s - from) / (to - from), 0.0, 1.0);
	return s * s * (3.0 - 2.0 * s);
}
static inline int clampi(int64_t v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : (int)v); }

namespace gd {
extern GDExtensionInterfaceMemAlloc mem_alloc;
extern GDExtensionInterfaceMemFree mem_free;
extern GDExtensionInterfaceObjectMethodBindPtrcall ptrcall;
extern GDExtensionMethodBindPtr noise3;

// What's inside a Variant (a pointer to it: read, never kept).
const void *inside(GDExtensionConstVariantPtr v, GDExtensionVariantType t);
inline V3 vec3(GDExtensionConstVariantPtr v) { return *(const V3 *)inside(v, GDEXTENSION_VARIANT_TYPE_VECTOR3); }
inline double num(GDExtensionConstVariantPtr v) { return *(const double *)inside(v, GDEXTENSION_VARIANT_TYPE_FLOAT); }
inline int64_t whole(GDExtensionConstVariantPtr v) { return *(const int64_t *)inside(v, GDEXTENSION_VARIANT_TYPE_INT); }
int64_t count(const void *packed, GDExtensionVariantType t);
const void *first(const void *packed, GDExtensionVariantType t);   // (its first element, or null)
GDExtensionVariantPtr item(const void *array, int64_t i);
GDExtensionObjectPtr object(GDExtensionConstVariantPtr v);
bool yes(GDExtensionConstVariantPtr v);   // (a true bool)
bool is_int(GDExtensionConstVariantPtr v);
GDExtensionVariantType type(GDExtensionConstVariantPtr v);
inline V2 vec2(GDExtensionConstVariantPtr v) { return *(const V2 *)inside(v, GDEXTENSION_VARIANT_TYPE_VECTOR2); }
inline const float *placing(GDExtensionConstVariantPtr v) { return (const float *)inside(v, GDEXTENSION_VARIANT_TYPE_TRANSFORM3D); }   // (its basis's rows, its origin)
enum Key { KEY_K, KEY_S, KEYS };   // ("k", "s": an ECurve edge record's)
int64_t field(GDExtensionConstVariantPtr dict, Key k);   // (a Dictionary's whole number, or 0)

// Results.
void ret_num(GDExtensionVariantPtr r, double v);
void ret_int(GDExtensionVariantPtr r, int64_t v);
void ret_vec(GDExtensionVariantPtr r, V3 v);
// A packed array of `n` made in the (nil) Variant `r`: its elements to write.
void *make_packed(GDExtensionVariantPtr r, GDExtensionVariantType t, int64_t n);
// The packed array inside `v` itself (the script's own: they're passed by reference) made longer by `more` -> the first new
// element, to write; `was`: how long it was.
void *more(GDExtensionConstVariantPtr v, GDExtensionVariantType t, int64_t more, int64_t *was);
// An Array of `n` nils made in `r`; its i-th by item(inside(r)).
void make_array(GDExtensionVariantPtr r, int64_t n);
// An empty Dictionary made in `r` -> it; the (nil) value of a new key in one: Vector2i(x, y), or a whole number.
void *make_dict(GDExtensionVariantPtr r);
GDExtensionVariantPtr slot(void *dict, int x, int y);
GDExtensionVariantPtr slot(void *dict, int64_t k);

inline double noise(GDExtensionObjectPtr o, V3 p) {
	const void *a[1] = { &p };
	double out = 0.0;
	ptrcall(noise3, o, a, &out);
	return out;
}
}

// A list of its own (a packed array's elements copied: never freed under a worker reading it).
template <class T>
struct List {
	T *p = nullptr;
	int n = 0;
	void size(int64_t m) {
		n = (int)m;
		p = m > 0 ? (T *)gd::mem_alloc(sizeof(T) * (size_t)m) : nullptr;
	}
	void take(GDExtensionConstVariantPtr v, GDExtensionVariantType t) {
		const void *a = gd::inside(v, t);
		size(gd::count(a, t));
		if (n) __builtin_memcpy(p, gd::first(a, t), sizeof(T) * (size_t)n);
	}
	void drop() { if (p) gd::mem_free(p); p = nullptr; n = 0; }
	const T &operator[](int64_t i) const { return p[i]; }
	T &operator[](int64_t i) { return p[i]; }
};
#define T_F32 GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY
#define T_F64 GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY
#define T_I32 GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY
#define T_U8 GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY
#define T_V2 GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY
#define T_V3 GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY
#define T_COL GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY
#define T_V4 GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR4_ARRAY
