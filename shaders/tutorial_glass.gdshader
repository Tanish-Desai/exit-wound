shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 surface_size = vec2(460.0, 110.0);
uniform float blur_lod = 3.0;

void fragment() {
	vec2 q = abs((UV - 0.5) * surface_size) - surface_size * 0.5 + vec2(4.0);
	float edge_distance = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 4.0;
	float mask = 1.0 - smoothstep(-0.5, 0.5, edge_distance);
	float outline = smoothstep(-2.5, -1.5, edge_distance);
	vec3 blurred = textureLod(screen_texture, SCREEN_UV, blur_lod).rgb;
	vec3 glass = mix(blurred, vec3(0.055, 0.08, 0.085), 0.66);
	COLOR = vec4(mix(glass, vec3(0.0), outline), mask) * COLOR;
}
