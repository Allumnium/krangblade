shader_type canvas_item;
render_mode unshaded;

// Centered Sprite2D quad padded by 12 source pixels on each side.
// Sample the actual animation frame, including transparent space beyond it.
uniform float shield_fraction : hint_range(0.0, 1.0) = 1.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec2 hit_direction = vec2(0.0);
uniform float break_progress : hint_range(0.0, 1.0) = 0.0;
uniform float breaking : hint_range(0.0, 1.0) = 0.0;
uniform float recharge : hint_range(0.0, 1.0) = 0.0;
uniform vec4 field_color : source_color = vec4(0.26, 0.76, 1.0, 1.0);

void vertex() {
	VERTEX += sign(VERTEX) * 12.0;
}

float mask_alpha(sampler2D tex, vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(tex, uv).a;
}

// Twelve normalized spokes at each radius. The three nested bands create
// a continuous silhouette halo, a narrow energetic rim and a soft outer edge.
float dilate(sampler2D tex, vec2 uv, vec2 pixel, float radius) {
	float value = mask_alpha(tex, uv);
	for (int i = 0; i < 12; i++) {
		float angle = float(i) * 0.5235987756;
		vec2 delta = vec2(cos(angle), sin(angle)) * pixel * radius;
		value = max(value, mask_alpha(tex, uv + delta));
	}
	return value;
}

void fragment() {
	vec2 uv = (UV - vec2(0.5)) * (vec2(1.0) + 24.0 * TEXTURE_PIXEL_SIZE) + vec2(0.5);
	float body = mask_alpha(TEXTURE, uv);
	float strength = clamp(shield_fraction, 0.0, 1.0);
	float collapse = 1.0 - break_progress;
	// A full field is about five source pixels thick; a depleted one
	// is about one pixel. A breaking field expands briefly, then fades.
	float thickness = mix(1.35, 5.4, strength);
	float gap = 0.0;
	if (breaking > 0.5) {
		thickness = mix(4.0, 1.5, break_progress);
		gap = break_progress * 6.0;
	}
	float inner = dilate(TEXTURE, uv, TEXTURE_PIXEL_SIZE, max(0.65, gap + thickness * 0.34));
	float edge = max(inner, dilate(TEXTURE, uv, TEXTURE_PIXEL_SIZE, gap + thickness));
	float glow = max(edge, dilate(TEXTURE, uv, TEXTURE_PIXEL_SIZE, gap + thickness + 2.0));
	float excluded = body;
	if (breaking > 0.5 && gap > 0.5) {
		excluded = max(body, dilate(TEXTURE, uv, TEXTURE_PIXEL_SIZE, gap));
	}
	float rim = max(0.0, edge - excluded);
	float bright = max(0.0, edge - inner);
	float halo = max(0.0, glow - edge);
	vec2 direction = uv - vec2(0.5);
	float directional = 1.0;
	if (length(hit_direction) > 0.1) {
		directional = pow(max(0.0, dot(normalize(direction + vec2(0.00001)), normalize(hit_direction))), 4.0);
	}
	float flare = hit_flash * (0.18 + 0.82 * directional);
	float shimmer = 0.91 + 0.09 * sin(TIME * 6.0 + uv.y * 19.0 + uv.x * 8.0);
	float flicker = mix(0.76 + 0.24 * sin(TIME * 21.0 + uv.y * 30.0), 1.0, strength);
	float alpha = (rim * mix(0.35, 0.72, strength) + bright * 0.16 + halo * mix(0.12, 0.27, strength));
	alpha = alpha * shimmer * flicker + flare * (rim * 0.58 + halo * 0.28);
	alpha += recharge * rim * (0.06 + 0.10 * sin(TIME * 12.0 - uv.y * 20.0));
	vec3 tint = mix(field_color.rgb, vec3(0.78, 0.97, 1.0), clamp(bright * 0.48 + flare * 0.85, 0.0, 1.0));
	if (breaking > 0.5) {
		alpha *= collapse * collapse;
		tint = mix(tint, vec3(0.9, 0.98, 1.0), collapse * 0.65);
	} else if (strength <= 0.0) {
		alpha = 0.0;
	}
	// The sprite itself is still drawn normally, with the stadium lighting.
	COLOR = vec4(tint, clamp(alpha, 0.0, 1.0));
}
