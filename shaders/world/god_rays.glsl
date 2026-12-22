#[compute]
#version 450
// The sun's rays (CosmosGodRays): shafts of light through the gaps in the
// clouds and the trees. Four passes over the frame after its transparent
// things (the clouds, the air) are drawn:
//   0 the mask (half size): the open sky near the sun - not behind anything
//     drawn (the depth's far), brighter as it's bright (the clouds' gaps, the
//     sun's glow) and nearer the sun on screen;
//   1, 2 the rays (half size): the mask smeared along the lines to the sun,
//     fading out along them - long steps, each pixel's begun a little apart,
//     then short ones between them: long smooth shafts in few reads;
//   3 added to the frame (full size, smoothed up), tinted by the light - less
//     where it's bright already: shafts, never a white veil.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(rgba16f, set = 0, binding = 1) uniform image2D color_img;
layout(r16f, set = 0, binding = 2) uniform image2D mask_img;
layout(r16f, set = 0, binding = 3) uniform image2D rays_img;

layout(push_constant, std430) uniform Params {
	vec2 size;        // the frame's
	vec2 half_size;   // the masks'
	vec2 sun;         // the sun on screen (0..1, may be off it)
	float strength;
	float mode;
	vec4 tint;        // the light's colour; w: how wide its reach on screen
} p;

layout(set = 0, binding = 4) uniform sampler2D rays_tex;

float grain(vec2 q) {   // (interleaved gradient noise: a pixel's own start, even over its neighbours)
	return fract(52.9829189 * fract(dot(q, vec2(0.06711056, 0.00583715))));
}

void main() {
	ivec2 gid = ivec2(gl_GlobalInvocationID.xy);
	if (p.mode < 0.5) {
		if (gid.x >= int(p.half_size.x) || gid.y >= int(p.half_size.y)) return;
		ivec2 px = gid * 2;
		vec2 uv = (vec2(px) + 1.0) / p.size;
		float depth = texture(depth_tex, uv).r;
		float sky = depth <= 0.000001 ? 1.0 : 0.0;   // (reverse z: nothing drawn there - the sky, the clouds over it)
		vec3 c = imageLoad(color_img, px).rgb;
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		vec2 dsun = (uv - p.sun) * vec2(p.size.x / p.size.y, 1.0);
		float d2 = dot(dsun, dsun);
		float wide = exp(-d2 / max(p.tint.w * p.tint.w, 1e-4));
		// the sun itself and what glows round it (far over white: as much as the clouds let through), then the sky's bright gaps
		float hot = min(max(lum - 1.0, 0.0) * 0.55, 5.0) * exp(-d2 * 9.0);
		imageStore(mask_img, gid, vec4((sky * smoothstep(0.35, 1.2, lum) * 0.35 + step(depth, 0.00001) * hot) * wide));
	} else if (p.mode < 2.5) {
		if (gid.x >= int(p.half_size.x) || gid.y >= int(p.half_size.y)) return;
		bool first = p.mode < 1.5;
		vec2 uv = (vec2(gid) + 0.5) / p.half_size;
		const int N = 24;
		vec2 to = p.sun - uv;
		vec2 st = first ? to / float(N) : to / float(N) / 8.0;
		int n = first ? N : 8;
		float acc = 0.0;
		float tot = 0.0;
		float w = 1.0;
		vec2 q = uv + st * (first ? grain(vec2(gid)) - 0.5 : -0.5);
		for (int i = 0; i < n; i++) {
			q += st;
			if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {   // (off the screen: nothing known there)
				ivec2 qi = ivec2(q * p.half_size);
				acc += (first ? imageLoad(mask_img, qi).r : imageLoad(rays_img, qi).r) * w;
			}
			tot += w;
			w *= first ? 0.93 : 1.0;
		}
		if (first) imageStore(rays_img, gid, vec4(acc / tot * p.strength));
		else imageStore(mask_img, gid, vec4(acc / tot));
	} else {
		if (gid.x >= int(p.size.x) || gid.y >= int(p.size.y)) return;
		vec4 c = imageLoad(color_img, gid);
		vec2 uv = (vec2(gid) + 0.5) / p.size;
		vec2 h = 0.75 / p.half_size;
		float r = (texture(rays_tex, uv + vec2(-h.x, -h.y)).r + texture(rays_tex, uv + vec2(h.x, -h.y)).r
			+ texture(rays_tex, uv + vec2(-h.x, h.y)).r + texture(rays_tex, uv + vec2(h.x, h.y)).r) * 0.25;
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		c.rgb += p.tint.rgb * r * mix(1.0, 0.25, smoothstep(0.15, 1.0, lum));
		imageStore(color_img, gid, c);
	}
}
