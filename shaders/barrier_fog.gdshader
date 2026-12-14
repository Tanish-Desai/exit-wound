shader_type canvas_item;
render_mode unshaded;

uniform vec4 blockers[32];
uniform int blocker_count = 0;
uniform vec2 player_position;
uniform vec4 arena_bounds;
uniform float obscurity = 0.97;

varying vec2 viewport_position;

void vertex() {
	// Match the logical canvas coordinates supplied by barrier_fog.gd.
	// FRAGCOORD uses render-target pixels, which differ under window stretch
	// (especially in an embedded/resized web export).
	// The full-viewport ColorRect starts at (0, 0) in its CanvasLayer.
	// Keep its untransformed vertices: CANVAS_MATRIX also includes stretch.
	viewport_position = VERTEX;
}

float noise(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(noise(cell), noise(cell + vec2(1.0, 0.0)), blend.x),
		mix(noise(cell + vec2(0.0, 1.0)), noise(cell + vec2(1.0)), blend.x), blend.y);
}

void fragment() {
	vec2 point = viewport_position;
	vec2 direction = point - player_position;
	vec2 safe_direction = mix(vec2(0.0001), direction, greaterThan(abs(direction), vec2(0.0001)));
	bool hidden = false;
	for (int i = 0; i < 32; i++) {
		if (i >= blocker_count) { break; }
		vec2 near_edge = (blockers[i].xy - player_position) / safe_direction;
		vec2 far_edge = (blockers[i].zw - player_position) / safe_direction;
		vec2 low = min(near_edge, far_edge);
		vec2 high = max(near_edge, far_edge);
		float enter = max(max(low.x, low.y), 0.0);
		float leave = min(min(high.x, high.y), 1.0);
		// Keep the near face readable; conceal space beyond the far face.
		if (leave > enter && leave < 0.999) { hidden = true; break; }
	}
	bool inside = point.x >= arena_bounds.x && point.y >= arena_bounds.y && point.x <= arena_bounds.z && point.y <= arena_bounds.w;
	float clouds = cloud(point / 85.0 + vec2(TIME * 0.035, TIME * -0.02));
	float grain = noise(point + floor(TIME * 8.0));
	vec3 tint = mix(vec3(0.035, 0.055, 0.075), vec3(0.12, 0.16, 0.19), clouds) + (grain - 0.5) * 0.025;
	COLOR = vec4(tint, hidden && inside ? obscurity : 0.0);
}
