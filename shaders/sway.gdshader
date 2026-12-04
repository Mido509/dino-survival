shader_type canvas_item;
// Plants bending in the wind. The top of the sprite (UV.y = 0) moves, the base stays put.
// Offsets are rounded to whole pixels so the sprite shears like hand-made pixel art.
// wind (global): xy = direction, z = strength 0..1, w = gust speed.
global uniform vec4 wind;
uniform float amp = 2.0;      // max lean in pixels at the top
// tall plants: see-through where they hide the local player (global player_pos, world pixels)
global uniform vec2 player_pos;
uniform bool fade = false;
varying vec2 world_px;
varying float base_y;

void vertex() {
	vec2 wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float bend = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.5);
	// a gust is a band that travels across the map along the wind
	float g = 0.5 + 0.5 * sin(dot(wp, wind.xy) * 0.004 - TIME * wind.w);
	g = g * g * g;
	float idle = sin(TIME * 1.7 + wp.x * 0.05 + wp.y * 0.031) * 0.3;
	float lean = (idle + wind.z * (0.35 + 1.4 * g)) * amp * bend;
	VERTEX += round(wind.xy * lean);
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	base_y = MODEL_MATRIX[3].y;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	if (fade && base_y > player_pos.y && base_y - player_pos.y < 90.0) {
		vec2 d = (world_px - (player_pos + vec2(0.0, -6.0))) / vec2(16.0, 22.0);
		if (dot(d, d) < 1.0) c.a *= 0.35;
	}
	COLOR = c;
}
