shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 surface_size = vec2(260.0, 54.0);
uniform vec4 base_tint : source_color = vec4(0.12, 0.19, 0.20, 0.80);
uniform float focus_amount : hint_range(0.0, 1.0) = 0.0;
uniform float blur_lod : hint_range(0.0, 5.0) = 3.0;
uniform float corner_radius = 3.0;

void fragment() {
	vec2 half_size = surface_size * 0.5;
	vec2 q = abs((UV - 0.5) * surface_size) - half_size + vec2(corner_radius);
	float distance_to_edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_radius;
	float mask = 1.0 - smoothstep(-0.6, 0.6, distance_to_edge);
	float border = smoothstep(-1.8, -0.7, distance_to_edge);
	vec3 blurred = textureLod(screen_texture, SCREEN_UV, blur_lod).rgb;
	vec3 tint = mix(base_tint.rgb, vec3(0.18, 0.31, 0.32), focus_amount);
	vec3 glass = mix(blurred, tint, base_tint.a);
	// A restrained vertical wash keeps the frosted surface legible over black, too.
	glass += vec3(0.035, 0.05, 0.05) * (1.0 - UV.y);
	vec3 edge = mix(vec3(0.34, 0.48, 0.49), vec3(0.44, 0.94, 0.82), focus_amount);
	COLOR = vec4(mix(glass, edge, border * 0.85), mask * 0.96) * COLOR;
}
