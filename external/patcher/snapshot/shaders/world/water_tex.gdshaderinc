// The waters' baked textures (tools/make_water_textures.py; SurfaceTex sets them): 0 wind waves, 1 ripples, 2 foam (B:
// how readily it shows there - `amount` of foam covers that share), 3 caustics (B shallow, A deeper). RG the normal.
uniform sampler2DArray water_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;

// Layer `l` laid on the ground of a sphere at `p` (planet-local, m; `up` there), `size` m across, moved by `go` (m):
// xyz its slope along the ground, w its B.
vec4 wt_ground(vec3 p, vec3 up, float l, float size, vec2 go) {
	vec3 w = pow(abs(up), vec3(12.0));
	w /= w.x + w.y + w.z;
	vec3 q = p / size;
	vec3 dx = dFdx(q), dy = dFdy(q);
	go /= size;
	vec4 o = vec4(0.0);
	if (w.x > 0.03) {
		vec4 t = textureGrad(water_tex, vec3(q.zy + go, l), dx.zy, dy.zy);
		vec2 s = 1.0 - t.xy * 2.0;
		o += vec4(0.0, s.y, s.x, t.z) * w.x;
	}
	if (w.y > 0.03) {
		vec4 t = textureGrad(water_tex, vec3(q.xz + go, l), dx.xz, dy.xz);
		vec2 s = 1.0 - t.xy * 2.0;
		o += vec4(s.x, 0.0, s.y, t.z) * w.y;
	}
	if (w.z > 0.03) {
		vec4 t = textureGrad(water_tex, vec3(q.xy + go, l), dx.xy, dy.xy);
		vec2 s = 1.0 - t.xy * 2.0;
		o += vec4(s.x, s.y, 0.0, t.z) * w.z;
	}
	o.xyz -= up * dot(o.xyz, up);
	return o;
}

// Light gathered by the waves on a floor (`p` m in its plane, `deep` 0 shallow .. 1), moving: where two of the patterns
// drifting across each other both are bright.
float wt_caustic(vec2 p, float t, float deep, float px) {
	float lod = log2(max(px * 1024.0 / 5.2, 1.0));
	vec4 a = textureLod(water_tex, vec3(p / 5.2 + vec2(t * 0.031, t * 0.017), 3.0), lod);
	vec4 b = textureLod(water_tex, vec3(vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / 6.7 - vec2(t * 0.023, t * -0.029), 3.0), lod);
	vec2 m = min(a.zw, b.zw);
	return mix(m.x, m.y, deep) * 2.4;
}
