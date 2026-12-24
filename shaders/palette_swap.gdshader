shader_type canvas_item;
#include "res://shaders/cloth_light.gdshaderinc"
// 《墨劫》V9.7 轻量 1D 色板重映射 / 品质分级 tint + 微光 shader。
// 同款武器/装备不同品质（common/fine/rare/mystic/unique）仅改本材质 uniform：
// palette_id 0..4、tint_color、accent_color、glow_strength；不改图形/动作、不破坏硬边像素。
// 由 scripts/visual/PaletteUtil.gd 统一写入参数，可测试可热换。

uniform int palette_id = 0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(0.72, 0.78, 0.82, 1.0);
uniform float palette_strength = 0.0;
uniform float glow_strength = 0.0;
uniform float flash_amount = 0.0;

void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	// CanvasItem COLOR already includes the texture at fragment entry.
	vec4 src = COLOR;
	if (src.a <= 0.001) {
		COLOR = src;
	} else {
		vec3 rgb = src.rgb;
		float l = dot(rgb, vec3(0.299, 0.587, 0.114));
		// 1D 明暗分级重映射：暗部压向 tint，亮部保留原标志色相并带出 accent 微光
		vec3 banded = rgb * mix(vec3(1.0), tint_color.rgb, clamp(palette_strength, 0.0, 1.0) * 0.85);
		float hi = smoothstep(0.58, 0.96, l);
		banded = mix(banded, accent_color.rgb, hi * clamp(palette_strength, 0.0, 1.0) * 0.34);
		// 克制轮廓微光（只提亮高光像素，绝不糊边）
		banded += accent_color.rgb * glow_strength * smoothstep(0.66, 0.98, l) * 0.20;
		if (cloth_light.x > 0.5) {
			banded = light_cloth(1.0 - texture(TEXTURE, UV - dy).a,
				1.0 - texture(TEXTURE, UV - dx).a, 1.0 - texture(TEXTURE, UV + dx).a, banded);
		}
		// 受击白闪兼容
		banded = mix(banded, vec3(1.0), clamp(flash_amount, 0.0, 1.0));
		COLOR = vec4(clamp(banded, vec3(0.0), vec3(1.0)), src.a);
	}
}
