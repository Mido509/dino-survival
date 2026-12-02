shader_type canvas_item;
// Ground of an era map. TEXTURE = biome index map (one pixel per ground cell, R = index / 4).
// Each biome has a tiling texture; edges between biomes are jittered so they don't look like stairs.
uniform sampler2D tex0 : filter_nearest, repeat_enable;
uniform sampler2D tex1 : filter_nearest, repeat_enable;
uniform sampler2D tex2 : filter_nearest, repeat_enable;
uniform sampler2D tex3 : filter_nearest, repeat_enable;
uniform vec2 map_cells;        // size of the index map
uniform float cell = 8.0;      // world px per index pixel
uniform float tile = 64.0;     // world px per texture repeat

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 world = UV * map_cells * cell;
	vec2 px = floor(world);
	vec2 jitter = (vec2(hash(floor(px / 2.0)), hash(floor(px / 2.0) + 17.0)) - 0.5) * cell;
	vec2 uv = clamp((world + jitter) / (map_cells * cell), vec2(0.0), vec2(0.9999));
	float idx = floor(texture(TEXTURE, uv).r * 4.0 + 0.5);
	vec2 t = (px + 0.5) / tile;
	vec4 c = texture(tex0, t);
	if (idx > 0.5) c = texture(tex1, t);
	if (idx > 1.5) c = texture(tex2, t);
	if (idx > 2.5) c = texture(tex3, t);
	COLOR = c;
}
