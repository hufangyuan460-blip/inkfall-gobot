shader_type canvas_item;

// 《墨劫》水墨晕染转场遮罩着色器（彻底替代生硬纯黑瞬切）：
// progress = 0.0 全透明；progress = 1.0 浓墨晕染吞没全屏，边缘带有宣纸渗透飞白肌理。

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ink_color : source_color = vec3(0.045, 0.058, 0.072);
uniform vec3 mist_edge_color : source_color = vec3(0.24, 0.32, 0.36);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p *= 2.05;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	if (progress <= 0.001) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		// 从左右与四周迷雾边缘向屏幕中央水墨晕染渗透
		vec2 centered = UV - vec2(0.5, 0.5);
		float edge_bias = length(centered * vec2(1.15, 0.95));
		float n = fbm(UV * vec2(6.5, 4.2) + vec2(progress * 0.35, -progress * 0.2));
		float field = n * 0.62 + (1.0 - edge_bias * 0.58) * 0.38;

		float threshold = 1.0 - progress * 1.18;
		float ink_alpha = smoothstep(threshold - 0.12, threshold + 0.08, field);
		float rim = smoothstep(threshold - 0.16, threshold - 0.02, field) * (1.0 - smoothstep(threshold, threshold + 0.14, field));

		vec3 col = mix(ink_color, mist_edge_color, rim * 0.72);
		COLOR = vec4(col, clamp(ink_alpha * smoothstep(0.0, 0.08, progress), 0.0, 1.0));
	}
}
