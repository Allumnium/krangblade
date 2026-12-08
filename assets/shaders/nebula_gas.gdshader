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
	vec2 flow = cloud_position + vec2(0.18, -0.12);
	float curl = 3.4 * exp(-dot(flow, flow) * 1.65) + 0.22 * sin(TIME * 0.065 + noise_origin.x);
	float c = cos(curl);
	float s = sin(curl);
	vec2 p = mat2(vec2(c, s), vec2(-s, c)) * flow * 3.8 + noise_origin;
	float cushion = noise_field(p * 0.64 + drift);
	float grain = noise_field(p * 2.3 - drift);
	float folds = noise_field(p + vec2(grain, cushion) * 0.85 + drift);
	float density = smoothstep(0.14, 0.85, 0.56 * folds + 0.34 * cushion + 0.10 * grain);
	float light = smoothstep(0.13, 0.77, density);
	float stream = p.x * 2.25 + 0.9 * p.y + 1.55 * folds;
	vec3 weights = pow(0.5 + 0.5 * cos(stream + vec3(0.0, 2.0944, 4.1888)), vec3(3.0));
	vec3 color = (weights.x * vec3(0.78, 0.24, 0.34)
		+ weights.y * vec3(0.20, 0.64, 0.49)
		+ weights.z * vec3(0.26, 0.47, 0.88)) / (weights.x + weights.y + weights.z);
	vec3 shadow = mix(vec3(0.12, 0.10, 0.25), color * 0.58, 0.68);
	vec3 lit = mix(color, vec3(0.81, 0.85, 0.97), 0.24 * light);
	vec2 mask = texture(TEXTURE, UV).rg;
	float feather = smoothstep(0.04, 0.85, mask.r);
	float gas_alpha = mix(0.15 + density * 0.61, 0.92, smoothstep(0.08, 0.88, mask.g));
	COLOR = vec4(mix(shadow, lit, light), feather * gas_alpha * opacity);
}
