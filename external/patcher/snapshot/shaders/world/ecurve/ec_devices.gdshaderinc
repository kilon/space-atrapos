// ECurve materials' "emblem" and "frieze" layers (ec_layers.gdshaderinc): the empires' devices - empire.gdshader's
// emblems (0 the Minoan triskelion, 1 Athens' owl, 2 Sparta's lambda, 3 Mycenae's rosette, 4 Ionia's lyre, 5 the
// Cyclades' spiral, 6 the Sea Peoples' skull, 7 a plain star), the banner (the bull's head for 0) and the friezes
// (0 the running wave, 1 the meander, 2 lambdas, 3 rosettes, 4 spirals, 5 teeth) - ported as they are (prefixed ecd_),
// the device's number an argument (a layer's index, or the palette's `emblem` / `frieze`).

float ecd_seg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return 1.0 - smoothstep(w, w * 1.15, length(pa - ba * h));
}

float ecd_ring(vec2 p, float r, float w) {
	return 1.0 - smoothstep(w, w * 1.2, abs(length(p) - r));
}

// The triskelion: three spirals round the middle.
float ecd_triskelion(vec2 p) {
	float r0 = length(p);
	float ink = 0.0;
	float best = 9.0;
	vec2 bq = vec2(0.0);
	for (int k = 0; k < 3; k++) {
		float a = 1.5708 + float(k) * 2.0944;
		vec2 c = vec2(cos(a), sin(a)) * 0.33;
		vec2 q = p - c;
		float d = length(q);
		if (d < best) { best = d; bq = q; }
	}
	if (best < 0.3) {
		float a = atan(bq.y, bq.x);
		float t = (best / 0.075 - a / 6.2832);
		float line = abs(fract(t) - 0.5);
		ink = max(ink, smoothstep(0.24, 0.3, line) * smoothstep(0.3, 0.26, best));
	}
	float a0 = atan(p.y, p.x);
	float arm = abs(fract(a0 / 2.0944 + r0 * 0.9) - 0.5);
	ink = max(ink, smoothstep(0.43, 0.47, arm) * smoothstep(0.2, 0.05, r0));
	return ink;
}

// A wreath round the rim: leaves in pairs (Athens', Sparta's laurel).
float ecd_laurel(vec2 p, float r, float from, float to) {
	float a = atan(p.y, p.x);
	float t = (a + 3.14159) / 6.2832;
	if (t < from || t > to) return 0.0;
	float k = fract(t * 26.0) - 0.5;
	float d = abs(length(p) - r) - 0.05 * (1.0 - abs(k) * 2.0);
	return 1.0 - smoothstep(0.0, 0.012, d);
}

