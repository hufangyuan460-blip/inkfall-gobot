shader_type canvas_item;

// 《墨劫》全局水墨调色后处理着色器：
// 统一青灰暮雾色温 + 轻微宣墨反差 + 柔和四周暗角，使背景、主角、怪物与道具同炉烤色。

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float mist_tint_strength : hint_range(0.0, 0.35) = 0.14;
uniform float desaturate_amount : hint_range(0.0, 0.4) = 0.10;
uniform float contrast_boost : hint_range(0.9, 1.2) = 1.04;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.28;
uniform vec3 shadow_tint : source_color = vec3(0.08, 0.13, 0.16);
uniform vec3 highlight_tint : source_color = vec3(0.93, 0.90, 0.83);

void fragment() {
	vec4 src = texture(screen_texture, SCREEN_UV);
	vec3 col = src.rgb;

	// 1. 轻度退饱和，收束高饱和杂色，保留宣纸暖白与青墨冷灰
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma), desaturate_amount);

	// 2. 暗部入青墨、亮部微带宣纸暖米色
	vec3 graded = mix(shadow_tint, highlight_tint, clamp(luma, 0.0, 1.0));
	col = mix(col, col * (0.65 + graded * 0.65), mist_tint_strength);

	// 3. 克制反差微提
	col = clamp((col - 0.5) * contrast_boost + 0.5, 0.0, 1.0);

	// 4. 柔和电影暗角（不遮挡核心视线）
	vec2 centered = SCREEN_UV * 2.0 - 1.0;
	float dist = dot(centered * vec2(0.85, 1.0), centered * vec2(0.85, 1.0));
	float vig = smoothstep(0.45, 1.48, dist);
	col *= (1.0 - vig * vignette_strength);

	COLOR = vec4(col, 1.0);
}
