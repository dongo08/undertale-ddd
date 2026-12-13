shader_type canvas_item;
render_mode blend_mix;

// Eanaro 战场：青绿色天幕 + 身后光柱 + 城堡辉光
uniform vec4 top_color : source_color = vec4(0.008, 0.043, 0.047, 1.0);
uniform vec4 mid_color : source_color = vec4(0.016, 0.208, 0.204, 1.0);
uniform vec4 low_color : source_color = vec4(0.031, 0.129, 0.145, 1.0);
uniform vec4 glow_color : source_color = vec4(0.36, 0.94, 0.86, 1.0);
uniform vec2 resolution = vec2(640.0, 300.0);
uniform vec2 glow_center = vec2(0.5, 0.80);
uniform float glow_strength = 1.0;
uniform float ray_strength = 1.0;
uniform float time_scale = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float aspect = resolution.x / max(1.0, resolution.y);
	vec2 d = uv - glow_center;
	d.x *= aspect;

	// 基础竖渐变
	vec4 col = mix(top_color, mid_color, smoothstep(0.0, 0.58, uv.y));
	col = mix(col, low_color, smoothstep(0.52, 0.88, uv.y));
	col = mix(col, vec4(0.0, 0.0, 0.0, 1.0), smoothstep(0.84, 0.96, uv.y));

	// 中央辉光（boss 身后的青色光团）
	float glow = exp(-length(d * vec2(1.35, 2.15)) * 4.2);
	glow += exp(-length(d * vec2(3.1, 4.6)) * 5.0) * 0.55;
	col.rgb += glow_color.rgb * glow * glow_strength * 0.85;

	// 向上发散的竖向光柱
	float ang = atan(d.x, max(0.001, glow_center.y - uv.y));
	float above = smoothstep(0.0, 0.10, glow_center.y - uv.y);
	float beam = 0.5 + 0.5 * sin(ang * 31.0 + TIME * 0.16 * time_scale);
	beam *= 0.55 + 0.45 * sin(ang * 8.0 - TIME * 0.09 * time_scale);
	beam = pow(beam, 2.0);
	float beam_mask = above * (1.0 - smoothstep(0.85, 1.45, abs(ang)));
	col.rgb += glow_color.rgb * beam * beam_mask * ray_strength * 0.22;

	// 一层缓慢横向流动的雾
	float fog = sin(uv.x * 7.0 + TIME * 0.05) * 0.5 + 0.5;
	fog *= sin(uv.y * 13.0 - TIME * 0.08) * 0.5 + 0.5;
	col.rgb += glow_color.rgb * fog * 0.03 * above;

	// 轻微的像素噪点，避免大面积纯色
	float n = hash(floor(uv * resolution * 0.5) + floor(TIME * 4.0));
	col.rgb += (n - 0.5) * 0.012;

	COLOR = col;
}
