shader_type canvas_item;
render_mode blend_mix;
// V9.5 手持武器品质描边：沿同源武器图轮廓外侧描克制细边（不盖角色/不产生散点/不泛白）。
uniform vec4 outline_color : source_color = vec4(0.96, 0.70, 0.34, 0.74);
uniform float outline_strength = 0.58;
uniform float outline_radius = 4.0;

void fragment() {
	vec2 ts = TEXTURE_PIXEL_SIZE * max(1.0, outline_radius);
	vec4 src = texture(TEXTURE, UV);
	float edge = 0.0;
	if (src.a < 0.5) {
		for (int ix = -1; ix <= 1; ix++) {
			for (int iy = -1; iy <= 1; iy++) {
				if (ix == 0 && iy == 0) {
					continue;
				}
				vec2 nuv = UV + vec2(float(ix), float(iy)) * ts;
				if (nuv.x < 0.0 || nuv.x > 1.0 || nuv.y < 0.0 || nuv.y > 1.0) {
					continue;
				}
				vec4 s = texture(TEXTURE, nuv);
				if (s.a > 0.5) {
					edge = 1.0;
				}
			}
		}
	}
	float a = clamp(edge * outline_color.a * outline_strength, 0.0, 1.0);
	COLOR = vec4(outline_color.rgb, a);
}
