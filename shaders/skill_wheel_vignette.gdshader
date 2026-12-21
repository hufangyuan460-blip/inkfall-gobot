shader_type canvas_item;

uniform float active = 0.0;
uniform vec4 cool_ink : source_color = vec4(0.035, 0.065, 0.085, 1.0);
uniform vec4 mist_edge : source_color = vec4(0.16, 0.26, 0.30, 1.0);

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float d = length(uv * vec2(0.92, 1.06));
	float vig = smoothstep(0.42, 1.34, d);
	float rim = smoothstep(0.72, 1.02, d) * (1.0 - smoothstep(1.02, 1.42, d));
	vec3 col = mix(cool_ink.rgb, mist_edge.rgb, rim * 0.25);
	float alpha = (vig * 0.62 + rim * 0.16) * active;
	COLOR = vec4(col, clamp(alpha, 0.0, 0.92));
}
