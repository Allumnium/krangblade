shader_type canvas_item;
render_mode unshaded;
varying float strength;
varying float impact;
void vertex() {
	strength = clamp(INSTANCE_CUSTOM.x, 0.0, 1.0);
	impact = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
}
void fragment() {
	vec4 mask = texture(TEXTURE, UV);
	float radius = mix(0.28, 0.14, strength) + 0.16 * impact;
	float edge = smoothstep(1.0 - radius, 1.0 - radius + 0.13, mask.r);
	float opacity = mix(0.19, 0.095, strength) + 0.34 * impact;
	float alpha = edge * (1.0 - mask.g) * opacity;
	COLOR = vec4(mix(vec3(0.22, 0.58, 0.88), vec3(0.65, 0.88, 1.0), impact), COLOR.a * alpha);
}
