shader_type canvas_item;
// Ground of an era map. TEXTURE = index map, one pixel per ground cell:
//   R = terrain index / 8 (0..2 biomes, 3 water, 4 path, 5 cliff rock), G = height level / 2.
// Each terrain has a tiling texture. Edges are jittered so they don't look like stairs,
// higher ground is a little lighter, and the foot of a cliff is in shadow.
uniform sampler2D tex0 : filter_nearest, repeat_enable;
uniform sampler2D tex1 : filter_nearest, repeat_enable;
uniform sampler2D tex2 : filter_nearest, repeat_enable;
uniform sampler2D tex3 : filter_nearest, repeat_enable;
uniform sampler2D tex4 : filter_nearest, repeat_enable;
uniform sampler2D tex5 : filter_nearest, repeat_enable;
uniform vec2 map_cells;        // size of the index map
uniform float cell = 8.0;      // world px per index pixel
uniform float tile = 64.0;     // world px per texture repeat
uniform float jitter = 1.0;    // edge jitter, in cells
uniform bool relief = false;
uniform sampler2D trails : filter_nearest;   // 8 px path mask, smoother than the cells
uniform bool has_trails = false;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec2 map_uv(vec2 world) {
	return clamp(world / (map_cells * cell), vec2(0.0), vec2(0.9999));
}

void fragment() {
	vec2 world = UV * map_cells * cell;
	vec2 px = floor(world);
	vec2 j = (vec2(hash(floor(px / 2.0)), hash(floor(px / 2.0) + 17.0)) - 0.5) * cell * jitter;
	vec4 m = texture(TEXTURE, map_uv(world + j));
	float idx = floor(m.r * 8.0 + 0.5);
	vec2 t = (px + 0.5) / tile;
	vec4 c = texture(tex0, t);
	if (idx > 0.5) c = texture(tex1, t);
	if (idx > 1.5) c = texture(tex2, t);
	if (idx > 2.5) c = texture(tex3, t);
	if (idx > 3.5) c = texture(tex4, t);
	if (idx > 4.5) c = texture(tex5, t);
	if (has_trails && idx < 2.5) {
		vec2 tj = (vec2(hash(px), hash(px + 5.0)) - 0.5) * 4.0;
		if (texture(trails, clamp((world + tj) / (map_cells * cell), vec2(0.0), vec2(0.9999))).r > 0.5)
			c = texture(tex4, t);
	}
	if (relief) {
		float lvl = m.g * 2.0;
		c.rgb *= 1.0 + 0.07 * lvl;
		// shadow cast southwards by a higher cell just above
		float above = texture(TEXTURE, map_uv(world + vec2(0.0, -10.0))).g * 2.0;
		if (above > lvl + 0.5) c.rgb *= 0.62;
	}
	COLOR = c;
}
