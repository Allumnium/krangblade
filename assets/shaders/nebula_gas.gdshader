shader_type canvas_item;
render_mode unshaded;

uniform bool foreground = false;
uniform float texture_radius = 6500.0;

const float MASK_OPACITY = 0.70;

varying vec2 cloud_position;
varying vec2 noise_origin;
varying float opacity;

void vertex() {
	cloud_position = VERTEX;
	noise_origin = COLOR.gb * 17.0;
	opacity = COLOR.a;
}

float hash_cell(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise_field(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), f.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0)), f.x), f.y);
}

vec4 storm_cloud(vec2 p, vec2 drift, float seam) {
	vec2 warped = p + 0.65 * vec2(noise_field(p * 0.66 + drift), noise_field(p * 0.72 + vec2(13.3, 6.1) - drift));
	float billows = noise_field(warped + drift);
	mat2 octave = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	vec2 detail = octave * warped;
	float folds = noise_field(detail * 2.1 + vec2(3.1, 8.7) + drift * 1.6);
	float dust = noise_field(octave * detail * 4.9 - drift);
	float grain = noise_field(detail * 10.1 + drift);
	float density = smoothstep(0.18, 0.79, 0.39 * billows + 0.28 * folds + 0.21 * dust + 0.12 * grain);
	float crest = smoothstep(0.56, 0.94, density) * mix(0.65, 1.0, dust);
	float pocket = smoothstep(0.32, 0.67, noise_field(p * 0.53 + vec2(19.4, 8.2)) + 0.16 * folds - 0.08);
	float temper = smoothstep(0.34, 0.76, noise_field(p * 0.46 + vec2(5.2, 14.7)) + 0.13 * dust);
	vec3 cool = mix(vec3(0.26, 0.44, 0.70), vec3(0.28, 0.57, 0.51), temper);
	vec3 vapor = mix(cool, vec3(0.72, 0.37, 0.35), pocket);
	vec3 shadow = mix(vec3(0.085, 0.095, 0.15), vapor * 0.49, smoothstep(0.05, 0.55, density));
	vec3 lit = mix(vapor, vec3(0.90, 0.88, 0.91), crest * 0.56);
	float alpha = mix(0.15 + density * 0.61, 0.92, smoothstep(0.08, 0.88, seam));
	return vec4(mix(shadow, lit, smoothstep(0.17, 0.78, density)), alpha);
}

void fragment() {
	vec2 mask = texture(TEXTURE, UV).rg;
	float feather = smoothstep(0.04, 0.85, mask.r);
	vec2 drift = vec2(TIME * 0.003, -TIME * 0.002);
	vec2 p = cloud_position * (31.0 / texture_radius) + noise_origin;
	vec4 gas;
	if (foreground) {
		float wisps = 0.7 * noise_field(p * 1.65 + vec2(3.1, 8.7) + drift)
			+ 0.3 * noise_field(p * 4.5 - drift);
		vec3 tint = mix(vec3(0.34, 0.48, 0.60), vec3(0.65, 0.49, 0.51), noise_field(p * 0.55));
		gas = vec4(tint, 0.25 * smoothstep(0.46, 0.83, wisps));
	} else {
		gas = storm_cloud(p, drift, mask.g);
	}
	COLOR = vec4(gas.rgb, feather * gas.a * opacity * MASK_OPACITY * MASK_OPACITY);
}
