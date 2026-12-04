shader_type canvas_item;
// Plants bending in the wind. The top of the sprite (UV.y = 0) moves, the base stays put.
// Offsets are rounded to whole pixels so the sprite shears like hand-made pixel art.
// wind (global): xy = direction, z = strength 0..1, w = gust speed.
global uniform vec4 wind;
uniform float amp = 2.0;      // max lean in pixels at the top

void vertex() {
	vec2 wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float bend = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.5);
	// a gust is a band that travels across the map along the wind
	float g = 0.5 + 0.5 * sin(dot(wp, wind.xy) * 0.004 - TIME * wind.w);
	g = g * g * g;
	float idle = sin(TIME * 1.7 + wp.x * 0.05 + wp.y * 0.031) * 0.3;
	float lean = (idle + wind.z * (0.35 + 1.4 * g)) * amp * bend;
	VERTEX += round(wind.xy * lean);
}
