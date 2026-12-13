shader_type canvas_item;
render_mode blend_mix;

// Undertale DDD Chapter 0 battle backdrop.
// A stark white core behind Eanaro, shredded by black radial streaks. This is
// deliberately monochrome so the black silhouette reads at any resolution.
uniform vec2 resolution = vec2(640.0, 480.0);
uniform vec2 core = vec2(0.36, 0.66);
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float ray_amount : hint_range(0.0, 2.0) = 1.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.35;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float aspect = resolution.x / max(1.0, resolution.y);
	vec2 p = uv - core;
	p.x *= aspect;

	float r = length(p);
	float a = atan(p.y, p.x);

	// Long, irregular spokes radiating out of the white core.
	float wobble = sin(a * 19.0 + TIME * 0.17) * 0.10
		+ sin(a * 47.0 - TIME * 0.11) * 0.05;
	float spokes = 0.0;
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float freq = 31.0 + fi * 23.0;
		float seed = hash(fi * 9.73);
		float s = sin(a * freq + seed * 6.283 + wobble * freq * 0.12);
		s = pow(max(0.0, s), 7.0 + fi * 3.0);
		spokes += s * (0.55 - fi * 0.09);
	}
	spokes = clamp(spokes * ray_amount, 0.0, 1.0);

	// Fast radial streaks that look like torn light.
	float streak = sin(a * 173.0 + hash(floor(r * 9.0)) * 6.283 + TIME * 0.6);
	streak = pow(max(0.0, streak), 14.0);

	// Core falloff: one blown-out hotspot and a softer halo.
	float core_hot = exp(-r * 6.0);
	float halo = exp(-r * 2.1);
	float ring = exp(-pow((r - 0.11) * 12.0, 2.0));

	float glow = core_hot * 1.35 + halo * 0.55 * intensity + ring * 0.25;
	glow += spokes * smoothstep(0.015, 0.52, r) * (0.72 + 0.28 * sin(TIME * 1.3));
	glow += streak * smoothstep(0.05, 0.85, r) * 0.18;

	float flicker = 1.0 + pulse * sin(TIME * 2.1 + a * 3.0) * 0.06;
	glow *= flicker;

	// Keep the far corners black and add fine grain so large white areas
	// still have the crunchy GameMaker texture.
	float vignette = smoothstep(0.92, 0.28, r);
	vec3 col = vec3(clamp(glow * vignette, 0.0, 1.0));
	float grain = (hash2(floor(uv * resolution * 0.55) + floor(TIME * 18.0)) - 0.5) * 0.035;
	col += grain;
	col = clamp(col, vec3(0.0), vec3(1.0));

	COLOR = vec4(col, 1.0);
}
