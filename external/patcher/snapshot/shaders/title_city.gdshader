// The title's cities (title_flight.gd): dark walls with lit windows, their edges drawn in light. UV: the place on a face in
// metres; UV2: the face's size (0: none of its edges drawn that way); COLOR: r a number of its own, g how much window, b glow.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform float bend = 0.00012;
uniform float sun_x = 0.0;

const vec3 PINK = vec3(1.0, 0.2, 0.7);
const vec3 CYAN = vec3(0.3, 0.9, 1.0);
const vec3 AMBER = vec3(1.0, 0.62, 0.22);

varying vec3 wpos;

float h2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 d = wpos.xz - CAMERA_POSITION_WORLD.xz;
	wpos.y -= dot(d, d) * bend;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
}

float line(float d, float fw, float w) {
	float hw = max(w, fw * 0.6);
	return smoothstep(hw + fw * 0.7, hw - fw * 0.7, d) * min(w / hw * 1.7, 1.0);
}

void fragment() {
	vec3 n = normalize(cross(dFdy(wpos), dFdx(wpos)) + vec3(0.0, 1e-9, 0.0));   // (a face seen edge on: no direction of its own - never 0 / 0)
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	n *= -sign(dot(n, v));
	vec2 fw = fwidth(UV) + 0.0001;
	vec3 tint = mix(PINK, mix(vec3(0.55, 0.35, 1.0), CYAN, step(0.72, COLOR.r)), step(0.45, COLOR.r));
	vec3 c = mix(vec3(0.022, 0.008, 0.055), vec3(0.075, 0.018, 0.115), COLOR.r);
	c += vec3(0.42, 0.07, 0.30) * clamp(dot(n, normalize(vec3(sun_x, 0.15, -1.0))), 0.0, 1.0) * 0.6;
	c += vec3(0.10, 0.03, 0.17) * clamp(n.y, 0.0, 1.0);
	// windows: tall ones in rows, some lit, a few of them cyan
	vec2 pane = UV2.x > 0.0 ? UV2 / max(round(UV2 / vec2(2.6, 3.6)), vec2(1.0)) : vec2(2.6, 3.6);   // (whole ones across a wall)
	vec2 w = UV / pane;
	vec2 wf = fract(w);
	vec2 wfw = fw / pane;
	float far = smoothstep(0.25, 0.7, max(wfw.x, wfw.y));
	vec2 id = floor(w) + round(COLOR.r * 255.0);
	float pick = h2(id + 11.0);
	vec2 in_w = smoothstep(vec2(0.28, 0.24) - wfw, vec2(0.28, 0.24) + wfw, wf) * smoothstep(vec2(0.72, 0.78) + wfw, vec2(0.72, 0.78) - wfw, wf);
	float lit = step(0.52, pick) * in_w.x * in_w.y * (0.55 + 0.45 * h2(id + 3.0));
	lit = mix(lit, 0.10, far) * COLOR.g * step(abs(n.y), 0.5);
	c += mix(AMBER, CYAN, step(0.92, h2(id + 5.0))) * lit * 1.25;
	// its edges
	if (UV2.x > 0.0) {
		vec2 e = min(UV, UV2 - UV);
		c += tint * max(line(e.x, fw.x, 0.10), line(e.y, fw.y, 0.10)) * 0.95;
		c += tint * (exp(-e.x / 0.5) + exp(-e.y / 0.5)) * 0.10 * exp(-dist / 200.0);
	}
	c += tint * COLOR.b * 1.1;
	float air = 1.0 - exp(-pow(dist / 760.0, 2.0));
	vec3 haze = mix(vec3(0.30, 0.05, 0.32), vec3(0.95, 0.25, 0.55), exp(-abs(v.x / max(-v.z, 0.05) - sun_x) * 2.2) * 0.55);
	ALBEDO = pow(clamp(mix(c, haze, air * 0.72), vec3(0.0), vec3(1.6)), vec3(2.2));   // (the colours as they are on the screen)
}
