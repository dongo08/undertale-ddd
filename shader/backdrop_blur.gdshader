shader_type canvas_item;
render_mode blend_mix, unshaded;

// 把游戏画面糊成一张小图，给 edge_fill 当「模糊背景层」用。
//
// 跑在一个只有游戏画面 1/8 大小的 SubViewport 里（scene/edge_fill.gd 自动建），
// 所以在这里做 8x8 = 64 次采样也很便宜；edge_fill 再用双线性把它放大，
// 放大的插值顺便把采样的"颗粒"抹平，比在全分辨率上直接 16 次采样干净得多。
//
// 颜色空间：游戏视口是 HDR（线性），这里原样求和、原样写回 COLOR。

uniform sampler2D source_tex : filter_linear, repeat_disable;

// 相邻两次采样之间的 uv 步长；64 次采样铺开的范围是 7 * blur_uv
uniform float blur_uv : hint_range(0.001, 0.1, 0.001) = 0.01;

const int TAPS = 8;

void fragment() {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < TAPS; i++) {
		for (int j = 0; j < TAPS; j++) {
			// 均匀铺开，中心对齐 0
			vec2 offset = (vec2(float(i), float(j)) / float(TAPS - 1) - 0.5) * float(TAPS - 1) * blur_uv;
			sum += texture(source_tex, clamp(UV + offset, vec2(0.0), vec2(1.0))).rgb;
		}
	}
	COLOR = vec4(sum / float(TAPS * TAPS), 1.0);
}
