shader_type canvas_item;
render_mode unshaded;

varying vec2 cloud_position;
varying vec2 noise_origin;
varying float interior;
varying float opacity;

void vertex() {
	cloud_position = VERTEX;
	noise_origin = COLOR.gb * 17.0;
	interior = COLOR.r;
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

float puff(vec2 point, vec2 center, float radius) {
	return 1.0 - smoothstep(0.10, 1.0, length(point - center) / radius);
}

void fragment() {
	vec2 drift = vec2(TIME * 0.005, -TIME * 0.003);
	vec2 p = cloud_position * 2.8 + noise_origin;
	float cushion = noise_field(p * 0.64 + drift);
	float grain = noise_field(p * 2.3 - drift);
	vec2 body = cloud_position + vec2(cushion - 0.5, grain - 0.5) * 0.12;
	vec2 shift = (fract(noise_origin * 0.37) - 0.5) * 0.19;
	float clear = 1.0 - 0.79 * puff(body, vec2(-0.17, -0.29) + shift, 0.47);
	clear *= 1.0 - 0.71 * puff(body, vec2(0.30, -0.17) - shift, 0.42);
	clear *= 1.0 - 0.66 * puff(body, vec2(-0.34, 0.13) - shift, 0.38);
	clear *= 1.0 - 0.77 * puff(body, vec2(0.10, 0.17), 0.51);
	clear *= 1.0 - 0.60 * puff(body, vec2(0.01, 0.47) + shift, 0.34);
	float density = (1.0 - clear) * 0.84 + cushion * 0.11 + grain * 0.05;
	float light = smoothstep(0.13, 0.77, density);
	vec3 shadow = vec3(0.26, 0.19, 0.47);
	vec3 lit = mix(vec3(0.69, 0.47, 0.82), vec3(0.41, 0.58, 0.83), cushion);
	float feather = smoothstep(0.0, 0.34, interior);
	COLOR = vec4(mix(shadow, lit, light), feather * (0.15 + density * 0.61) * opacity);
}
