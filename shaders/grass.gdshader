// Tufts that ripple in gusts and part round the player's boots.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D blades : source_color, filter_nearest;
uniform vec3 pusher = vec3(0.0, -1000.0, 0.0);
uniform vec4 blasts[4];

varying vec3 tone;

void vertex() {
	tone = COLOR.rgb;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float high = 1.0 - UV.y;
	float gust = sin(TIME * 2.1 + origin.x * 0.23 + origin.z * 0.31) + 0.5 * sin(TIME * 4.3 + origin.x * 0.7);
	vec3 push = vec3(gust * 0.16, 0.0, gust * 0.07) * high;
	vec3 away = origin - pusher;
	float gap = length(away.xz);
	if (gap < 1.3 && abs(away.y) < 1.5) {
		push += vec3(away.x, 0.0, away.z) / max(gap, 0.05) * (1.3 - gap) * 0.6 * high;
		push.y -= (1.3 - gap) * 0.18 * high;
	}
	for (int i = 0; i < 4; i++) {
		float age = blasts[i].w;
		vec3 from = origin - blasts[i].xyz;
		float far = length(from);
		if (age < 1.2 && far < 14.0) {
			push.xz += from.xz / max(far, 0.1) * (1.0 - far / 14.0) * sin(age * 16.0) * exp(-age * 3.0) * high;
		}
	}
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + push;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	vec4 c = texture(blades, UV);
	ALBEDO = c.rgb * tone;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}
