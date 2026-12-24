// Signed light in screen space. Sample towards the sky and the lamp
// inside the opaque cloth only. No new pixels outside the silhouette.
uniform vec2 cloth_light = vec2(0.0);

vec3 light_cloth(float up, float left, float right, vec3 cloth) {
	float cool = max(up, 0.54 * max(left, right));
	float warm = max(left * -cloth_light.y, right * cloth_light.y);
	float shadow = 1.0 - smoothstep(0.17, 0.58, dot(cloth, vec3(0.3, 0.6, 0.1)));
	vec3 sky = vec3(0.20, 0.255, 0.29) * cool;
	vec3 lamp = vec3(0.51, 0.29, 0.115) * warm;
	return cloth + shadow * (sky * (1.0 - warm) + lamp);
}
