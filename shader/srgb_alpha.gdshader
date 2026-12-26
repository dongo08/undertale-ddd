shader_type canvas_item;
// HDR 2D 下的透明度补偿（blend_mix 版）+ 可选的去色。
//
// 背景：项目开着 rendering/viewport/hdr_2d = true，2D 会先画进 RGB16F 线性缓冲、
// 在线性空间混合，最后才按 sRGB 曲线编码给显示器。于是「写的 alpha」和
// 「屏幕上的亮度」不是一回事（实测白块叠黑底：alpha 0.5 → 188/255 而不是 128），
// 淡入淡出/软边看起来会发硬。additive_gray.gdshader 里的 srgb_compensate 解决的是
// 加法混合那份，这个 shader 把同一套换算给普通 blend_mix 的贴图用（TouhouBullet
// 的所有弹型都挂它）。
//
// 做法：把 alpha 用 sRGB → linear 反解后再写进 COLOR.a，混合时它就是线性空间里
// 该用的覆盖率。
//
// 去色：素材里没有黑白版、只有彩色版的时候（比如 bullet3 的火弹动画）打开
// gray_amount，把颜色压成灰度，保持项目「黑白子弹」的观感。
//
// 注意：
//   * 换算在「背景是纯黑 / 纯白」时是精确的，灰底上是很接近的近似；
//   * HDR 2D 关掉时把 srgb_compensate 设成 false 即可（TouhouBullet 会按
//     project.godot 里的设置自动选）。

render_mode blend_mix, unshaded;

// 开：alpha 按 sRGB→linear 补偿（HDR 2D 时用）；关：原样输出（普通 2D）
uniform bool srgb_compensate = true;

// 去色强度：0 = 保留原色，1 = 完全灰度（按感知亮度 Rec.709）
uniform float gray_amount : hint_range(0.0, 1.0) = 0.0;

// 覆盖成纯色（比如白色剪影）：0 = 不用，1 = 整个贴图变 target_color 剪影。
// 透明度始终来自原贴图，所以形状不变。
uniform vec4 target_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float color_amount : hint_range(0.0, 1.0) = 0.0;

// 手写 sRGB → linear（内置没有 srgb_to_linear，别踩这个坑）
float _srgb_to_linear(float c) {
	return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

void fragment() {
	vec4 col = COLOR;
	float a = clamp(col.a, 0.0, 1.0);

	// 取没乘 modulate 的贴图来做灰度 / 剪影，modulate 的颜色最后再乘回去当染色用；
	// 不然 gray_amount / color_amount 会把 modulate 的染色也一起吃掉（一 modulate 就白）。
	vec4 tex = texture(TEXTURE, UV);
	// 贴图某通道为 0 的地方除不出 modulate（0/0 会把通道清零），这些通道按 1 处理。
	vec3 tint = col.rgb / max(tex.rgb, vec3(0.0001));
	tint = clamp(mix(vec3(1.0), tint, step(vec3(0.0001), tex.rgb)), vec3(0.0), vec3(8.0));

	vec3 rgb = tex.rgb;
	float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
	rgb = mix(rgb, vec3(luma), gray_amount);
	rgb = mix(rgb, target_color.rgb, color_amount);
	rgb *= tint;

	COLOR = vec4(rgb, srgb_compensate ? _srgb_to_linear(a) : a);
}
