shader_type canvas_item;
render_mode unshaded;

// The far wash sits between the painted hills and the playable platforms.
// Quantize in logical pixels even under canvas_items scaling.
uniform float drift;
uniform float scroll;
uniform float shafts;

float hash(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float wash(vec2 uv) {
	vec2 i = floor(uv);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(uv));
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
		mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

void fragment() {
	vec2 p = floor(UV * vec2(480.0,270.0));
	float x = p.x + scroll * 0.28;
	float fleck = wash(vec2((x + drift * 4.0) / 27.0, p.y / 6.0));
	float fog = wash(vec2((x - drift * 6.0) / 95.0, p.y / 17.0) + 9.0);
	float belt = 1.0 - smoothstep(6.0, 82.0, abs(p.y - 166.0 + 16.0 * fog));
	float line = x + p.y * 0.52 + 2.0 * sin(drift * 0.4);
	float ray = wash(vec2(line * 0.022, 13.6)) * (0.56 + 0.44 * wash(vec2(line * 0.13, 7.3)));
	float light = shafts * smoothstep(0.28, 0.82, ray) * (1.0 - smoothstep(50.0,220.0,p.y));
	float edge = smoothstep(125.0, 276.0, length((p - vec2(223.0,153.0)) * vec2(1.0,1.18)));
	float vapor = belt * (0.12 + 0.41 * fog + 0.15 * fleck);
	float k = clamp(vapor + light * 0.65 - edge * 0.28, 0.0, 1.0);
	vec3 dye = mix(vec3(0.025,0.063,0.092), vec3(0.72,0.82,0.82), smoothstep(0.03,0.7,k));
	COLOR = vec4(dye, 0.16 + edge * 0.32 + k * 0.32);
}
