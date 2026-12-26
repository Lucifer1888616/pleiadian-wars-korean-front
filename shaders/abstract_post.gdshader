// Ink lines where colours meet, on flat paper.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 1.2;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 l = texture(screen, SCREEN_UV - vec2(px.x, 0.0)).rgb;
	vec3 r = texture(screen, SCREEN_UV + vec2(px.x, 0.0)).rgb;
	vec3 u = texture(screen, SCREEN_UV - vec2(0.0, px.y)).rgb;
	vec3 d = texture(screen, SCREEN_UV + vec2(0.0, px.y)).rgb;
	float edge = length(r - l) + length(d - u);
	float ink = smoothstep(0.22, 0.5, edge);
	// a faint paper tooth
	float grain = fract(sin(dot(floor(FRAGCOORD.xy / 2.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	c += grain * 0.028;
	COLOR = vec4(mix(c, vec3(0.08, 0.08, 0.14), ink * 0.85), 1.0);
}
