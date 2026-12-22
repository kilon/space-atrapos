// The stones' baked pictures (tools/make_rock_textures.py) - their normal maps, heights and tones - for whatever's stone:
// the rocks (rock.gdshader), the caves (cave.gdshader), the ore boulders (deposit.gdshader). SurfaceTex sets the texture.
uniform sampler2DArray rock_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;   // (SurfaceTex sets it)
const float RK_SIZE[8] = {2.4, 2.4, 2.4, 2.0, 2.0, 2.6, 0.4, 0.6};   // (m across each: the tool's SIZE)
const int GRANITE = 0, LIMESTONE = 1, SANDSTONE = 2, BASALT = 3, SCHIST = 4, SPACE = 5, GRAIN = 6, LICHEN = 7;

// Layer `l` at `uv` (m): xy the height's slope along u and v, z the height, w the tone.
vec4 rk_flat(vec2 uv, vec2 dx, vec2 dy, int l, float grow) {
	float k = 1.0 / (RK_SIZE[l] * grow);
	vec4 t = textureGrad(rock_tex, vec3(uv * k, float(l)), dx * k, dy * k);
	vec2 q = t.xy * 2.0 - 1.0;
	return vec4(-q / sqrt(max(1.0 - dot(q, q), 0.08)), t.z, t.w);
}

// The same laid on from three sides (`w` how much of each, `l` the sides', `top` the one from above - beds seen from
// above are one bed's face): xyz the slope as a gradient, w the tone; `h` the height.
vec4 rk_solid(vec3 p, vec3 dx, vec3 dy, vec3 w, int l, int top, float grow, out float h) {
	vec4 o = vec4(0.0);
	h = 0.0;
	if (w.x > 0.03) {
		vec4 a = rk_flat(p.zy, dx.zy, dy.zy, l, grow);
		o += vec4(0.0, a.y, a.x, a.w) * w.x;
		h += a.z * w.x;
	}
	if (w.y > 0.03) {
		vec4 a = rk_flat(p.xz + 0.37, dx.xz, dy.xz, top, grow);
		o += vec4(a.x, 0.0, a.y, a.w) * w.y;
		h += a.z * w.y;
	}
	if (w.z > 0.03) {
		vec4 a = rk_flat(p.xy + 0.71, dx.xy, dy.xy, l, grow);
		o += vec4(a.x, a.y, 0.0, a.w) * w.z;
		h += a.z * w.z;
	}
	return o;
}
