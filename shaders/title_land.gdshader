// The title's land (title_flight.gd): a flat grid of cells raised here into a winding valley between ridges of sharp
// mountains, a wireframe of light on dark glass. The camera stands still; `run` is how far it has flown: the grid slides a
// cell and starts over, the heights read from the cells' own numbers - so new land comes for ever. It bends down with
// the distance (`bend`): what's new rises over the horizon.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float run_cells = 0.0;   // (whole cells flown, 0 .. PERIOD)
uniform float run_part = 0.0;    // (m into the next one)
uniform float side_cells = 0.0;  // (the camera's cell across)
uniform float bend = 0.00012;
uniform float sun_x = 0.0;       // (where the sun stands across the view, in view slopes)

const float CELL = 14.0;
const float PERIOD = 4096.0;
const vec3 PINK = vec3(1.0, 0.2, 0.7);
const vec3 CYAN = vec3(0.3, 0.9, 1.0);

varying vec2 cell;
varying float high;
varying vec3 wpos;

float h2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vn(vec2 p, float per) {   // (wraps with the run)
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = vec2(i.x + 700.0, mod(i.y, per));
	vec2 b = vec2(i.x + 700.0, mod(i.y + 1.0, per));
	return mix(mix(h2(a), h2(a + vec2(1, 0)), f.x), mix(h2(b), h2(b + vec2(1, 0)), f.x), f.y);
}

// The valley's middle at cell row `r` (m) - the same as title_flight.gd's way().
float way(float r) {
	float a = r / PERIOD * TAU;
	return 60.0 * sin(a * 32.0) + 34.0 * sin(a * 75.0 + 1.0);
}

float height(vec2 c) {
	float s = abs(c.x * CELL - way(c.y));
	float up = smoothstep(120.0, 430.0, s);
	float a = 1.0 - abs(vn(c / 16.0, PERIOD / 16.0) * 2.0 - 1.0);
	float b = 1.0 - abs(vn(c / 8.0 + vec2(9.0, 0.0), PERIOD / 8.0) * 2.0 - 1.0);
	float j = h2(vec2(c.x + 900.0, mod(c.y, PERIOD)));
	return up * (12.0 + a * a * 95.0 + b * 42.0 + (j - 0.5) * 30.0) + smoothstep(100.0, 160.0, s) * j * 7.0;
}

void vertex() {
	cell = vec2(round(VERTEX.x / CELL) + side_cells, round(-VERTEX.z / CELL) + run_cells);
	VERTEX.x = cell.x * CELL;
	VERTEX.z += run_part;
	high = height(cell);
	VERTEX.y = high;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 d = wpos.xz - CAMERA_POSITION_WORLD.xz;
	wpos.y -= dot(d, d) * bend;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
}

float line(float d, float fw, float w) {   // (thinner than a pixel: dimmer, never broken)
	float hw = max(w, fw * 0.6);
	return smoothstep(hw + fw * 0.7, hw - fw * 0.7, d) * min(w / hw * 1.7, 1.0);
}

void fragment() {
	vec2 f = fract(cell);
	vec2 fw = fwidth(cell);
	vec2 e = min(f, 1.0 - f);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(cross(dFdy(wpos), dFdx(wpos)) + vec3(0.0, 1e-9, 0.0));   // (a face seen edge on: no direction of its own - never 0 / 0)
	n *= sign(n.y + 0.0001);
	float up = clamp(high / 110.0, 0.0, 1.0);
	float hill = smoothstep(1.0, 8.0, high);
	// the faces: black glass, warm where they look to the sun low ahead
	float lit = clamp(dot(n, normalize(vec3(sun_x, 0.25, -1.0))), 0.0, 1.0);
	vec3 face = mix(vec3(0.010, 0.004, 0.030), vec3(0.030, 0.008, 0.075), hill);
	face += vec3(0.34, 0.05, 0.28) * lit * hill * 0.55;
	// the floor's mirror: the sun long and rippling on it
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float rip = (vn(vec2(cell.x * 3.0, cell.y * 5.0), PERIOD * 5.0) - 0.5) * 0.08;
	float col = abs(v.x / max(-v.z, 0.05) - sun_x + rip);
	float low = 1.0 - hill;
	face += mix(vec3(1.0, 0.18, 0.5), vec3(1.0, 0.55, 0.25), exp(-dist / 160.0)) * smoothstep(0.26, 0.05, col) * 0.30 * low * (0.35 + 0.65 * exp(-pow(dist / 190.0, 2.0)));
	// the lines: the grid's, and on the slopes the faces' diagonals
	float g = max(line(e.x, fw.x, 0.014), line(e.y, fw.y, 0.014));
	float dg = abs(f.x + f.y - 1.0);
	float diag = line(dg * 0.7, (fw.x + fw.y) * 0.7, 0.008) * hill;
	float halo = exp(-e.x / (0.035 + fw.x)) + exp(-e.y / (0.035 + fw.y));
	vec3 tint = mix(PINK, mix(vec3(0.5, 0.32, 1.0), CYAN, smoothstep(0.35, 0.95, up)), smoothstep(0.05, 0.5, up));
	vec3 c = face + tint * (g * mix(1.15, 0.95, hill) + diag * 0.45 + halo * 0.055 * exp(-dist / 260.0));
	// sparks of light running down some of the floor's lines, towards you
	float li = floor(cell.x + 0.5);
	float r = h2(vec2(li + 300.0, 7.0));
	float run = fract(cell.y / 24.0 + TIME * (0.10 + 0.10 * r) + r * 9.0);
	c += CYAN * step(0.6, r) * smoothstep(0.88, 1.0, run) * line(e.x, fw.x, 0.022) * low * 1.6;
	// the air: magenta over the distance, brighter towards the sun
	float air = 1.0 - exp(-pow(dist / 760.0, 2.0));
	vec3 haze = mix(vec3(0.30, 0.05, 0.32), vec3(0.95, 0.25, 0.55), exp(-abs(v.x / max(-v.z, 0.05) - sun_x) * 2.2) * 0.55);
	ALBEDO = pow(clamp(mix(c, haze, air * 0.72), vec3(0.0), vec3(1.6)), vec3(2.2));   // (the colours as they are on the screen)
}
