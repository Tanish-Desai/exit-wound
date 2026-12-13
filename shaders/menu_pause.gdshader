shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

float luminance(vec3 value) {
	return dot(value, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec3 world = texture(screen_texture, SCREEN_UV).rgb;
	vec2 px = SCREEN_PIXEL_SIZE;
	float gx = luminance(texture(screen_texture, SCREEN_UV + vec2(px.x, 0.0)).rgb)
		- luminance(texture(screen_texture, SCREEN_UV - vec2(px.x, 0.0)).rgb);
	float gy = luminance(texture(screen_texture, SCREEN_UV + vec2(0.0, px.y)).rgb)
		- luminance(texture(screen_texture, SCREEN_UV - vec2(0.0, px.y)).rgb);
	float edge = clamp(length(vec2(gx, gy)) * 1.6, 0.0, 1.0);
	vec3 outline_world = vec3(luminance(world) * 0.075 + edge * 0.32);
	// Retain the occupied body's cyan; sample the already fogged frame so pause
	// cannot reveal enemies or terrain hidden by sealed geometry.
	float cyan = smoothstep(0.12, 0.35, world.g - world.r) * step(world.b, world.g);
	vec3 treatment = mix(outline_world, world * 0.78, cyan);
	COLOR = vec4(treatment, 1.0) * COLOR;
}
