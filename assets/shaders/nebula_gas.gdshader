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

void fragment() {
	vec2 drift = vec2(TIME * 0.006, -TIME * 0.004);
	vec2 p = cloud_position * 3.2 + noise_origin;
	float broad = noise_field(p + drift);
	float eddies = noise_field(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 1.9 - drift);
	float gas = smoothstep(0.24, 0.72, broad * 0.69 + eddies * 0.31);
	vec2 flow = vec2(p.x * 1.7 + p.y * 0.8, p.y * 3.7 - p.x * 1.4);
	float filaments = noise_field(flow + vec2(broad * 2.7, eddies * 2.5) + drift);
	float filigree = noise_field(flow * 2.1 - drift);
	float dust = noise_field(flow * 5.3 + drift);
	float strands = smoothstep(0.43, 0.85, filaments * 0.62 + filigree * 0.27 + dust * 0.11);
	vec3 violet = mix(vec3(0.23, 0.10, 0.39), vec3(0.56, 0.24, 0.74), gas);
	vec3 color = mix(violet, vec3(0.27, 0.61, 0.88), strands * 0.83);
	float feather = smoothstep(0.0, 0.20, interior);
	COLOR = vec4(color, feather * (0.06 + gas * (0.37 + dust * 0.13) + strands * 0.20) * opacity);
}