// The emblem in the unit disc (p: -1..1, y up): 1 where its ink is.
float ecd_device(vec2 p, int em) {
	float ink = 0.0;
	if (em == 0) {
		ink = ecd_triskelion(p);
	} else if (em == 1) {
		// (the owl: a body, a round head, great eyes, ear tufts, a beak; a laurel round it)
		vec2 b = (p - vec2(0.0, -0.2)) / vec2(0.27, 0.36);
		ink = step(dot(b, b), 1.0);
		ink = max(ink, step(length(p - vec2(0.0, 0.22)), 0.27));
		ink = max(ink, ecd_seg(p, vec2(-0.2, 0.36), vec2(-0.27, 0.56), 0.05));
		ink = max(ink, ecd_seg(p, vec2(0.2, 0.36), vec2(0.27, 0.56), 0.05));
		vec2 e = vec2(abs(p.x) - 0.115, p.y - 0.25);
		ink *= 1.0 - step(length(e), 0.095);
		ink = max(ink, step(length(e), 0.045));
		ink *= 1.0 - ecd_seg(p, vec2(0.0, 0.2), vec2(0.0, 0.08), 0.03);
		ink *= 1.0 - ecd_seg(vec2(abs(p.x), p.y), vec2(0.1, -0.1), vec2(0.2, -0.42), 0.012);   // (the wings' edges)
		ink = max(ink, ecd_laurel(p, 0.74, 0.05, 0.95));
	} else if (em == 2) {
		// (the lambda, a laurel under it)
		vec2 q = vec2(abs(p.x), p.y);
		ink = ecd_seg(q, vec2(0.0, 0.5), vec2(0.36, -0.36), 0.085);
		ink = max(ink, ecd_laurel(p, 0.72, 0.55, 0.95));
	} else if (em == 3) {
		// (the rosette: eight petals round a boss)
		float r = length(p);
		float a = atan(p.y, p.x);
		float petal = 0.28 + 0.4 * pow(abs(cos(a * 4.0)), 0.6);
		ink = step(r, petal) * step(0.16, r);
		ink *= 1.0 - (1.0 - smoothstep(0.0, 0.05, abs(sin(a * 4.0)))) * step(0.2, r);
		ink = max(ink, step(r, 0.11));
		ink = max(ink, ecd_ring(p, 0.8, 0.03));
	} else if (em == 4) {
		// (the lyre: two arms curving up from a sound box, a yoke, its strings)
		vec2 q = vec2(abs(p.x), p.y);
		float arm = ecd_ring(q - vec2(0.12, 0.0), 0.3, 0.045) * step(-0.15, p.y) * step(0.12, q.x);
		ink = arm;
		ink = max(ink, ecd_seg(p, vec2(-0.42, 0.34), vec2(0.42, 0.34), 0.04));
		vec2 box = (p - vec2(0.0, -0.3)) / vec2(0.3, 0.2);
		ink = max(ink, step(dot(box, box), 1.0));
		float strings = step(abs(fract(p.x * 9.0 + 0.5) - 0.5), 0.12) * step(abs(p.x), 0.2) * step(-0.2, p.y) * step(p.y, 0.34);
		ink = max(ink, strings);
		ink = max(ink, ecd_seg(p, vec2(0.0, -0.5), vec2(0.0, -0.62), 0.05));
	} else if (em == 5) {
		// (the spiral, wound out from the middle)
		float r = length(p);
		float a = atan(p.y, p.x);
		float t = r / 0.2 - a / 6.2832;
		ink = (1.0 - smoothstep(0.16, 0.22, abs(fract(t) - 0.5))) * step(r, 0.78);
		ink = max(ink, step(r, 0.07));
	} else if (em == 6) {
		// (the skull over crossed bones)
		vec2 q = vec2(abs(p.x), p.y);
		float bones = max(ecd_seg(p, vec2(-0.55, -0.5), vec2(0.55, 0.3), 0.06), ecd_seg(p, vec2(0.55, -0.5), vec2(-0.55, 0.3), 0.06));
		bones = max(bones, step(length(q - vec2(0.57, 0.33)), 0.09));
		bones = max(bones, step(length(q - vec2(0.57, -0.53)), 0.09));
		vec2 c = (p - vec2(0.0, 0.14)) / vec2(0.36, 0.33);
		float skull = step(dot(c, c), 1.0);
		skull = max(skull, step(abs(p.x), 0.2) * step(-0.36, p.y) * step(p.y, 0.0));
		skull *= 1.0 - step(length((q - vec2(0.15, 0.12)) / vec2(0.1, 0.11)), 1.0);
		skull *= 1.0 - ecd_seg(p, vec2(0.0, -0.02), vec2(0.0, -0.1), 0.035);
		skull *= 1.0 - step(abs(fract(p.x * 7.0) - 0.5), 0.1) * step(p.y, -0.22) * step(-0.36, p.y);
		ink = max(bones * (1.0 - step(dot(c * 0.9, c * 0.9), 1.0)), skull);
	} else if (em == 8) {
		// (a horned skull before two crossed blades, in a broken ring of eight spikes - the raiders' banner)
		float r = length(p);
		float a = atan(p.y, p.x);
		float ring = ecd_ring(p, 0.8, 0.05) * step(0.13, abs(fract(a / 1.5707963) - 0.5));
		float spike = step(0.8, r) * step(r, 0.8 + 0.2 * pow(abs(cos(a * 4.0)), 14.0));
		vec2 q = vec2(abs(p.x), p.y);
		// the blades: from low outside to high outside, crossing behind the skull
		vec2 bd = normalize(vec2(1.0, 1.05));
		float al = dot(q - vec2(0.0, -0.02), bd);
		float ac = abs(dot(q - vec2(0.0, -0.02), vec2(-bd.y, bd.x)));
		float blade = step(ac, 0.062 * smoothstep(0.98, 0.7, al)) * step(0.0, al) * step(al, 0.98);
		vec2 bl = normalize(vec2(1.0, -1.05));
		float al2 = dot(q - vec2(0.0, -0.02), bl);
		float ac2 = abs(dot(q - vec2(0.0, -0.02), vec2(-bl.y, bl.x)));
		blade = max(blade, step(ac2, 0.04) * step(0.0, al2) * step(al2, 0.78));
		blade = max(blade, step(abs(al2 - 0.56), 0.03) * step(ac2, 0.13));   // (their guards)
		// the skull: a broad cranium, cheekbones, a narrow jaw of teeth
		vec2 c = (p - vec2(0.0, 0.16)) / vec2(0.46, 0.42);
		float skull = step(dot(c, c), 1.0);
		skull = max(skull, step(q.x, 0.4 - 0.16 * smoothstep(-0.02, -0.24, p.y)) * step(-0.24, p.y) * step(p.y, 0.1));
		float jaw = step(q.x, 0.235 - 0.05 * smoothstep(-0.3, -0.54, p.y)) * step(-0.54, p.y) * step(p.y, -0.2);
		float halo = step(length((p - vec2(0.0, 0.1)) / vec2(0.54, 0.56)), 1.0);
		halo = max(halo, step(q.x, 0.3) * step(-0.62, p.y) * step(p.y, 0.0));
		skull = max(skull, jaw);
		vec2 e = q - vec2(0.2, 0.06);
		e = vec2(e.x * 0.95 + e.y * 0.3, e.y * 0.95 - e.x * 0.3);
		skull *= 1.0 - step(length(e / vec2(0.135, 0.105)), 1.0);
		skull *= 1.0 - step(q.x * 0.9 + max(p.y + 0.1, 0.0) * 0.55, 0.062) * step(-0.17, p.y) * step(p.y, -0.02);
		skull *= 1.0 - step(abs(p.y + 0.36), 0.013) * step(q.x, 0.2);
		skull *= 1.0 - step(abs(fract(p.x * 9.5) - 0.5), 0.09) * step(p.y, -0.27) * step(-0.49, p.y);
		skull *= 1.0 - ecd_seg(p, vec2(0.12, 0.56), vec2(0.2, 0.33), 0.012);   // (a crack)
		skull *= 1.0 - ecd_seg(p, vec2(0.2, 0.33), vec2(0.13, 0.25), 0.01);
		ink = max(max(ring, spike) , blade * (1.0 - halo));
		ink = max(ink, skull);
	} else {
		// (a plain star of eight points)
		float r = length(p);
		float a = atan(p.y, p.x);
		ink = step(r, 0.3 + 0.38 * pow(abs(cos(a * 4.0)), 3.0));
		ink = max(ink, ecd_ring(p, 0.8, 0.03));
	}
	return clamp(ink, 0.0, 1.0);
}

