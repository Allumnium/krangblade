shader_type canvas_item;
render_mode unshaded;

uniform vec2 surface_size = vec2(100.0, 40.0);
uniform bool panel = false;
uniform vec4 tint : source_color = vec4(0.38, 0.80, 0.91, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px = UV * surface_size;
	float inset = smoothstep(4.0, 7.0, px.x) * smoothstep(4.0, 7.0, surface_size.x - px.x);
	float alpha = 0.0;
	if (panel) {
		float bevel = exp(-px.y * 0.14) * (0.025 + 0.12 * UV.x);
		float tick = step(surface_size.x - 49.0, px.x) * step(px.x, surface_size.x - 11.0);
		tick *= step(2.0, mod(px.x, 7.0)) * exp(-abs(px.y - 3.0) * 1.3);
		alpha = bevel + tick * 0.29;
	} else {
		float glint_x = mix(-18.0, surface_size.x - 12.0, reveal);
		float glint = exp(-abs(px.x - glint_x) / 19.0) * exp(-abs(px.y - 2.0) * 0.8);
		float edge = exp(-abs(px.y - (surface_size.y - 3.0)) * 0.95);
		alpha = reveal * (0.48 * glint + 0.22 * edge * (1.0 - UV.x));
	}
	COLOR = vec4(tint.rgb, tint.a * alpha * inset * step(1.0, px.y) * step(1.0, surface_size.y - px.y));
}
