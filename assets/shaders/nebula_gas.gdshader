shader_type canvas_item;
render_mode unshaded;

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

void fragment() {
	vec2 drift = vec2(TIME * 0.005, -TIME * 0.003);
	vec2 p = cloud_position * 2.8 + noise_origin;
	float cushion = noise_field(p * 0.64 + drift);
	float grain = noise_field(p * 2.3 - drift);
	float folds = noise_field(p + vec2(grain, cushion) * 0.63 + drift);
	float density = smoothstep(0.14, 0.85, 0.56 * folds + 0.34 * cushion + 0.10 * grain);
	float light = smoothstep(0.13, 0.77, density);
	vec3 shadow = vec3(0.26, 0.19, 0.47);
	vec3 lit = mix(vec3(0.69, 0.47, 0.82), vec3(0.41, 0.58, 0.83), cushion);
	vec2 mask = texture(TEXTURE, UV).rg;
	float feather = smoothstep(0.04, 0.85, mask.r);
	float gas_alpha = mix(0.15 + density * 0.61, 0.92, smoothstep(0.08, 0.88, mask.g));
	COLOR = vec4(mix(shadow, lit, light), feather * gas_alpha * opacity);
}
