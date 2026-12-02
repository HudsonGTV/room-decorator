shader_type spatial;
// Overlay that turns one height band of a lamp model (its shade) into white
// fabric, lit by the room like any surface. When the lamp is on, `strength`
// adds a warm emission so the shade glows from inside. Heights are in the lamp
// model's own space.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 shade_color : source_color = vec3(0.96, 0.94, 0.9);
uniform vec3 glow_color : source_color = vec3(1.0, 0.78, 0.52);
uniform float strength = 0.0;
uniform vec2 band = vec2(1.5, 1.85);
uniform mat4 to_model = mat4(1.0);

varying float model_y;

void vertex() {
	model_y = (to_model * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float edge = 0.01;
	float mask = smoothstep(band.x - edge, band.x + edge, model_y) * (1.0 - smoothstep(band.y - edge, band.y + edge, model_y));
	// Brighter toward the lower rim, where light spills out of the shade.
	float falloff = mix(1.0, 0.6, clamp((model_y - band.x) / max(band.y - band.x, 0.001), 0.0, 1.0));
	ALBEDO = shade_color;
	ROUGHNESS = 0.9;
	EMISSION = glow_color * strength * falloff;
	ALPHA = mask;
}
