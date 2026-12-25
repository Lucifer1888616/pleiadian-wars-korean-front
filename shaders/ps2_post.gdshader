// Soft 448-line picture with 16-bit ordered dithering, drawn under the HUD.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float lines = 448.0;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 res = vec2(floor(lines * aspect), lines);
	vec2 cell = floor(SCREEN_UV * res);
	// a slight horizontal smear, like a composite signal
	vec2 step_x = vec2(0.6 / res.x, 0.0);
	vec3 c = texture(screen, SCREEN_UV).rgb * 0.6;
	c += (texture(screen, SCREEN_UV - step_x).rgb + texture(screen, SCREEN_UV + step_x).rgb) * 0.2;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(grey), c, 0.96);
	int i = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
	c += (BAYER[i] / 16.0 - 0.5) / 31.0;
	c = floor(clamp(c, 0.0, 1.0) * 31.0 + 0.5) / 31.0;
	c *= 1.0 - 0.035 * mod(cell.y, 2.0);
	COLOR = vec4(c, 1.0);
}
