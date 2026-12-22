shader_type canvas_item;

// V8.3 时停轮盘后处理：暗墨晕影 + 冷灰去色 + 轻微青墨色调，切入即一眼可感知时间凝滞。
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float active = 0.0;
uniform float desaturate_amount : hint_range(0.0, 1.0) = 0.62;
uniform float darken_amount : hint_range(0.0, 1.0) = 0.34;
uniform vec4 cool_ink : source_color = vec4(0.030, 0.048, 0.064, 1.0);
uniform vec4 mist_edge : source_color = vec4(0.10, 0.18, 0.22, 1.0);

void fragment() {
	if (active <= 0.001) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		vec2 uv = UV * 2.0 - 1.0;
		float d = length(uv * vec2(0.90, 1.04));
		float vig = smoothstep(0.34, 1.30, d);
		float rim = smoothstep(0.66, 1.00, d) * (1.0 - smoothstep(1.00, 1.42, d));
		vec4 src = texture(screen_texture, SCREEN_UV);
		float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
		vec3 gray = vec3(luma) * vec3(0.94, 0.98, 1.02);
		vec3 desat = mix(src.rgb, gray, desaturate_amount);
		desat = mix(desat, desat * cool_ink.rgb * 2.4 + desat * 0.28, 0.22) * (1.0 - darken_amount * 0.55);
		float vig_mix = clamp(vig * 0.86 + rim * 0.32, 0.0, 1.0);
		vec3 col = mix(desat, mix(cool_ink.rgb, mist_edge.rgb, rim * 0.35), vig_mix);
		float alpha = clamp(0.24 + vig * 0.72 + rim * 0.12, 0.0, 0.96) * active;
		COLOR = vec4(col, alpha);
	}
}
