shader_type canvas_item;
// Ground of a structured map (MapGen), drawn as smooth "autotiled" terrain.
// TEXTURE = one pixel per 32 px cell: R = terrain / 8 (0 arid, 1 forest, 2 banks, 3 water, 4 ramp, 5 ford),
// G = height level / 2, B = cliff (1 wall facing south, 0.5 other cliff edge).
// Each pixel blends the 4 surrounding cell centres per terrain (like marching squares), adds a little
// noise and keeps the strongest terrain: rounded, organic borders instead of square cells.
// A dark 1 px outline marks the borders, water moves and gets a light shore line,
// south-facing cliffs are drawn as a rock wall with a lit rim and a shadow at their foot.
uniform sampler2D tex0 : filter_nearest, repeat_enable;   // arid
uniform sampler2D tex1 : filter_nearest, repeat_enable;   // forest
uniform sampler2D tex2 : filter_nearest, repeat_enable;   // banks
uniform sampler2D tex3 : filter_nearest, repeat_enable;   // water
uniform sampler2D tex4 : filter_nearest, repeat_enable;   // path
uniform sampler2D tex5 : filter_nearest, repeat_enable;   // cliff rock
uniform sampler2D wall : filter_nearest, repeat_enable;   // cliff face, one cell high, tiles horizontally
uniform bool has_wall = false;
uniform sampler2D atlas : filter_nearest;      // autotile atlas (32 px tiles)
uniform sampler2D dual_map : filter_nearest;   // RG8: atlas column, row for each cell corner
uniform bool has_atlas = false;
uniform sampler2D water_mask : filter_nearest;  // same layout as the atlas: R water, G shore line
uniform bool has_water_mask = false;
uniform sampler2D cliff_side : filter_nearest, repeat_enable;   // rock strip for east / west drops
uniform sampler2D cliff_top : filter_nearest, repeat_enable;    // grass rim + rock lip for north drops
uniform bool has_edges = false;
uniform sampler2D trails : filter_nearest;
uniform sampler2D index_map : filter_nearest;   // same image as the sprite texture
uniform vec2 map_cells;
uniform float cell = 32.0;
uniform float tile = 96.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

vec4 cell_at(vec2 c) {
	return texture(index_map, (clamp(c, vec2(0.0), map_cells - 1.0) + 0.5) / map_cells);
}

int terrain_of(vec4 m) { return int(floor(m.r * 8.0 + 0.5)); }

vec4 tex_of(int t, vec2 px, float time) {
	vec2 uv = (px + 0.5) / tile;
	if (t == 0) return texture(tex0, uv);
	if (t == 1) return texture(tex1, uv);
	if (t == 2) return texture(tex2, uv);
	if (t == 3) return texture(tex3, uv + vec2(time * 0.01, sin(time * 0.6 + px.y * 0.05) * 0.004));
	if (t == 5) {
		// ford: shallow water over sand, with stepping stones
		vec4 wv = texture(tex3, uv + vec2(time * 0.01, 0.0));
		vec4 sand = texture(tex4, uv);
		vec4 c = mix(wv, sand, 0.45);
		vec2 st = floor(px / 7.0);
		if (hash(st) > 0.72 && length(fract(px / 7.0) - 0.5) < 0.32) c.rgb = vec3(0.55, 0.53, 0.5) * (0.85 + 0.3 * hash(st + 3.0));
		return c;
	}
	return texture(tex4, uv);
}