// The bull's head (the Minoans' banner).
float ecd_bull(vec2 p) {
	vec2 f = p - vec2(0.0, 0.02);
	float w = mix(0.17, 0.1, clamp((f.y + 0.1) / 0.3, 0.0, 1.0));
	float face = step(abs(f.x), w) * step(-0.12, f.y) * step(f.y, 0.2);
	face = max(face, step(length((f - vec2(0.0, 0.2)) / vec2(0.1, 0.06)), 1.0));
	vec2 h = p - vec2(0.0, -0.06);
	float rr = length(h);
	float horns = step(0.2, rr) * step(rr, 0.26) * step(h.y, -0.02) * step(0.12, abs(h.x));
	float ears = step(length((abs(p - vec2(0.0, -0.07)) - vec2(0.2, 0.0)) / vec2(0.07, 0.035)), 1.0);
	float eyes = step(length(abs(p - vec2(0.0, 0.0)) - vec2(0.075, 0.0)), 0.025);
	float nose = step(length(abs(p - vec2(0.0, 0.23)) - vec2(0.04, 0.0)), 0.018);
	return max(max(face, horns), ears) * (1.0 - max(eyes, nose));
}

// A banner (uv: 0..1 across, 0 at the top): the emblem on it, a band at its foot, an edge.
float ecd_banner(vec2 uv, int em) {
	float ink;
	if (em == 0) {
		ink = ecd_bull((uv - vec2(0.5, 0.42)) * vec2(1.0, 1.45));
	} else {
		ink = ecd_device((uv - vec2(0.5, 0.4)) * vec2(2.6, -3.9), em);
	}
	float wave = step(0.8, uv.y) * step(uv.y, 0.92) * step(abs(uv.y - 0.86 - 0.035 * sin(uv.x * 25.0)), 0.025);
	float edge = step(uv.x, 0.04) + step(0.96, uv.x) + step(0.97, uv.y) + step(uv.y, 0.02);
	if (em == 8) {   // (the raiders' banner: bare cloth round the device, no band)
		wave = 0.0;
		edge = 0.0;
	}
	return clamp(ink + wave + edge, 0.0, 1.0);
}

