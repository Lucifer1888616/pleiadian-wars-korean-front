// A software-renderer picture: big square pixels and a small palette with
// ordered dithering, drawn under the status bar.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float lines = 400.0;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 res = vec2(floor(lines * aspect), lines);
	vec2 cell = floor(SCREEN_UV * res);
	vec3 c = texture(screen, (cell + 0.5) / res).rgb;
	// firm contrast and a slightly warm, heavy colour
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.35);
	c *= vec3(1.04, 1.0, 0.94);
	int i = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
	float dither = (BAYER[i] / 16.0 - 0.5);
	vec3 steps = vec3(22.0, 22.0, 18.0);
	c = floor(clamp(c, 0.0, 1.0) * steps + 0.5 + dither * 0.45) / steps;
	COLOR = vec4(c, 1.0);
}
