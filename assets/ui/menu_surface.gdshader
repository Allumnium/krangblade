shader_type canvas_item;
render_mode unshaded;

uniform vec2 surface_size = vec2(100.0, 40.0);
uniform bool panel = false;
uniform vec4 tint : source_color = vec4(0.38, 0.80, 0.91, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px = UV * surface_size;
	float inset = smoothstep(4.0, 7.0, px.x) * smoothstep(4.0, 7.0, surface_size.x - px.x);
	vec3 light_color = tint.rgb;
	float alpha = 0.0;
	if (panel) {
		float bevel = exp(-px.y * 0.14) * (0.025 + 0.12 * UV.x);
		float tick = step(surface_size.x - 49.0, px.x) * step(px.x, surface_size.x - 11.0);
		tick *= step(2.0, mod(px.x, 7.0)) * exp(-abs(px.y - 3.0) * 1.3);
		alpha = bevel + tick * 0.29;
	} else {
		float glint_x = mix(8.0, surface_size.x - 21.0, reveal);
		float distance_to_glint = abs(px.x - glint_x + (px.y - 3.0) * 1.65);
		float core = exp(-distance_to_glint / 23.0 - abs(px.y - 3.0) * 0.47);
		float halo = exp(-distance_to_glint / 40.0 - max(px.y - 3.0, 0.0) * 0.29);
		float rail = smoothstep(0.42, 0.94, UV.x) * exp(-abs(px.y - 3.0) * 0.65);
		light_color = mix(tint.rgb, vec3(0.87, 0.99, 1.0), core * 0.85);
		alpha = smoothstep(0.0, 0.18, reveal) * min(0.92, 0.78 * core + 0.23 * halo + 0.22 * rail * reveal);
	}
	COLOR = vec4(light_color, tint.a * alpha * inset * step(1.0, px.y) * step(1.0, surface_size.y - px.y));
}
