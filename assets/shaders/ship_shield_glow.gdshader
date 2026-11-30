shader_type canvas_item;
render_mode unshaded;
varying float strength;
void vertex() {
	strength = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec4 mask = texture(TEXTURE, UV);
	float radius = mix(0.24, 1.0, clamp(strength, 0.0, 1.0));
	float edge = smoothstep(1.0 - radius, 1.0 - radius + 0.20, mask.r);
	float halo = edge * (0.20 + 0.55 * mask.r);
	float alpha = halo * (1.0 - mask.g) * mix(0.48, 1.0, strength);
	COLOR = vec4(vec3(0.32, 0.76, 1.0), COLOR.a * alpha);
}