void fragment() {
	vec2 world = UV * map_cells * cell;
	vec2 px = floor(world);
	vec2 cf = px / cell - 0.5;          // position in cell-centre space
	vec2 c0 = floor(cf);
	vec2 f = cf - c0;
	float w[6] = float[6](0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
	vec4 m00 = cell_at(c0); vec4 m10 = cell_at(c0 + vec2(1, 0));
	vec4 m01 = cell_at(c0 + vec2(0, 1)); vec4 m11 = cell_at(c0 + vec2(1, 1));
	w[terrain_of(m00)] += (1.0 - f.x) * (1.0 - f.y);
	w[terrain_of(m10)] += f.x * (1.0 - f.y);
	w[terrain_of(m01)] += (1.0 - f.x) * f.y;
	w[terrain_of(m11)] += f.x * f.y;
	float n = (vnoise(px / 9.0) - 0.5) * 0.28 + (vnoise(px / 3.0) - 0.5) * 0.08;
	int best = 0; float bw = -1.0; float second = -1.0;
	for (int t = 0; t < 6; t++) {
		float v = w[t] + (w[t] > 0.0 ? n * float(t + 1) * 0.35 : -1.0);
		if (v > bw) { second = bw; bw = v; best = t; }
		else if (v > second) { second = v; }
	}
	vec4 c = tex_of(best, px, TIME);
	float margin = bw - second;
	if (has_atlas) {
		// dual grid: the tile under this pixel sits on the cell corners
		vec2 dp = px + cell * 0.5;
		vec2 dc = floor(dp / cell);
		vec2 local = dp - dc * cell;
		vec2 dsz = vec2(textureSize(dual_map, 0));
		vec2 t = floor(texture(dual_map, (dc + 0.5) / dsz).rg * 255.0 + 0.5);
		vec2 asz = vec2(textureSize(atlas, 0));
		vec2 auv = (t * cell + local + 0.5) / asz;
		c = texture(atlas, auv);
		margin = 1.0;
		best = -1;
		if (has_water_mask) {
			vec4 wm = texture(water_mask, auv);
			if (wm.r > 0.5) {
				// slow light waves and short-lived sparkles
				c.rgb *= 1.0 + 0.06 * sin(px.x * 0.12 + px.y * 0.07 + TIME * 1.4);
				float cellt = floor(TIME * 1.2 + hash(floor(px / 6.0)) * 9.0);
				if (hash(floor(px / 2.0) + cellt * 3.1) > 0.993) c.rgb += vec3(0.25, 0.28, 0.3);
				// foam breathing along the shore
				if (wm.g > 0.5) c.rgb = mix(c.rgb, vec3(0.86, 0.93, 0.95), 0.25 + 0.25 * sin(TIME * 2.2 + px.x * 0.35 + px.y * 0.2));
			}
		}
	}
	// trails (8 px mask) over land
	if (!has_atlas && best != 3 && best != 5) {
		vec2 tj = (vec2(hash(px), hash(px + 5.0)) - 0.5) * 3.0;
		if (texture(trails, clamp((world + tj) / (map_cells * cell), vec2(0.0), vec2(0.9999))).r > 0.5) {
			c = tex_of(4, px, TIME);
			margin = 1.0;
		}
	}
	// borders: dark outline on land, light shore line on water
	if (margin < 0.07) {
		if (best == 3 || best == 5) c.rgb = mix(c.rgb, vec3(0.78, 0.86, 0.88), 0.55);
		else c.rgb *= 0.72;
	}
	// relief
	vec4 here = cell_at(floor(px / cell));
	float lvl = here.g * 2.0;
	c.rgb *= 1.0 + 0.06 * lvl;
	float ly = mod(px.y, cell);
	if (here.b > 0.9 && has_wall) {
		// south-facing cliff: drawn face (grass rim included), darker towards the foot
		vec2 ws = vec2(textureSize(wall, 0));
		c = texture(wall, vec2(mod(px.x, ws.x) + 0.5, ly * ws.y / cell + 0.5) / ws);
		c.rgb *= mix(1.0, 0.8, ly / cell);
	} else if (here.b > 0.9) {
		// south-facing cliff: lit rim on top, rock wall, darker foot
		if (ly < 4.0) c.rgb *= 1.18;
		else if (ly < 5.0) c.rgb *= 0.55;
		else {
			vec2 ruv = (px + 0.5) / tile;
			c = texture(tex5, ruv);
			c.rgb *= mix(1.05, 0.7, (ly - 5.0) / (cell - 5.0));
		}
	} else if (here.b > 0.4 && has_edges) {
		// other cliff edges: drawn rim pieces laid over the ground
		vec2 cc = floor(px / cell);
		float lx = mod(px.x, cell);
		vec4 l = cell_at(cc + vec2(-1, 0));
		vec4 r = cell_at(cc + vec2(1, 0));
		vec4 u = cell_at(cc + vec2(0, -1));
		vec2 ss = vec2(textureSize(cliff_side, 0));
		vec2 ts = vec2(textureSize(cliff_top, 0));
		if (u.g < here.g && ly < ts.y) {
			vec4 o = texture(cliff_top, (vec2(mod(px.x, ts.x), ly) + 0.5) / ts);
			c.rgb = mix(c.rgb, o.rgb, o.a);
		}
		if (l.g < here.g && lx < ss.x) {
			vec4 o = texture(cliff_side, (vec2(ss.x - 1.0 - lx, mod(px.y, ss.y)) + 0.5) / ss);
			c.rgb = mix(c.rgb, o.rgb, o.a);
		}
		if (r.g < here.g && lx > cell - ss.x - 1.0) {
			vec4 o = texture(cliff_side, (vec2(lx - (cell - ss.x), mod(px.y, ss.y)) + 0.5) / ss);
			c.rgb = mix(c.rgb, o.rgb, o.a);
		}
	} else if (here.b > 0.4) {
		// other cliff edges: a dark lip along the drop
		vec4 l = cell_at(floor(px / cell) + vec2(-1, 0));
		vec4 r = cell_at(floor(px / cell) + vec2(1, 0));
		vec4 u = cell_at(floor(px / cell) + vec2(0, -1));
		float lx = mod(px.x, cell);
		if ((l.g < here.g && lx < 3.0) || (r.g < here.g && lx > cell - 4.0) || (u.g < here.g && ly < 3.0)) c.rgb *= 0.5;
	}
	// shadow at the foot of a wall
	vec4 above = cell_at(floor(px / cell) + vec2(0, -1));
	if (above.b > 0.9 && ly < 9.0) c.rgb *= mix(0.55, 0.85, ly / 9.0);
	COLOR = c;
}
