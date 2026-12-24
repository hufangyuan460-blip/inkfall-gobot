shader_type canvas_item;
#include "res://shaders/cloth_light.gdshaderinc"

// 《墨劫》角色与墨妖统一水墨色阶/轮廓适配 + 受击纯白闪帧着色器：
// 1. 压低外来素材高饱和杂色，拉入阴暮冷青灰墨调；
// 2. 选择性保留克制朱砂红点睛（围巾/墨妖赤眸）；
// 3. demon_mode=1.0 时将普通武士深度墨化为「墨瘴游魂 / 墨傀」，带冷青墨气边光与幽暗赤瞳；
// 4. 统一 1px 深墨轮廓感，彻底消除“贴纸浮在背景上”的违和感；
// 5. flash_amount=1.0 时完整覆盖为宣纸纯白受击剪影闪帧。

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.96, 0.94, 0.89, 1.0);

uniform float demon_mode : hint_range(0.0, 1.0) = 0.0;
uniform float desaturate : hint_range(0.0, 1.0) = 0.34;
uniform float ink_grade_strength : hint_range(0.0, 1.0) = 0.56;
uniform vec3 tint_shadow : source_color = vec3(0.11, 0.16, 0.19);
uniform vec3 tint_highlight : source_color = vec3(0.76, 0.80, 0.78);
uniform float preserve_cinnabar : hint_range(0.0, 1.0) = 0.62;
uniform float outline_strength : hint_range(0.0, 1.0) = 0.78;
uniform vec3 outline_color : source_color = vec3(0.04, 0.055, 0.07);

void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 tex = texture(TEXTURE, UV);
	float a = tex.a;

	// 1px 水墨外轮廓检测（仅在透明边缘补柔和深墨描边）
	vec2 px = TEXTURE_PIXEL_SIZE;
	float neighbor_a = max(
		max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
	);

	if (a < 0.08) {
		if (neighbor_a > 0.5 && outline_strength > 0.01) {
			vec3 edge_col = mix(outline_color, flash_color.rgb, flash_amount);
			// 墨妖边缘微泛幽青墨雾轮廓
			if (demon_mode > 0.5 && flash_amount < 0.1) {
				edge_col = mix(outline_color, vec3(0.16, 0.30, 0.34), 0.32);
			}
			COLOR = vec4(edge_col, outline_strength * COLOR.a);
		} else {
			COLOR = vec4(0.0, 0.0, 0.0, 0.0);
		}
	} else {
		vec3 col = tex.rgb;
		float luma = dot(col, vec3(0.299, 0.587, 0.114));

		// 检测朱砂/赤红像素（围巾、赤眸）
		float red_dominance = clamp((col.r - max(col.g, col.b)) * 2.6, 0.0, 1.0);
		float is_cinnabar = smoothstep(0.18, 0.55, red_dominance);

		// 基础退饱和与水墨冷青灰映射
		vec3 ink_mapped = mix(tint_shadow, tint_highlight, pow(clamp(luma, 0.0, 1.0), 0.92));
		vec3 muted = mix(col, vec3(luma), desaturate);
		vec3 graded = mix(muted, ink_mapped, ink_grade_strength);

		// 保留克制朱砂点睛
		vec3 cinnabar_accent = mix(vec3(0.58, 0.15, 0.14), vec3(0.88, 0.25, 0.20), clamp(luma * 1.4, 0.0, 1.0));
		graded = mix(graded, cinnabar_accent, is_cinnabar * preserve_cinnabar);

		// 墨妖深度墨化：衣袍压暗为玄墨浓雾、亮边缘带苍青幽光、赤面化作幽红煞眸
		if (demon_mode > 0.01) {
			float body_luma = pow(clamp(luma, 0.0, 1.0), 1.35);
			vec3 demon_body = mix(vec3(0.045, 0.058, 0.072), vec3(0.26, 0.36, 0.40), body_luma);
			vec3 demon_eye = vec3(0.95, 0.24, 0.20);
			vec3 demon_col = mix(demon_body, demon_eye, is_cinnabar * 0.92);
			// 外缘略带墨瘴幽蓝呼吸微光
			float rim = clamp(1.0 - min(
				min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
				min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
			), 0.0, 1.0);
			demon_col += vec3(0.12, 0.24, 0.28) * rim * 0.65;
			graded = mix(graded, demon_col, demon_mode);
		}

		if (cloth_light.x > 0.5) {
			graded = light_cloth(1.0 - texture(TEXTURE, UV - dy).a,
				1.0 - texture(TEXTURE, UV - dx).a, 1.0 - texture(TEXTURE, UV + dx).a, graded);
		}
		// 受击纯白剪影闪帧
		vec3 final_rgb = mix(graded, flash_color.rgb, flash_amount);
		COLOR = vec4(final_rgb, a * COLOR.a);
	}
}
