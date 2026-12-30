// A field of upright sprites: each instance picks its own picture from a row,
// turns to face the camera, sways, bends from the player and shakes from blasts.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D sheet : source_color, filter_nearest;
uniform float across = 4.0;
uniform float sway = 0.1;
uniform vec3 pusher = vec3(0.0, -1000.0, 0.0);
uniform vec4 blasts[4];
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 lamps[4];
uniform vec4 lamp_colours[4];
varying vec3 lit;

varying float cell;
varying float shade;
varying float close;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 to = CAMERA_POSITION_WORLD - origin;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	cell = INSTANCE_CUSTOM.r;
	shade = INSTANCE_CUSTOM.b;
	// foliage thins out when the viewer is in among it, so it never blinds
	close = sway > 0.0 ? 1.0 - smoothstep(1.4, 3.2, length(to.xz)) : 0.0;
	// only what stands off the ground moves, and the tips most of all
	float high = (1.0 - UV.y) * (1.0 - UV.y);
	float phase = INSTANCE_CUSTOM.g * 6.2831 + origin.x * 0.17;
	float bend = sway * high * (sin(TIME * 1.3 + phase) + 0.45 * sin(TIME * 3.7 + phase * 2.3));
	if (sway > 0.0) {
		vec2 near = origin.xz - pusher.xz;
		float gap = length(near);
		if (gap < 1.7 && abs(origin.y - pusher.y) < 2.0) {
			bend += (1.7 - gap) * (dot(near, right.xz) < 0.0 ? -0.35 : 0.35) * (1.0 - UV.y);
		}
		for (int i = 0; i < 4; i++) {
			float age = blasts[i].w;
			float far = distance(origin, blasts[i].xyz);
			if (age < 1.6 && far < 18.0) {
				bend += (1.0 - far / 18.0) * sin(age * 19.0 + far) * exp(-age * 2.6) * sway * 7.0 * high;
			}
		}
	}
	lit = tint.rgb;
	for (int i = 0; i < 4; i++) {
		float near = 1.0 - distance(origin + vec3(0.0, 1.0, 0.0), lamps[i].xyz) / max(lamps[i].w, 0.1);
		lit += lamp_colours[i].rgb * max(near, 0.0) * 1.3;
	}
	vec3 world = origin + right * (VERTEX.x * size + bend) + vec3(0.0, VERTEX.y * size, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	vec4 c = texture(sheet, vec2((UV.x + cell) / across, UV.y));
	ALBEDO = c.rgb * shade * lit;
	float grain = fract(dot(floor(FRAGCOORD.xy), vec2(0.7548, 0.5698)));
	ALPHA = grain < close * 0.85 ? 0.0 : c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