// The frieze (x: along, in repeats; y: 0 at its foot .. 1): 1 where its ink is.
float ecd_frieze_at(float x, float y, int fz) {
	float ink = 0.0;
	if (fz == 0) {
		// (the running wave: crests curling over, a band under them)
		float crest = 0.42 + 0.2 * sin(6.2832 * (x - 0.25));
		ink = step(y, crest) * step(0.14, y);
		vec2 c = vec2(fract(x + 0.12), y) - vec2(0.5, 0.56);
		float rr = length(c * vec2(1.0, 1.3));
		ink = clamp(ink + step(0.1, rr) * step(rr, 0.2) * step(c.x + c.y * 0.3, 0.12), 0.0, 1.0);
		ink = max(ink, step(y, 0.08));
	} else if (fz == 1) {
		// (the meander: a key turning in on itself, lines above and below)
		vec2 q = vec2(x, y);
		ink = step(y, 0.1) + step(0.9, y);
		ink += step(0.08, q.x) * step(q.x, 0.2) * step(0.22, y) * step(y, 0.78);
		ink += step(0.08, q.x) * step(q.x, 0.8) * step(0.66, y) * step(y, 0.78);
		ink += step(0.68, q.x) * step(q.x, 0.8) * step(0.36, y) * step(y, 0.78);
		ink += step(0.38, q.x) * step(q.x, 0.8) * step(0.36, y) * step(y, 0.48);
		ink += step(0.38, q.x) * step(q.x, 0.5) * step(0.22, y) * step(y, 0.48);
		ink += step(0.22, y) * step(y, 0.34) * (step(0.38, q.x) + step(q.x, 0.2));   // (on into the next key)
	} else if (fz == 2) {
		// (lambdas in a row between two lines)
		vec2 q = vec2(abs(x - 0.5), y);
		ink = ecd_seg(q, vec2(0.0, 0.76), vec2(0.26, 0.24), 0.06);
		ink = max(ink, step(y, 0.1) + step(0.9, y));
	} else if (fz == 3) {
		// (rosettes in a row)
		vec2 q = vec2(x - 0.5, y - 0.5) * 2.0;
		float r = length(q);
		float a = atan(q.y, q.x);
		ink = step(r, 0.34 + 0.34 * pow(abs(cos(a * 4.0)), 0.7)) * step(0.2, r);
		ink = max(ink, step(r, 0.13));
		ink = max(ink, step(y, 0.08) + step(0.92, y));
	} else if (fz == 4) {
		// (spirals in a row, joined)
		vec2 q = vec2(x - 0.5, y - 0.5) * 2.0;
		float r = length(q);
		float a = atan(q.y, q.x);
		ink = (1.0 - smoothstep(0.14, 0.2, abs(fract(r / 0.34 - a / 6.2832) - 0.5))) * step(r, 0.78);
		ink = max(ink, step(abs(y - 0.5), 0.05) * step(0.78, r));
	} else {
		// (teeth: a jagged row)
		ink = step(y, 0.15 + 0.7 * abs(fract(x) - 0.5) * 2.0);
	}
	return clamp(ink, 0.0, 1.0);
}

