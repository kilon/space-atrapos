// The built and grown surfaces' baked materials (tools/make_surface_textures.py; SurfaceTex sets the texture on each
// shader that includes this): 0 ashlar, 1 brick, 2 cyclopean, 3 paving, 4 plaster, 5 wood, 6 bark (ridged), 7 bark
// (plates), 8 stone, 9 strata, 10 dry stone, 11 setts (a cobbled road). RG the normal's x and y, B the height, A the tone (0.5: the surface's own colour).
uniform sampler2DArray surface_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
const float SF_SIZE[12] = {3.36, 1.76, 6.0, 4.8, 3.0, 1.6, 1.4, 1.4, 2.4, 2.4, 2.0, 2.56};   // (m across each: the tool's SIZE)

// Brick's own colours, from its tone `t`: the hard-fired ones near purple, the common ones red, the soft ones orange and buff.
vec3 sf_clay(float t) {
	vec3 c = mix(vec3(0.075, 0.038, 0.034), vec3(0.30, 0.10, 0.052), smoothstep(0.22, 0.46, t));
	return mix(c, vec3(0.50, 0.24, 0.115), smoothstep(0.48, 0.72, t));
}

// Layer `layer` at `uv` (m; `dx`, `dy` its derivatives): xy the height's slope along u and v, z the height, w the tone.
vec4 sf_flat(vec2 uv, vec2 dx, vec2 dy, int layer, float grow) {
	float k = 1.0 / (SF_SIZE[layer] * grow);
	vec4 t = textureGrad(surface_tex, vec3(uv * k, float(layer)), dx * k, dy * k);
	vec2 q = t.xy * 2.0 - 1.0;
	return vec4(-q / sqrt(max(1.0 - dot(q, q), 0.08)), t.z, t.w);
}

// The same laid on from three sides (`p` in m, `n` its normal there): xyz the slope as a gradient, w the tone; `h` the height.
vec4 sf_solid(vec3 p, vec3 dx, vec3 dy, vec3 n, int layer, float grow, out float h) {
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z + 1e-5;
	vec4 o = vec4(0.0);
	h = 0.0;
	if (w.x > 0.03) {
		vec4 a = sf_flat(p.zy, dx.zy, dy.zy, layer, grow);
		o += vec4(0.0, a.y, a.x, a.w) * w.x;
		h += a.z * w.x;
	}
	if (w.y > 0.03) {
		vec4 a = sf_flat(p.xz + 0.37, dx.xz, dy.xz, layer, grow);
		o += vec4(a.x, 0.0, a.y, a.w) * w.y;
		h += a.z * w.y;
	}
	if (w.z > 0.03) {
		vec4 a = sf_flat(p.xy + 0.71, dx.xy, dy.xy, layer, grow);
		o += vec4(a.x, a.y, 0.0, a.w) * w.z;
		h += a.z * w.z;
	}
	return o;
}
