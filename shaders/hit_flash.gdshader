shader_type canvas_item;

// 受击纯白剪影闪帧（2~3 帧）与微染色着陆着色器。

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.96, 0.94, 0.89, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = mix(tex.rgb, flash_color.rgb, flash_amount);
	COLOR = vec4(rgb, tex.a * COLOR.a);
}
