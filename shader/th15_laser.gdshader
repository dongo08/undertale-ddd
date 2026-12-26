shader_type canvas_item;
render_mode blend_mix, unshaded;

// TH15 风激光的“白芯 + 彩色辉光”光束。
//
// 这个 shader 只负责画：不参与任何碰撞或计时判定。
// Th15Laser 会把 ColorRect 拉成长条并旋转好，这里按 UV 画出：
//   * 宽度等于 beam_width 的白色核心（也就是实际判定宽度）
//   * 核心外渐隐的彩色辉光（只是视觉，不参与判定）
//   * 光束内部缓慢流动的亮纹
//   * 光束头（in-flight tip）的圆形光球，配合 extend_speed 的推进
//
// 颜色在 HDR 2D 的线性空间里混：alpha 用 sRGB→linear 反解，
// 和 srgb_alpha.gdshader / TouhouBullet 的做法一致，淡出不发硬。

uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.90, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.16, 0.38, 1.0);
uniform float core_width = 18.0;
uniform float visual_height = 54.0;
uniform float beam_length = 900.0;
// 实际绘制画布的像素长度。直线型会把 ColorRect 多留一截给圆头，所以它比 beam_length 大；
// 曲线网格的 UV 已经是“弧长/beam_length”，这里保持和 beam_length 相等。
// 用 canvas_length 把 UV.x 还原成真实像素 x，圆头往外多画的那半圈才不会被画布边界切平。
uniform float canvas_length = 900.0;
// 尾巴（发射点一侧）已经收到哪里：只画 [tail_length, visible_length] 这一段。
// 0 = 原来的行为，尾巴一直在原点；>0 时配合 Tail 收尾会变成一段越来越短的拖尾。
uniform float tail_length = 0.0;
// 尾端透明渐变长度（像素）：从 tail_length 处的 alpha=0 用 smoothstep 渐变到
// tail_length + tail_fade 处的 alpha=1。0 = 关闭（实心圆头）。调用方会把它夹到有效段长度内。
uniform float tail_fade = 0.0;
uniform float visible_length = 900.0;
uniform float strength = 1.0;
uniform bool srgb_compensate = true;
// 直线型 Th15Laser 用 false（当前 shader 自己用 SDF 画圆头）；
// 曲线型 Th15CurvedLaser 用 true（三角带网格是整条预生成、按 x 硬切 active 段，
// 两端圆头由它的 _draw() 用光球补上，避免在弯道法线上出现“幽灵尾巴”）。
uniform bool ribbon_mode = false;


float _srgb_to_linear(float c) {
	return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}


void fragment() {
	// x 是沿光束方向的像素坐标；y 是离光束中轴线的像素距离。
	float x = UV.x * canvas_length;
	float y = abs(UV.y - 0.5) * visual_height;
	float half_core = max(core_width * 0.5, 0.5);
	float glow_radius = max(visual_height * 0.5 - half_core, 1.0);

	// 直线段到 [0, visible_length] 的最近距离：两端自然形成圆头。
	// ribbon_mode 则直接用 y 当距离——纵向由 x 做硬切，圆头交给曲线类补。
	float dist;
	if (ribbon_mode) {
		dist = y;
	} else {
		float seg_x = clamp(x, tail_length, visible_length);
		vec2 delta = vec2(x - seg_x, y);
		dist = length(delta);
	}
	float d = max(dist - half_core, 0.0);
	float r = clamp(d / glow_radius, 0.0, 1.0);

	// 白芯 + 紧贴白芯的亮壳 + 向外指数衰减的彩色辉光。
	float core = 1.0 - smoothstep(half_core - 1.0, half_core + 0.75, dist);
	float halo = pow(1.0 - r, 2.6);
	float mid = exp(-pow(d / max(half_core * 1.45, 1.0), 2.0) * 2.0);

	// 流动亮纹：沿光束方向推进；只影响观感，不改变判定。
	float flow = 0.5 + 0.5 * sin(x * 0.085 - TIME * 12.0);
	float streak = 0.5 + 0.5 * sin(x * 0.035 + y * 0.55 - TIME * 6.0);
	float hot_axis = exp(-pow(y / max(half_core * 0.42, 0.7), 2.0));

	vec3 halo_rgb = glow_color.rgb * (1.0 + 0.25 * mid + 0.16 * streak);
	vec3 core_rgb = mix(core_color.rgb, core_color.rgb + glow_color.rgb * 0.32, 0.16 + 0.34 * flow);
	core_rgb += vec3(1.0) * hot_axis * 0.16;
	vec3 col = mix(halo_rgb, core_rgb, core);
	// 压低一点高光，保留白芯里流动的暖色，不让整条核心都过曝成死白。
	col *= 1.0 + 0.08 * core + 0.12 * mid;

	// 透明形状：白芯、外层辉光；最终取最亮的那层。
	float glow_alpha = 1.0 - (1.0 - halo * 0.62) * (1.0 - mid * 0.30);
	float alpha = max(core, glow_alpha);

	if (ribbon_mode) {
		// 整条曲线网格都已经生成好：只保留 [tail_length, visible_length] 的主带。
		float head_cut = 1.0 - smoothstep(visible_length - 0.75, visible_length + 0.75, x);
		float tail_cut = smoothstep(tail_length - 0.75, tail_length + 0.75, x);
		alpha *= head_cut * tail_cut;
	} else {
		float head_size = max(half_core * 1.9, 1.0);
		vec2 head_delta = vec2(x - visible_length, y) / head_size;
		float head = exp(-dot(head_delta, head_delta) * 1.5);
		alpha = max(alpha, head);
		// 光束头中心偏白，边缘保留辉光色。
		col = mix(col, core_color.rgb * 1.18, clamp(head * 0.80, 0.0, 1.0));
	}

	if (tail_fade > 0.0) {
		float tail_t = smoothstep(tail_length, tail_length + tail_fade, x);
		alpha *= tail_t;
		// 淡化时不只减 alpha：白芯变透明后若保持白芯颜色，叠在黑底上会偏灰。
		// 渐变段同时把颜色拉向 glow_color，尾迹才是“彩色余辉”而不是灰色脏尾。
		col = mix(glow_color.rgb * 1.15, col, tail_t);
	}

	float a = clamp(alpha * strength * COLOR.a, 0.0, 1.0);
	COLOR = vec4(col * COLOR.rgb, srgb_compensate ? _srgb_to_linear(a) : a);
}
